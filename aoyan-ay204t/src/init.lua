local capabilities = require "st.capabilities"
local ZigbeeDriver = require "st.zigbee"
local clusters = require "st.zigbee.zcl.clusters"
local defaults = require "st.zigbee.defaults"
local constants = require "st.zigbee.constants"
local data_types = require "st.zigbee.data_types"
local generic_body = require "st.zigbee.generic_body"
local messages = require "st.zigbee.messages"
local zcl = require "st.zigbee.zcl"

local TUYA_CLUSTER = 0xEF00
local PRESENCE_DP = 1
local SENSITIVITY_DP = 2
local ILLUMINANCE_DP = 106

local PREFERENCE_NAMESPACE = "drumfield13835."
local SENSITIVITY_PREFERENCE = "detectionSensitivity"
local ABSENCE_DELAY_PREFERENCE = "absenceDelay"
local DEFAULT_SENSITIVITY = 10
local CONFIRMED_SENSITIVITY = "confirmedSensitivity"
local ABSENCE_STARTED_AT = "absenceStartedAt"
local ABSENCE_TIMER = "absenceTimer"
local DEFAULT_ABSENCE_DELAY = 30
local PENDING_SENSITIVITY = "pendingSensitivity"
local TUYA_VALUE = 0x02
local transaction = 0

local function preference_value(preferences, name)
  return tonumber(preferences[PREFERENCE_NAMESPACE .. name] or preferences[name])
end

local function send_sensitivity(device, value)
  transaction = (transaction + 1) % 65536
  local header = zcl.ZclHeader({ cmd = data_types.ZCLCommandId(0x00) })
  header.frame_ctrl:set_cluster_specific()
  header.frame_ctrl:set_disable_default_response()

  device:send(messages.ZigbeeMessageTx({
    address_header = messages.AddressHeader(
      constants.HUB.ADDR,
      constants.HUB.ENDPOINT,
      device:get_short_address(),
      device:get_endpoint(TUYA_CLUSTER),
      constants.HA_PROFILE_ID,
      TUYA_CLUSTER
    ),
    body = zcl.ZclMessageBody({
      zcl_header = header,
      zcl_body = generic_body.GenericBody(string.pack(
        ">I2BBI2I4", transaction, SENSITIVITY_DP, TUYA_VALUE, 4, value
      )),
    }),
  }))
end

local function apply_sensitivity(device, value)
  if value and value >= 0 and value <= 19 and value % 1 == 0 then
    device:set_field(PENDING_SENSITIVITY, { value = value, sent_at = os.time() })
    send_sensitivity(device, value)
  end
end

local function cancel_absence_timer(device)
  local timer = device:get_field(ABSENCE_TIMER)
  if timer then
    device.thread:cancel_timer(timer)
    device:set_field(ABSENCE_TIMER, nil)
  end
end

local function finish_absence(device)
  device:set_field(ABSENCE_TIMER, nil)
  device:set_field(ABSENCE_STARTED_AT, nil, { persist = true })
  device:emit_event(capabilities.presenceSensor.presence.not_present())
end

local function schedule_absence(device)
  cancel_absence_timer(device)
  local started_at = device:get_field(ABSENCE_STARTED_AT)
  if not started_at then
    return
  end

  local delay = preference_value(device.preferences, ABSENCE_DELAY_PREFERENCE) or DEFAULT_ABSENCE_DELAY
  local remaining = delay - (os.time() - started_at)
  if remaining <= 0 then
    finish_absence(device)
    return
  end

  local timer = device.thread:call_with_delay(remaining, function()
    finish_absence(device)
  end, "AY204T absence delay")
  device:set_field(ABSENCE_TIMER, timer)
end

local function handle_presence(device, value)
  if not device:supports_capability(capabilities.presenceSensor) then
    return
  end

  local state = device:get_latest_state("main", capabilities.presenceSensor.ID, "presence")
  if value == 1 then
    cancel_absence_timer(device)
    if device:get_field(ABSENCE_STARTED_AT) then
      device:set_field(ABSENCE_STARTED_AT, nil, { persist = true })
    end
    if state ~= "present" then
      device:emit_event(capabilities.presenceSensor.presence.present())
    end
  elseif value == 0 then
    if not state then
      finish_absence(device)
    elseif state == "present" and not device:get_field(ABSENCE_STARTED_AT) then
      device:set_field(ABSENCE_STARTED_AT, os.time(), { persist = true })
      schedule_absence(device)
    end
  end
end

local function init(_, device)
  if not device:supports_capability(capabilities.presenceSensor) then
    local profile = "tuya-presence-sensor-4"
    if device:get_manufacturer() == "HOBEIAN" and device:get_model() == "ZG-204ZV" then
      profile = "tuya-presence-sensor-2"
    end
    device:try_update_metadata({ profile = profile })
  else
    schedule_absence(device)
    local sensitivity = preference_value(device.preferences, SENSITIVITY_PREFERENCE)
    if sensitivity and sensitivity ~= DEFAULT_SENSITIVITY
        and sensitivity ~= device:get_field(CONFIRMED_SENSITIVITY) then
      apply_sensitivity(device, sensitivity)
    end
  end
end

local function info_changed(_, device, _, args)
  local old = args.old_st_store
  local old_main = old.profile and old.profile.components and old.profile.components.main
  if old_main and old_main.capabilities and old_main.capabilities.motionSensor then
    return -- Do not send the new preference default during profile migration.
  end

  local old_preferences = old.preferences or {}
  if preference_value(old_preferences, ABSENCE_DELAY_PREFERENCE) ~= preference_value(device.preferences, ABSENCE_DELAY_PREFERENCE) then
    schedule_absence(device)
  end

  local previous = preference_value(old_preferences, SENSITIVITY_PREFERENCE)
  local value = preference_value(device.preferences, SENSITIVITY_PREFERENCE)
  if value ~= previous then
    apply_sensitivity(device, value)
  end
end

local function handle_tuya_report(_, device, zb_rx)
  local payload = zb_rx.body.zcl_body.body_bytes
  local offset = 3 -- The two-byte Tuya transaction identifier precedes the records.
  while offset + 3 <= #payload do
    local datapoint, data_type, length, value_offset = string.unpack(">BBI2", payload, offset)
    if value_offset + length - 1 > #payload then
      return
    end

    if datapoint == PRESENCE_DP and (data_type == 0x01 or data_type == 0x04) and length == 1 then
      handle_presence(device, payload:byte(value_offset))
    elseif datapoint == SENSITIVITY_DP and data_type == TUYA_VALUE and length == 4 then
      local pending = device:get_field(PENDING_SENSITIVITY)
      local reported = string.unpack(">I4", payload, value_offset)
      if reported ~= device:get_field(CONFIRMED_SENSITIVITY) then
        device:set_field(CONFIRMED_SENSITIVITY, reported, { persist = true })
      end
      if pending and reported == pending.value then
        device:set_field(PENDING_SENSITIVITY, nil)
      end
    elseif datapoint == ILLUMINANCE_DP and data_type == TUYA_VALUE and length == 4 then
      local lux = string.unpack(">I4", payload, value_offset)
      device:emit_event(capabilities.illuminanceMeasurement.illuminance(lux))
    end

    offset = value_offset + length
  end

  -- Retry once during a later wake window if the initial write was not echoed.
  local pending = device:get_field(PENDING_SENSITIVITY)
  if pending and os.time() - pending.sent_at >= 3 then
    device:set_field(PENDING_SENSITIVITY, nil)
    send_sensitivity(device, pending.value)
  end
end

local function refresh(_, device)
  if not device:supports_capability(capabilities.temperatureMeasurement) then
    return
  end
  device:send(clusters.TemperatureMeasurement.attributes.MeasuredValue:read(device))
  device:send(clusters.RelativeHumidity.attributes.MeasuredValue:read(device))
end

local driver = {
  supported_capabilities = {
    capabilities.presenceSensor,
    capabilities.illuminanceMeasurement,
    capabilities.temperatureMeasurement,
    capabilities.relativeHumidityMeasurement,
    capabilities.refresh,
  },
  capability_handlers = {
    [capabilities.refresh.ID] = { [capabilities.refresh.commands.refresh.NAME] = refresh },
  },
  lifecycle_handlers = {
    init = init,
    added = refresh,
    infoChanged = info_changed,
  },
  zigbee_handlers = {
    cluster = {
      [TUYA_CLUSTER] = {
        [0x01] = handle_tuya_report,
        [0x02] = handle_tuya_report,
      },
    },
  },
}

-- The AY204T also sends Tuya temperature and humidity DPs. Its ZCL attributes
-- already report both measurements with hundredth-unit resolution.
defaults.register_for_default_handlers(driver, {
  capabilities.temperatureMeasurement,
  capabilities.relativeHumidityMeasurement,
})

ZigbeeDriver("aoyan-ay204t", driver):run()

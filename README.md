# SmartThings Edge Drivers

## AOYAN AY204T Presence Sensor

AOYAN AY204T와 HOBEIAN ZG-204ZV Zigbee 센서를 지원하는 Edge 드라이버입니다. AY204T는 `tuya-presence-sensor-4` 프로필에서 재실, 조도, 온도, 습도를 표시합니다. 온습도 미탑재 ZG-204ZV는 `tuya-presence-sensor-2` 프로필에서 재실과 조도를 표시합니다.

### 설치

1. [SmartThings 드라이버 설치 링크](https://bestow-regional.api.smartthings.com/invite/qWjBN3X5majy)를 열고 SmartThings에서 사용하는 Samsung 계정으로 로그인합니다.
2. 채널 초대를 수락하고 SmartThings 허브를 등록합니다.
3. **AOYAN AY204T Presence Sensor**를 선택해 허브에 설치합니다.
4. 새 센서는 SmartThings 앱에서 추가합니다. 이미 연결된 센서는 기기 상세 화면의 **⋮ → 드라이버 → 다른 드라이버 선택**에서 이 드라이버로 전환할 수 있습니다.

### 지원 기기

| 제조사 | 모델 | 프로필 | 측정 기능 |
| --- | --- | --- | --- |
| AOYAN | `AY204T` | `tuya-presence-sensor-4` | 재실, 조도, 온도, 습도 |
| HOBEIAN | `ZG-204ZV` (온습도 미탑재 버전에서 확인) | `tuya-presence-sensor-2` | 재실, 조도 |

AY204T는 제조사 문자열 `AOYAN`과 뒤에 ASCII 공백 11개가 붙은 문자열에 모두 매칭됩니다. [Fingerprint 원본](aoyan-ay204t/fingerprints.yml)

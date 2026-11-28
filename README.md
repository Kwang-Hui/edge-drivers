# SmartThings Edge Drivers

## AOYAN AY204T Presence Sensor

AOYAN AY204T Zigbee 센서의 재실, 조도, 온도, 습도를 SmartThings에 표시하는 Edge 드라이버입니다. 프로필 이름은 `tuya-presence-sensor-4`입니다.

### 설치

1. [SmartThings 드라이버 설치 링크](https://bestow-regional.api.smartthings.com/invite/qWjBN3X5majy)를 열고 SmartThings에서 사용하는 Samsung 계정으로 로그인합니다.
2. 채널 초대를 수락하고 SmartThings 허브를 등록합니다.
3. **AOYAN AY204T Presence Sensor**를 선택해 허브에 설치합니다.
4. 새 센서는 SmartThings 앱에서 추가합니다. 이미 연결된 센서는 기기 상세 화면의 **⋮ → 드라이버 → 다른 드라이버 선택**에서 이 드라이버로 전환할 수 있습니다.

### 지원 Zigbee fingerprint

| Fingerprint ID | 제조사 문자열 | 모델 문자열 |
| --- | --- | --- |
| `AOYAN/AY204T` | `AOYAN` | `AY204T` |
| `AOYAN/AY204T/padded` | `AOYAN` 뒤에 ASCII 공백 11개 | `AY204T` |

두 fingerprint는 동일한 `tuya-presence-sensor-4` 프로필을 사용합니다. [Fingerprint 원본](aoyan-ay204t/fingerprints.yml)

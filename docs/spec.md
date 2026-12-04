# 설계 명세: 추적형 광학 드론 경보 노드 (병합안)

2026-12-04. 팀원 트래커(tracker/)를 기반으로 여러 프레임 경보 판단을 더했다.

## 구성
- HuskyLens v1 (UART 9600 8N1) → huskylens.v 파서 → 라운드마다 x, y, w, h, 플래그를 고정
- PicoRV32 3개가 같은 펌웨어(tracker/firmware/main.S)를 실행 → 결과 {alert, tilt, pan} 48비트를 다수결
- 서보 PWM 2채널(팬·틸트), 진단 UART(64바이트 스냅샷, 115200)

## 스위치와 LED (DE2)
| 신호 | 핀 | 뜻 |
|---|---|---|
| SW[0] | PIN_N25 | 1 = TMR 다수결, 0 = CPU0 단독 |
| SW[1] | PIN_N26 | CPU0 결과에 고장 주입 |
| SW[2] | PIN_P25 | 서보 PWM 출력 켬 (끄면 카메라 고정) |
| SW[3] | PIN_AE14 | 1 = 판단 끔(기준선: 탐지 즉시 경보) |
| LEDG[0] | PIN_AE22 | 경보 레벨 ≥ 1 |
| LEDG[1] | PIN_AF22 | 경보 레벨 2 (위협) |

핀은 DE2 사용자 매뉴얼에서 확인했다. LEDR[8:0]은 기존 그대로.

## CPU 메모리맵 (0x1000_0000 + 오프셋)
읽기: 0x00 라운드 번호, 0x04 플래그, 0x08 x, 0x0c y, 0x10 이전 팬, 0x14 이전 틸트, 0x28 박스 폭 w, 0x2c 박스 높이 h
쓰기: 0x18 팬, 0x1c 틸트, 0x24 경보 레벨, 0x20 커밋(라운드 번호)

플래그: bit0 target_valid, bit1 comm_error, bit2 judge_off(SW3), bit3 pwm_enable(SW2)

## 경보 판단 (펌웨어)
- 세계 좌표: wx = (x − 160) ± ((팬 − 1500) << WORLD_SHIFT). 서보가 켜진 라운드에만 서보 항을 더한다. 카메라가 따라 움직여도 같은 표적은 같은 wx를 가진다. wy도 같은 방식.
- 크기: size = w + h
- 최근 8개 탐지 프레임을 링버퍼에 둔다.
- 레벨 0: 탐지 프레임이 CONFIRM_FRAMES 미만
- 레벨 1: 연속 확인됨
- 레벨 2: 확인된 뒤 8프레임 전보다 size가 APPROACH_DELTA 이상 커지거나(접근), |Δwx|+|Δwy|가 MOVE_DELTA 이상(이동). 표적을 잃을 때까지 유지
- 놓침이 MISS_LIMIT 프레임 연속이면 모두 0으로 초기화. 그 전까지는 레벨 유지
- 통신 오류 라운드: 직전 출력 유지
- judge_off: 탐지 있으면 2, 없으면 0 (판단 없는 기준선)

상수는 tracker/config.json. WORLD_SHIFT, APPROACH_DELTA, MOVE_DELTA는 초기값이며 실측 보정이 필요하다 (서보 µs당 화면 픽셀 수 미확인).

## 실험
- 주 실험: SW2=0(카메라 고정)에서 SW3 켜고 끈 두 조건의 오경보·놓침·경보 지연을 진단 로그(alert_level, judge_off 열)로 비교
- 시연: SW2=1 추적 + SW0/SW1 TMR 고장 주입

## 진단 로그 추가 필드
바이트 60 = 다수결 뒤 경보 레벨, 바이트 61 = 입력 플래그 하위 4비트. scripts/capture_log.py가 alert_level, judge_off 열로 푼다.

## 검증
- tracker/sim/tb_alert.v: 실제 펌웨어를 돌리는 CPU 1개에 라운드를 직접 넣어 레벨 전이를 검사
- 회귀: tb_tracker 등 기존 5개
- 실행: tracker/에서 `python scripts/run_sim.py --iverilog C:\iverilog\bin\iverilog.exe`
- 보드 검증(다운로드, 카메라, 서보, 움직이는 중 인식 유지)은 사람이 해야 한다. 아직 안 했다.

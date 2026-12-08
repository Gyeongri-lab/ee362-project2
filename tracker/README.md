# HuskyLens v1 · DE2 · RISC-V 3코어 2축 추적기

대상: **SEN0305 HuskyLens v1 / DE2 Cyclone II EP2C35F672C6**. 갱신: 2026.12.01.

학습한 물체 하나를 화면 중앙에 유지하도록 카메라를 좌우·상하로 움직인다. DE2 FPGA 안의 PicoRV32 세 개가 같은 입력과 프로그램으로 팬·틸트 지령을 계산하고, 같은 회차의 결과 두 개가 일치하면 채택한다. 스위치로 코어 0 출력에 오류를 넣고 단일 경로와 다수결 경로를 비교한다.

**코드는 v1용이다. 실제 카메라 통신·보드 프로그램 실행·모터 추적은 실물에서 확인해야 한다.** 시뮬레이션과 FPGA 빌드 결과는 [VALIDATION.md](VALIDATION.md)에 따로 기록한다. 과제 조건은 상위 [R2.1 요구사항](../PROJECT_2_REQUIREMENTS_R2.1.md)을 따른다.

## 1. 열 파일과 회로 구성

Quartus에서 **[simple_tracker.qpf](simple_tracker.qpf)** 를 연다. 새 프로젝트를 만들 필요는 없다.

```text
HuskyLens v1 <--UART--> huskylens (요청·검사·대상 선택·프레임 중복 제거)
                           |
                    같은 회차 입력 고정
                       /   |   \
                 PicoRV32 0/1/2 + 각자 2KiB 메모리
                       \   |   /
                 코어 0 출력 오류 주입·결과 선택
                           |
                  범위 제한 → PWM 2채널 → 서보 2개
                           |
                회차 스냅샷 → 진단 UART → PC CSV
```

| 파일 | 내용 |
|---|---|
| `rtl/de2_top.v` | 스위치 동기화·리셋·LED·보드 신호·진단 출력 연결 |
| `rtl/huskylens.v` | **v1** UART 프로토콜, 알고리즘 선택(`HUSKY_ALGORITHM`, 기본 Object Tracking), ID·프레임 검사, 대상 ID 여러 개면 가장 큰 상자 선택, 새 ID(`BIRD_ID`) 표시 |
| `rtl/tracker_system.v` | 동일 회차 입력 배포·실제 CPU 3개·다수결·지령 제한·진단 스냅샷 |
| `rtl/cpu_lane.v` | PicoRV32 한 개, 전용 2KiB 메모리, MMIO |
| `rtl/servo_pwm.v` | 팬·틸트 펄스, 프레임 경계에서 지령 반영 |
| `rtl/diagnostic_uart.v` | 제어를 기다리게 하지 않는 진단 패킷 송신 |
| `rtl/uart.v` | 8N1 송수신 |
| `firmware/main.S` | **기본 빌드의 실제 RISC-V 프로그램** |
| `firmware/main.c` | 같은 제어 규칙의 C 등가 코드. 별도 컴파일 경로는 미검증 |
| `config.json` | 통신·좌표·서보 지령 범위·방향 설정 |
| `simple_tracker.qsf` / `.sdc` | 대상 FPGA·외부 핀·타이밍 제약 |

CPU가 x/y와 직전 최종 지령을 읽어 실제 RV32I 명령으로 다음 지령을 계산한다. RTL에서 계산한 이동 결과를 CPU가 단순 전달하는 구조가 아니다. 세 코어와 세 작업 메모리는 독립이며 프로그램 이미지는 동일하다.

## 2. 재현 가능한 빌드

PowerShell에서 이 폴더를 작업 위치로 둔다. Python 3, Icarus Verilog, Quartus II 13.0 SP1이 필요하다.

```powershell
python scripts/run_sim.py
.\tools\build_quartus.ps1
```

- 두 진입점 모두 먼저 `config.json`으로 헤더와 기본 `main.S` 실행 이미지를 다시 생성한다. 오래된 HEX와 새 설정을 섞어 검사하지 않는다.
- 펌웨어 생성만 하려면 `python scripts/build_firmware.py`를 실행한다. 기본 인코더는 이 프로그램이 사용하는 RV32I 명령만 지원한다.
- 시뮬레이션은 UART, v1 파서, 실제 세 CPU와 다수결, PWM, 진단 송신을 확인한다. 한글 경로 문제를 피하려고 관리되는 임시 영문 경로에서 실행하고 `build/`에 로그를 보관한다.
- Icarus 기본 위치는 `.tools/iverilog/bin/iverilog.exe`다. 필요하면 `--iverilog '설치경로\bin\iverilog.exe'`를 지정한다.
- Quartus 기본 위치는 `C:\altera\13.0sp1\quartus\bin64`다. 필요하면 빌드 스크립트에 `-QuartusBin '설치경로\bin64'`를 지정한다.
- Quartus 스크립트는 합성 → 배치·배선 → 타이밍/CPU/RAM 검사 → Assembler 순서다. **보드 다운로드는 수행하지 않는다.**
- `build/verified_build.json`은 빌드 시작에 미검증 상태가 되고, 현재 소스와 새 `.sof`까지 검증한 뒤에만 `verified=true`가 된다. 설정·RTL·펌웨어·도구·보고서·`.sof`의 SHA256을 기록한다. 실패한 빌드 뒤 남아 있는 예전 `.sof`를 새 성공 결과로 취급하지 않는다.
- GUI로 빌드해도 먼저 펌웨어를 생성해야 한다. 최종 검증 기록까지 일관되게 남기려면 위 스크립트를 사용한다.

C 빌드 선택 경로는 `python scripts/build_firmware.py --cc 'riscv32-unknown-elf-gcc'`다. 기본 검증 결과는 Python으로 생성한 `main.S` 이미지 기준이며 C 경로 결과로 바꾸어 설명하지 않는다.

## 3. 카메라 설정과 v1 통신

1. 카메라를 Micro-USB로 켠다.
2. 기능 버튼으로 **Object Tracking**을 선택하고 학습 버튼으로 물체 하나를 등록한다. 기본 대상은 **ID 1**이다. 드론/새 생김새 구분을 쓰려면 `config.json`의 `HUSKY_ALGORITHM`을 2로 바꾸고 카메라도 **Object Recognition**으로 맞춘 뒤 드론을 `TARGET_ID`, 새를 `BIRD_ID`로 학습한다 (../docs/spec.md).
3. 카메라 일반 설정의 Protocol Type을 **UART 9600**으로 맞추고 저장한다. FPGA 기본값도 9600bps·8N1이다.
4. 카메라만으로 물체를 움직일 때 추적 박스가 따라오는지 확인한다. 등록 ID는 물체 종류 이름이 아니다.

프레임 형식은 `55 AA 11 LEN CMD DATA... CHECKSUM`이며 검사합은 앞선 모든 바이트 합의 하위 8비트다. 구형 v2의 `command/algorithm/length` 순서를 사용하지 않는다.

| 순서 | 송신 | 기대 응답 |
|---|---|---|
| 연결 확인 | KNOCK `0x2C`, 데이터 없음 | OK `0x2E`, 길이 0 |
| 알고리즘 선택 | `0x2D`, 데이터 `HUSKY_ALGORITHM` 하위·상위 바이트 (기본 `01 00`) | OK `0x2E`, 길이 0 |
| 박스 요청 | REQUEST_BLOCKS `0x21`, 데이터 없음 | INFO `0x29` 후 개수만큼 BLOCK `0x2A` |

INFO와 BLOCK은 각각 데이터 10바이트다. INFO에서 결과 수·학습 ID 수·16비트 센서 프레임 번호를 읽는다. BLOCK에서 x/y/폭/높이/ID를 리틀엔디언으로 읽는다.

- 전체 응답의 모든 박스를 끝까지 검사한 뒤 `TARGET_ID` 박스 하나를 채택한다. 다른 ID는 제어 대상으로 쓰지 않는다. 같은 응답에 대상 ID가 두 번 나오면 통신 오류로 처리한다.
- 헤더 주소·길이·명령 순서·검사합·좌표·박스 크기·응답 시간을 검사한다. 최대 결과 수는 32개로 제한한다.
- 박스가 없거나 대상 ID가 없으면 정상적인 대상 소실이다. 통신 오류와 구분한다.
- 같은 센서 프레임 번호를 다시 받으면 **새 제어 회차를 만들지 않는다**. 프레임 65535→0은 서로 다른 프레임이므로 정상 처리한다.
- 오류·타임아웃에는 좌표를 폐기하고 지령을 유지한다. 다음 시도는 KNOCK부터 재연결한다. 재연결 뒤에는 카메라의 프레임 번호 재시작을 허용한다.
- 정상 응답 후 `POLL_MS`만큼 기다린 뒤 요청한다. 실제 제어 주기는 통신·센서·대기 시간을 포함하므로 고정 10Hz라고 쓰지 않는다.

공식 근거: [v1 프로토콜](https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md), [SEN0305 안내](https://wiki.dfrobot.com/sen0305).

## 4. 실물 신호와 전원

대상 보드는 **원래 DE2 / EP2C35F672C6 / 50MHz**다. 다른 DE2 모델에는 핀 배정을 그대로 쓰지 않는다.

아래는 현재 QSF의 신호 배정이다. `GPIO_0[n]`은 논리 신호 이름이며 **40핀 커넥터의 물리 핀 번호가 아니다.** JP1=GPIO_0, JP2=GPIO_1의 실물 표기와 1번 핀 방향을 매뉴얼 회로도에 대조한다.

| 외부 장치 | DE2 신호 | FPGA 볼 |
|---|---|---|
| HuskyLens TX | `GPIO_0[0]` / HUSKY_RX | D25 |
| HuskyLens RX | `GPIO_0[1]` / HUSKY_TX | J22 |
| 팬 서보 신호 | `GPIO_0[2]` / PAN_PWM | E26 |
| 틸트 서보 신호 | `GPIO_0[3]` / TILT_PWM | E25 |
| PC 기록용 USB–TTL 어댑터 RX (선택) | `GPIO_0[4]` / DIAG_TX | F24 |
| 카메라·서보 전원·기록 어댑터 GND | DE2 GND | 헤더의 GND 위치 확인 |

- DE2는 보드용 전원, 카메라 v1은 Micro-USB, 서보는 선정 모델 정격에 맞는 외부 전원을 사용한다. 서로 다른 전원의 양극은 임의로 묶지 않는다.
- DE2 GPIO 설정은 3.3-V LVTTL이다. 카메라 TX 전압과 서보 신호 입력 사양을 확인해 직결 또는 레벨 변환을 정한다. 전원 전압과 UART 신호 전압을 혼동하지 않는다.
- 카메라의 4핀 전원선은 Micro-USB 급전과 함께 임의로 다른 전원에 연결하지 않는다. 통신은 TX/RX/GND를 사용한다.
- DE2의 DB9는 MAX232가 연결된 **RS-232**다. 이 카메라 UART 및 3.3V 진단 UART의 직접 연결 단자가 아니다.
- 진단용 어댑터는 3.3V 로직을 받는 USB–TTL 제품을 쓴다. 어댑터 전원선과 TX는 이 송신 전용 연결에 필요하지 않다.
- 구입한 팬틸트 프레임에 카메라를 고정한다. 서보 모델·기구에 따라 방향·펄스 범위를 조정한다. 케이블은 회전에 필요한 여유를 둔다.

[DE2 제조사 매뉴얼: 배치·GPIO 회로·핀 배정](https://www-ug.eecg.toronto.edu/msl/manuals/DE2_User_Manual.pdf), 특히 4.6 및 표 4.7 참조.

## 5. 보드 조작과 표시

| 조작 | 동작 |
|---|---|
| KEY0 | 전체 초기화, 초기 지령으로 복귀 |
| SW0=0 / 1 | 코어 0 직접 경로 / 세 결과 다수결 |
| SW1=1 | 코어 0 출력의 팬 지령 bit 6 반전 (`XOR 0x40`) |
| SW2=0 / 1 | PWM 두 출력 Low / PWM 허용 |
| SW3=0 / 1 | 여러 프레임 경보 판단 / 판단 끔 기준선 (탐지 즉시 경보) |

SW0·SW1은 회차 시작에 고정된다. 단일 경로에서도 세 CPU는 계속 실행한다. 오류 주입은 **CPU 계산 후 출력 경로**에 적용하며 CPU 내부 고장을 주입하는 실험이 아니다. SW2는 제어 신호 허용이며 모터 전원 차단이 아니다.

| LEDR | 의미 |
|---|---|
| 0 | 최근 채택 입력의 대상 검출 |
| 1 | 최근 카메라 통신 오류 |
| 2 | 완료된 같은 회차 결과의 불일치 |
| 3 | 결과 선택 대기 시간 초과 |
| 4 | 하나 이상의 CPU trap |
| 5 | 현재 다수결 모드 스위치 |
| 6 | 현재 PWM 허용 스위치 |
| 7 | 제어 회차 종료 토글. 실패도 포함 |
| 8 | 진단 UART 사용 중 추가 회차 발생으로 로그 누락. 초기화 전까지 유지 |

| LEDG | 의미 (경보 판단은 ../docs/spec.md) |
|---|---|
| 0 | 드론 확인 (레벨 1 또는 2) |
| 1 | 드론 위협: 접근 또는 이동 (레벨 2) |
| 2 | 새로 판단: 카메라 분류 또는 날갯짓 (레벨 3) |

LEDR0/1은 새 응답이 제어 입력으로 발행될 때 갱신된다. 중복 센서 프레임을 받은 동안에는 이전 표시가 유지된다. LED 점멸만으로 프로그램 정상 실행이나 실제 추적을 입증하지 않고 진단 지령과 실제 동작을 함께 확인한다.

## 6. 첫 실물 실행

1. 카메라 단독 학습·추적을 확인한다. 서보를 연결하기 전에 SW2=0으로 둔다.
2. 펌웨어 생성·시뮬레이션·Quartus 빌드를 수행하고 `verified_build.json`의 현재 성공 상태를 확인한다.
3. DE2 전원과 PC의 USB–USB-B 케이블을 **USB BLASTER** 단자에 연결한다. RUN/PROG=RUN. Quartus Programmer에서 USB-Blaster와 `output_files/simple_tracker.sof`를 선택하고 Program/Configure→Start로 내려받는다. JTAG `.sof` 설정은 전원을 끄면 사라진다.
4. SW0=1, SW1=0, SW2=0에서 KEY0를 눌러 초기화한다. 전원·신호 조건을 확인한 후 카메라 TX/RX/GND를 연결한다.
5. 카메라에 물체를 보이거나 가려 LEDR0·1과 PC 로그의 x/y·CPU 회차·최종 지령을 확인한다.
6. 서보 모델에 맞는 중립·범위를 설정한 뒤 **팬 한 축**만 연결하고 SW2를 허용한다. 방향이 반대이면 `PAN_DIRECTION`을 -1로 바꾸고 재빌드한다. 틸트도 같은 순서로 추가한다.
7. 두 축 정상 추적 후 SW1 오류를 켠다. SW0=1에서 정상 두 결과로 새 지령이 계속 갱신되는지, SW0=0에서 주입값이 선택되는지 비교한다.

대상 소실·잘못된 입력·선택 실패 때 마지막 지령을 유지하는 것과, 출력 오류 중 새 지령으로 계속 추적하는 것은 서로 다른 확인이다.

## 7. PC 로그

진단 출력은 카메라 UART와 독립된 **GPIO_0[4], 115200bps·8N1**이다. USB-Blaster가 자동으로 COM 포트 로그를 제공하는 구성은 아니다. PC 기록이 필요하면 별도 USB–TTL 어댑터의 RX와 GND를 연결한다. 기록 장치가 없어도 추적은 동작한다.

```powershell
# 이미 저장한 바이너리 로그 해석: 표준 Python만 필요
python scripts/capture_log.py --input capture.bin --output capture.csv

# 실제 COM 포트 기록: pyserial 필요
python -m pip install pyserial
python scripts/capture_log.py --port COM5 --output capture.csv
```

송신 패킷은 `A5 5A 01 40 [64바이트 payload] sum8`이다. payload는 리틀엔디언이며 회차·센서 프레임·대상/오류/모드 상태·x/y·직전 지령·코어별 원본 및 주입 후 결과·최종 지령·완료 마스크·완료 회차·처리 클럭을 담는다. 바이트 60은 다수결 뒤 경보 레벨, 바이트 61은 입력 플래그 하위 5비트(bit2 판단 끔, bit3 PWM, bit4 새 ID만 보임)다. 코어별 결과는 팬·틸트 32비트만 기록한다.

- 제어 결과를 선택한 바로 그 클럭에서 입력과 결과 전체를 고정한다. 늦은 코어의 나중 쓰기와 섞이지 않는다.
- 코어 결과는 완료 마스크와 해당 코어의 완료 회차가 현재 회차와 일치할 때 유효하다. 두 결과로 먼저 끝낸 회차에서 나머지 한 결과는 미완료일 수 있다.
- `round_ok`는 결과 선택에 성공했다는 뜻이다. 대상 소실이나 통신 오류 입력에서도 CPU 결과를 선택하면 1일 수 있으므로 target/comm 플래그와 함께 읽는다.
- `pwm_enable`은 회차 시작 시점의 값이다. 실제 출력 허용 스위치는 즉시 반영되므로 로그 지령을 실제 측정 각도로 쓰지 않는다.
- 진단 송신이 바쁘면 새 로그를 버리고 LEDR8을 켠다. 추적 제어는 기다리지 않는다. PC 해석기는 검사합·버전·길이를 확인하고 스트림 재동기화와 회차 누락을 표시한다.
- 보드 tick은 50MHz의 32비트 카운터로 약 85.9초마다 순환한다. 처리 시간은 회차의 `processing_cycles / CLOCK_HZ`로 계산한다. PC 수신 시각·실제 물체 이동부터의 기계 응답 시간과 구분한다.

## 8. 제어 설정과 한계

| 설정 | 기본값 | 의미 |
|---|---|---|
| UART_BAUD / DIAGNOSTIC_BAUD | 9600 / 115200 | 카메라 / PC 진단 속도 |
| TARGET_ID | 1 | 학습 대상 ID |
| IMAGE_WIDTH / IMAGE_HEIGHT | 320 / 240 | v1 좌표 기준 |
| DEAD_BAND | 10픽셀 | 중앙 (160,120)의 각 축 허용 범위 |
| STEP_US | 10μs | 새 유효 센서 프레임당 지령 변화량 |
| PAN_DIRECTION / TILT_DIRECTION | +1 / +1 | 기구 방향에 따라 각각 -1 가능 |
| SERVO_MIN_US / CENTER / MAX | 1300 / 1500 / 1700μs | **실물 모델 확인 전 임시 지령 범위** |
| SERVO_PERIOD_US | 20000μs | PWM 주기, 서보 사양 확인 |
| BOOT_MS / POLL_MS | 2000 / 100ms | 초기 대기 / 응답 후 대기 |
| REPLY_TIMEOUT_MS / CPU_TIMEOUT_MS | 1000 / 10ms | 전체 응답 / CPU 결과 대기 한도 |

펄스 폭은 지령값이며 측정 각도가 아니다. 초기 구현은 느리게 움직이는 책상 위 물체를 대상으로 한다. 카메라 오추적·공통 UART·입력 회로·다수결 회로·전원·서보의 고장이나 공통 프로그램 버그까지 보호하지 않는다. 코어 한 개의 출력 오류를 다수결로 마스킹하는 범위다.

과제의 실제 RISC-V 실행, 실제 HuskyLens 활용, 합산 기여도 40% 이상 증명은 실물 자료로 별도 확인한다. 같은 제어 기능을 세 코어 개수만큼 중복 산정하지 않는다.

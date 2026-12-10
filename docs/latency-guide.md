# 경보 지연 줄이기 안내 (팀원용)

작성: 2026-12-08. 대상: `tracker/` 빌드. 본 실험(판단 켬/끔 측정)을 **지금 빌드로 끝낸 뒤에** 한다.

## 왜 하나

경보까지 걸리는 시간은 `(확인 프레임 − 1) × 라운드 시간`이다. 라운드 시간을 줄이면 다음이 좋아진다.

1. **오경보와 지연을 같이 개선한다.** 라운드가 140 ms에서 60 ms가 되면, 같은 약 280 ms 지연 안에서 확인 3 대신 확인 5를 쓸 수 있다. 더 깐깐하게 확인하니 오경보가 더 준다. 확인 3을 그대로 두면 지연이 약 120 ms로 준다.
2. **경보가 빨라진다.** 운용자가 대응할 시간이 는다 (드론 속도에 따라 달라서 초 단위 숫자는 말하지 않는다).
3. **새 판단이 빨라진다.** 날갯짓 판단은 8프레임이 쌓여야 시작한다. 지금 약 1.1초, 라운드가 빨라지면 약 0.5초.
4. **추적이 빨라진다.** 서보는 라운드마다 `STEP_US`만큼 움직이므로 라운드가 2배 빨라지면 따라가는 속도도 약 2배다.
5. **발표 숫자가 생긴다.** "라운드 140 ms → X ms" 전후 비교를 구현성 근거로 쓴다.

## 지금 시간이 어디로 가나 (코드 기준 계산)

| 구간 | 시간 | 근거 |
|---|---|---|
| 응답 후 다음 요청까지 대기 | 100 ms | `config.json` `POLL_MS`, `rtl/huskylens.v` PAUSE 상태 |
| 카메라 UART 통신 (9600 baud) | 약 40 ms | 요청 6 B + 응답 32 B(INFO 16 + 물체 1개 BLOCK 16), 바이트당 약 1.04 ms |
| 카메라 내부 처리 | 미확인 | 보드에서 잰다 |
| CPU 판단 | 수 µs (시뮬레이션 2 µs) | 진단 로그 `processing_us` |

**CPU와 클럭은 병목이 아니다.** 클럭을 올리거나 slack을 줄여도 체감 효과가 없으니 하지 않는다. (setup slack 6.664 ns, Fmax 74.99 MHz. 덱의 "0.215 ns"는 hold slack이라 속도와 무관하다.)

## 할 일

### 1단계: 지금 빌드로 라운드 주기 재기 (약 20분)

1. 3.3V 로직용 USB–TTL 어댑터의 **RX**를 DE2 `GPIO_0[4]`(DIAG_TX, 핀 F24)에, GND를 공통 GND에 연결한다. 어댑터의 전원선과 TX는 연결하지 않는다. DB9(RS-232) 단자는 쓰지 않는다 (`tracker/README.md` 핀 표).
2. 장치 관리자에서 COM 포트 번호를 확인한다.
3. 처음 한 번만 pyserial을 설치한다.
   ```powershell
   py -m pip install pyserial
   ```
4. `tracker` 폴더에서, 실험 영상을 틀어 둔 채 60초 기록한다 (COM5는 실제 번호로).
   ```powershell
   py scripts/capture_log.py --port COM5 --output before.csv --raw before.bin --duration 60
   ```
5. 요약을 본다.
   ```powershell
   py scripts/round_stats.py before.csv
   ```
   - `round period median`: 라운드 시간. 약 140 ms + 카메라 처리 시간이 나올 것으로 예상한다.
   - `CPU processing median`: CPU 판단 시간. 작게 나오면 "CPU는 병목이 아니다"의 근거가 된다.
   - `repeated frames`: 같은 카메라 프레임을 다시 받은 횟수.

### 2단계: POLL_MS를 낮춘 빌드 만들기 (약 30분)

1. main 폴더를 건드리지 않도록 별도 worktree에서 한다.
   ```powershell
   git worktree add -b poll-20 ..\EE362-Project2-topic-poll20 main
   ```
2. 새 폴더의 `tracker/config.json`에서 `"POLL_MS": 100`을 `20`으로 바꾼다. 0이 아니라 20부터 시작한다.
3. `tracker`에서 시뮬레이션을 돌린다. 마지막 줄이 `PASS all simulations`여야 한다.
   ```powershell
   py scripts/run_sim.py --iverilog C:\iverilog\bin\iverilog.exe
   ```
4. Quartus로 빌드한다 (5~10분). 마지막에 `Built: output_files\simple_tracker.sof`가 나와야 한다. 빌드 스크립트는 안에서 `python`을 부르는데, 이 PC의 PowerShell에서는 `python`이 Microsoft Store 바로가기로 잡혀 실패한다. 같은 창에서 첫 줄을 먼저 실행한다.
   ```powershell
   $env:PATH = "$env:LOCALAPPDATA\Programs\Python\Python312;" + $env:PATH
   ```
   ```powershell
   .\scripts\build_quartus.ps1
   ```

### 3단계: 보드에서 비교 (약 20분)

1. Quartus Programmer로 새 폴더의 `tracker/output_files/simple_tracker.sof`를 올린다.
2. 1단계와 **같은 영상, 같은 위치**로 다시 기록한다.
   ```powershell
   py scripts/capture_log.py --port COM5 --output after.csv --raw after.bin --duration 60
   py scripts/round_stats.py after.csv
   ```
3. 판단 기준
   | 결과 | 뜻 | 다음 |
   |---|---|---|
   | 라운드가 줄고 repeated가 거의 0 | 카메라가 더 빨리 응답할 여유가 있다 | POLL_MS를 10, 0으로 더 낮춰 본다 |
   | 라운드가 줄었지만 repeated가 많다 | 카메라 프레임 속도가 한계 | repeated가 거의 0이 되는 값으로 되돌린다 |
   | 라운드가 거의 안 줄었다 | 카메라 처리 시간이 대부분 | 4단계(115200) 검토, 아니면 여기서 멈춘다 |
4. LED 경보 동작이 이전과 비슷한지 눈으로 본다. 서보가 목표를 지나쳤다 돌아오며 흔들리면 기록해 둔다.

### 4단계 (선택): 카메라 UART 115200

1. HuskyLens 설정 메뉴에 UART 속도 항목이 있는지 먼저 본다. v1 지원 여부는 **미확인**이다.
2. 있으면 카메라를 115200으로 바꾸고, `config.json`의 `UART_BAUD`도 115200으로 바꿔 2~3단계를 반복한다. **둘을 같이 바꾸지 않으면 통신이 끊긴다.**
3. 통신 시간이 약 40 ms에서 약 3.5 ms로 준다 (계산값).

## 주의

- **본 실험 결과와 빌드를 섞지 않는다.** 결과 표의 확인 지연(ms)은 측정한 빌드의 라운드 시간으로 계산한다. 빌드가 바뀌면 지연 값도 다시 계산한다.
- **임계값 의미가 바뀐다.** "8프레임 전보다 커짐", 날갯짓 점수는 프레임 단위다. 라운드가 빨라지면 같은 프레임 수가 더 짧은 시간이 되어 크기 변화가 작게 잡힌다. 접근·새 판단이 둔해지면 이 때문이다.
- 시뮬레이션이나 빌드가 실패하면 보드에 올리지 않는다.

## 결과를 남기는 곳

`docs/status.md`에 아래 한 줄을 적고, `before.csv`, `after.csv`는 `docs/verify/`에 둔다.

```
YYYY-MM-DD 라운드 시간: POLL_MS 100 → __ ms / 20 → __ ms, CPU __ µs, repeated __/__ (영상: __)
```

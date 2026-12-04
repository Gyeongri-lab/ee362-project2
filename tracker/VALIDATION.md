# 검증 기록 — SEN0305 HuskyLens v1 · 2026.12.01

현재 기본 설정과 `firmware/main.S`를 대상으로 실행했다. UART는 9600bps, 좌표는 320×240, 중앙 허용 범위는 각 축±10픽셀이다. 동일한 164바이트 RV32I 프로그램을 코어별 독립8KiB 메모리에 넣는다. C 등가 코드의 별도 컴파일 경로는 이번 결과에 포함하지 않는다.

**확인한 범위는 RTL 시뮬레이션과 원래 DE2용 FPGA 빌드다. 실제 보드 다운로드·카메라 통신·서보 회전은 수행하지 않았다.** 이전 v2 결과는 [11/29 역사 기록](VALIDATION_V2_20261129.md)과 `build/history_v2_20261129/`에 분리했다.

## 실행 명령과 환경

```powershell
python scripts/run_sim.py
.\tools\build_quartus.ps1
```

Python3·Icarus Verilog12·Quartus II13.0 SP1 Web Edition 64비트를 사용했다. 대상은 **Cyclone II EP2C35F672C6**, top=`de2_top`, CLOCK_50=50MHz다. 두 실행기는 설정과 기본 펌웨어 이미지를 먼저 재생성한다.

현재 Windows Icarus가 stdin=NUL을 상속하면 native access violation으로 종료되는 문제를 A/B 비교로 확인했다. `run_sim.py`는 컴파일·vvp에 실제 stdin 파이프와 EOF를 제공해 해결했다. 한글 설치 경로 회피를 위한 임시 영문 경로 복사도 유지했다. 실행기 수정 후 공식 명령 전체가 exit0와 `PASS all simulations`로 완료됐다.

## UART·카메라 프로토콜

| 시험 | 실제 결과 |
|---|---|
| UART bit order·TX/RX loopback·홀수 분주·false start·framing error와 복귀 | **25바이트 통과** |
| v1 단독 카메라 파서 | **61개 샘플·63개 요청·26개 핸드셰이크 통과** |
| KNOCK·Object Tracking(1)·박스 요청 송신 바이트/검사합 | 모의 카메라가 비트 단위로 독립 검사 |
| 같은 센서 프레임 반복 / 65535→0 순환 | 반복은 새 제어 샘플 미발행, 순환은 새 샘플 허용 |
| 다른 ID·여러 박스·대상 ID 중복 | 다른 ID 제외, 응답 전체 소비, 대상 중복 거부 |
| 대상 박스 뒤에 오는 다른 박스의 검사합 오류 | 먼저 대상 좌표를 발행하지 않고 전체 응답 거부 |
| 주소·길이·명령 순서·개수33·좌표/크기 오류·BUSY | 통신 오류 처리와 복귀 확인 |
| 검사합 오류·응답 없음·박스 누락·UART stop bit 오류 | 좌표 폐기·오류 샘플·KNOCK부터 복구 |
| 헤더 앞 잡음·요청 backpressure | 재동기화 및 제어 입력 수용 조건 확인 |

근거: [UART 로그](build/tb_uart.log), [v1 파서 로그](build/tb_huskylens.log), [공식 v1 프로토콜](https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md).

## 실제 CPU 세 개를 포함한 통합 시뮬레이션

카메라만 UART 비트 단위 모의 장치다. UART·파서·**PicoRV32 세 개**·프로그램·각 전용 메모리·결과 비교·PWM은 실제 RTL이다. CPU 계산을 테스트벤치의 가짜 결과로 대체하지 않았다.

**99개 제어 회차, 101개 카메라 요청, 5개 초기/복구 핸드셰이크가 통과했다.**

| 확인한 상황 | 결과 |
|---|---|
| 중앙 오른쪽/왼쪽·위/아래·두 축 반대 방향 | 실제 명령 실행으로 해당 축 지령 ±10μs |
| x150/170·y110/130 경계 | 허용 범위 경계 포함 지령 유지 |
| x0/y0·x319/y239 | 유효 좌표 양끝 정상 처리 |
| 대상 없음·다른 ID·통신 오류 | 직전 최종 지령 유지 |
| 코어0 출력 bit6 오류와 다수결 | 정상 두 결과 선택·불일치 표시 |
| **오류를 계속 켜고 새 프레임 제공** | **두 축의 새 지령 계속 갱신** |
| 같은 오류와 단일 경로 | 주입 후 코어0 지령 선택 |
| 센서 중복 프레임·프레임 번호 순환 | 추가 이동 억제·새 번호 갱신 |
| CPU 하나의 메모리 응답 정지 | 남은 두 같은 회차 결과로 갱신 지속 |
| CPU 둘 정지 | 선택 타임아웃·지령 유지·실패 표시 |
| 정지 해제 | 새 회차 정상 처리 복귀 |
| 지령 상한/하한까지 반복 | 1700μs/1300μs 제한 |
| 매 회차 진단 스냅샷 | 입력·원본/오류결과·최종값·완료태그·quorum·flags·tick차 검증 |
| 완료 다음 클럭 | 진단 스냅샷 불변 |

[통합 로그](build/tb_tracker.log), [실행 이미지 명령 목록](firmware/firmware.lst).

## PWM·PC 진단

- PWM 두 채널의 폭·프레임 중간 변경의 다음 프레임 반영·출력 허용 해제 Low가 통과했다. [PWM 로그](build/tb_pwm.log)
- 진단 UART는 실제 송수신으로 **138바이트, 64바이트 payload 패킷 두 개**를 비교했다. 스냅샷 유지·합산 검사합·송신 중 추가 이벤트 폐기·sticky overflow·초기화가 통과했다. [진단 로그](build/tb_diagnostic.log)
- 진단 UART 시험이 저장한 [바이너리](build/diagnostic_capture.bin)를 `capture_log.py`로 읽어 [CSV 2행](build/diagnostic_capture.csv)으로 변환했다. 정상 두 패킷의 검사합/헤더 오류는0이다. 이 CSV는 **진단 모듈의 시험 패턴**이며 실제 카메라 측정 데이터가 아니다.
- PC 해석기의 손상 패킷·잡음 뒤 재동기화·1바이트 분할 수신·회차 누락/중복/재시작·0xffffffff→1 순환·32비트 tick 순환을 별도 확인했다.
- 진단 포트는 `GPIO_0[4]`, 115200bps다. 실제 PC 기록에는 별도3.3V 로직 USB–TTL 수신 어댑터가 필요하다. 해당 장치가 없어도 제어는 동작한다.

[시뮬레이션 소스·로그 해시](build/verified_simulation.json)에 현재 소스와 다섯 테스트벤치의 결과를 묶어 기록했다.

## DE2 전체 FPGA 빌드

합성·배치·배선·TimeQuest·Assembler 모두 성공했다. **보드에 다운로드하지 않았다.**

| 항목 | 12/1 v1 최종 결과 |
|---|---|
| 논리 요소 | **7,342 / 33,216 LE, 22%** |
| 메모리 데이터 비트 | 202,752 / 483,840, 42% |
| M4K 블록 | 54 / 105 |
| 핀 | 19 / 475 |
| 기준 클럭 | 50MHz, 20ns |
| Slow setup / hold slack | +7.294ns / +0.391ns |
| Fast setup / hold slack | +13.633ns / +0.215ns |
| 최소 펄스 폭 slack | slow/fast 모두 +7.500ns |
| unconstrained clocks / inputs / outputs | 모두0. 비동기 입력 동기화 첫 단은 명시 제외 |
| 실제 CPU 인스턴스 | 3개, 각1363 / 1358 / 1358 LE |
| 코어별 전용 프로그램·작업 RAM | 각65,536비트, 독립3개 |
| SOF 크기 | **841,449바이트** |
| SOF SHA256 | `63df1f29d71e28d8f3e288cb73067db1f23781790a2f097d863d74f835a36b8f` |

새 진단 포트와 LEDR8까지 QSF·SDC에 포함했다. 소스·펌웨어·보고서·최종 `.sof` 해시가 [verified_build.json](build/verified_build.json)과 일치하는 것도 최종 확인했다. **`status=VERIFIED`, `verified=true`**다. 빌드 시작 시 이전 성공 기록을 무효화하고, 새 보고서와 새 SOF의 생성·입력 일치·Assembler 성공을 확인한 뒤에만 성공을 기록한다.

Error·Critical Warning은 없다. 합성89개·Fitter4개·STA2개의 경고는 남는다. 주로 vendor의 합성 속성/미사용·미연결 디버그 포트, 의도된 폭 축소, Web Edition/Cyclone II 분석 제한이다. 추론 latch·다중 구동 경고는 확인되지 않았다. 외부 출력 부하는 기본값을 사용하는 타이밍 모델이며 실물 전기 조건 측정 결과가 아니다.

근거: [전체 빌드 로그](build/quartus_v1.log), [자원 요약](output_files/simple_tracker.fit.summary), [계층별 보고서](output_files/simple_tracker.fit.rpt), [타이밍 요약](output_files/simple_tracker.sta.summary), [SOF](output_files/simple_tracker.sof).

## 실물에서 남은 확인

1. DE2 전원·USB-Blaster 인식·다운로드와 실제 RISC-V 실행.
2. 보유 SEN0305 v1의 UART 설정·신호 레벨·실제 패킷 수신·ID1 추적.
3. 구매한 프레임의 카메라 고정, 서보 정격 전원·중립·펄스 범위·방향 조정.
4. 팬 한 축부터 실제 추적을 확인하고 틸트를 추가.
5. 오류 주입 중 새 좌표·같은 회차의 정상 두 결과·새 지령·실제 카메라 회전이 계속되는지 비교.
6. 실제 기능과 자료로 HuskyLens와 RISC-V 합산 기여도40% 이상을 설명. 코어 개수로 같은 제어 기능을 중복 산정하지 않음.

시뮬레이션과 빌드만으로 과제의 실제 장치 동작 조건이 충족됐다고 쓰지 않는다. 위 항목은 이 구현의 실물 확인 순서이며 과제의 추가 필수 시험 목록이 아니다.

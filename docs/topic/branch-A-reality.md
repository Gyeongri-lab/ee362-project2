# 갈래 A 현실성 검토 (검증자, 현실성 모드)

- 작성: 검증자, 2026-11-30
- 대상: docs/topic/branch-A-r3-syn.md 의 정 A-R3 (PicoRV32 2코어 DMR + 불일치 시 스텝 재실행, ROM 영역 쓰기 차단, M1/M1-P/M2')
- 참고: docs/topic/branch-A-r3-score.md, docs/topic/branch-A-r3-anti.md, docs/topic/seeds.md 공통 절(9~61행)
- 점수는 매기지 않는다. 기준일: D1 = 12/1, D10 = 12/10(발표).

## 0. 결론 먼저

- **12/10까지 최소 동작 시연 가능성: 보통.**
  - 필수 조건 3개를 채우는 단일 코어 실시간 경보 + 열화 표시(최소 동작 1)는 D1 관문(G1·G2·G3)을 통과하면 가능성이 높다. 막는 것은 자원이나 성능이 아니라 일수, 그리고 시뮬레이터 없이 보드에서만 디버깅하는 부담이다.
  - (a) 1~4 전체(DMR + 주입 캠페인 + M2' + F3·F4)는 예비일이 D9 하루뿐이고 D3에 통합이 몰려 있어 보통이다. 아래 7절처럼 순서를 바꾸고 코어 B를 마지막 선택 항목으로 내리면 가능성이 오른다.
  - 자원(LE·M4K)과 타이밍 예산은 병목이 아니다(2·5절 계산). 병목은 (1) D1에 미확인 사실 9개가 몰려 있다는 점, (2) 시뮬레이터 부재, (3) D3의 첫 통합이다.
- 이 안이 스스로 "미확인"이라 쓴 것 가운데 이번 검토에서 풀린 것:
  - PicoRV32 소스에 `output reg trap` 포트가 있다(확인됨, picorv32.v 원문). 합의 남은 약점 9("trap 출력 문구 없음")는 README만 본 결과다. 멈춤(trap)과 무한 루프(마감 초과)는 따로 셀 수 있다.
  - HuskyLens 물체 인식 내장 20종에 "person"이 있다(확인됨, DFRobot 위키). 다만 ID는 학습 순서로 붙는다. 사람을 학습시켜 ID 1을 만들어야 다른 물체와 구별된다(4절).
- 새로 찾은 구현상 함정 3개. 합에 없다.
  - (가) 주입기가 실제로 발사되지 않은 스텝이 "가려짐"으로 섞인다(6절).
  - (나) 스텝마다 리셋하므로 L3의 W 창과 열화 카운터가 전부 코어 밖 커밋 상태에 있어야 한다. 이 상태의 형식이 P1·P2 사이의 첫 인터페이스 계약이다(6절).
  - (다) DE2 VCC33에서 HuskyLens를 급전한 채 손으로 전원을 뽑으면 보드 3.3V 레일이 흔들려 FPGA 구성이 날아갈 수 있다(측정 필요). M2' 시행이 FPGA 리셋으로 오염된다(4절).

---

## 1. 코어 경로: 기존 IP PicoRV32 (기본 경로)

| 항목 | 판정 | 근거 |
|---|---|---|
| 확보 | 문제없음 | 단일 파일 picorv32.v, ISC 라이선스. https://github.com/YosysHQ/picorv32 (README 열람) |
| Verilog 방언 | Quartus 13.0 분석 가능성 높음, 측정 필요 | 원문에 SystemVerilog 구문이 없다. `always @*`, `parameter`, 백틱 매크로, `(* parallel_case *)` 속성 정도다(picorv32.v 원문 열람, https://raw.githubusercontent.com/YosysHQ/picorv32/main/picorv32.v ). README는 Verilog 표준을 밝히지 않는다. Cyclone II/Quartus 합성 사례는 이번 검색에서 찾지 못했다. → D1에 `quartus_map chk`(이 PC에서 동작 확인됨)로 바로 확인 |
| Altera 자원 수치 | 미확인 → 측정 필요 | README는 Xilinx 7-series 수치만 있다(regular 917 LUT/583 FF). Altera 수치 없음 |
| 레지스터 파일 | M4K에 못 들어갈 가능성, 측정 필요 | 원문의 읽기가 조합 회로다: `cpuregs_rs1 = decoded_rs1 ? cpuregs[decoded_rs1] : 0;`(always @*). 비동기 읽기는 동기 블록 RAM에 그대로 매핑되지 않으므로 LE로 풀릴 수 있다. 그 경우 플립플롭만 31×32 = 992개(계산, x0 제외)다. Cyclone II LE 하나에 FF 하나이므로 레지스터 파일만 약 1,000 LE + 읽기 MUX다 |
| LE 예산 | 여유 큼(가정 기반) | DE2 2C35 = 33,216 LE(seeds.md, DE2 매뉴얼). 코어당 5,000 LE를 가정해도(가정이지 측정이 아님) 2코어 10,000 LE = 30%. 주입기·비교기·UART·카운터·7-seg 구동은 코어보다 작다. 실제 값은 D1 합성 보고서로만 판단 |
| 파라미터 권고 | 기본값 그대로 + 확인 | 기본값: ENABLE_REGS_DUALPORT=1, COMPRESSED_ISA=0, ENABLE_MUL=0, BARREL_SHIFTER=0, CATCH_ILLINSN=1, ENABLE_COUNTERS=1(원문). RV32I만 쓰면 C 확장·곱셈이 꺼져 있어 펌웨어도 -march=rv32i로 맞춘다. LE가 빠듯하면 ENABLE_COUNTERS=0, ENABLE_REGS_DUALPORT=0 순으로 줄인다 |
| 메모리 인터페이스 | 부담 작음 | "The core initiates a memory transfer by asserting `mem_valid`. The valid signal stays high until the peer asserts `mem_ready`."(README). M4K는 동기 읽기라 mem_ready를 한 클럭 늦게 올리는 표준 구성이 된다. CPI 표는 "a memory that can accommodate requests within one clock cycle" 기준이므로 1클럭 대기가 들어가면 CPI가 조금 는다(값 측정 필요, 타이밍 예산에는 영향 없음, 5절) |
| ROM 쓰기 차단 | 쉬움 | ROM에는 원래 쓰기 포트가 없다. 회로는 "영역 R 주소 && mem_wstrb≠0 → mem_ready 올리고 카운터 +1"이 전부다. 진행 여부(합 남은 약점 10)는 핸드셰이크 정의상 성립하나 실보드 확인 필요 |
| trap | 해결 | `output reg trap`이 포트 목록에 있다(원문). M1 분류에 "trap"을 마감 초과와 따로 둘 수 있다 |
| fmax | 측정 필요 | Cyclone II 수치 없음. 50 MHz가 안 맞으면 25 MHz로 내려도 된다(5절 예산상 무관). DE2 오실레이터는 50/27 MHz(seeds.md) |

- 직접 구현과 비교: 더 나은 점이 없다. 남은 9일에 RV32I 코어와 검증까지 끝낼 근거가 없고, M1의 주입점(mem_rdata, mem_instr, mem_wstrb)을 PicoRV32가 IP 수정 없이 내준다. 비교 대상에서 뺀다.
- 대안 IP(VexRiscv, SERV)는 Cyclone II 합성 여부 미확인 그대로다. G1 실패 시 하루를 더 쓰게 되므로, G1 실패 = 일정 1일 손실로 본다.

## 2. 메모리와 프로그램 적재

| 항목 | 판정 | 근거·계산 |
|---|---|---|
| M4K 예산 | 여유 큼 | M4K 1개 = 4,096 데이터 비트, 105개(seeds.md). ROM 8 KB = 8,192×8/4,096 = 16개. 코어별 사본 2개면 32개. RAM 코어당 2 KB = 4개, 2코어 8개. 합계 40/105 = 38%(계산). 펌웨어 크기는 측정 필요 |
| 공유 이중 포트 ROM | 측정 필요, 우회 쉬움 | Cyclone II M4K의 2포트 ROM 구성이 되는지 이번에 문서로 확인하지 못했다. 안 되면 코어별 사본(위 32개)으로 간다. 예산상 사본이 더 안전하므로 처음부터 사본으로 가는 것을 권한다 |
| 바이트 쓰기 | 주의 | PicoRV32 SB/SH는 mem_wstrb로 바이트 단위 쓰기를 한다. RAM은 바이트 이네이블이 있는 altsyncram을 쓰거나 8비트 RAM 4개로 나눈다. RTL 추론으로 바이트 이네이블이 M4K에 들어가는지는 측정 필요 |
| ELF → 초기화 파일 | 측정 필요 | Quartus는 .mif/.hex로 M4K를 초기화한다. objcopy의 Intel HEX는 바이트 주소라 32비트 폭 메모리와 주소 단위가 맞는지 확인이 필요하다(미확인). 가장 확실한 경로는 `objcopy -O binary` 뒤 PowerShell 스크립트로 .mif를 쓰는 것이다(PowerShell은 이 PC에 있음. Python 설치 여부는 미확인) |
| 펌웨어 갱신 속도 | 측정 필요 | 펌웨어만 바꿀 때 전체 재컴파일을 피하는 경로(Quartus의 메모리 초기화 파일 갱신 + 어셈블러만 재실행)가 있다고 알고 있으나 이 세션에서 확인하지 않았다. 안 되면 바이너리 수정마다 전체 컴파일(시간 측정 필요)이다. 합이 D6에 펌웨어를 고정하는 것은 이 점에서 맞다 |
| .data = 0, .bss 매 스텝 지우기 | 쉬움 | 링커 스크립트에 `ASSERT(SIZEOF(.data) == 0, ...)`를 넣으면 빌드가 멈춘다. .bss 지우기는 crt0 루프 몇 줄이다 |

## 3. 툴체인과 시뮬레이터

| 항목 | 판정 | 근거 |
|---|---|---|
| RISC-V GCC | 확보 가능성 높음, 측정 필요 | xPack riscv-none-elf-gcc는 Windows x64 zip을 낸다(v14.3.0-1 릴리스 페이지 https://xpack-dev-tools.github.io/riscv-none-elf-gcc-xpack/blog/2025/10/23/riscv-none-elf-gcc-v14-3-0-1-released ). multilib에 rv32i/ilp32가 있다(v11.5.0-2 노트, 검색 요약 기준 https://xpack-dev-tools.github.io/riscv-none-elf-gcc-xpack/blog/2024/09/02/riscv-none-elf-gcc-v11-5-0-2-released ). 펌웨어는 -nostdlib로 짜므로 libc 의존이 없다. 설치 후 `-print-multi-lib`로 확인 |
| 시뮬레이터 | 지금 없음. D1에 설치를 권함 | 이 PC에 iverilog/Verilator/ModelSim 없음(CLAUDE.md). 13.0sp1에 맞는 ModelSim-Altera Starter는 10.1d라는 안내가 있다(https://help.ece.ubc.ca/Altera , 검색 요약 기준). 13.0sp1 다운로드 페이지에서 Starter를 받을 수 있다는 서술은 포럼 답변이다(https://community.altera.com/discussions/quartus-prime/is-there-a-free-student-version-of-modelsim/250790 ). PicoRV32 테스트벤치는 Icarus Verilog용이다(README). 설치 크기·시간은 측정 필요. 도구 사용은 제한이 없다(사양서 "자유로운 설계 범위") |
| 보드 디버깅 | 가능성 있음, 측정 필요 | 이 PC에 quartus_stp.exe(SignalTap II)가 있다(파일 확인). Web Edition에서는 TalkBack을 켜야 쓸 수 있다는 Intel 지식 문서가 있다(https://www.intel.com/content/www/us/en/support/programmable/articles/000079541.html , 검색 요약 기준). 시뮬레이터가 끝내 안 되면 SignalTap이 유일한 내부 관찰 수단이다 |
| 시뮬레이터 없이 갈 때의 부담 | 중대 | 스텝 제어기(리셋 펄스, 마감, 재실행), 1회용 주입기(거래 번호 세기), 비교기 타이밍을 모두 보드 + LED/7-seg로 디버깅해야 한다. 오류 하나에 컴파일 1회(시간 측정 필요)가 든다. 이것이 D3·D4·D6 지연의 가장 큰 원인 후보다 |

## 4. HuskyLens v1 연동과 전원

| 항목 | 판정 | 근거 |
|---|---|---|
| 프로토콜 | 확인됨 | "9600 (bps) 8N1", 머리 0x55 0xAA, 주소 0x11, 체크섬 "Sum all and only use low byte". 요청 0x21 = `55 AA 11 00 21 31`(6 B). 응답 0x29 INFO = 16 B(블록 수, 학습 ID 수, **현재 프레임 번호** 포함), 0x2A BLOCK = 16 B. 노크 0x2C → 0x2E OK. 타이밍·전압 문구 없음. https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md (이번 세션 열람) |
| UART 분주 | 계산 | 50,000,000 / 9,600 = 5,208.3 클럭/비트. 5,208로 잡으면 오차 0.006%(계산). 수신기는 16배 오버샘플 또는 중앙 샘플 둘 다 문제없다 |
| UART 신호 전압 (HuskyLens) | 미확인 → 측정 필요 | 공식 위키에는 VCC "3.3~5.0V"뿐이고 신호 수준 문구가 없다(https://wiki.dfrobot.com/HUSKYLENS_V1.0_SKU_SEN0305_SEN0336 , 이번 세션 열람). "HuskyLens UART is 3.3V TTL"은 HuskyLens 2 스레드의 사용자 답변이다(https://www.dfrobot.com/forum/topic/403637 , 열람. 직원 표시 없음). v1 근거로 쓸 수 없다 |
| DE2 헤더 I/O 전압 | 미확인 → 측정 필요 | DE2 매뉴얼 4.6절은 "Each pin on the expansion headers is connected to two diodes and a resistor"만 쓰고 논리 전압을 밝히지 않는다(slideshare 본문 열람). 3.3V라는 서술은 포럼뿐이다 |
| 측정 방법(D1, 10분) | - | HuskyLens를 USB로만 급전하고 T핀 대기 전압을 멀티미터로 잰다(UART 대기 = High). DE2 헤더 핀 하나를 High로 내보내 잰다. 둘 다 3.3V 근처면 직접 연결. 멀티미터 보유 여부 미확인 |
| 레벨 변환 대비 | 조건부 | TXB0104 "1~2일", 재고 소진 시 최대 2주(seeds.md, 디바이스마트). G3 결과를 기다리지 말고 D1 오후 3시 전에 주문하면 D3경 도착 가능성(재고 미확인) |
| 커넥터 | 미확인 | 동봉 Gravity 4핀 케이블 반대쪽 형태 미확인(seeds.md). 점퍼선 국내 판매처 확인됨, 재고 미확인 |
| 사람 인식 ID | 확인됨 + 조치 필요 | 내장 20종에 "person"이 있다. ID는 "The ID number is related to the order of marking objects"(https://wiki.dfrobot.com/sen0305/docs/22637 , 열람). 프로토콜상 ID 0 = 미학습. 사람만 학습시켜 ID 1로 만들고 펌웨어는 ID 1 블록만 침입으로 본다. 학습하지 않은 내장 물체가 어떤 ID로 오는지는 위키에 없다(포럼 사용자는 0이라 함, https://www.dfrobot.com/forum/topic/335164 , 검색 요약 기준) |
| 학습·알고리즘 유지 | 미확인 → D1 관문 | 전원 재투입 뒤 학습 데이터·알고리즘이 남는지 위키에 문구가 없다(위 두 위키 열람). M2'에서 전원을 뽑은 뒤 학습이 사라지면 경보가 영영 복귀하지 않는다. 합은 "알고리즘 기억 여부"만 D1에 넣었다. **학습 ID 유지 여부**도 함께 봐야 한다 |
| 전원 용량 | 미확인 | HuskyLens "320mA @ 3.3V, 230mA @ 5.0V"(위키, seeds.md). DE2 VCC33 핀 공급 가능 전류는 매뉴얼에 없다(slideshare 본문). 판정 불가 |
| 전원 경로 권고 | 별도 급전 | HuskyLens USB 포트는 "power supply for Huskylens"로 쓰인다(위키 열람). M2'에는 USB(또는 별도 5V 어댑터)로 급전하고 GND만 공통으로 두는 것을 권한다. 이유: DE2 VCC33에서 급전한 채 손으로 뽑고 꽂으면 돌입 전류로 보드 3.3V가 흔들릴 수 있다(측정 필요). FPGA는 SRAM 구성이라 레일이 떨어지면 구성이 날아가고, EPCS16에 AS로 구워 두었다면 그 비트스트림으로 다시 올라온다(DE2 매뉴얼 4.1절, slideshare 본문). 어느 경우든 그 시행은 FPGA 리셋으로 오염된다 |
| 신호선 역급전 | 위험, 우회 있음 | 전원만 끊고 신호선을 이어 두면 FPGA TX(대기 High)가 HuskyLens RX로 전류를 밀어 넣는다(일반 회로 상식, 출처 미첨부). 직렬 저항(값은 팀이 정함, 실습실 보유 미확인)을 넣거나 합의 축소안대로 4핀 전체를 뽑는다. 4핀 전체를 뽑으면 M2'는 "전원+링크 동시 차단"이 되어 측정 대상이 바뀐다(합도 인정) |

## 5. 타이밍 예산 (계산, 모두 프로토콜 문서 기반)

- 폴링 1회의 링크 시간(블록 N개): 요청 6 B + INFO 16 B + 블록 16N B. 바이트당 10비트(8N1).
  - N = 1: 38 B × 10 / 9,600 = 39.6 ms. N = 2: 54 B → 56.3 ms(계산).
  - HuskyLens 내부 처리 시간은 더해지며 문서에 없다(측정 필요). 따라서 프레임 간격 Tf ≥ 약 40 ms.
- 스텝 실행 시간: 측정 필요. 규모 감만 적는다. 파싱 + L1 + L3 + 열화 판정에 5,000명령(가정) × CPI 4(README 평균) / 50 MHz = 0.4 ms. Tf의 약 1%다. 재실행 1회와 .bss 지우기를 더해도 Tf 안에 들어갈 여유가 두 자릿수 배다. 25 MHz로 내려도 같다.
  - 결론: 합의 "재실행이 같은 프레임 안에 끝난다"는 전제는 수치상 무리가 없다. D3 측정은 확인용이다.
- M1 시행 속도: 스텝을 프레임 도착에 묶으면 1/39.6 ms ≈ 25 스텝/초(계산)다. 인출·적재 각각 N = 2,000이면 약 80초씩이다. 시연 시간 안에 들어간다. 스텝을 프레임과 떼어 같은 스냅샷으로 빠르게 돌리면 더 빨라지지만, 그러면 "실시간 입력으로 잰다"는 주장이 약해진다(사람이 정할 선택).

## 6. 합에 없는 구현상 함정

1. **발사되지 않은 주입이 "가려짐"으로 섞인다.**
   - 주입기는 LFSR로 거래 번호 k를 고른다. 그 스텝의 실제 인출(또는 적재) 거래 수가 k보다 적으면 주입은 일어나지 않는다. 그런데 A = B이므로 "가려짐"으로 세어진다.
   - 거래 수는 입력에 따라 스텝마다 다르다(측정 필요). 그래서 가려짐 비율이 부풀려진다.
   - 조치: 주입기에 "발사됨" 플래그를 두고, 발사되지 않은 스텝은 분류에서 뺀다. 회로 몇 줄이지만 빠뜨리면 M1의 대표 수치가 틀린다. 적재 모드의 거래 카운터는 `mem_valid && !mem_instr && mem_wstrb == 0`만 센다.
2. **커밋 상태의 형식이 P1·P2의 첫 인터페이스 계약이다.**
   - 코어가 스텝마다 리셋되고 .bss를 지우므로, L3의 최근 W프레임 관측, 연속 무응답 카운터, 복구 절차 단계, 그림자 판정 B0·B1의 상태가 모두 코어 밖 커밋 레지스터에 있어야 한다. 펌웨어는 "이전 커밋 상태 읽기 → 새 상태 쓰기"를 한다. 비교기는 이 상태 전체를 A·B 사이에서 비교한다.
   - 이 구조체의 비트 폭은 W와 그림자 상태 수에 따라 정해진다. D2 아침까지 메모리 맵, MMIO 주소, 커밋 상태 배치, 완료 신호 규칙을 한 장으로 정하지 않으면 D3 통합에서 둘의 작업이 어긋난다. 합 일정에는 이 항목이 없다.
3. **코어 A의 쓰기 경로 격리.**
   - A가 오염되어 커밋 레지스터나 스냅샷 MMIO에 직접 쓰면 안 된다. A의 MMIO 쓰기는 A 전용 출력 사본으로만 가고, 커밋은 비교기만 한다. 합에 문구는 있다(48행). 주소 해독기에서 실제로 그렇게 묶는지 D4 확인 항목으로 둔다.
4. **재실행 회로는 이 실험에서 결과를 바꾸지 않는다.**
   - B에는 주입하지 않으므로 B의 출력을 바로 커밋해도 시스템 출력은 같다. 재실행은 "어느 코어가 틀렸는지 모르는 실제 시스템"을 보이려는 장치다. 일정이 밀리면 가장 먼저 잘라도 M1·M1-P 값이 바뀌지 않는 항목이다(이야기는 약해진다. 사람이 정함).

## 7. 일정 초안 날짜별 검증

| 날짜 | 합의 계획 | 판정 | 막히는 점 / 근거 |
|---|---|---|---|
| D1 12/1 | P1 G1(1코어 합성, LE·M4K). P2 G2(GCC, 링커, .data 0, crt0). 함께 G3, HuskyLens 기억 여부 | **과부하** | 미확인 사실이 9개 몰린다(10절 목록). G1의 "합성"만으로는 RISC-V가 실제로 도는지 모른다. P1은 손으로 짠 몇 워드짜리 LED 루프 .mif로 G2와 떼어 보드 실행까지 확인해야 한다. 시뮬레이터 설치와 레벨 변환기 주문이 계획에 없다 |
| D2 12/2 | P1 UART 송수신, 스냅샷 MMIO. P2 파싱·L1·0x21 펌웨어 | 가능 | 6절의 인터페이스 계약을 D2 오전에 먼저 정해야 한다. UART는 W13 실습 기록이 있으나 구현물 존재는 미확인 |
| D3 12/3 | P1 스텝 제어기, 영역 R 차단. P2 L3·열화·복구. 단일 코어 실시간 경보 완성 | **가장 위험** | 처음으로 펌웨어 + 스텝 리셋 모델 + UART + HuskyLens가 함께 돈다. 시뮬레이터가 없으면 하루가 더 들 수 있다(판단, 근거: 3절). 여기서 하루 밀리면 D9 예비일이 사라진다 |
| D4 12/4 | P1 코어 B, 비교기, 커밋, 재실행. P2 B0·B1, M2' 첫 시행 | 조건부 | P2의 M2'는 D3 결과에 의존한다. 코어 B는 같은 모듈 인스턴스 하나와 ROM 사본이라 RTL 양은 작지만 비교·재실행 제어는 보드 디버깅이 필요하다 |
| D5 12/5 | DMR 완료 판정. M2' 계속, 부품 특성 기록 | 가능 | 판정일을 둔 것은 맞다. 다만 실패 시 넘어갈 "단일 코어 이중 실행"도 스텝 제어기 수정이 필요해 반나절이 든다 |
| D6 12/6 | P1 주입기, 분류, 영구 갈라짐. P2 펌웨어 고정 | 조건부 | 6절 1번의 "발사됨" 플래그를 넣어야 한다. 주입기 타이밍(1회용, 거래 번호)은 시뮬레이션이 가장 필요한 부분이다 |
| D7 12/7 | M1 인출 모드, F3·F4 | 가능 | 5절 계산상 시행 시간은 짧다. 문제는 결과가 이상할 때 원인 찾기다 |
| D8 12/8 | M1 적재 모드, 표 정리 | 가능 | 적재 모드는 같은 주입기의 선택만 바뀐다 |
| D9 12/9 | 예비일, 발표 자료 | **부족** | 예비와 발표 자료(표현방법 약 17%)를 하루에 같이 한다. D3이 하루 밀리면 예비가 0이 된다 |
| D10 12/10 | 발표 | - | - |

### 권고 순서 (같은 일, 의존을 줄인 배치)
- M2'와 ROM 차단 카운터는 코어 B에 의존하지 않는다. 단일 코어 위에서 D4에 먼저 끝낸다.
- 주입기 + 분류는 "단일 코어 이중 실행"(합의 축소안 (b))으로 D5~D6에 먼저 완성한다. 이것만으로 M1·M1-P가 그대로 나온다(합 남은 약점 3이 인정).
- 코어 B(DMR)와 재실행은 D7에 남은 시간이 있을 때 얹는 선택 항목으로 내린다. 그러면 D1의 공유 ROM 관문(G1c)도 D7로 미뤄진다.
- 이 순서를 본안으로 할지는 사람이 정한다. 대가는 "RISC-V 2개" 문구가 마지막에 붙거나 빠진다는 것이다.

## 8. 축소 경로 (단계별, 각 단계가 그 자체로 발표 가능)

| 단계 | 내용 | 목표일 | 필수 조건 충족 |
|---|---|---|---|
| T0 | 단일 PicoRV32 + HuskyLens 실시간 경보 + 열화 LED + 렌즈 가림·전원 차단 전후 비교 | D3(늦어도 D4) | 3개 모두(기여도 표는 주입·DMR 항목을 빼고 다시 계산해야 함) |
| T1 | T0 + ROM 차단·보호 위반 카운터 + M2' 카운터(L1 거름, B0·B1 그림자) | D4~D5 | 같음 |
| T2 | T1 + 단일 코어 이중 실행 주입기·분류(발사됨 플래그 포함) + M1·M1-P | D6~D7 | 같음 |
| T3 | T2 + 코어 B DMR + 재실행 + F3·F4 | D7~D8 | 같음 |

- 주입기가 늦으면: 스위치로 비트 번호, 버튼으로 1회 주입(합의 축소안). T2를 수동 주입으로 낮춘다.
- G3 실패 + 레벨 변환기 미도착: 직접 연결 불가이면 T0부터 막힌다. 이 경우만 최소 동작 자체가 위험하다. 그래서 변환기는 D1에 주문한다.

## 9. 2명 작업량

- 하루 작업 시간은 충분하다(project-brief.md). 병목은 일수와 순차 의존이다.
- P1(RTL) 몫: 메모리 해독기, UART 송수신, 스냅샷, 스텝 제어기, 차단·카운터, 주입기, 분류, 비교·커밋, 7-seg/LCD 표시. 모듈 수가 많다. LCD(HD44780) 구동은 상태 기계 하나가 더 든다. 7-seg만으로 시작하고 LCD는 T3 이후로 미루는 것을 권한다.
- P2(펌웨어·측정) 몫: 툴체인, 링커·crt0, ELF→.mif 변환, 파싱·L1·L3·열화·복구, 그림자 판정, HuskyLens 학습·특성 기록, M2' 시행. D1~D2에 P2가 앞서고 D3부터는 P1의 하드웨어를 기다린다. P2가 D3~D4에 시뮬레이터 테스트벤치(펌웨어를 PicoRV32 위에서 돌리는 것)를 맡으면 P1의 보드 디버깅 부담이 준다.

## 10. D1에 반드시 확인할 관문 목록

| # | 확인할 것 | 통과 기준 | 실패 시 |
|---|---|---|---|
| 1 | picorv32.v를 EP2C35F672C6으로 Quartus 13.0sp1 분석·합성 | 오류 없음. LE, M4K, fmax 보고서 기록. 레지스터 파일이 LE인지 M4K인지 기록 | 같은 날 VexRiscv/SERV 시도(합성 여부 미확인). 일정 1일 손실로 본다 |
| 2 | 보드 실행: 손으로 짠 LED 루프 .mif로 PicoRV32가 실제로 도는지 | LED가 펌웨어 의도대로 깜빡임 | 메모리 핸드셰이크(1클럭 대기) 점검 |
| 3 | xPack GCC 설치, `-march=rv32i -mabi=ilp32 -nostdlib`로 빌드, `-print-multi-lib` 확인 | ELF 생성 | WSL 배포판(존재 미확인) |
| 4 | 링커 스크립트 ROM/RAM 분리, `.data` 크기 0 ASSERT, ELF→.mif 변환(PowerShell 등) | 2번 보드에 C 펌웨어로 LED 루프 | 어셈블리 펌웨어 |
| 5 | 시뮬레이터 설치(ModelSim-Altera Starter 10.1d 또는 Icarus) | PicoRV32 + ROM 모델 컴파일 | SignalTap(TalkBack 켜기)로 대체 |
| 6 | HuskyLens T핀 대기 전압, DE2 헤더 High 출력 전압(멀티미터) | 둘 다 3.3V 계열 | 레벨 변환기(아래 7번으로 이미 주문) |
| 7 | 레벨 변환기(TXB0104 등)·점퍼선 주문(오후 3시 전) | 주문 완료 | 실습실 보유품 확인 |
| 8 | HuskyLens: 사람 학습 → ID 1 블록 수신, 전원 재투입 뒤 알고리즘·학습 ID 유지 여부, 부팅 중 응답(무응답/0x3D/쓰레기), 노크 0x2C → 0x2E 응답 | 기록 완료 | 학습이 사라지면 M2'에서 펌웨어가 학습을 되살릴 방법이 없다(프로토콜 문서에 학습 명령이 있는지 이번에 확인 안 함). 얼굴 인식 ID 0 경로로 바꾼다 |
| 9 | HuskyLens 급전 경로 결정(USB 별도 급전 + GND 공통 권고) | 손 차단 중 FPGA가 리셋되지 않음 | 4핀 전체 뽑기 |
| (D2 오전) | 메모리 맵, MMIO, 커밋 상태 배치, 완료 규칙 한 장 | 두 사람 합의 | D3 통합 지연 |

## 출처
- PicoRV32 README: https://github.com/YosysHQ/picorv32 (이번 세션 열람: mem_valid/mem_ready 문구, CPI 표, 파라미터, Altera 언급 없음)
- PicoRV32 원문: https://raw.githubusercontent.com/YosysHQ/picorv32/main/picorv32.v (이번 세션 열람: `output reg trap`, cpuregs 조합 읽기, 파라미터 기본값)
- HuskyLens 프로토콜: https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md (이번 세션 열람)
- HuskyLens v1 위키: https://wiki.dfrobot.com/HUSKYLENS_V1.0_SKU_SEN0305_SEN0336 (이번 세션 열람)
- HuskyLens v1 물체 인식: https://wiki.dfrobot.com/sen0305/docs/22637 (이번 세션 열람)
- HuskyLens 3.3V TTL 사용자 답변(HuskyLens 2 스레드): https://www.dfrobot.com/forum/topic/403637 (열람, 공식 아님)
- 내장 물체 ID 0 사용자 답변: https://www.dfrobot.com/forum/topic/335164 (검색 요약 기준)
- DE2 매뉴얼 본문 텍스트: https://www.slideshare.net/slideshow/de2-user-manual-48267284/48267284 (이번 세션 열람: 헤더 보호 회로, 전압 문구 없음, EPCS16 AS, RS-232)
- xPack GCC: https://xpack-dev-tools.github.io/riscv-none-elf-gcc-xpack/blog/2025/10/23/riscv-none-elf-gcc-v14-3-0-1-released , https://xpack-dev-tools.github.io/riscv-none-elf-gcc-xpack/blog/2024/09/02/riscv-none-elf-gcc-v11-5-0-2-released (검색 요약 기준)
- ModelSim 버전 안내: https://help.ece.ubc.ca/Altera , https://community.altera.com/discussions/quartus-prime/is-there-a-free-student-version-of-modelsim/250790 (검색 요약 기준)
- SignalTap Web Edition TalkBack: https://www.intel.com/content/www/us/en/support/programmable/articles/000079541.html (검색 요약 기준)
- 이 PC 파일 확인: C:\altera\13.0sp1\quartus\bin64\quartus_stp.exe 존재
- 부품 판매처·준비 기간: docs/topic/seeds.md 공통 절(디바이스마트 페이지)

## 완료 기준 체크리스트 (현실성 모드)
- [✓] 안이 택한 코어 경로(기존 IP PicoRV32)의 확보·합성·연동 부담을 근거와 함께 평가했다. (1·2절. 합성 자체는 D1 측정 필요로 둠)
- [✓] HuskyLens 연동 방식의 근거 문서를 적었다. (프로토콜 문서. 신호 전압은 공식 근거가 없어 "측정 필요")
- [✓] DE2 용량, 외부 전원, 일정·작업량을 다뤘다. (2·4·7·9절)
- [✓] 모든 수치에 근거가 있거나 "측정 필요"로 표시했다. (코어당 5,000 LE, 5,000명령은 가정으로 표시)
- [✓] 시연 가능 여부 결론과 조건을 적었다. (보통. T0는 D1 관문 통과 조건으로 높음)

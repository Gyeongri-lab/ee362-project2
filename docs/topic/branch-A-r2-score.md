# 갈래 A 2라운드 채점 (critic, 채점 모드)

- 작성: critic, 2026-11-30
- 대상: docs/topic/branch-A-r2-syn.md 의 정 A-R2 (M1 코어 A 메모리 읽기 경로 비트 반전, M2 HuskyLens 실제 전원 차단 복구 시간, PicoRV32 3중화)
- 맥락: docs/topic/branch-A-r1-anti.md, docs/topic/branch-A-r2-anti.md
- 반론은 쓰지 않는다(별도 호출).

## 이번 채점에서 직접 확인한 것

| 항목 | 결과 | 출처 |
|---|---|---|
| 근거 과제 원문 | 확인됨. "prevent electromagnetic pulse damage, mitigate the effects on critical infrastructure and capabilities", "ensure rapid recovery", "could cripple systems reliant on electricity ... hospitals and military command and control systems". 등록 마감 4월 24일(2019). 페이지에 챌린지 고유 제목은 따로 없다(합이 쓴 "Prevent and Recover Electro-Magnetic Pulse"는 이 페이지에서 확인 못 함) | https://www.nato.int/en/news-and-events/articles/news/2019/03/12/nato-launches-innovation-challenge-to-inventors-and-entrepreneurs |
| PicoRV32 trap 출력, 리셋 동작, mem_instr | 확인됨. `output reg trap`, `output reg mem_instr`. resetn이 낮으면 `reg_pc <= PROGADDR_RESET`. 합의 남은 약점 8(trap 유무 미확인)은 해소된다 | https://raw.githubusercontent.com/YosysHQ/picorv32/main/picorv32.v |
| M1(코어 명령어·데이터 경로 비트 반전 → 가려짐/SDC/행 분류)의 선행 | 흔함. PicoRV32를 대상으로 한 오류 주입 캠페인(TU Delft 석사논문), PicoRV32 과도 고장을 masked/non-SDC/SDC로 분류하는 공개 벤치마크(Kyutech infield), PicoRV32 명령어 비트 반전을 RTL 주입과 비교한 FDTC 2024 발표, RISC-V 코어 SEU를 No effect/SDC/Crash/Hang으로 나눈 연구. 모두 검색 요약 기준, 본문 미열람 | https://repository.tudelft.nl/file/File_6ac923a9-cb3a-47ba-89a9-04d9fca836a1 , https://git.vlab.cse.kyutech.ac.jp/stefan/infield , https://fdtc.deib.polimi.it/FDTC24/slides/FDTC2024-talk-1.3.pdf , https://arxiv.org/html/2405.12089v1 |
| M2(센서 전원 차단 뒤 펌웨어 주도 재설정·복구 시간)의 선행 | 미확인. 이번 세션에서 검색하지 않았다 | - |
| M1+M2를 카메라 경보 노드 하나에서 함께 잰 사례 | 미확인 | - |

## 필수 조건

| 조건 | 판정 | 근거 |
|---|---|---|
| RISC-V 실제 구동 | 통과(계획 기준) | PicoRV32가 온칩 RAM 펌웨어로 파싱·경보·열화·복구 명령 결정을 한다. M1 카운터가 펌웨어 흐름 오염의 결과를 보이므로 "프로그램이 실제로 실행"의 근거가 된다. 단, G1(Quartus 13.0sp1/EP2C35 합성)과 G2(GCC)는 측정 필요 |
| HuskyLens 실제 사용 | 통과(계획 기준) | 경보 판단의 유일한 입력이고, M1·M2 모두 실시간 입력으로 잰다. 렌즈 가림·전원 차단 전후 비교가 있다. 물체 인식 사람 클래스 존재는 미확인이나 얼굴 인식 ID 0 대체안이 있다 |
| 합산 기여도 40% 이상 | 통과 | 기능 분담표 초안 있음. HuskyLens 20% + RISC-V 35%(10+15+10) = 55%. 중복 점검: 3코어를 한 번만 셌다. 복구 절차는 "명령 결정 = RISC-V, 바이트 전송 = UART 회로"로 나눠 겹치지 않는다. 주입기·카운터·타이머는 DE2 회로로만 셌다. 비중은 팀 산정 기준이라고 밝혔고 사양서는 산정 기준을 팀이 설명하도록 한다("기여도의 산정 기준 ... 팀이 설명합니다") |

## 점수

| 안 | 근거 과제 URL | 선행 빈도 | 아이디어 | 구현성 | 표현방법 | 환산 | 방산 |
|---|---|---|---|---|---|---|---|
| A-R2 | 확인됨(NATO 2019 공지, 위 URL) | 구성 요소: 흔함(TMR 소프트 CPU+보터+주입, M1 결과 분류). 합이 차별점으로 내세운 (1)+(2) 조합: 미확인. 차별성 탈락은 아님(흔한 부분을 차별점에서 뺐음), 그러나 남은 차별점이 미확인 | 3 | 3 | 판정 불가 | 50.0 / 83.4 (표현방법 제외) | 예(탐지·경보·회복탄력성, 추적·조준 없음) |

환산 계산: 3/5×41.7 + 3/5×41.7 = 25.0 + 25.0 = 50.0. 표현방법(16.7)은 판정 불가라 계산에서 뺐다. 만점 83.4 기준 60%.

### 아이디어 3점
- 사양서 문구: 5점 "해결할 문제와 사용 목적이 명확하고, 장치 활용과 기대 효과가 구체적임", 3점 "주제와 목적은 설명했으나 활용 이유 또는 차별성이 충분히 드러나지 않음".
- 문제·사용 목적(먼저 본 축): 과제 문장은 원문 확인됨. 두 동사("mitigate the effects", "ensure rapid recovery")를 M1·M2에 하나씩 대응시켰고, 사용자(노드 설계자: 3중화·자동 복구 여부 결정, 운용자: "경보 없음"과 "복구 중" 구별)가 적혀 있다. 여기까지는 5점 쪽이다. 다만 과제(EMP) → 회로 고장 모델(mem_rdata 1비트 1회 XOR, 점퍼선 차단)의 대표성 근거가 여전히 없다(합도 A-r1-1 부분 해소·미확인으로 인정). 사슬의 "과제 → 기술적 한계" 고리가 유추에 머문다.
- 장치 활용·기대 효과: 장치 활용은 구체적이다(프로토콜 명령 0x2C/0x2D/0x21, 블록 형식, mem_instr로 인출/적재 구분). 기대 효과는 "측정 항목"까지만 구체적이고 목표 값은 없다(측정 필요). M2는 합 스스로 값의 대부분이 HuskyLens 자체 부팅·재인식 시간일 수 있다고 인정했다(남은 약점 2). 그러면 팀 설계(L1·L3·복구 절차)의 효과가 수치에서 작게 보일 수 있다. M1에서 TMR 시스템 결과는 설계상 "가려짐"이고, 측정으로 나오는 값은 단일 코어 A의 분포다. "3중화가 무엇을 얻는가"는 반사실(코어 A 혼자였다면)로 설명된다.
- 차별점(보조): M1 측정 방식은 흔함(위 표, PicoRV32 대상 사례 포함). 합도 이를 인정했다. 남은 차별점은 "경보 노드에서 코어 내부 경로 고장과 실제 센서 전원 차단 복구를 함께 잼"이고 선행은 미확인이다. 3점 문구의 "차별성이 충분히 드러나지 않음"에 해당한다.
- 4점으로 올라갈 조건: (가) M2 단계 타이머에서 팀 회로·펌웨어 몫(열화 판정 지연, 노크 재시도 간격 등)이 의미 있게 분리된다는 근거, (나) (1)+(2) 조합의 선행이 드묾으로 확인.

### 구현성 3점
- 사양서 문구: 5점 "제안한 전체 동작이 실제 구현되어 있고, 구성 요소의 역할과 동작 근거를 충분히 확인할 수 있음", 3점 "주요 동작은 확인되지만 일부 구현 또는 근거에 보완이 필요함".
- 2명이 12/10까지 돌려 보일 수 있는가로 본 예상 도달 수준이 3점이다.
- 되는 쪽 근거: 코어는 기존 IP(PicoRV32 단일 파일)이고 IP를 고치지 않는다. trap·mem_instr·리셋 동작은 소스로 확인했다. 트레이스·골든 RAM을 빼 1라운드보다 회로가 줄었다. M2를 단일 코어로 D4에 먼저 확보하는 순서와 DMR·수동 주입 축소안이 있어, 최소 동작((a)1·2)은 TMR 없이도 성립한다. 추가 부품이 없다.
- 깎는 근거:
  - 기존 Verilog 자산 0, 시뮬레이터 없음(CLAUDE.md). 스텝 제어기(리셋 펄스·완료 대기·마감), 1회용 XOR 주입기, 3코어 동기 비교기는 타이밍이 핵심인 회로인데 실보드에서만 검증한다.
  - G1(Quartus 13.0sp1에서 PicoRV32 합성, 3코어 LE·M4K 여유), G2(RISC-V GCC on Windows), G3(DE2 헤더 전압·HuskyLens v1 신호 수준·전원 경로)가 모두 측정 필요이고 D1 하루에 몰려 있다. 하나라도 막히면 D2 이후 일정이 밀린다.
  - D5(3코어·보터·상태 사본·송신 보팅)와 D6(주입기·분류 카운터)이 각각 하루다. 예비일은 D9 하루뿐이다.
  - 남은 약점 6(전원만 끊을 때 신호선 역전류)은 미확인이고, 커넥터 전체를 뽑으면 M2가 "전원+링크 동시 차단"으로 바뀐다.
- 그래서 예상 결과는 "실시간 경보 + M2 + DMR 또는 TMR M1의 일부"이고, (a)1~4 전체가 근거와 함께 도는 5점 수준은 일정상 근거가 부족하다. D1 관문(G1~G3) 중 하나가 실패하면 2점 이하로 내려간다.

### 표현방법 판정 불가
- 안 단계라 발표 자료·시연 화면이 없다. 7-seg·LCD 카운터와 손으로 옮기는 표만 계획돼 있고 PC 로그는 (a)에서 뺐다. 근거 전달 방식을 판정할 자료가 부족하다.

## 수렴 판정용 메모
- 수렴 조건(필수 조건 통과, 아이디어·구현성 모두 4점 이상) 미충족. 아이디어 3, 구현성 3.

## 이번 채점에서 참고한 출처
- 사양서: docs/spec/project2-spec.md (평가 항목 0/3/5 문구, 기여도 증명 절)
- NATO 2019 공지 (열람): https://www.nato.int/en/news-and-events/articles/news/2019/03/12/nato-launches-innovation-challenge-to-inventors-and-entrepreneurs
- PicoRV32 소스 (열람): https://raw.githubusercontent.com/YosysHQ/picorv32/main/picorv32.v
- M1 선행 (검색 요약 기준): [TU Delft thesis](https://repository.tudelft.nl/file/File_6ac923a9-cb3a-47ba-89a9-04d9fca836a1), [Kyutech infield](https://git.vlab.cse.kyutech.ac.jp/stefan/infield), [FDTC 2024 talk](https://fdtc.deib.polimi.it/FDTC24/slides/FDTC2024-talk-1.3.pdf), [Formal SEU eval of RISC-V core](https://arxiv.org/html/2405.12089v1), [Polito thesis](https://webthesis.biblio.polito.it/28539/1/tesi.pdf)
- 이전 선행 판정: docs/topic/branch-A-r1-anti.md (A-r1-2 흔함), docs/topic/branch-A-r2-anti.md

## 완료 기준 체크리스트 (채점 모드)
- [✓] 필수 조건 3가지를 통과/실패로 판정했다. (3개 모두 통과, 1·2는 계획 기준임을 밝힘)
- [✓] 기여도 판정에 기능 분담표 유무와 중복 여부를 확인했다. (분담표 있음, 55%, 3코어 1회 계산·복구 절차 분리 확인)
- [✓] 각 점수에 사양서 0/3/5 문구에 맞춘 근거가 있다.
- [✓] 근거 없는 항목은 "판정 불가"로 두었다. (표현방법)
- [✓] 방산 여부를 점수에 넣지 않았다.
- [✓] 안마다 근거 과제 URL 확인 결과(확인됨/근거 미확인)와 선행 사례 빈도(흔함/보통/드묾/미확인)를 표에 넣었다.

# 갈래 A, 라운드 1 반: 정 S1 (초소 출입 기록기)에 대한 반론

작성: critic (반론 모드), 2026-11-30. 대상: docs/topic/seeds.md "정 S1". 참고: docs/topic/seeds-score.md S1.
점수는 매기지 않는다. 새 안은 내지 않는다. 반론 번호는 다음 라운드에서 해소 여부를 추적하는 데 쓴다.

---

### 반론 A1-1: HuskyLens 태그 인식은 RFID·바코드로 바꿔도 되는 "ID 읽기"일 뿐이고, 인가 판정 일부는 HuskyLens 학습 자체와 겹친다
- 공격하는 전제: "태그 ID와 위치가 유일한 입력"이므로 HuskyLens가 시스템에 꼭 필요하고, RISC-V의 "인가 대조"는 HuskyLens와 다른 기능이라는 전제 (seeds.md S1 "필수 조건 충족 방법" 2·3항, 분담표 1·2행).
- 근거:
  1. 이 안에서 HuskyLens가 내는 정보 중 판정에 쓰는 것은 ID와 "화면 좌/우 절반"뿐이다 (seeds.md S1 "HuskyLens 활용 방식"). 좌/우 절반은 "입장/퇴장" 1비트이며, 출입 통제에서는 입구 리더와 출구 리더를 따로 두는 방식으로 얻는 정보다 ("both entry and exit readers must be installed at all access points", https://gfos.com/en/blog/anti-passback). 즉 카메라 영상이 아니면 얻을 수 없는 정보가 판정에 들어가지 않는다. RFID 리더 두 개(또는 리더 하나 + 방향 스위치)로 같은 입력이 나온다. seeds-score.md도 "출입증 식별에 카메라 태그를 쓸 이유가 RFID·바코드 대비 안에 설명되지 않았다"고 적었다.
  2. 문제 문장은 "대리 출입"을 잡는다고 하지만, 출력한 AprilTag는 화면에 보이면 읽히도록 만든 시각 표식이라 복사(사진, 복사기)로 그대로 재현된다. 같은 ID가 두 장 생기면 안티패스백은 "재실 중 재입장"으로 한 번은 잡지만, 원본이 밖에 있는 동안 복사본으로 들어오면 정상 입장으로 보인다. 카드 대여·복제로 인한 대리 출입 자체는 ID 기반 판정(RFID든 태그든)으로 구분할 수 없고, 태그 방식은 RFID보다 복제가 쉽다는 점에서 문제를 더 약하게 푼다. (태그 복제 용이성은 AprilTag가 공개 패턴 표식이라는 성질에서 나온 추론이며, 별도 시험 근거는 미확인.)
  3. HuskyLens V1 프로토콜은 학습하지 않은 대상의 ID를 0으로 돌려준다 ("Item is detected but not learned", https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md). 태그 인식도 학습한 태그에만 ID를 붙인다 (V1 위키 태그 인식, "Learn Multiple", https://wiki.dfrobot.com/sen0305/docs/22646). 그러면 시연 (2) "미인가 태그 경보"는 사실상 HuskyLens 학습 여부(ID==0)가 결정하고, RISC-V의 "인가 ID 목록 조회"는 그 결과를 한 번 더 비교하는 일이 된다. 사양서는 "동일한 기능을 두 장치의 기여에 중복하여 더하지 않습니다"라고 한다 (project2-spec.md "기여도 증명"). 스위치로 인가 목록을 편집하는 기능(분담표 5%)을 넣어도, HuskyLens에 학습된 태그 집합이 바뀌지 않으면 두 목록이 따로 논다.
  4. RISC-V 판정 규칙(안티패스백, 시간 간격 재사용 금지)은 상용 출입 통제의 표준 기능이다: 정의 https://www.directives.doe.gov/terms_definitions/anti-passback , 시간형 안티패스백 https://answers.alarm.com/Partner/Installation_and_Troubleshooting/Access_Control/Access_Control_User_Interface/Access_Control_Subscriber_Interface/Reader-Based_Anti-Passback , soft/hard 모드 https://help.verkada.com/access-control/access/configure-access-control-areas/secure-access-control-areas-with-anti-passback . 규칙 자체에 새로움은 없다.
- 선행 사례: 흔함 (구성 요소 기준) / HuskyLens+안티패스백 조합은 미확인.
  - FPGA·Verilog로 카드 ID를 대조해 출입을 허가/거부하는 학생 프로젝트: MIT 6.111 2005 RFID 리더 https://fpga.mit.edu/videos/2005/team02/report.pdf , DE2-115 RFID 출입문 과제 https://awesome.ecosyste.ms/projects/github.com%2Fshinowtf%2Ffgpa-rfid-door-access-gate-control-with-de2-115 .
  - HuskyLens 출입 통제: 얼굴 인식 기반 DFRobot 예제 https://community.dfrobot.com/makelog-308345.html . 태그 기반 출입문은 OpenMV+AprilTag 사례 https://www.hackster.io/news/herb-peyerl-puts-location-tracking-apriltag-fiducials-to-work-as-a-motorized-gate-key-system-263776f5365a . HuskyLens 태그 인식 도서 대출 예제 https://learn.dfrobot.com/makelog-308379.html (seeds-score.md에서 인용, 이번에 재열람 안 함).
  - HuskyLens 태그 인식에 안티패스백 규칙을 얹은 사례: 검색에서 찾지 못함 (미확인).
- 이 반론이 맞다면 안이 어떻게 무너지나: 아이디어 평가의 5점 문구 "장치 활용과 기대 효과가 구체적임"에 대해 "왜 카메라인가"에 답이 없고, 3점 문구 "활용 이유 또는 차별성이 충분히 드러나지 않음"에 걸린다. 차별점이 "흔한 RFID 출입 통제 + 흔한 안티패스백 규칙에서 리더만 HuskyLens로 바꿈"으로 요약된다. 또 미인가 판정이 HuskyLens 학습과 겹치면 RISC-V 몫 35% 중 인가 대조 부분을 HuskyLens와 나눠야 해서, 분담표의 근거 설명이 약해진다(합산 40% 하한 자체는 남은 규칙들로 넘을 가능성이 있으나 산정 근거는 다시 써야 한다). 구현은 그대로 가능하므로 안 전체가 무너지지는 않지만, HuskyLens가 영상에서만 얻는 정보를 판정에 쓰도록 장치 역할을 바꾸지 않으면 피어리뷰에서 "RFID로 하면 되지 않나"를 막을 수 없다.
- 치명도: 중대 (구조 변경 필요: HuskyLens 역할 또는 문제 설정)

---

### 반론 A1-2: 코어를 직접 만든다는 가정에서 남은 10일 안에 S1의 4가지 경보 시연까지 닿기 어렵고, seeds.md는 필요한 블록을 빠뜨렸다
- 공격하는 전제: "판정 규칙이 단순하므로 구현 위험이 낮다"(seeds.md S1 "좋은 주제라는 주장", "구현 위험이 HuskyLens 인식률에 덜 묶인다")와, 시연 최소 동작 4종 + 로그 열람이 발표일까지 가능하다는 전제.
- 근거:
  1. 남은 기간 계산: 2026-11-30 기준 발표 2026-12-10까지 10일. 팀 2명, 하루 작업 시간 미확인 (project-brief.md "아직 모르는 것" 6번).
  2. 코어 규모: RV32I 기본 명령어는 40개이며, FENCE를 NOP으로, ECALL/EBREAK를 단일 트랩으로 처리하면 38개로 줄일 수 있다 (RISC-V 비특권 사양 RV32I 장, https://docs.riscv.org/reference/isa/v20240411/unpriv/rv32.html). S1 판정에는 로드/스토어(테이블 조회·로그), 분기, 비교(시간 간격), 시프트(바이트 조립)가 모두 필요하므로 일부만 구현해 줄일 여지가 작다. Cyclone II(DE2)용으로 공개된 RV32I Verilog 코어는 이번 검색에서 찾지 못했다(미확인). 코어 직접 구현 시 대략의 LE 수는 측정 필요.
  3. 검증 수단: 이 PC에서 iverilog, Verilator, ModelSim을 찾지 못했다 (CLAUDE.md 툴체인, 2026-11-30 확인). 문법 검사만 quartus_map으로 된다. 코어 디버깅을 보드 위에서만 하면 한 번 수정할 때마다 합성·다운로드를 거쳐야 한다(1회 소요 시간은 측정 필요). RISC-V 프로그램을 만들 컴파일러/어셈블러 설치 여부도 CLAUDE.md에 없다(미확인). 없으면 판정 규칙과 로그 코드를 손으로 기계어로 바꿔야 한다.
  4. seeds.md가 "DE2 하드웨어 몫"으로 적지 않은 일이 있다.
     - HuskyLens V1 프로토콜은 호스트가 요청 명령을 보내야 결과를 돌려주는 방식으로 기술되어 있다 (COMMAND_REQUEST/REQUEST_BLOCKS 후 RETURN_INFO/RETURN_BLOCK, 헤더 0x55 0xAA, 체크섬 포함, 시리얼 9600 8N1. https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md). 즉 "UART 수신·프레임 파싱"만으로는 안 되고 UART 송신과 요청 프레임 생성(체크섬 포함)도 필요하다. 무요청 연속 출력 모드가 있는지는 문서에 없다(미확인). v2에서 같은 프로토콜인지도 미확인.
     - 태그가 렌즈 앞에 있는 동안 요청마다 같은 ID 블록이 반복해 돌아오므로, "한 번 지나감 = 이벤트 하나"로 바꾸는 이벤트 분할(나타남/사라짐 검출, 같은 ID 중복 억제)이 RISC-V 프로그램에 들어가야 한다. 태그가 화면 중앙선을 넘어가며 보이면 같은 통과가 "입장"과 "퇴장" 둘로 쪼개져 안티패스백 오경보가 날 수 있다. 이 처리는 seeds.md 판정 목록에 없다. "판정 논리가 결과를 좌우하므로 인식률에 덜 묶인다"는 주장은 이 분할이 안정적이라는 가정에 기대며, 분할 정확도는 측정 필요.
     - 문자 LCD 초기화·쓰기, 초 단위 타이머, 7세그, 스위치 MMIO, 로그 열람 UI까지 합치면 코어 외 블록이 6개 이상이고, 팀이 이미 가진 Verilog 자산은 미확인이다 (project-brief.md 3번; W13 UART 실습 자료만 기록 있음).
  5. 블록 수 대비 일정: 코어, 메모리/MMIO, UART 송수신+프로토콜, 타이머, LCD, 7세그·LED·스위치, RISC-V 프로그램(판정+이벤트 분할+로그), 통합 시연까지 최소 8개 작업 단위를 10일·2명이 시뮬레이터 없이 처리해야 한다. 작업 단위당 소요 시간 근거는 없다(측정 필요). seeds-score.md도 S1 구현성을 직접 구현 시 2, 기존 IP 사용 시 4로 크게 갈랐다(참고만 하고 여기서 점수로 쓰지 않음).
- 선행 사례: 보통. RV32I 코어를 학생/개인이 Verilog로 만든 공개 사례는 여럿 있다 (예: 다중 사이클 RV32I 학교 과제 https://github.com/realchonk/rv32-cpu , README에 리셋 버그가 남아 있다고 적힘 / Cyclone V 대상 https://github.com/wyvernsemi/riscv). 다만 이 사례들이 얼마의 기간과 인원으로 만들어졌는지, DE2(Cyclone II)에서 돌았는지는 미확인.
- 이 반론이 맞다면 안이 어떻게 무너지나: 코어가 발표일까지 보드에서 프로그램을 실행하지 못하면 필수 조건 1 "RISC-V 코어에서 프로그램이 실제로 실행될 것"이 실패하고, 판정 전부를 RISC-V에 두었으므로 4가지 경보 시연이 한꺼번에 사라진다. 코어는 돌아도 UART 송신·이벤트 분할이 늦으면 "입력 없음" 또는 오경보 상태로 시연하게 되어, 구현성 3점 문구 "주요 동작은 확인되지만"에도 못 미칠 수 있다. 시연 4종 + 로그 열람이라는 범위가 현재 일정에 맞춰 줄여지지 않았다. 기존 IP 사용이 허용되면 코어 위험은 크게 줄지만, 허용 여부는 미확인이다 (CLAUDE.md).
- 치명도: 치명적 (직접 구현 가정 하에서. 기존 IP 허용 시 중대로 내려감. 허용 여부 미확인)

---

## 다음 라운드(합)에서 확인할 것
- A1-1: HuskyLens가 영상에서만 얻는 정보가 판정에 실제로 쓰이는지, RISC-V 인가 대조와 HuskyLens 학습의 중복을 분담표에서 어떻게 분리했는지.
- A1-2: 시연 범위를 10일에 맞게 줄였는지, UART 송신·요청 프레임과 이벤트 분할을 작업 목록에 넣었는지, 코어 직접 구현/IP 두 경우를 나눠 적었는지.

## 완료 기준 체크리스트 (반론 모드)
- [✓] 반론이 2개 이하이고 각각 가장 약한 전제를 겨눈다.
- [✓] 반론마다 근거(출처/사양서 문구/계산)가 있다.
- [✓] 선행 사례를 검색해 흔함/보통/드묾/미확인과 출처를 적었다.
- [✓] "맞다면 어떻게 무너지나"와 치명도를 적었다.
- [✓] 칭찬이나 막연한 동의가 없다.

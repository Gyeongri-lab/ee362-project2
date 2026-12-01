# 갈래 B 1라운드 반 (critic, 반론 모드)

- 작성: critic, 2026-11-30
- 대상: docs/topic/seeds.md 의 정 S1 "통신이 끊긴 전방 환자 집결점의 무선 송신 없는 분류·재평가 일정 보드"
- 참고: docs/topic/seeds-score.md S1 채점 (아이디어 3, 구현성 4). 그 채점의 6절이 지목한 끊긴 고리 두 개(HuskyLens 대체 가능성, 과제 방향과 해법의 반대)를 이번 세션에서 원문으로 다시 확인하고 반론으로 세웠다.
- 제외: 기존 RISC-V IP·추가 부품 허용 여부(허용됨). 모든 갈래 공통 위험은 끝의 "공통 위험" 절에 따로 적었다.

---

### 반론 B-r1-1: HuskyLens가 하는 일은 "미리 학습한 카드 N장 중 몇 번인가"를 읽는 것뿐이라 번호 버튼으로 그대로 대체되고, 장치 동작은 공식 태그 인식 예제와 같다

- 공격하는 전제: "환자 등록과 재실 확인이 태그 인식에만 의존한다"(seeds.md S1, 필수 조건 2)는 전제, 그리고 HuskyLens가 이 안에서 꼭 필요하다는 전제.
- 근거:
  1. HuskyLens v1 태그 인식은 학습한 태그에만 ID를 준다. 공식 기능 설명은 첫 학습 태그를 "Tag:ID1"로 보여 주고, 학습 전 태그는 흰 테두리로만 표시한다 (https://wiki.dfrobot.com/sen0305/docs/22646 열람 확인). 통신 프로토콜도 "ID(0은 미학습)"이다 (seeds.md가 인용한 https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md, seeds.md 기준). 그러므로 환자 ID는 AprilTag에 인쇄된 코드가 아니라 학습 순서 번호(1~N)다. 현장에서 쓰려면 카드 N장을 미리 학습해 둔 고정 묶음이어야 하고, 이때 HuskyLens가 RISC-V에 넘기는 정보는 "1~N 중 하나"다. 시연 (a)-1의 "카드 4장 한 장씩 등록"은 정보량 면에서 2비트 스위치 + 확정 버튼과 같다. 이 안은 등급 입력에 이미 스위치 2비트 + 버튼을 쓴다 (seeds.md S1 (a)-2).
  2. 분류의 핵심 정보인 등급은 위생병이 스위치로 넣는다. 재평가 기한과 후송 순서는 등급과 시간만으로 정해진다 (seeds.md S1 RISC-V 역할: "등급 → 기한 초과 여부 → 등록 순"). HuskyLens 출력(ID)은 판단 규칙의 어느 항에도 들어가지 않고 테이블 행 번호로만 쓰인다. 위치(X, Y)와 재실 확인은 (a)에서 빠졌다 (seeds.md S1 "(a)에 넣지 않는다").
  3. 사양서는 "어떤 기능이 두 장치의 동작에 의존하는지 확인할 수 있어야 합니다"라고 한다. 안의 전후 비교("HuskyLens를 가리면 등록이 안 된다")는 등록 경로를 HuskyLens 하나로만 설계해서 생긴 의존이다. 버튼 등록 경로를 하나 더 달면 같은 동작이 그대로 나온다. 분담표의 "환자 태그 ID·위치 획득 20%" 가운데 위치는 (a)에서 쓰지 않으므로 실제 기여는 ID 1~4 읽기뿐이다.
  4. 사양서 아이디어 3점 문구 "활용 이유 또는 차별성이 충분히 드러나지 않음"에 바로 걸린다. seeds-score.md S1 아이디어 3점의 근거와 같은 지점이며, 이번 확인으로 "ID = 학습 순서 번호"라는 사실이 더해져 대체 가능성이 더 분명해졌다.
- 선행 사례: 흔함 (장치 동작 기준: 태그 인식 → ID → 마이크로컨트롤러 처리). DFRobot 공식 태그 인식 예제가 태그 수, ID, 위치를 시리얼로 읽는 코드를 제공한다 (https://wiki.dfrobot.com/sen0638/docs/24834, HuskyLens 2용, 검색 요약 기준). AprilTag + HuskyLens 교육 과정과 FTC 예제도 있다 (https://www.cs2n.org/badges/apriltag-navigation-with-arduino-shieldbot-and-huskylens , https://www.digikey.com/en/maker/projects/how-to-use-huskylens-camera-apriltag-recognition-in-first-tech-challenge/3f4277fe100e4ac9af44c61b214d2e8e , 둘 다 검색 요약 기준). 응용(분류 일정) 쪽 선행은 아래 B-r1-2에 적는다. seeds-score.md가 N2에 쓴 기준("장치 동작이 공식 예제와 같으면 응용 포장")을 그대로 적용하면 S1의 HuskyLens 부분도 같은 판정을 받는다.
- 이 반론이 맞다면 안이 어떻게 무너지나: 동료 평가자가 "왜 카메라인가"를 물으면 답이 "필수 조건이라서"밖에 남지 않는다. 아이디어 점수는 3점에 묶이고, 기여도 증명에서 HuskyLens 20%가 "버튼으로 대체 가능한 ID 입력"으로 깎일 수 있다. 합산이 RISC-V 35%만 남으면 40% 조건을 못 넘는다 (분담표 수치로 계산: 55 - 20 = 35). 구조를 바꾸지 않고 문구만 고치면 해소되지 않는다. HuskyLens가 사람이 넣을 수 없는 정보(예: 카메라만 알 수 있는 상태 변화)를 판단 규칙에 넣는 구조로 바꿔야 한다.
- 치명도: 중대 (장치 역할 구조 변경 필요. 필수 조건 3의 기여도 증명까지 흔들 수 있음)

---

### 반론 B-r1-2: 근거 과제는 "재밍에 강한 저피탐 메시 네트워크"를 요구하는데 안은 송신을 없앴고, 과제에 없는 "재평가 기한" 문제를 안이 스스로 세웠다. 그 자리에는 이미 다환자 감시·경보 도구가 있다

- 공격하는 전제: 문제-해법 사슬의 첫 두 고리(과제 문장 → 기술적 한계). 즉 "과제가 송신 없는 분류·재평가 일정 장치를 요구한다"는 전제와 "네트워크형 의료 지휘통제는 노출되고 끊기면 상태가 사라진다"는 기술적 한계.
- 근거:
  1. 우크라이나 국방부 과제 공지 원문 (https://mod.gov.ua/en/news/saving-lives-inside-an-8-km-drone-kill-box-nato-innovation-challenge-invites-medical-equipment-developers-to-participate-in-the-competition , 이번 세션 열람 확인):
     - Medical C2 항목: "Secure, resilient low-probability-of-intercept/low-probability-of-exploitation (LPI/LPE) digital mesh network" that supports "triage, vital-sign telemetry, tasking, and telemedicine near the front." 과제는 노출 문제를 "송신을 없앤다"가 아니라 "LPI/LPE 통신으로 만든다"로 풀라고 한다. 안의 해법은 과제가 요구한 해법 방향(네트워크)을 버린다.
     - Concealed CCP 항목: "Deployable low-signature shelters/decoys that support ≥8 hours of prolonged field care". 저신호는 쉘터·기만체에 붙은 말이고 분류 장치와 이어지지 않는다.
     - 재평가(reassessment), 추적(tracking)이라는 말은 공지에 없다 (열람 결과). 안의 핵심 기능인 "재평가 기한 누락"은 과제 문장이 아니라 proposer가 세운 문제다. 원 RFIP PDF는 403으로 미확인(seeds.md 기준)이라 거기에 있을 가능성은 남지만 지금은 근거 미확인이다.
  2. "끊기면 상태가 사라진다"는 기술적 한계에 출처가 없다. 반대 사례가 있다. 미 공군 BATDOK는 Android 스마트폰·태블릿에서 돌며 위생병 한 명이 여러 환자의 활력징후를 동시에 보고, 사용자가 정한 임계값을 넘으면 경보를 준다. 네트워크 자원이 제한된 전장을 고려한 설계라는 서술도 있다 (검색 요약 기준, https://www.airforcemedicine.af.mil/News/Display/Article/1263565/embedded-air-force-researchers-develop-innovative-battlefield-medical-technology/ 는 403으로 원문 미열람, 같은 기사 https://www.airuniversity.af.edu/News/Display/Article/1263816/embedded-air-force-researchers-develop-innovative-battlefield-medical-technology/ , https://c4isrnet.com/it-networks/2018/01/26/the-battlefield-doctor-is-in-your-phone 도 검색 요약 기준). 다환자 감시 단말이 오프라인에서 완전히 동작하는지는 미확인이다. 그래도 "국소 단말이 여러 환자를 관리하고 경보를 낸다"는 기능은 이미 있다.
  3. 전자 분류 태그 선행: 마이크로프로세서와 비휘발 메모리를 단 분류 태그(WIISARD 계열), 메시 네트워크로 위급 변화를 알리는 JHU APL 시스템, 2021년 국내 IoT e-triage 태그 시제품 (https://pmc.ncbi.nlm.nih.gov/articles/PMC1560742 , https://secwww.jhuapl.edu/techdigest/Content/techdigest/pdf/V27-N01/27-01-Gao.pdf , https://pmc.ncbi.nlm.nih.gov/articles/PMC8307670 , 모두 검색 요약 기준). "주기적 재분류가 필요하나 수동으로 지속하기 어렵다"는 서술이 IEEE 논문 요약에 있다 (https://web.eecs.umich.edu/~prabal/teaching/eecs598-w10/readings/GMS+07.pdf , 검색 요약 기준). 문제 자체는 실재하지만 선행이 이미 다룬다. 재평가 기한 타이머를 명시한 사례는 이번 검색에서 찾지 못했다. 다만 그것은 스마트폰 타이머 앱 하나로도 되는 기능이라, 차이가 회로·구조에서 나오지 않는다.
  4. 더 쉬운 대안: 등급별 카운트다운 4개와 정렬은 스마트폰 앱이나 손목시계 타이머로 된다. 송신이 문제라면 비행기 모드 스마트폰으로 충분하다. 안은 "왜 FPGA+RISC-V+카메라 보드여야 하는가"에 답하는 고리가 없다.
- 선행 사례: 보통 (전자 분류 태그·다환자 감시 단말: 위 출처들, 모두 검색 요약 기준. seeds-score.md 2절 판정과 같음). 재평가 기한 + 후송 순서 큐를 한 장치에 넣은 사례는 미확인.
- 이 반론이 맞다면 안이 어떻게 무너지나: 발표에서 "NATO 과제에서 출발했다"는 주장이 "과제가 요구한 메시 네트워크를 빼고, 과제에 없는 재평가 기한을 넣었다"로 뒤집힌다. 팀이 원하는 "공신력 있는 과제에서 출발한 차별성"(CLAUDE.md 규칙)이 근거를 잃는다. 기술적 한계가 비면 사슬이 "과제 → (빈칸) → 4행 타이머 정렬"이 되어 흔한 일정 관리 예제로 내려간다. 해소하려면 과제 문장과 직접 이어지는 한계(예: LPI/LPE 조건에서 송신 횟수·시간을 최소화해야 하는 이유)를 세우고 장치 구조를 그에 맞추거나, 근거 과제를 바꿔야 한다.
- 치명도: 중대 (문제 설정 구조 변경 필요. 근거 과제를 바꾸지 못하면 차별성 주장이 무너진다)

---

## 공통 위험 (반론 번호에서 제외, 모든 갈래에 같이 걸림)
- 기존 RISC-V IP(PicoRV32)의 Quartus 13.0sp1 / EP2C35 합성·동작 여부 미확인 (seeds.md G1).
- RISC-V GCC 설치 가능 여부 미확인 (G2).
- 시뮬레이터 부재 (CLAUDE.md: iverilog, Verilator, ModelSim 미발견). 펌웨어·RTL 디버깅을 보드에서만 해야 한다.
- DE2 헤더 I/O 전압과 HuskyLens UART 신호 수준, VCC33 전류 여유 미확인 (G3). 레벨 변환 부품 재고 미확인.
- PC 로그 경로(USB-RS232 케이블, CP2102) 재고·드라이버 미확인 (G4).
- 남은 일수 10일, 기존 Verilog 자산 없음 (project-brief.md).

S1에만 걸리는 구현 사실(공통 아님, 이번 라운드 반론으로는 세우지 않음): v1 태그 패밀리는 공식 페이지의 다운로드 파일 이름이 "TAG36H11"이라 36h11로 보인다 (https://wiki.dfrobot.com/sen0305/docs/22646 열람, 본문 명시 아님 → 미확인 유지). 학습 가능한 태그 수와 동시 인식 최대 수는 같은 페이지에 없다 (미확인). seeds.md (b)의 "흔한 패밀리 몇 종을 인쇄해 시험" 단계는 36h11부터 시험하면 줄일 수 있다.

---

## 완료 기준 체크리스트 (반론 모드)
- [✓] 반론이 2개 이하이고 각각 가장 약한 전제를 겨눈다. (B-r1-1: HuskyLens 필요성, B-r1-2: 과제 → 기술적 한계 고리)
- [✓] 반론마다 근거(출처/사양서 문구/계산)가 있다.
- [✓] 선행 사례를 검색해 흔함/보통/드묾/미확인과 출처를 적었다. (B-r1-1 흔함, B-r1-2 보통. 대부분 검색 요약 기준이라고 표시)
- [✓] "맞다면 어떻게 무너지나"와 치명도를 적었다. (둘 다 중대)
- [✓] 칭찬이나 막연한 동의가 없다.

# 씨앗 채점 (critic, 채점 모드)

- 작성: critic, 2026-11-30
- 대상: docs/topic/seeds.md 의 S0, S1, S2, N1, N2
- 기준: docs/spec/project2-spec.md (R2.1) 필수 조건 3가지, 평가 항목 0/3/5점 문구
- 전제: 기존 RISC-V IP(PicoRV32)와 추가 부품은 허용됨. 쟁점으로 쓰지 않는다. HuskyLens v1.
- 필수 조건 판정은 안(계획) 기준이다. 실제 통과 여부는 공통 관문 G1(PicoRV32의 Quartus 13.0sp1/EP2C35 합성, 미확인)에 모두 걸려 있으며, 이 위험은 다섯 안이 같아서 안끼리 점수 차이를 만들지 않는다.

## 1. 근거 과제 원문 확인 (이번 세션에서 직접 열람)

| ID | URL | 판정 | 확인한 문장 | 과제 → 안 연결 |
|---|---|---|---|---|
| S0 | https://www.nato.int/en/news-and-events/articles/news/2019/03/12/nato-launches-innovation-challenge-to-inventors-and-entrepreneurs | 근거 확인 | "prevent electromagnetic pulse damage, mitigate the effects on critical infrastructure and capabilities", "ensure rapid recovery", EMP가 "could cripple systems reliant on electricity" | 약함. 과제는 EMP에 의한 피해(장비 손상 포함)를 다룬다. 안은 일시적 비트 반전(SEU형)을 다수결로 가리는 방식이다. EMP가 소프트 코어 RAM 비트를 일시적으로 뒤집는 상황이라는 근거는 안에 없다. 이 고리(과제 → 기술적 한계)가 사슬에서 가장 약하다. |
| S1 | https://mod.gov.ua/en/news/saving-lives-inside-an-8-km-drone-kill-box-nato-innovation-challenge-invites-medical-equipment-developers-to-participate-in-the-competition | 근거 확인 | "Medical Command and Control (C2) in a Contested Electromagnetic Environment", "digital mesh network supporting triage, vital-sign telemetry, tasking, and telemedicine", "resistant to GNSS denial and jamming". "Concealed casualty collection point"는 "Deployable low-signature shelters/decoys that support ≥8 hours of prolonged field care" | 부분 연결. 과제는 재밍에 강한 메시 네트워크를 요구한다. 안은 송신을 아예 없앤 국소 장치라 과제의 해법 방향과 다르다. "은폐 집결점" 항목은 쉘터·기만체에 관한 것이고 분류 일정 보드와는 직접 이어지지 않는다. |
| S2 | https://www.canada.ca/en/department-national-defence/programs/defence-ideas/element/innovation-networks/challenge/autonomous-systems-defence-security-trust-barriers-adoption.html | 근거 확인 | 예시 연구 영역 "Robustness and reliability of autonomous systems in degraded environments", "robust and reliable autonomy" | 약함~보통. 이 페이지는 연구 네트워크(Micro-nets)를 꾸리라는 공모이고 센서는 언급하지 않는다 (열람 결과). "열화 환경에서의 신뢰성"이라는 영역 이름에 기대는 수준이다. |
| N1 | https://psnet.ahrq.gov/issue/preventing-unintended-retained-foreign-objects | 근거 확인 | "never event", "nearly 800 cases being reported to The Joint Commission between 2005 and 2012", "enhancing the reliability of the traditional manual count", "investigating technological approaches (e.g., bar coding of surgical sponges)" | 강함. 권고 문장(수기 계수 신뢰성 향상)이 안의 기능(계수 원장 대조)과 바로 이어진다. Joint Commission 원문 자체는 미확인(seeds.md 기준 403). |
| N2 | https://www.osha.gov/laws-regs/regulations/standardnumber/1910/1910.147 | 근거 확인 | (e)(3) "Each lockout or tagout device shall be removed from each energy isolating device by the employee who applied the device." (f)(3)(ii)(D) 개인 잠금을 그룹 잠금장치에 걸고 작업을 멈출 때 떼라는 문장. (e)(3) 예외: 건 사람이 없을 때 "under the direction of the employer" 문서화된 절차로 제거 가능 | 강함. 조항이 그대로 판단 규칙이 된다. 감독자 예외 절차도 (e)(3) 예외와 맞는다. |

## 2. 선행 사례 검색 (이번 세션)

| ID | 검색에서 찾은 것 | 판정 |
|---|---|---|
| S0 | TMR RISC-V 오류 주입·방사선 연구가 여러 건: PicoRV32 coarse-grain TMR 석사논문 https://research.sabanciuniv.edu/47418/1/10334871.pdf , BYU의 TMR 공개 RISC-V(PicoRV32 포함) FPGA 연구 https://par.nsf.gov/servlets/purl/10442788 , NEORV32 TMR 석사논문 https://webthesis.biblio.polito.it/28552/1/tesi.pdf , TMR VexRiscv 중성자 시험 https://space.pitt.edu/sites/default/files/2024-10/Neutron-Radiation-Testing-of-TMR-VexRiscv-Soft-Processor-on-SRAM-Based-FPGAs-PDF-A.pdf (모두 검색 요약 기준, 본문 미열람). 카메라 경보 응용과 결합한 사례는 찾지 못함. | 보통 |
| S1 | 전자 분류 태그(RFID·광학 ID + DB) 연구가 여럿: Intelligent Triage Tag https://pmc.ncbi.nlm.nih.gov/articles/PMC1560742 , e-Triage https://epub.ub.uni-muenchen.de/17562/1/Adler_IT-supported_management.pdf , TU Wien RFID 분류 프레임워크 https://repositum.tuwien.at/bitstream/20.500.12708/12267/2/Srndic%20Edin%20-%202011%20-%20Requirement%20evaluation%20and%20prototype%20implementation%20of%20an...pdf (검색 요약 기준). 카메라 태그 인식 + 재평가 기한 + 후송 순서 큐를 한 장치에서 하는 사례는 찾지 못함. | 보통 |
| S2 | 카메라 탬퍼 탐지(가림·흐림·이동)는 연구·특허 다수: https://arxiv.org/pdf/2310.07886 , https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8073261 , https://boracchi.faculty.polimi.it/docs/2015_06_TamperingDetection_EANN.pdf (검색 요약 기준). 장면 안 고정 기준점으로 탬퍼를 판정하는 사례는 찾지 못함 (미확인). | 보통 (탬퍼 탐지 일반). 기준점 방식 자체는 미확인 |
| N1 | 영상 기반 수술 도구 계수 연구: https://pmc.ncbi.nlm.nih.gov/articles/PMC11265075 (YOLO 기반), 캔버라대 박사논문 https://researchprofiles.canberra.edu.au/en/studentTheses/computer-vision-based-instance-counting-of-surgical-instruments/ , 계수 CNN 특허 https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/12573188 (검색 요약 기준). 단계 원장 대조형 저가 장치는 찾지 못함. | 보통 |
| N2 | HuskyLens 얼굴 인식 출입 통제는 DFRobot 공식 강좌 수준의 예제: https://community.dfrobot.com/makelog-308345.html , https://learn.dfrobot.com/makelog-308702.html , https://learn.dfrobot.com/makelog-314929.html , 그 밖에 얼굴 인식 도어락 프로젝트 다수 (검색 요약 기준). LOTO 쪽은 영상 AI 확인 서비스(https://roboflow.com/ai/lockout-tagout-verification , 판매사 홍보)와 디지털 잠금 관리(https://www.masterlock.com/cloto). 얼굴 인식 LOTO 인터록 사례는 찾지 못함. | 흔함 (장치 동작 기준: 얼굴 ID → 허가/거부 출력) → 차별성 탈락. LOTO 원장 규칙은 응용 포장이고, HuskyLens·RISC-V가 하는 일은 공식 예제와 같다. |

## 3. 채점표

환산 점수 = 아이디어/5×41.7 + 구현성/5×41.7 + 표현방법/5×16.7. 표현방법은 다섯 안 모두 "판정 불가"(안 단계라 발표 자료·결과가 없음)이므로 계산에서 뺐다. 환산 만점은 83.4다.

| ID | 방산(점수 미반영) | 근거 과제 URL | 선행 사례 | RISC-V 구동 | HuskyLens 사용 | 기여도 40% (분담표·중복) | 아이디어 | 구현성 | 표현방법 | 환산 (/83.4) |
|---|---|---|---|---|---|---|---|---|---|---|
| S0 | 예 (회복탄력성·경보) | 근거 확인 (연결 약함) | 보통 | 통과 (계획) | 통과 (계획) | 통과: 분담표 있음, HL 20 + RV 25 = 45%, 3코어를 한 번만 셈, 중복 없음 | 4 | 2 | 판정 불가 | 50.0 |
| S1 | 예 (의료 지휘통제) | 근거 확인 (부분 연결) | 보통 | 통과 (계획) | 통과 (계획) | 통과: 분담표 있음, HL 20 + RV 35 = 55%, 중복 없음 | 3 | 4 | 판정 불가 | 58.4 |
| S2 | 예 (감시 센서 신뢰) | 근거 확인 (연결 약함~보통) | 보통 | 통과 (계획) | 통과 (계획) | 통과: 분담표 있음, HL 20 + RV 30 = 50%, 중복 없음 | 4 | 3 | 판정 불가 | 58.4 |
| N1 | 아니오 | 근거 확인 (연결 강함) | 보통 | 통과 (계획) | 통과 (계획) | 통과: 분담표 있음, HL 25 + RV 25 = 50%, 중복 없음 | 4 | 4 | 판정 불가 | 66.7 |
| N2 | 아니오 | 근거 확인 (연결 강함) | 흔함 → 차별성 탈락 | 통과 (계획) | 통과 (계획) | 통과: 분담표 있음, HL 25 + RV 25 = 50%, 중복 없음 | 3 | 4 | 판정 불가 | 58.4 |

계산: 4/5×41.7 = 33.36, 3/5×41.7 = 25.02, 2/5×41.7 = 16.68. S0 33.36+16.68 = 50.04, S1·S2·N2 58.38, N1 33.36+33.36 = 66.72.

## 4. 점수 근거 (사양서 문구 기준, 한 줄씩)

### 아이디어 (5: "해결할 문제와 사용 목적이 명확하고, 장치 활용과 기대 효과가 구체적임" / 3: "활용 이유 또는 차별성이 충분히 드러나지 않음")
- S0 = 4: 사용자(무인 경보 노드 운용자)와 기대 효과(단일 코어 대비 마스킹률·복구율)는 구체적이다. 그러나 과제(EMP)에서 일시적 비트 반전으로 가는 고리에 근거가 없고, 오류가 실제 교란이 아니라 인위 주입이다. 그래서 "문제 명확" 쪽에서 1점을 뺐다.
- S1 = 3: 사용자와 시점은 분명하다. 그런데 HuskyLens의 역할(태그로 환자 ID 등록)은 등급을 이미 스위치로 넣는 구조에서 스위치나 버튼 ID 입력으로 바로 대체된다. 그래서 "활용 이유가 충분히 드러나지 않음"에 해당한다. 과제가 요구한 메시 네트워크와도 방향이 다르다.
- S2 = 4: "경보 없음과 센서 불능을 구별"이라는 문제와 혼동 행렬이라는 기대 효과가 구체적이다. 색 인식이 조도에 민감한 성질을 신호로 쓰므로 HuskyLens가 꼭 필요한 이유도 있다. 근거 과제가 연구 네트워크 공모라 문제의 출처가 느슨해서 1점을 뺐다.
- N1 = 4: 권고 문장과 기능이 직접 맞물리고, 사용 시점(마감 계수)과 기대 효과(숨긴 물품의 마감 전 검출률)가 분명하다. 다만 실제 기구가 아닌 대용품 3종 분류라서 장치 활용의 현실 대응이 약하고, 영상 계수 선행과의 차이는 "원장 대조" 하나다.
- N2 = 3: 문제와 사용 목적은 법령 수준으로 분명하다. 그러나 장치 동작이 공식 예제(얼굴 인식 출입 통제)와 같아서 "차별성이 충분히 드러나지 않음"에 해당한다 (차별성 탈락).

### 구현성 (5: "제안한 전체 동작이 실제 구현되어 있고, 구성 요소의 역할과 동작 근거를 충분히 확인할 수 있음" / 3: "주요 동작은 확인되지만 일부 구현 또는 근거에 보완이 필요함")
안 단계라서, 2명이 12/10까지 (a) 최소 동작을 실제로 보여 줄 가능성으로 판정했다.
- S0 = 2: 할 일이 많다. PicoRV32 3개, 보터, 상태 레지스터 보팅, 소수 코어 리셋·재합류, M4K 이중 포트 주입기다. 코어 3개의 EP2C35 LE 사용량은 측정 필요이고 시뮬레이터도 없다(CLAUDE.md). 그런데 일정에는 재동기(6일차)와 주입기(7일차)가 각각 하루뿐이다. 재합류 시점에 코어 간 사이클 정렬이 어긋나는 문제를 다루는 내용이 없다. DMR 축소안으로 가면 핵심 수치(마스킹률)가 바뀐다. 3점의 "주요 동작 확인"에 못 미칠 위험이 있어 2점이다.
- S1 = 4: 코어 1개에 펌웨어 로직(4행 테이블, 타이머, 정렬)만 있어 가볍다. AprilTag 패밀리는 미확인이지만 색 카드 축소안이 있고, 축소안으로 가도 동작은 성립한다.
- S2 = 3: 동작이 측정 필요 사실에 많이 기댄다. 실습실 조명에서 색 인식이 안정적인지, 같은 색 여러 블록이 반환되는지, 서로 다른 4색을 학습할 수 있는지다. 4가지 사건을 가르는 규칙(특히 "이동"은 좌표가 안정적이어야 함)을 조정할 시간이 8~9일차 이틀뿐이다. 주요 동작은 가능하나 보완이 필요한 수준이다.
- N1 = 4: 코어 1개에 단순한 원장 로직이다. 대용품 3종 분류 정확도는 측정 필요지만, 버튼 1회 = 1건 규칙과 태그 축소안이 있어 시연은 성립한다 (태그로 가면 차별점이 약해진다).
- N2 = 4: 얼굴 2명 학습은 HuskyLens의 대표 기능이고, 펌웨어와 AND 래치도 작다. 두 얼굴이 서로 오인되는지는 측정 필요이며, 축소안이 있다.

### 표현방법
- 다섯 안 모두 판정 불가: 안 단계라 "목표, 구조, 동작 결과와 근거"를 전달하는 발표 자료나 결과물이 없다.

## 5. 문제 영역 비교 (갈래 선정 참고용, 선정하지 않음)
- S0: 처리기 내부 고장에 대한 회복탄력성 (방산, 무인 경보). 고장 위치는 연산부다.
- S1: 의료 지휘통제와 일정 관리 (방산, 전방 의료). 다른 넷과 영역이 다르다.
- S2: 센서 입력 열화에 대한 신뢰 판정 (방산, 감시). S0와 같은 "회복탄력성/무인 감시" 계열이지만 고장 위치가 센서 입력이라 S0와는 다르다. 둘을 함께 고르면 응용 무대(무인 경계)가 겹친다.
- N1: 환자안전 (수술 계수 절차). 비방산이다.
- N2: 산업안전 (LOTO 절차). 비방산이다. 영역은 N1과 다르지만 RISC-V 판단 구조(사건별 원장 + 조건부 단계 차단)가 N1과 거의 같다. S1의 환자 테이블도 같은 계열이다.

## 6. 다음 반론 모드에서 먼저 볼 끊긴 고리 (참고)
- S0: 과제(EMP) → 기술적 한계(일시적 비트 반전) 고리, 그리고 재합류 시 사이클 정렬.
- S1: 과제(재밍 내성 메시 네트워크)와 해법(송신 없음)이 반대 방향인 문제, HuskyLens의 대체 가능성.
- S2: 근거 과제가 센서 열화 문제 진술이 아닌 점.

## 완료 기준 체크리스트 (채점 모드)
- [✓] 필수 조건 3가지를 통과/실패로 판정했다. (3절 표, 계획 기준이라고 밝힘)
- [✓] 기여도 판정에 기능 분담표 유무와 중복 여부를 확인했다. (3절 표 기여도 열)
- [✓] 각 점수에 사양서 0/3/5 문구에 맞춘 근거가 있다. (4절)
- [✓] 근거 없는 항목은 "판정 불가"로 두었다. (표현방법 5개)
- [✓] 방산 여부를 점수에 넣지 않았다. (표시 열만, 환산식에 없음)
- [✓] 안마다 근거 과제 URL 확인 결과와 선행 사례 빈도를 표에 넣었다. (1·2·3절)

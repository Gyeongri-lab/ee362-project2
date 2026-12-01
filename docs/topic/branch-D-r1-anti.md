# 갈래 D 1라운드 반 (critic, 반론 모드)

- 작성: critic, 2026-11-30
- 대상: docs/topic/seeds.md 정 S2 "색 기준점 배열로 침입 통과와 센서 열화(가림·이동·눈부심)를 구별하는 감시 카메라 자기진단"과 공통 절(장치 사실, RISC-V 확보 경로, G1~G5, 공통 부품). 참고: docs/topic/seeds-score.md S2 (아이디어 4, 구현성 3, 선행 "보통", 근거 연결 "약함~보통").
- 방산 여부: 예 (감시 센서 신뢰·회복탄력성). 무기 유도·재밍·추적/조준 기능 없음. 범위 안.
- 근거 과제 재확인: https://www.canada.ca/en/department-national-defence/programs/defence-ideas/element/innovation-networks/challenge/autonomous-systems-defence-security-trust-barriers-adoption.html 열람 확인 (2026-11-30). 페이지 성격은 "Innovation Networks", "Up to $1.5M", 3개 이상 기관 5명 이상의 연구진 "Micro-nets"를 꾸리는 연구 네트워크 공모다. 예시 연구 영역에 "Robustness and reliability of autonomous systems in degraded environments"가 있다. 센서·카메라·인식·탬퍼는 본문에 언급이 없다. surveillance는 배경 설명에서 민간과 함께 쓰는 응용 예로 한 번 나온다.

---

### 반론 D-r1-1: 사슬의 "기술적 한계" 고리가 사실과 다르다. 상용 감시 카메라는 이미 가림·방향 이동·흐림·저조도를 따로 알리고, "장면 안의 고정 구조를 기준으로 삼는" 방식도 상용 기능이다

- 공격하는 전제: seeds.md 기술적 한계 "인식 결과만 내는 카메라는 열화 상태를 따로 알리지 않는다", 문제 한 문장 "'아무것도 안 보임'과 '아무도 안 옴'이 같은 출력이 된다", 차별점 "장면 안의 고정 기준점으로 카메라가 자기 건강을 확인하는 출처는 이번 검색에서 찾지 못함".
- 근거:
  - Axis Image Health Analytics 사용 설명서는 감지 상태를 "Blocked image", "Redirected image", "Blurred image", "Underexposed image" 네 가지로 적는다. 출처: https://help.axis.com/axis-image-health-analytics (열람 확인). S2의 사건 분류(부분 가림, 이동, 불능/조도 이상)와 이름과 범위가 거의 같다. 즉 "경보 없음"과 "센서 불능"을 구별하는 출력은 상용 카메라에 이미 있다.
  - Bosch 카메라 펌웨어(FW 6.30) 탬퍼 감지 항목은 "Scene too dark / bright", "Global change", "Reference image check" 세 가지다. Reference image check는 "The evaluation can and should be restricted to significant and stable edges"이고 "For independence to illumination changes, only the edges in both images are evaluated"다. 출처: https://knowledge.keenfinity-group.com/video-systems/article/how-to-configure-bosch-camera-tamper-detection (열람 확인). 설치자가 장면 안의 안정된 구조만 골라 기준으로 삼는 방식이다. S2의 "장면 안 고정 기준점"과의 차이는 기준이 건물 모서리 같은 자연 구조냐, 붙인 색종이냐뿐이다.
  - 같은 계열 학술 연구: 저전력 스마트 카메라에서 장면을 영역으로 나눠 영역별 지표를 감시해 흐림·이동을 찾는 방법 (Gaibotti 외 2015, https://boracchi.faculty.polimi.it/docs/2015_06_TamperingDetection_EANN.pdf , 검색 요약 기준, 본문 미열람). seeds.md가 든 "프레임 저장 메모리와 연산이 든다"는 한계도 영역 지표 방식이 이미 다룬 문제다 (검색 요약 기준).
  - 근거 과제 쪽: IDEaS 페이지는 연구 네트워크 공모이고 센서 열화를 문제로 진술하지 않는다 (위 열람 결과). 과제 문장에서 "카메라가 자기 열화를 알리지 못한다"로 가는 고리는 과제가 아니라 안이 만든 것이다. 그리고 그 고리 자체가 위 상용 기능으로 반박된다.
  - 침입 판정 쪽: "이웃 기준점이 순서대로 가려지면 통과(방향 포함)"는 빔 차단식 경계 센서의 순차 차단 원리와 같다. 카메라 분석의 가상 선 넘기(line crossing)도 상용 기능이다 (Bosch 같은 문서의 Intelligent Video Analytics 언급 수준, 선 넘기 기능 원문은 이번에 열지 않음 → 미확인).
- 선행 사례: 흔함 (카메라 자기진단 출력 기준: Axis, Bosch 상용 기능과 특허 다수 https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8073261 , https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/9230166 , 특허는 검색 결과 목록 기준). 인공 색 마커를 기준으로 쓰는 탬퍼 감지는 이번 검색에서도 찾지 못함 (미확인). 따라서 남는 차별점은 "자연 구조 대신 색종이를 붙인다"와 "같은 마커로 통과도 본다" 두 가지다.
- 이 반론이 맞다면 안이 어떻게 무너지나: 문제 한 문장("구별되지 않는다")이 거짓이 되어 사양서 아이디어 5점 문구의 "해결할 문제가 명확"에 답할 수 없다. 남는 차별점 중 "색종이 기준점"은 설치물이 추가로 필요하고 조명에 더 약하므로(반론 D-r1-2 참고) 상용 방식보다 나은 점으로 주장하기 어렵다. 동료평가에서 "CCTV에 이미 있는 탬퍼 경보"라는 지적이 나오면 사양서 3점 문구 "활용 이유 또는 차별성이 충분히 드러나지 않음"에 해당한다. 공통 규칙의 "선행 흔함 → 차별성 탈락"에 걸린다. 합에서 살리려면 상용 기능이 못 하는 것(예: Axis가 스스로 적은 한계 "can't determine whether camera movement is intentional or accidental", 트럭이 앞에 서면 blocked로 뜨는 문제)을 겨누고 그 차이를 수치로 보여야 한다.
- 치명도: 치명적 (핵심 붕괴). 문제 진술과 차별점이 함께 무너진다.

---

### 반론 D-r1-2: 4가지 사건이 "기준점 보임/안 보임" 패턴만으로는 서로 구별되지 않고, 유일한 정상 동작 축소안(디바운스)이 통과 신호를 지운다. 혼동 행렬은 각본이 규칙에 맞춰져 있어 효과를 증명하지 못한다

- 공격하는 전제: seeds.md 회로/구조 "통과 = 이웃 기준점이 순서대로 잠깐 가려졌다 돌아옴, 부분 가림 = 하나가 T초 이상 가려짐, 이동 = 모두 같은 벡터로 밀림, 불능 = 모두 동시에 사라짐"과, 수치 "사건 종류별 N회 시험의 혼동 행렬".
- 근거:
  - 관측이 같은 사건쌍:
    1. 침입자가 기준점 앞에 멈춰 서면 "하나가 T초 이상 가려짐" = 부분 가림(열화)으로 판정된다. 안이 막겠다던 "아무도 안 옴으로 오인"이 반대 방향(침입을 센서 열화로 오인)으로 다시 생긴다.
    2. 사람이 카메라 가까이 서면 기준점 전부가 동시에 사라진다 = 불능으로 판정된다. 렌즈 덮기와 같은 관측이다. Axis도 같은 한계를 적었다: "trucks or buses that happen to stop in front of the camera can obstruct the view" → blocked 이벤트, 급격한 소등은 "both due to an underexposed and a blocked image" (https://help.axis.com/axis-image-health-analytics , 열람 확인). 영상 전체를 보는 상용 방식도 못 가르는 쌍을, 정보가 더 적은 기준점 4개의 보임 비트로 가른다는 근거가 안에 없다.
    3. 조도 변화와 불능: HuskyLens 위키는 "Color recognition is greatly affected by ambient light", "Sometimes HuskyLens may misidentify similar colors"라고 적는다 (https://wiki.dfrobot.com/sen0305/docs/22645 , 열람 확인). 안은 이 성질을 "열화 감지 신호로 쓴다"고 하지만, 그러면 실내 조명 변화와 렌즈 가림이 같은 "전부 사라짐"이 된다. 같은 색 옷을 입은 사람이 지나가면 기준점 블록이 늘거나 합쳐질 수 있다 (측정 필요).
  - 디바운스와 통과 판정의 충돌 (계산):
    - 샘플 주기 상한: 프로토콜상 요청 0x21 프레임 6바이트, 응답은 INFO(0x29) 1개 + 블록(0x2A) N개이고 각 16바이트다 (헤더 2 + 주소 1 + 길이 1 + 명령 1 + 데이터 10 + 체크섬 1, https://github.com/HuskyLens/HUSKYLENSArduino/blob/master/HUSKYLENS%20Protocol.md 열람 확인). 시리얼은 "9600 (bps) 8N1"이고 문서에 보율 변경 명령은 없다. 기준점 4개면 (6 + 16×5) 바이트 × 10비트 / 9600 = 860/9600 ≈ 89.6 ms, 즉 UART만으로 초당 약 11회가 상한이다. HuskyLens 자체 처리 프레임률은 미확인이라 실제는 이보다 낮을 수 있다.
    - 통과 시 한 기준점이 가려지는 시간 = (몸 폭 + 기준점 폭) / 걷는 속도. 몸 폭 0.3 m, 기준점 0.05 m, 속도 1.4 m/s로 가정하면(세 값 모두 근거 미확인 가정) 약 0.25 s, 샘플 약 2~3회다.
    - seeds.md (b)의 조명 깜빡임 대책은 "보임 판정을 연속 프레임 수 기준으로 디바운스"다. 디바운스를 3프레임 이상으로 잡으면 통과 신호가 지워지고, 2프레임 이하면 조명 깜빡임이 통과로 오인될 수 있다. 어느 쪽이 맞는지는 측정 필요지만, 안에 이 충돌을 다루는 내용이 없다.
  - 다중 블록 반환: 같은 색 블록 여러 개 동시 인식은 펌웨어 "V0.5.1 and above"에서만 되고 그 아래는 "only one block can be recognized at a time" (위 위키, 열람 확인). 팀 HuskyLens의 펌웨어 버전은 미확인이다. 축소안(기준점마다 다른 색)은 위키 경고 "similar colors" 오인에 더 노출되고, 학습 가능한 색 개수는 위키에 없다 (미확인).
  - 혼동 행렬의 의미: (a) 3번은 "사건마다 정해진 횟수를 반복"이고 각본 사건(통과, 손으로 하나 가림, 카메라 밀기, 렌즈 덮기)은 위 4개 규칙의 정의와 1대1로 맞춰져 있다. 위 1~3번 혼동쌍(멈춘 침입자, 근접 인물, 조명 변화)은 각본에 없다. 따라서 높은 대각 성분은 규칙이 각본을 재현한다는 뜻일 뿐, "경보 없음과 센서 불능을 구별한다"는 기대 효과를 보이지 못한다. seeds-score.md가 아이디어 4점 근거로 든 "혼동 행렬이라는 기대 효과가 구체적"이 이 각본 구성에 기대고 있다.
  - 제목과 (a)의 불일치: 제목의 "눈부심"은 (a)에서 빠졌다 (seeds.md "손전등 눈부심 사건 ... (a)에 넣지 않는다").
- 선행 사례: 해당 없음 (이 반론은 사슬의 "회로 → 수치" 고리를 겨눈다). 같은 혼동쌍이 상용 제품의 공개 한계로 적혀 있다는 점만 위 Axis 출처로 확인됨.
- 이 반론이 맞다면 안이 어떻게 무너지나: 분류 4종 중 "통과"와 "부분 가림", "불능"과 "근접 인물/조명 변화"가 갈리지 않으면 신뢰 등급 출력이 틀리는 경우가 바로 안이 풀겠다던 경우(침입을 센서 문제로 처리)가 된다. 디바운스를 넣으면 통과가 사라지고 빼면 조명이 통과로 뜨므로, 8~9일차 이틀의 규칙 조정(seeds.md 일정)으로 끝날 문제인지 근거가 없다. 구현성에서는 "주요 동작"인 4종 분류가 실습실 조명에서 성립하는지가 측정 필요 사실 3개(조명 안정성, 다중 블록 펌웨어 버전, 디바운스 창)에 동시에 걸린다. 합에서 살리려면 (1) 혼동쌍을 각본에 넣고, (2) 보임 비트 외의 정보(블록 폭·높이 변화, 가려지는 순서와 지속시간의 조합 등)로 그 쌍을 가르는 규칙을 제시하고, (3) 1일차에 HuskyLens 펌웨어 버전과 정상 상태 깜빡임 빈도를 측정해야 한다.
- 치명도: 중대 (구조 변경 필요). 4종 분류 규칙과 측정 각본을 다시 짜야 한다.

---

## 공통 위험 (반론 번호에서 제외, 모든 갈래 공통)
- PicoRV32의 Quartus 13.0sp1 / EP2C35 합성·동작 (seeds.md G1, 미확인).
- RISC-V GCC 설치 (G2, 미확인).
- HuskyLens UART 신호 전압과 DE2 헤더 I/O 전압 정합, VCC33 전류 여유 (G3, 미확인). 레벨 변환 부품 재고 미확인 (seeds.md 부품 표).
- PC 로그 경로 (G4). USB-RS232/CP2102 재고 미확인.
- 시뮬레이터 부재 (CLAUDE.md: iverilog, Verilator, ModelSim 없음). 검증이 보드 실측에만 기대게 된다.
- 남은 일수 10일 중 1~3일차가 공통 기반에 들어감.

## 완료 기준 체크리스트 (반론 모드)
- [✓] 반론이 2개 이하이고 각각 가장 약한 전제를 겨눈다. (D-r1-1 과제 → 기술적 한계 고리와 차별점, D-r1-2 회로 → 수치 고리와 분류 식별성)
- [✓] 반론마다 근거(출처/사양서 문구/계산)가 있다. (D-r1-2의 몸 폭·속도는 근거 미확인 가정으로 표시)
- [✓] 선행 사례를 검색해 흔함/보통/드묾/미확인과 출처를 적었다. (D-r1-1 흔함, 인공 색 마커 방식은 미확인. D-r1-2는 선행 대상 아님으로 표시)
- [✓] "맞다면 어떻게 무너지나"와 치명도를 적었다.
- [✓] 칭찬이나 막연한 동의가 없다.

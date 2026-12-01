# 갈래 C 1라운드 반 (critic, 반론 모드)

- 작성: critic, 2026-11-30
- 대상: docs/topic/seeds.md 정 N1 "수술 계수 단계별 원장 대조기" (HuskyLens 물체 분류 + RISC-V 원장 대조·마감 차단). 참고: docs/topic/seeds-score.md N1 (아이디어 4, 구현성 4, 선행 "보통").
- 방산 여부: 아니오 (범위 밖 기능 없음. 무기 유도·재밍·추적 없음).
- 근거 과제 재확인: https://psnet.ahrq.gov/issue/preventing-unintended-retained-foreign-objects 열람 확인. "nearly 800 cases being reported to The Joint Commission between 2005 and 2012", 권고는 수기 계수 신뢰성 향상과 "bar coding of surgical sponges" 같은 기술 검토. 과제 문장 자체는 확인됨.

---

### 반론 C-r1-1: 유일한 차별점인 "계수 원장 대조"는 상용 바코드 계수 시스템과 공개 튜토리얼이 이미 하는 기능이고, N1은 그것을 식별력이 더 낮은 센서로 다시 만든 것이다

- 공격하는 전제: seeds.md 차별점 "이 안은 한 장의 사진 계수가 아니라 '계수 단계와 투입/반환 사건의 원장'을 대조하는 것이 핵심"이며 "계수 원장 대조형 저가 장치는 이번 검색에서 찾지 못함".
- 근거:
  - Stryker SurgiCount (바코드 스펀지 계수): 업계 기사에 따르면 스펀지마다 고유 바코드가 있고, "digital ledger"가 "real-time reconciliations throughout the operative case"를 하며, 중간에 빼거나 더한 스펀지를 반영해 갱신하고, "prohibits duplicate counts of the same sponge", 끝에 "final reconciliation"을 클라우드 기록으로 남긴다. 출처: https://www.hospimedica.com/surgical-techniques/articles/294771061/tablet-system-keeps-tally-of-surgical-sponges.html (열람 확인). 제조사 페이지 https://www.stryker.com/us/en/surgical-technologies/products/surgicount-safety-sponge-system/surgicount-index/surgicount-safety-sponge-system/surgicount-tablet.html 는 "Count, track, and locate surgical sponges" 문구만 확인됨 (열람 확인).
  - 같은 시스템의 무작위 비교 연구(Greenberg 등, Brigham and Women's Hospital): 바코드 시스템이 기존 계수보다 불일치를 더 많이 잡았다는 요약(잘못 센 스펀지 11 대 1, P = 0.007). 출처: https://www.stryker.com/content/dam/stryker/surgical-technologies/resources/Greenberg1_Apr2008_BarCoding-sponges-to-improve-safety-1.pdf (PDF 텍스트 추출 실패. 수치는 검색 요약 기준이라 미확인).
  - Roboflow 공개 튜토리얼(2026-04-06): 시작 기준 계수를 저장하고 마감 계수를 "automatically compared with the saved baseline", 종류별로 OK/MISSING/EXTRA를 매기고 불일치 시 ALERT와 "exactly which instrument is mismatched and by how many"를 낸다. 출처: https://roboflow.com/blog/surgical-instrument-counting (열람 확인). N1의 (a) 3번 "빠진 종류 번호 표시"와 같은 출력이다.
  - 원장 기능 대조표 (위 출처 기준):

    | N1 RISC-V 기능 | SurgiCount | Roboflow 튜토리얼 |
    |---|---|---|
    | 단계별 원장(초기 → 추가 → 마감) | 있음 (중간 추가·제거 갱신, final reconciliation) | 시작·마감 2단계 |
    | 이중 계수 방지 | 있음 (같은 스펀지 중복 금지, 고유 ID 기준) | 해당 없음 |
    | 종류별 차이와 빠진 종류 표시 | 미확인 (기사에 누락 경보 서술 없음) | 있음 |
    | 마감 차단 | 미확인 | ALERT 상태 (차단은 아님) |

  - 식별력 비교: HuskyLens 물체 분류는 프레임 전체의 분류 ID(종류)만 준다 (seeds.md "프레임 전체의 분류 ID만 쓴다"). 그래서 N1의 "이중 계수 방지"는 같은 물품이 두 번 보였는지를 막지 못하고, 같은 프레임이 두 번 트리거되는 것만 막는다 (seeds.md 규칙 "분류 ID가 일정 프레임 안정돼야 1건으로 확정"). 바코드는 개체 단위이고 HuskyLens는 종류 단위다. N1은 SurgiCount보다 원장 기능이 약하다.
  - 더 쉬운 대안: 종류 버튼 3개(DE2 스위치)로 같은 원장을 만들 수 있다. 사람이 물품을 한 개씩 카메라 앞에 보이고 투입/반환 버튼을 이미 누르는 구조라서, 종류 버튼 하나를 더 누르는 것과 정보량이 같다. seeds-score.md가 S1에 적은 감점 사유("스위치나 버튼 ID 입력으로 바로 대체된다")가 N1에도 그대로 걸린다.
- 선행 사례: 흔함 (원장 대조 기능 기준). 근거: 수기 계수 절차 자체가 단계별 대조이고(PSNet "traditional manual count"), 상용 제품(SurgiCount)과 공개 튜토리얼(Roboflow)이 같은 출력을 낸다. "HuskyLens급 저가 분류 센서로 만든 원장 장치"는 이번 검색에서 찾지 못함 (미확인). 다만 이 남는 차별점은 "더 싸고 더 부정확한 센서"라서 아이디어 점수에 쓸 근거가 못 된다.
- 이 반론이 맞다면 안이 어떻게 무너지나: seeds.md가 내세운 차별점 하나가 사라지므로 공통 규칙의 "선행 사례 흔함 → 차별성 탈락"에 걸린다. 남는 주장은 "SurgiCount를 HuskyLens와 RISC-V로 다시 만들었다"인데, 이 경우 HuskyLens의 역할이 버튼으로 대체돼 사양서 아이디어 3점 문구 "활용 이유 또는 차별성이 충분히 드러나지 않음"에 해당한다. seeds-score.md의 아이디어 4점 근거("영상 계수 선행과의 차이는 '원장 대조' 하나")가 바로 이 하나에 기대고 있다.
- 치명도: 치명적 (핵심 붕괴). 합에서 구조를 바꾸려면 HuskyLens가 바코드·버튼으로 대체되지 않는 정보(예: 사람이 보여 주지 않은 물품을 카메라가 직접 보는 구조)를 내야 한다.

---

### 반론 C-r1-2: 문제-해법 사슬의 "기술적 한계 → 회로" 고리가 끊겼다. 실제 사고는 "계수가 맞다고 기록된" 경우에 주로 나는데, N1은 사람이 보여 주고 사람이 누른 사건만 대조하므로 그 실패를 잡지 못한다

- 공격하는 전제: seeds.md 문제 한 문장 "틀린 계수는 봉합 직전에야 드러나므로, 계수를 단계별 원장으로 자동 대조해 불일치를 그 자리에서 알려야 한다"와 기술적 한계 "수기 계수는 사람 오류에 취약하다".
- 근거:
  - Cima 등 (Mayo Clinic, J Am Coll Surg 2008) 요약: "the majority of RFOs occurred in patients with reportedly correct counts" (영상 촬영을 한 경우에도). 출처: https://psnet.ahrq.gov/issue/incidence-and-characteristics-potential-and-actual-retained-foreign-object-events-surgical (열람 확인). 62%라는 수치는 2차 자료 검색 요약 기준이라 미확인.
  - Gawande 등 (NEJM 2003): 제조사 페이지가 "88% of retained surgical items are due to a false correct count"로 인용한다. 출처: https://stryker.com/us/en/surgical-technologies/products/surgicount-safety-sponge-system/surgicount-index/evidence/false-correct-counts.html (열람 확인. 논문 원문 PDF는 텍스트 추출 실패라 수치 자체는 미확인, 제조사 인용 수준).
  - 같은 연구의 위험 요인은 응급 수술, 예정에 없던 술식 변경, 높은 체질량이다. 출처: https://psnet.ahrq.gov/issue/risk-factors-retained-instruments-and-sponges-after-surgery (열람 확인). 즉 혼란 속에서 계수에 안 잡힌 물품이 문제다.
  - N1 구조와 대조:
    1. N1은 물품이 카메라 앞에 "보여지고" 투입 버튼이 "눌린" 사건만 원장에 넣는다 (seeds.md 회로/구조). 계수에 안 잡히고 수술 부위에 들어간 물품, 반환이 아닌데 반환 버튼을 누른 경우, 다른 물품을 두 번 보여 준 경우는 원장이 0으로 맞는다. 이것이 위 "reportedly correct count" 실패와 같은 형태다. 사람 오류를 줄이겠다는 안이 사람 입력을 그대로 진실로 받는다.
    2. "그 자리에서 알린다"는 주장과 달리 (a) 3번 시연은 "하나를 숨기면 마감 단계 진입이 거부"다. 불일치는 마감 단계에서 드러난다. 수기 계수가 봉합 직전에 드러나는 것과 시점이 같다.
    3. 수치 (b) "숨긴 물품의 마감 전 검출률"은 구조상 항상 높게 나온다. 각본이 "투입 처리한 뒤 숨김"이므로 원장 차이가 생기는 것이 정의상 보장된다. 이 수치는 원장 산술이 맞는지를 보일 뿐, 위 실패 형태(계수에 안 잡힌 물품)에 대한 효과를 보이지 않는다. 사양서 아이디어 5점 문구 "기대 효과가 구체적임"을 이 수치로 채울 수 없다.
- 선행 사례: 해당 없음 (이 반론은 선행이 아니라 사슬 고리를 겨눈다). 참고로 "계수 맞음에도 잔류" 문제를 겨냥한 기술은 계수와 무관하게 몸 안을 직접 찾는 방식(RF 태그 검출, 엑스선)으로 알려져 있으나 이번 세션에 원문을 열지 않았다 (미확인).
- 이 반론이 맞다면 안이 어떻게 무너지나: 과제 → 기술적 한계 → 회로 → 수치 사슬에서 회로가 과제의 실제 실패 형태를 겨누지 않으므로, 발표에서 "이 장치가 잔류 사고를 줄인다"는 기대 효과를 주장할 근거가 없다. 수치 (b)는 자명한 결과가 되어 동료평가에서 "각본이라 당연히 잡힌다"는 지적에 답할 수 없다. 사슬을 살리려면 원장의 입력이 사람 선언이 아니어야 한다 (예: 카메라가 트레이·폐기통을 직접 세어 사람 선언과 교차 대조). 이것은 문제 설정과 HuskyLens 역할을 바꾸는 구조 변경이다.
- 치명도: 중대 (구조 변경 필요). C-r1-1과 같은 처방(사람이 보여 주지 않은 것을 카메라가 보는 구조)으로 함께 풀릴 수 있으나, 그 경우 HuskyLens v1이 여러 물품을 한 프레임에서 셀 수 있는지가 새 의존 사실이 된다 (물체 분류는 프레임 전체 ID만 내므로 불가, 물체 인식·색 인식의 다중 블록 반환 수는 측정 필요).

---

## 공통 위험 (반론 번호에서 제외, 모든 갈래 공통)
- PicoRV32의 Quartus 13.0sp1 / EP2C35 합성·동작 (seeds.md G1, 미확인).
- RISC-V GCC 설치 (G2, 미확인).
- 시뮬레이터 부재 (CLAUDE.md: iverilog, Verilator, ModelSim 없음). 검증이 보드 실측에만 기대게 된다.
- HuskyLens UART 신호 전압과 DE2 헤더 I/O 전압 정합, VCC33 전류 여유 (G3, 미확인). 레벨 변환 부품 재고 미확인 (seeds.md 부품 표).
- PC 로그 경로 (G4). USB-RS232/CP2102 재고 미확인.
- 남은 일수 10일, 1~3일차가 공통 기반에 들어감.

## 완료 기준 체크리스트 (반론 모드)
- [✓] 반론이 2개 이하이고 각각 가장 약한 전제를 겨눈다. (C-r1-1 차별점 전제, C-r1-2 사슬의 기술적 한계 → 회로 고리)
- [✓] 반론마다 근거(출처/사양서 문구/계산)가 있다.
- [✓] 선행 사례를 검색해 흔함/보통/드묾/미확인과 출처를 적었다. (C-r1-1 흔함, C-r1-2는 선행 대상 아님으로 표시하고 관련 기술은 미확인)
- [✓] "맞다면 어떻게 무너지나"와 치명도를 적었다.
- [✓] 칭찬이나 막연한 동의가 없다.

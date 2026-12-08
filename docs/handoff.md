# 인계 문서 (2026-12-07)

새 세션은 이 파일, `CLAUDE.md`, `docs/spec.md`, `docs/status.md` 순서로 읽으면 이어서 일할 수 있다. 발표는 2026-12-10.

## 지금 상태 한눈에
- 코드: `tracker/`. 최신 커밋 `6802c35` (main, push 완료). 시뮬레이션 6개 모두 통과, 경보 판단 테스트 297라운드.
- 보드 시험: 아직 아무도 안 했다. 보드는 팀원에게 있다.
- 팀원에게 보낼 파일: `tmp/share/ee362-project2_6802c35_보드테스트.zip` (안내서와 sof 3개 포함). zip 하나만 보내면 된다. `tmp/`는 git에 안 올라간다.
- 발표 자료: claude.ai 아티팩트 https://claude.ai/artifact/1VuzusLQMg1xuuJ7ZXtLeJ (16장, 비공개. 12-07 실험 장 개념도·firmware 장·결과 막대 추가, 12-09 7장 프로젝트 정의 추가·TMR·출처 문구 정정·LE 7,681(fe6b797), 버전 1796747875-fbaa. 표지는 위 밝게·아래 남색 띠, 2장 원문 캡처, 장 번호·쪽 번호, 각 장 노트 첫 줄에 평가 문구). 원본 파일은 `docs/presentation/deck/`에 복사해 두었다.

## 이번 대화에서 한 일
1. 판단 끔(SW3=1) 동안 판단 상태를 매 라운드 지우도록 펌웨어 수정 (`tracker/firmware/main.S`, `main.c`). 전에는 꺼진 동안에도 뒤에서 확인이 쌓여 켬/끔 비교가 섞였다.
2. CONFIRM_FRAMES 1·3·5 빌드 세 개. 모두 시뮬레이션 통과, 7,686 LE (23%), 최소 slack 0.215 ns.
   - sof SHA256 앞자리: confirm1 `c75d03d2`, confirm3(기본) `919fdb0b`, confirm5 `4557d9a8`
3. 팀원 안내서 `tmp/share/00_먼저읽기_보드테스트.md`에 7단계(영상 비교 실험) 추가. 영상:
   - 드론과 새: https://youtube.com/shorts/_ngMjVZfdOc ("Dji Drone Vs Birds Funny")
   - 새만: https://youtu.be/CrLCKOobl1M, https://youtu.be/wZVbPe5HVvg
4. 코드·기획 전체 리뷰 (리뷰 에이전트). 코드에 시연을 막는 결함 없음. 지적 사항은 아래 "남은 결정"에.
5. 발표 자료 14장 제작. 평가표 문구에 맞춰 구성하고, Design 플러그인 비평을 반영했다. 화면 넘침 없음(가장 꽉 찬 judge 805px / 허용 920px).

## 발표 자료 구조 (평가표 대응)
| 평가 항목 | 장 |
|---|---|
| 아이디어 (문제·목적, 장치 활용 이유, 기대 효과, 차별성) | 2 problem, 3 gap, 4 purpose, 5 devices, 6 diff |
| 구현성 (실제 구현, 역할과 근거) | 7 system, 8 judge, 9 contrib(필수 조건), 12 demo |
| 표현방법 (동료평가) | 모든 장 제목을 주장 한 문장으로, 하단에 근거 한 줄. 14 close가 세 항목에 한 줄씩 답 |

디자인 규칙: 배경 #FAFAF7, 글자 남색 #14213D, 강조 주황 #C2410C는 장마다 한 곳과 빈칸 `[__]`에만. 글꼴 Noto Sans KR. 본문 32px, 표 30px, 최소 24px.

아티팩트 수정 주의: Slides는 grid-auto-*, white-space:pre, object-position, <pre>를 버린다(artifact-type/reference/format.md). 브라우저 미리보기로는 안 잡히니 이 목록을 먼저 확인한다.

아티팩트 수정 방법: `docs/presentation/deck/`의 파일을 고친 뒤 claude-artifacts `publish_files`로 slug `04097cae-04dd-486f-8b59-34bf9d92f3f7`에 patch로 올린다(base_version은 `get_artifact`로 확인).

## 채워야 할 칸 (발표 자료의 주황 `[__]`)
- 팀원 이름 (1장)
- 오경보 감소율, 지연 ms (4장, 11장, 14장): 보드 측정 후
- 기여도 비중 (9장): 팀이 정한다. 사양서 예시는 센서 획득 25% HuskyLens + 판단 20% RISC-V. 우리는 추적 지령 계산도 RISC-V 몫
- 로그 파일명, 영상 (9장, 11장, 12장)
- 보드 확인 결과 (14장)

## 남은 결정과 할 일 (우선순위 순)
1. 카메라 go/no-go: HuskyLens가 모니터 영상 속 드론·새를 인식하는지 먼저 확인. 안 되면 실물 물체로 실험을 바꾼다.
2. 보드 bring-up: 카메라 TX 전압(3.3 V 확인 전 연결 금지), 링크, 경보 LED. 팀원 안내서 1~6단계.
3. 카메라 모드 결정 (Object Tracking=1 / Recognition=2). Recognition을 고르면 리뷰가 지적한 두 가지를 고쳐야 한다(재빌드 필요):
   - 판단 끔 기준선이 카메라가 이미 "새"로 분류한 프레임에도 경보 2를 낸다 → `andi t1, t3, 17`을 `andi t1, t3, 1`로 (`main.S`, `main.c`, `tb_alert.v`, `spec.md` 함께)
   - 새 ID 한 프레임이 확인된 드론 추적을 통째로 지운다 → 확인된 상태면 놓침 경로로 보내기
4. 실험 지표 표기: 지연은 "(CONFIRM−1) × 실측 라운드 주기"로 쓴다(실측 지연이라고 하지 않음). 기준선은 "모든 탐지=경보"와 "드론 ID만 경보" 둘 다 같은 로그로 계산.
5. 대안 제안(리뷰): sof 3개를 바꿔 올리는 대신, 로그 한 번으로 CONFIRM 1/3/5와 판단 끔을 PC에서 재현. 단 날갯짓·접근은 로그에 크기가 없어 재현 불가.
6. TMR 슬라이드 문구: 고장 주입은 팬 지령 비트 하나만 뒤집는다. "TMR이 경보를 보호한다"고 말하지 않는다.

## 출처 확인 상태 (발표 2장)
- 원문 확인: NATO C-UAS Data Challenge 2026 (2026-12-21, nato.int 행사 페이지), NATO DIANA 2026 과제 10개 (nato.int 뉴스 2025-12-10), DIU C-UAS Low-Cost Sensing Challenge (diu.mil)
- 미확인: DIANA "자율·무인체계" 과제 안의 대드론 문구(과제 PDF가 안 열림), NATO ACT 16·17차 광섬유 드론 챌린지(ACT 사이트 봇 차단, 언론 보도 기준). 발표 전에 사람이 브라우저로 열어 확인.
- 유엔(UN) 대드론 챌린지는 찾지 못함.
- 2장 캡처 원문(2026-12-07, 파일 `docs/presentation/deck/assets/`): C-UAS https://www.nato.int/en/work-with-us/business-and-project-opportunities/events/2026/12/nato-c-uas-data-challenge-2026 · DIANA https://www.nato.int/en/news-and-events/articles/news/2025/12/10/nato-defence-innovation-accelerator-announces-largest-ever-cohort-of-150-innovators-to-work-on-ten-defence-and-security-challenges-in-2026 · DIU https://www.diu.mil/latest/diu-presents-c-uas-low-cost-sensing-challenge

## 지켜야 할 것 (사용자 지시)
- 보고는 한국어, 근거 없는 수치는 쓰지 않고 "미확인"으로.
- 커밋과 push는 해도 됨. 검사 통과 후에만. force push, reset --hard 금지.
- tracker/ 검사: `tracker/`에서 `python scripts/run_sim.py --iverilog C:\iverilog\bin\iverilog.exe` (실제 Python: `C:\Users\simkl\AppData\Local\Programs\Python\Python312`). 전체 빌드 순서는 `tracker/README.md`.
- 유튜브 영상은 브라우저로 재생하지 않는다(소리 문제).
- 팀원 zip 안의 `.tools` 실행 파일은 실행하지 않는다.
- 무기 유도·전파 재밍은 다루지 않는다.

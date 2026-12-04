# 디지털집적회로실험 팀 프로젝트

에이전트 팀이 공통으로 읽는 프로젝트 정보다. TODO 항목은 직접 채워 주세요.

## 프로젝트
- 주제: 추적형 광학 드론 경보 노드 (2026-12-04 병합). 팀원의 HuskyLens v1 팬틸트 + PicoRV32 3중(TMR) 추적기(tracker/)에 여러 프레임 경보 판단을 더했다. 명세: docs/spec.md. 주 실험은 카메라 고정(SW2=0)에서 판단 켬/끔(SW3)의 오경보·놓침·지연 비교, 추적과 TMR 고장 주입은 시연. 이전 개요서: docs/topic/overview-v3.md. 차별점은 "저가 고정 기능 인식기 + FPGA 소프트코어 조건과 켜고 끈 비교 측정"으로 한정한다.
- tracker/ 검사: tracker/에서 `python scripts/run_sim.py --iverilog C:\iverilog\bin\iverilog.exe` (실제 Python은 AppData\Local\Programs\Python\Python312). tools/check.sh와 .v 편집 훅은 루트 rtl/·tb/용이라 tracker/의 `include "config.vh"`를 못 찾고 실패한다
- 주제 영역: 방산이면 좋지만 필수는 아니다.
- 팀: 2명. 발표는 2026-12-10이다. 기간이 짧으므로 실제로 돌아가는 최소 동작을 기준으로 구현성을 가장 엄격하게 본다.
- 사양서: docs/spec/project2-spec.md (EE362 Project 2 R2.1). 필수 조건과 평가 기준은 항상 이 파일을 따른다.
- 팀 메모와 아직 모르는 것: docs/project-brief.md
- 점수 비중: 아이디어와 구현성이 같은 비중(각 약 42%)이고 표현방법이 약 17%다.
- 보드: DE2 (DE2-115 아님)
- 받은 장치: HuskyLens v1 (2026-11-30 팀 확인)
- RISC-V 코어: 제공받지 못했다. 기존 IP(공개 코어 등)를 써도 된다. 사양서 "자유로운 설계 범위"에 따라 IP, 부품, 추가 프로세서, 도구 모두 제한이 없다 (2026-11-30 팀 확인). 직접 구현은 선택지일 뿐 필수가 아니다.
- 제약은 사양서의 필수 조건 3가지와 평가 기준뿐이다. 그 밖에 "허용되는지 미확인"인 회색 지대는 없다.

## 툴체인
- 개발 환경: Windows 11 (PowerShell). Docker 없음. WSL 실행 파일은 있으나 배포판 미확인. TODO: 팀이 쓸 환경 확인
- 시뮬레이터: Icarus Verilog 12.0 (C:\iverilog\bin, 2026-12-02 winget 설치)
- 구현 팀: `claude --agent impl-lead` (지휘 Fable → rtl-dev, reviewer는 Opus). 훅이 .v 수정마다 문법 검사, 종료 시 전체 검사를 강제한다 (.claude/settings.json)
- 검사: `bash tools/check.sh` (rtl/ 문법 + tb/*_tb.v 시뮬레이션, 실패 시 exit 2). 테스트벤치는 성공 시 "TEST PASSED" 출력, 실패 시 "FAIL" 출력 또는 $fatal
- 문법 검사 명령: `C:\altera\13.0sp1\quartus\bin64\quartus_map.exe chk --analyze_file=<파일.v>` (성공 시 exit 0, 문법 오류 시 exit 3. 2026-11-30 시험 확인)
- 합성: Quartus II 13.0.1 Build 232 SP1 Web Edition (C:\altera\13.0sp1). 다른 설치본 23.1std는 Programmer만, 25.1std는 드라이버만 있음
- Verilog 표준: TODO. 팀 결정 필요 (Quartus 13.0의 기본 입력 설정은 Verilog-2001로 알고 있으나 이 세션에서 확인하지 않음)

## 폴더 구조
- docs/spec/ : 사양서 원문과 원본 PDF
- docs/project-brief.md : 팀 메모
- docs/archive/ : 폐기한 이전 아이디어 (사람이 요청하기 전에는 읽지 않는다)
- docs/background/ : 방산 문제 진술과 동향 자료 (원문 미검증, 발산 단계의 문제 후보 풀로만 사용)
- docs/topic/ : 주제 탐색 결과 (dialectic-log.md 정반합 논리 전개 기록, decision-brief.md)
- 아래는 주제가 확정된 뒤 구현 단계에서 쓴다.
  - rtl/ : 구현한 Verilog
  - tb/ : 테스트벤치
  - docs/spec.md : 설계 명세
  - docs/verify/ : 검증 리포트
  - docs/debug/ : 디버깅 기록
  - docs/status.md : 진행 상황
  - tmp/ : 임시 파일

## 규칙
- 보고는 한국어로 한다.
- 근거 없는 수치, 동향, 부품 규격은 쓰지 않는다. 모르면 "미확인"이라고 쓴다.
- 핀 번호, 클럭 주파수, 외부 부품 프로토콜 값은 추측하지 않고 근거를 확인하거나 질문한다.
- 주제는 에이전트끼리 합의했다고 확정하지 않는다. 추천까지만 하고 결정은 사람이 한다.
- 방산 주제의 범위는 탐지, 식별, 경보, 감시 기록, 회복탄력성(고장·교란에도 계속 동작), 지휘통제다. 무기 유도와 전파 재밍(송신)은 다루지 않는다 (2026-11-30 갱신).
- 주제는 차별성이 강해야 한다. 공신력 있는 기관의 문제 진술(NATO ACT 혁신 챌린지, NATO DIANA, DIU 등, 원문 확인 필수)에서 출발하고, 흔한 예제 수준의 안은 쓰지 않는다 (2026-11-30 팀 결정).
- 부품: 예산은 충분하다. 국내에서 12월 10일 전에 받을 수 있는 부품만 쓴다 (해외 직구·장기 배송 부품 제외).
- git 커밋과 push는 Claude가 해도 된다 (2026-12-02 변경). 검사(tools/check.sh)를 통과한 상태로 커밋한다. force push와 reset --hard는 하지 않는다.

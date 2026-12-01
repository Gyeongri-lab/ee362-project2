#!/usr/bin/env bash
# Stop 훅: rtl/ 또는 tb/의 .v가 마지막 통과 이후 바뀌었으면 전체 검사. 실패 시 exit 2 → Claude가 멈추지 않고 고친다.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STAMP="$ROOT/tmp/check/.last_pass"
input="$(cat)"
# 이미 한 번 되돌려 보낸 뒤면 무한 반복을 막으려고 통과시킨다 (실패 내용은 사람이 보도록 stderr에 남김).
retry=0; echo "$input" | grep -q '"stop_hook_active" *: *true' && retry=1

changed="$(find "$ROOT/rtl" "$ROOT/tb" -name '*.v' ${STAMP:+-newer "$STAMP"} 2>/dev/null | head -1)"
[ -f "$STAMP" ] || changed=yes
[ -z "$changed" ] && exit 0

if bash "$ROOT/tools/check.sh" >&2; then
  touch "$STAMP"; exit 0
fi
[ $retry -eq 1 ] && { echo "검사 실패가 남은 채로 멈춤 (재시도 1회 후). tmp/check/ 로그 확인 필요" >&2; exit 0; }
exit 2

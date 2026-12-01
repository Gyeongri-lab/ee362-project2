#!/usr/bin/env bash
# PostToolUse(Edit|Write) 훅: 수정한 파일이 .v면 그 파일만 문법 검사. 실패 시 exit 2 → Claude가 오류를 보고 고친다.
# shortcut: jq 없음 → sed로 file_path 추출. 경로에 큰따옴표가 들어가면 못 읽음(그 경우 검사 생략).
f="$(sed -n 's/.*"file_path" *: *"\([^"]*\)".*/\1/p' | head -1 | sed 's#\\\\#/#g')"
case "$f" in *.v) ;; *) exit 0;; esac
exec bash "$(dirname "$0")/check.sh" "$f"

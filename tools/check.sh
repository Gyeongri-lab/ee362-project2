#!/usr/bin/env bash
# RTL 검사: 문법(quartus_map chk) + 테스트벤치(iverilog). 실패 시 exit 2 (Claude Code 훅이 Claude에게 되돌려 고치게 함).
# 사용: tools/check.sh            → rtl/ 전체 문법 + tb/*_tb.v 전부 시뮬레이션
#       tools/check.sh a.v b.v    → 지정 파일 문법만
# 테스트벤치 규칙: 성공하면 "TEST PASSED"를 출력하고 $finish. 실패는 "FAIL"을 출력하거나 $fatal.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QMAP="/c/altera/13.0sp1/quartus/bin64/quartus_map.exe"
export PATH="$PATH:/c/iverilog/bin"  # winget 설치 경로. 새 터미널 전에도 찾도록
WORK="$ROOT/tmp/check"
mkdir -p "$WORK"
fail=0

syntax() {  # $1 = .v 파일
  local f; f="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
  local log="$WORK/$(basename "$1").chk.log"
  if (cd "$WORK" && "$QMAP" chk --analyze_file="$(cygpath -w "$f")" >"$log" 2>&1); then
    echo "OK   syntax $1"
  else
    echo "FAIL syntax $1" >&2
    grep -E "^Error" "$log" | head -10 >&2
    fail=1
  fi
}

if [ $# -gt 0 ]; then
  for f in "$@"; do case "$f" in *.v) syntax "$f";; esac; done
else
  while IFS= read -r f; do syntax "$f"; done < <(find "$ROOT/rtl" -name '*.v' | sed "s#^$ROOT/##")

  # 시뮬레이션
  shopt -s nullglob
  tbs=("$ROOT"/tb/*_tb.v)
  if ! command -v iverilog >/dev/null; then
    echo "SKIP sim: iverilog 없음 (설치: winget install Icarus.Verilog)" >&2
  elif [ ${#tbs[@]} -eq 0 ]; then
    echo "SKIP sim: tb/*_tb.v 없음"
  else
    mapfile -t srcs < <(find "$ROOT/rtl" -name '*.v')
    for tb in "${tbs[@]}"; do
      name="$(basename "$tb" .v)"; out="$WORK/$name.out"; log="$WORK/$name.log"
      if ! iverilog -g2005 -o "$out" "$tb" "${srcs[@]}" >"$log" 2>&1; then
        echo "FAIL compile tb/$name.v" >&2; head -10 "$log" >&2; fail=1; continue
      fi
      (cd "$WORK" && timeout 120 vvp -n "$out") >"$log" 2>&1
      if grep -q "TEST PASSED" "$log" && ! grep -qE "FAIL|FATAL" "$log"; then
        echo "OK   sim tb/$name.v"
      else
        echo "FAIL sim tb/$name.v (로그: tmp/check/$name.log)" >&2; tail -15 "$log" >&2; fail=1
      fi
    done
  fi
fi

[ $fail -eq 0 ] && exit 0 || exit 2

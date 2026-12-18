#!/usr/bin/env bash
# Führt alle automatischen Tests headless aus (Git Bash unter Windows oder Linux).
#   tools/run_tests.sh            # alle Suiten
#   tools/run_tests.sh combat     # nur eine Suite (parse, combat, input, ui, full)
# Ein Lauf scheitert bei Testfehlern UND bei jedem "SCRIPT ERROR" im Log.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-tools/godot/Godot_v4.8-stable_win64_console.exe}"
[ -x "$GODOT" ] || GODOT="tools/godot/Godot_v4.8-stable_linux.x86_64"
[ -x "$GODOT" ] || GODOT="$(command -v godot4 || command -v godot)"
export GODOT_MCP_RUNTIME=0
mkdir -p build
status=0
run() {  # name, script, timeout
  local log="build/test_$1.log"
  "$GODOT" --headless --fixed-fps 60 --path . --script res://tests/runner.gd -- "$2" "$3" >"$log" 2>&1
  local rc=$?
  if [ $rc -ne 0 ] || grep -q "SCRIPT ERROR" "$log"; then
    echo "FEHLER  $1 (Exit $rc) – siehe $log"; grep -E "FEHLER|SCRIPT ERROR" "$log" | head -20; status=1
  else
    echo "ok      $1  $(grep -E '^Ergebnis|Skripte geprüft' "$log" | tail -1)"
  fi
}
want="${1:-all}"
if [ "$want" = all ] || [ "$want" = parse ]; then
  "$GODOT" --headless --path . --script res://tests/parse_check.gd >build/test_parse.log 2>&1
  if grep -q "Fehler: 0$" build/test_parse.log; then echo "ok      parse  $(grep 'Skripte' build/test_parse.log)"; else echo "FEHLER  parse"; status=1; fi
fi
[ "$want" = all ] || [ "$want" = combat ] && run combat res://tests/combat_test.gd 400
[ "$want" = all ] || [ "$want" = input ] && run input res://tests/input_test.gd 150
[ "$want" = all ] || [ "$want" = ui ] && run ui res://tests/ui_smoke_test.gd 120
[ "$want" = all ] || [ "$want" = full ] && run full res://tests/full_run_test.gd 900
exit $status

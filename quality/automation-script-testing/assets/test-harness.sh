#!/usr/bin/env bash
# Minimal test harness for scripts. Source it, call the expect_* helpers, then `finish`.
#
#   . path/to/test-harness.sh
#   expect_exit 0 "clean ref passes" ./verify.sh --ref publish
#   expect_output "REJECTED" "guard rejects tags" bash -c 'printf "%s\n" "$LINE" | ./hook remote url'
#   finish
#
# Every helper runs the command, captures stdout+stderr, and records PASS/FAIL.

_t_pass=0
_t_fail=0

_t_report() { # _t_report <ok 0|1> <name> [detail]
  if (($1 == 0)); then
    printf 'PASS  %s\n' "$2"
    _t_pass=$((_t_pass + 1))
  else
    printf 'FAIL  %s%s\n' "$2" "${3:+ — $3}"
    _t_fail=$((_t_fail + 1))
  fi
}

# expect_exit <code> <name> <command...>
expect_exit() {
  local want="$1" name="$2"
  shift 2
  local out code
  out="$("$@" 2>&1)"
  code=$?
  [[ "$code" == "$want" ]]
  _t_report $? "$name" "exit $code, expected $want; output: $(printf '%s' "$out" | tail -2 | tr '\n' ' ')"
}

# expect_output <regex> <name> <command...>   (exit code ignored)
expect_output() {
  local re="$1" name="$2"
  shift 2
  local out
  out="$("$@" 2>&1)"
  printf '%s' "$out" | grep -Eq -e "$re"
  _t_report $? "$name" "missing /$re/; output: $(printf '%s' "$out" | tail -2 | tr '\n' ' ')"
}

# expect_no_output <regex> <name> <command...>
expect_no_output() {
  local re="$1" name="$2"
  shift 2
  local out
  out="$("$@" 2>&1)"
  ! printf '%s' "$out" | grep -Eq -e "$re"
  _t_report $? "$name" "unexpected /$re/ in output"
}

finish() {
  echo
  echo "$_t_pass passed, $_t_fail failed"
  ((_t_fail == 0))
}

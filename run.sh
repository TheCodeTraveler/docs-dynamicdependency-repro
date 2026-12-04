#!/usr/bin/env bash
set -u
cd "$(dirname "$0")"
rid="${RID:-$(dotnet --info | sed -n 's/^ *RID: *//p' | head -1)}"
mkdir -p results
fail=0
rows=""

run_leg() {
  local name="$1" sep="$2" expectWarning="$3" expectedLine="$4"
  shift 4
  rm -rf app/obj app/bin lib/obj lib/bin "out-$name"
  dotnet publish app/App.csproj -c Release -r "$rid" -p:NestedTypeSeparator="$sep" "$@" -o "out-$name" >"results/$name-publish.log" 2>&1
  local publishExit=$?
  local warned=no pattern="warning IL2036"
  [ "$expectWarning" = yes ] && pattern="warning IL2036: .*Unresolved type 'ReproLib.Outer+Inner'"
  grep -q "$pattern" "results/$name-publish.log" && warned=yes
  local appOutput="(app did not run)"
  [ -x "out-$name/App" ] && appOutput="$("out-$name/App" 2>&1)"
  echo "$appOutput" >"results/$name-app.log"
  local ok=yes
  # NativeAOT output has no App.dll; its presence means ILC never ran.
  case "$name" in *-aot) [ ! -e "out-$name/App.dll" ] || ok=no ;; esac
  [ "$name" != bug-plus-aot ] || grep -q "ILC : warning IL2036" "results/$name-publish.log" || ok=no
  [ "$publishExit" -eq 0 ] || ok=no
  [ "$warned" = "$expectWarning" ] || ok=no
  [ "$appOutput" = "$expectedLine" ] || ok=no
  [ "$ok" = yes ] || fail=1
  echo "[$name] publish exit=$publishExit IL2036=$warned (expected $expectWarning) app: $appOutput => ok=$ok"
  rows="$rows| $name | IL2036: $expectWarning; \`$expectedLine\` | IL2036: $warned; \`$appOutput\` | $ok |"$'\n'
}

run_leg bug-plus PLUS yes "DynamicDependency 'ReproLib.Outer+Inner': Inner was trimmed"
run_leg control-dot DOT no "DynamicDependency 'ReproLib.Outer.Inner': Inner kept, 1 public ctor(s)"
run_leg bug-plus-aot PLUS yes "DynamicDependency 'ReproLib.Outer+Inner': Inner was trimmed" -p:PublishAot=true
run_leg control-dot-aot DOT no "DynamicDependency 'ReproLib.Outer.Inner': Inner kept, 1 public ctor(s)" -p:PublishAot=true

summary=$'| Leg | Expected | Observed | OK |\n|---|---|---|---|\n'"$rows"
printf '%s' "$summary" >results/summary.md
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && { echo "### DynamicDependency typeName: Outer+Inner vs Outer.Inner, ILLink and NativeAOT (RID $rid)"; printf '%s' "$summary"; echo; [ $fail -eq 0 ] && echo "Green: both bug legs (ILLink and NativeAOT) show the dropped dependency and both control legs are clean." || echo "Red: a leg did not match."; } >>"$GITHUB_STEP_SUMMARY"
echo "{\"allLegsAsExpected\": $([ $fail -eq 0 ] && echo true || echo false)}" >results/results.json
[ $fail -eq 0 ] && echo "MARKER: REPRO_OK" || echo "MARKER: REPRO_FAILED"
exit $fail

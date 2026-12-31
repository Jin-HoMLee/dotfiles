#!/usr/bin/env bash
# Offline report contract: a normal finish cannot supply a missing observation.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
perl_bin=$(command -v perl)

check() {
  local name=$1 expected=$2 status=0
  shift 2
  output=$(PATH=/nonexistent "$perl_bin" "$ROOT/removal-report.pl" 2>&1) || status=$?
  [[ $status == "$expected" ]] || fail "$name: exit $status: $output"
  assert_contains "$output" 'Activation not authorized.' "$name: missing hold"
  if [[ $expected == 1 ]]; then
    assert_contains "$output" 'Incomplete; totals withheld' "$name: $output"
    assert_not_contains "$output" 'proposed removals:' "$name: premature total"
  fi
  for part in "$@"; do
    assert_contains "$output" "$part" "$name: missing $part: $output"
  done
  pass "$name"
}

fern=brew:formula:grove:Fernloom
ink=brew:formula:grove:Inkvale
pair="installed b1 t2 ledger tools full normal 2
$fern 1 direct weave
$ink 2 direct tint
end
target b1 t2 manifest tools full normal 2
$fern 1
$ink 2
end"
first="preview b1 t2 filtered tools full normal 1
$fern keep verified
end"
both="preview b1 t2 filtered tools full normal 2
$fern keep verified
$ink keep verified
end"
missing="$ink [direct tint] installed=2 target=2"$'\n  Unknown: no observation'
check omission 1 '1 of 2 installed' "$missing" <<< "$pair
$first"
check unrelated 1 '1 of 2 installed' "$missing" 'observation-only' <<< "$pair
${both/Inkvale/Mossway}"
check complete 0 '2 of 2 installed' 'proposed removals: 0' <<< "$pair
$both"

q=brew:formula:grove:Quillcart
l=nix:package:lake:Linefern
f=brew:app:grove:Fogstamp
check stopped 1 'Possible loss (formula)' 'Planned nix upgrade: 2.8 -> 2.9' \
  'Unknown: skip: version-unchecked' 'preview error: trust' '1 of 3 installed' <<INPUT
installed b1 t2 ledger tools full normal 3
$q 1 direct pdf
$l 2.8 direct lines
$f 3 direct stamp
end
target b1 t2 manifest tools full normal 2
$l 2.9
$f 3
end
preview b1 t2 filtered tools partial stopped 5
$q risk cleanup-list
$q risk cleanup-list
$l upgrade build
$f skip version-unchecked
error trust
end
INPUT
[[ $(grep -c 'Possible loss' <<< "$output") == 1 && $(grep -c cleanup-list <<< "$output") == 1 ]] || fail 'duplicate loss'

changes="installed b1 t2 ledger tools full normal 1
$l 2.8 dependency lines
end
target b1 t2 manifest tools full normal 1
$l 2.9
end"
for change in "$changes" "${changes/lake:Linefern 2.9/pond:Linefern 2.9}"; do
  check availability 1 '0 of 1 installed' 'no explicit outcome' <<< "$change
preview b1 t2 filtered tools full normal 1
$l available 2.9
end"
  assert_not_contains "$output" 'Planned' 'availability is not selection'
done
check changed-source 1 'target-only' 'needs matching inventory and target' <<< "${changes/lake:Linefern 2.9/pond:Linefern 2.9}
preview b1 t2 filtered tools full normal 1
$l upgrade build
end"
check dependency 1 'Possible loss (package)' 'no observation' <<< "${changes%target*}target b1 t2 manifest tools full normal 0
end
preview b1 t2 filtered tools full normal 0
end"
assert_not_contains "$output" 'Explicit removal' 'undeclared dependency is not a proposal'
for version in latest 2.7 2.9.0; do
  check "unsupported-$version" 1 'unsupported or inconsistent version change' <<< "${changes/2.9/$version}
preview b1 t2 filtered tools full normal 1
$l upgrade build
end"
done
check no-upgrade 1 'Homebrew activation requests --no-upgrade' <<< "${changes//nix:package/brew:formula}
preview b1 t2 filtered tools full normal 1
brew:formula:lake:Linefern upgrade build
end"

app=brew:app:orchard:Infinitary-example
src=brew:source:orchard:Infinitary-example
check conflict 1 'Unknown: conflicting actions' 'Explicit removal proposal (app)' \
  'Saved data at risk' 'Protect Infinitary' <<INPUT
installed b1 t2 ledger tools full normal 1
$app 1 direct notes
end
target b1 t2 manifest tools full normal 1
$app 1
end
preview b1 t2 filtered tools full normal 3
$app keep verified
$app remove cleanup
$app data saved-notes
end
INPUT
inventory="installed b1 t2 ledger tools full normal 1
$app 1 direct notes
end"
selection="target b1 t2 manifest tools full normal 1
$app 1
end"
keep="preview b1 t2 filtered tools full normal 1
$app keep verified
end"
remove="preview b1 t2 filtered tools full normal 1
$app remove cleanup
end"
for previews in "$keep
$remove" "$remove
$keep"; do
  check repeated-preview 1 'Unknown: conflicting actions' '0 of 1 installed' 'duplicate preview' \
    'Explicit removal proposal (app)' 'Saved data at risk' 'Protect Infinitary' <<< "$inventory
$selection
$previews"
done
check repeated-inventory 1 '0 of 1 installed' 'Unknown: duplicate' 'duplicate installed' <<< "$inventory
${inventory/1 direct/2 direct}
$selection
$keep"
check repeated-selection 1 '0 of 1 installed' 'Unknown: duplicate' 'duplicate target' <<< "$inventory
$selection
${selection/example 1/example 2}
$keep"
check actions 0 '4 of 4 installed' 'proposed removals: 3' 'Outcome: add' \
  'Planned nix downgrade: 3 -> 2' 'Explicit removal proposal (source)' \
  'Explicit removal proposal (formula)' 'Saved data at risk' 'cache: stale' 'old-version: 1' <<INPUT
installed b1 t2 ledger tools full normal 4
$q 1 dependency pdf
$app 1 direct notes
$src ? direct origin
$l 3 direct lines
end
target b1 t2 manifest tools full normal 2
$l 2
$ink 2
end
preview b1 t2 filtered tools full normal 8
$q remove cleanup
$q risk list
$app remove cleanup
$src remove untap
$l downgrade build
$ink add selected
$l cache stale
$l old-version 1
end
INPUT
[[ $output == *'direct lines'*'dependency pdf'* ]] || fail 'requested tools first'

check empty 1 'empty inventory' </dev/null
check absent 1 'missing preview' <<< "$pair"
check truncated 1 'missing end' <<< "$pair
${both%end}"
for invalid in "${both/t2/t3}" "${both/b1/b0}" "${both/tools/apps}"; do
  check mismatch 1 'mismatch; excluded' '0 of 2 installed' <<< "$pair
$invalid"
done
for header in installed target preview; do
  check "damaged-$header" 1 '1 of 2 installed' "$missing" 'malformed' <<< "$pair
${first%end}$header b1 t3 filtered tools full normal
$ink keep verified
end"
done
check stopped-only 1 '2 of 2 installed' 'full/stopped' <<< "$pair
${both/normal/stopped}"
check count 1 'expected 3 rows' <<< "$pair
${both/normal 2/normal 3}"
check partial 1 'partial/normal' <<< "${pair/full/partial}
$both"
check trust 1 'preview error: trust' <<< "$pair
${both/normal 2/normal 3
error trust}"
check inert 1 'unreadable preview row' <<< "$pair
${both/normal 2/normal 3
\$(printf EXECUTED)}"
assert_not_contains "$output" EXECUTED 'command-like input must not run'

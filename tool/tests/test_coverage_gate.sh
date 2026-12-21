#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_coverage_gate.sh – tests for tool/coverage_gate.sh with small
# hand-written LCOV reports.
#
# Usage:   tool/tests/test_coverage_gate.sh
# Exit codes: 0 all tests passed, 1 at least one failure.
set -uo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/coverage_gate.sh"
failures=0
dir="$(mktemp -d)"
trap 'rm -rf "${dir}"' EXIT

fail() {
	echo "FAIL - $1"
	failures=$((failures + 1))
}

# expect <name> <expected-exit> <expected-output-substring> <gate args…>
expect() {
	local name="$1" expected="$2" needle="$3" output actual
	shift 3
	output="$("${script}" "$@" 2>&1)"
	actual=$?
	if [[ ${actual} -ne ${expected} ]]; then
		fail "${name}: expected exit ${expected}, got ${actual}: ${output}"
	elif [[ "${output}" != *"${needle}"* ]]; then
		fail "${name}: output lacks '${needle}': ${output}"
	else
		echo "ok   - ${name}"
	fi
}

# record <path> <LF> <LH> <BRDA taken counts…>: one LCOV file record.
record() {
	local path="$1" lines="$2" hit="$3" taken line=1
	shift 3
	printf 'SF:%s\n' "${path}"
	for taken in "$@"; do
		printf 'BRDA:%d,0,%d,%s\n' "${line}" "${line}" "${taken}"
		line=$((line + 1))
	done
	printf 'LF:%s\nLH:%s\nend_of_record\n' "${lines}" "${hit}"
}

# Own code: 99/100 lines, 99/100 branches; generated and foreign code are
# badly covered and must not count.
fifty_hit=()
for _ in {1..49}; do fifty_hit+=(3); done
fifty_hit+=(1)
{
	record /repo/lib/a.dart 60 60 "${fifty_hit[@]}"
	record /repo/lib/b.dart 40 39 "${fifty_hit[@]:1}" 0
	record /repo/lib/l10n/generated/app_localizations.dart 500 0 0 0 0
	record /repo/test/helper.dart 10 0 0
} >"${dir}/at_limit.info"

expect "exactly at both limits passes" 0 "branch coverage: 99.00 % (99/100, min 99.0 %)" \
	"${dir}/at_limit.info" 99.0 99.0
expect "line total ignores generated and foreign files" 0 "line coverage: 99.00 % (99/100" \
	"${dir}/at_limit.info" 99.0 99.0
expect "line below threshold fails" 1 "line coverage: 99.00 %" "${dir}/at_limit.info" 99.5 90
expect "branch below threshold fails" 1 "branch coverage: 99.00 %" "${dir}/at_limit.info" 90 99.5
expect "files below a threshold are listed" 1 "/repo/lib/b.dart" "${dir}/at_limit.info" 99.5 99.5

{
	record /repo/lib/a.dart 10 10 - - 2
} >"${dir}/unexecuted.info"
expect "branches of lines that never ran count as missed" 1 "branch coverage: 33.33 % (1/3" \
	"${dir}/unexecuted.info" 0 50

record /repo/lib/a.dart 10 10 >"${dir}/no_branches.info"
expect "a report without BRDA records fails the branch gate" 1 "branch coverage: no data" \
	"${dir}/no_branches.info" 0 0

record /repo/test/only.dart 10 10 1 >"${dir}/no_lines.info"
expect "a report without own lines fails" 1 "line coverage: no data" "${dir}/no_lines.info" 0 0

{
	record tool/demo/cut_demo_video.py 20 20 1 1
	record /repo/lib/ignored.dart 10 0 0
} >"${dir}/python.info"
expect "--include selects other sources" 0 "line coverage: 100.00 % (20/20" \
	--include '^tool/' "${dir}/python.info" 99 99

mkdir -p "${dir}/src"
: >"${dir}/src/tested.dart"
record "${dir}/src/tested.dart" 10 10 1 >"${dir}/sources.info"
expect "--sources passes when every file is in the report" 0 "branch coverage: 100.00 %" \
	--include src/ --sources "${dir}/src" "${dir}/sources.info" 99 99
: >"${dir}/src/forgotten.dart"
expect "--sources names a file no test loads" 1 "report: ${dir}/src/forgotten.dart" \
	--include src/ --sources "${dir}/src" "${dir}/sources.info" 99 99
expect "missing source directory is a usage error" 2 "usage:" \
	--sources "${dir}/absent" "${dir}/sources.info" 99 99
expect "unknown option is a usage error" 2 "usage:" --nope x "${dir}/sources.info" 99 99
expect "missing threshold is a usage error" 2 "usage:" "${dir}/at_limit.info" 99
expect "missing file is a usage error" 2 "usage:" "${dir}/absent.info" 99 99
expect "non-numeric threshold is a usage error" 2 "usage:" "${dir}/at_limit.info" 99 high

[[ ${failures} -eq 0 ]] || exit 1
echo "all coverage_gate tests passed"

#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_jacoco_to_lcov.sh – tests for tool/jacoco_to_lcov.sh with small
# hand-written JaCoCo reports, alone and together with tool/coverage_gate.sh.
#
# Usage:   tool/tests/test_jacoco_to_lcov.sh
# Exit codes: 0 all tests passed, 1 at least one failure.
set -uo pipefail

tool_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="${tool_dir}/jacoco_to_lcov.sh"
failures=0
dir="$(mktemp -d)"
trap 'rm -rf "${dir}"' EXIT

# check <name> <expected> <actual>
check() {
	if [[ "$2" == "$3" ]]; then
		echo "ok   - $1"
	else
		echo "FAIL - $1: expected '$2', got '$3'"
		failures=$((failures + 1))
	fi
}

# report <lines-of-A> writes a report with the files A.kt and Unused.kt.
report() {
	printf '%s' '<?xml version="1.0"?><!DOCTYPE report PUBLIC "x" "report.dtd"><report name="debug">' \
		'<package name="org/example"><class name="org/example/A" sourcefilename="A.kt">' \
		'<counter type="LINE" missed="9" covered="9"/></class>' \
		'<sourcefile name="A.kt">' "$1" '<counter type="LINE" missed="0" covered="2"/></sourcefile>' \
		'<sourcefile name="Unused.kt"><line nr="7" mi="3" ci="0" mb="0" cb="0"/></sourcefile>' \
		'</package></report>' >"${dir}/report.xml"
}

report '<line nr="3" mi="0" ci="4" mb="1" cb="2"/><line nr="12" mi="5" ci="0" mb="0" cb="0"/>'
expected='SF:/src/org/example/A.kt
DA:3,4
BRDA:3,0,0,1
BRDA:3,0,1,1
BRDA:3,0,2,0
DA:12,0
LF:2
LH:1
end_of_record
SF:/src/org/example/Unused.kt
DA:7,0
LF:1
LH:0
end_of_record'
check "lines and branches are converted" "${expected}" "$("${script}" "${dir}/report.xml" /src)"

"${script}" "${dir}/report.xml" /src >"${dir}/kotlin.lcov"
output="$("${tool_dir}/coverage_gate.sh" --include '/org/example/' "${dir}/kotlin.lcov" 99 99)"
check "the gate fails for missed code" 1 $?
check "the gate counts all files" "line coverage: 33.33 % (1/3, min 99 %) branch coverage: 66.67 % (2/3, min 99 %)" \
	"$(tail -2 <<<"${output}" | paste -sd ' ' -)"

echo '<report name="debug"></report>' >"${dir}/empty.xml"
"${script}" "${dir}/empty.xml" /src >/dev/null
check "a report without lines fails" 1 $?
"${script}" "${dir}/missing.xml" /src >/dev/null 2>&1
check "a missing report is a usage error" 2 $?
"${script}" "${dir}/report.xml" >/dev/null 2>&1
check "a missing source root is a usage error" 2 $?

[[ ${failures} -eq 0 ]]

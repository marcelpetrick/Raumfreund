#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# jacoco_to_lcov.sh – convert the JaCoCo XML report of the Kotlin host tests to
# LCOV, so tool/coverage_gate.sh applies the same rules to every language.
#
# Usage:   tool/jacoco_to_lcov.sh <report.xml> <source-root> > <output.lcov>
#
# Writes one record per source file with DA, BRDA, LF and LH entries; <source-root>
# is put in front of the package path (SF:<source-root>/<package>/<file>). As in
# JaCoCo itself a line counts as hit when at least one of its instructions ran.
# JaCoCo lists every compiled class, so a file no test loads counts with 0 %.
#
# Exit codes: 0 converted, 1 the report contains no source lines,
#             2 usage error or missing file.
set -euo pipefail

if [[ $# -ne 2 || ! -f "$1" ]]; then
	echo "usage: $0 <report.xml> <source-root>" >&2
	exit 2
fi

# Every XML tag becomes one awk record; the report has no text content.
awk -v root="$2" '
	function attribute(name, start, rest) {
		start = index($0, " " name "=\"")
		if (start == 0) return ""
		rest = substr($0, start + length(name) + 3)
		return substr(rest, 1, index(rest, "\"") - 1)
	}
	BEGIN { RS = "<" }
	/^package / { package = attribute("name") }
	/^sourcefile / {
		print "SF:" root "/" package "/" attribute("name")
		found = hit = 0
	}
	/^line / {
		number = attribute("nr")
		covered = attribute("ci") + 0
		found++
		if (covered > 0) hit++
		print "DA:" number "," covered
		taken = attribute("cb") + 0
		branches = taken + attribute("mb")
		for (i = 0; i < branches; i++) {
			print "BRDA:" number ",0," i "," (i < taken ? 1 : 0)
		}
	}
	/^\/sourcefile>/ {
		print "LF:" found
		print "LH:" hit
		print "end_of_record"
		total += found
	}
	END { exit total == 0 }' "$1"

#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# coverage_gate.sh – fail when line or branch coverage of an LCOV report is
# below a threshold.
#
# Usage:   tool/coverage_gate.sh [--include REGEX] [--sources DIR]
#            <lcov.info> <min-line-%> <min-branch-%>
#
# Sums LF (lines found) and LH (lines hit) of every source file whose SF path
# matches REGEX (default: own Dart sources below lib/; generated localization
# code below lib/l10n/generated/ is always left out). Branches are counted from
# the BRDA records directly, because Flutter's LCOV has no BRF/BRH totals: a
# branch is hit when its taken count is a number above zero ("-" means the
# branch's line never ran). Files below either threshold are listed, then two
# final lines:
#   line coverage: NN.NN % (hit/found, min M %)
#   branch coverage: NN.NN % (hit/found, min M %)
# With --sources (absolute path) every *.dart file below DIR must appear in the
# report, because `dart test` silently leaves out files no test loads.
# A report without lines is a failure; a report without BRDA records fails the
# branch gate, so a run that forgot branch collection cannot pass silently.
#
# Exit codes: 0 both thresholds met, 1 a threshold missed or no data,
#             2 usage error or missing file.
set -euo pipefail

include='(^|/)lib/'
sources=""

usage() {
	echo "usage: $0 [--include REGEX] [--sources DIR] <lcov.info> <min-line-%> <min-branch-%>" >&2
	exit 2
}

while [[ $# -ge 2 && "$1" == --* ]]; do
	case "$1" in
	--include) include="$2" ;;
	--sources) sources="$2" ;;
	*) usage ;;
	esac
	shift 2
done
[[ $# -eq 3 && -f "$1" ]] || usage
for threshold in "$2" "$3"; do
	[[ "${threshold}" =~ ^[0-9]+(\.[0-9]+)?$ ]] || usage
done

if [[ -n "${sources}" ]]; then
	[[ -d "${sources}" ]] || usage
	missing=0
	while IFS= read -r source; do
		grep -qxF -- "SF:${source}" "$1" && continue
		echo "not in the coverage report: ${source}"
		missing=1
	done < <(find "${sources}" -name '*.dart' | sort)
	[[ ${missing} -eq 0 ]] || exit 1
fi

awk -v pattern="${include}" -v min_line="$2" -v min_branch="$3" '
	function pct(hit, found) { return found > 0 ? hit / found * 100 : 100 }
	/^SF:/ {
		file = substr($0, 4)
		keep = (file ~ pattern && file !~ /lib\/l10n\/generated\//)
		found = hit = br_found = br_hit = 0
	}
	!keep { next }
	/^LF:/ { found = substr($0, 4); total_found += found }
	/^LH:/ { hit = substr($0, 4); total_hit += hit }
	/^BRDA:/ {
		n = split(substr($0, 6), parts, ",")
		br_found++
		if (parts[n] != "-" && parts[n] + 0 > 0) br_hit++
	}
	/^end_of_record/ {
		total_br_found += br_found
		total_br_hit += br_hit
		if (pct(hit, found) < min_line || pct(br_hit, br_found) < min_branch) {
			printf "  %-60s lines %6.2f %%  branches %6.2f %% (%d/%d)\n", file,
				pct(hit, found), pct(br_hit, br_found), br_hit, br_found
		}
	}
	END {
		if (total_found == 0) { print "line coverage: no data"; exit 1 }
		line_pct = pct(total_hit, total_found)
		printf "line coverage: %.2f %% (%d/%d, min %s %%)\n", line_pct, total_hit, total_found, min_line
		if (total_br_found == 0) { print "branch coverage: no data"; exit 1 }
		branch_pct = pct(total_br_hit, total_br_found)
		printf "branch coverage: %.2f %% (%d/%d, min %s %%)\n", branch_pct, total_br_hit, total_br_found, min_branch
		exit (line_pct + 1e-9 < min_line || branch_pct + 1e-9 < min_branch) ? 1 : 0
	}' "$1"

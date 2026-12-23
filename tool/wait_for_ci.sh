#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# wait_for_ci.sh – wait until the CI workflow has succeeded for one commit.
#
# Usage:   tool/wait_for_ci.sh <commit>      (full SHA)
#
# The Docker workflow calls this between building the image and publishing it.
# Only runs of ci.yml on main count (push or workflow_dispatch), never those of
# a pull request. The run that started last decides; a re-run counts as a new
# start. Asks every 30 s and gives up
#   * at once when that run ends with anything but success,
#   * after 10 answers in a row without a run (5 minutes),
#   * after 5 failed requests in a row,
#   * after 120 questions (60 minutes; the longest CI job may take 45).
# Needs gh with GH_TOKEN (permission "actions: read"). gh takes the repository
# from GH_REPO or from the git remote.
#
# Exit codes: 0 CI succeeded, 1 CI failed, is missing, took too long or cannot
# be read, 2 usage error.
set -euo pipefail

readonly pause_seconds=30
readonly max_polls=120
readonly max_missing=10
readonly max_errors=5

fail() {
	echo "CI check failed: $*" >&2
	exit 1
}

# Prints one line per run: start, id, event, branch, status, conclusion, URL.
# A request that hangs counts as failed.
list_runs() {
	timeout 60 gh api --method GET \
		'repos/{owner}/{repo}/actions/workflows/ci.yml/runs' \
		-f "head_sha=$1" -f per_page=100 \
		--jq '.workflow_runs[] | [.run_started_at, .id, .event, .head_branch,
			.status, .conclusion // "none", .html_url] | map(tostring) | join(" ")'
}

# Reads these lines and prints "status conclusion URL" of the newest run on main.
newest_run() {
	awk '($3 == "push" || $3 == "workflow_dispatch") && $4 == "main"' |
		sort -k1,1 -k2,2n | tail -n 1 | cut -d ' ' -f 5-7
}

wait_for_ci() {
	local commit="$1" poll runs status conclusion url missing=0 errors=0
	for ((poll = 1; poll <= max_polls; poll++)); do
		((poll == 1)) || sleep "${pause_seconds}"
		if ! runs="$(list_runs "${commit}")"; then
			errors=$((errors + 1))
			echo "request ${errors} of ${max_errors} failed" >&2
			((errors < max_errors)) || fail "cannot read the CI runs of ${commit}"
			continue
		fi
		errors=0
		read -r status conclusion url <<<"$(newest_run <<<"${runs}")" || true
		if [[ -z "${status}" ]]; then
			missing=$((missing + 1))
			echo "no CI run on main for ${commit} yet" >&2
			((missing < max_missing)) || fail "no CI run on main for ${commit}"
			continue
		fi
		missing=0
		echo "CI is ${status} (${conclusion}): ${url}" >&2
		[[ "${status}" == completed ]] || continue
		[[ "${conclusion}" == success ]] || fail "CI ended with ${conclusion}: ${url}"
		return 0
	done
	fail "CI did not finish in time for ${commit}"
}

[[ $# -eq 1 && "$1" =~ ^[0-9a-f]{40}$ ]] || {
	echo "usage: $0 <full commit SHA>" >&2
	exit 2
}
wait_for_ci "$1"

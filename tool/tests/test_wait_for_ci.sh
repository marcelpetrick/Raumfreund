#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_wait_for_ci.sh – tests tool/wait_for_ci.sh with gh and sleep shims
# (which run decides, waiting, retries, every limit) and that its time limit
# fits the limits of the CI and Docker workflows. Nothing contacts GitHub.
#
# Usage:   tool/tests/test_wait_for_ci.sh
# Exit codes: 0 all tests passed, 1 first failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${root_dir}/tool/wait_for_ci.sh"
workflows="${root_dir}/.github/workflows"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export CALLS="${work}/calls.log" ANSWERS="${work}/answers"

commit="$(printf 'a%.0s' {1..40})"
early="2026-01-01T10:00:00Z"
late="2026-01-01T11:00:00Z"

fail() {
	echo "not ok - $*" >&2
	exit 1
}
ok() { echo "ok   - $*"; }

command -v jq >/dev/null || fail "jq is required, see docs/building.md"

# The n-th gh call answers with the runs in the file ANSWERS/n, or the last one
# there is, through the --jq filter of the request (its last argument), so the
# filter is tested too. An answer "error" fails the request.
write_shims() {
	mkdir -p "${work}/shims"
	cat >"${work}/shims/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" | head -n 1 >>"${CALLS}"
answer="${ANSWERS}/$(grep -c '^gh ' "${CALLS}")"
[[ -f "${answer}" ]] || answer="${ANSWERS}/$(ls "${ANSWERS}" | sort -n | tail -n 1)"
if [[ "$(cat "${answer}")" == error ]]; then
	echo "HTTP 502" >&2
	exit 1
fi
jq -rs "{workflow_runs: .} | ${*: -1}" "${answer}"
EOF
	cat >"${work}/shims/sleep" <<'EOF'
#!/usr/bin/env bash
echo "sleep $*" >>"${CALLS}"
EOF
	chmod +x "${work}"/shims/*
}

# ci_run <status> <conclusion|none> [start] [id] [event] [branch]: one run as
# GitHub reports it. Every run was created at the same time, so only the start
# tells a re-run from an older one.
ci_run() {
	local conclusion="\"$2\""
	[[ "$2" != none ]] || conclusion=null
	printf '{"id": %s, "event": "%s", "head_branch": "%s", "status": "%s", "conclusion": %s, ' \
		"${4:-1}" "${5:-push}" "${6:-main}" "$1" "${conclusion}"
	printf '"created_at": "%s", "run_started_at": "%s", "html_url": "https://example.org/%s"}\n' \
		"${early}" "${3:-${early}}" "${4:-1}"
}

# run <expected exit> <sleeps> <message> <answer>...: one argument per answer.
run() {
	local expected="$1" sleeps="$2" message="$3" status=0 count=0 answer actual
	shift 3
	rm -rf "${ANSWERS}"
	mkdir -p "${ANSWERS}"
	for answer in "$@"; do
		count=$((count + 1))
		printf '%s' "${answer:+${answer}$'\n'}" >"${ANSWERS}/${count}"
	done
	: >"${CALLS}"
	PATH="${work}/shims:${PATH}" "${script}" "${commit}" >"${work}/out" 2>&1 || status=$?
	[[ ${status} -eq ${expected} ]] ||
		fail "expected exit ${expected}, got ${status}: $(tail -n 3 "${work}/out")"
	grep -qF "${message}" "${work}/out" || fail "no '${message}' in: $(tail -n 3 "${work}/out")"
	actual="$(grep -c '^sleep 30$' "${CALLS}" || true)"
	[[ ${actual} -eq ${sleeps} ]] || fail "expected ${sleeps} pauses, got ${actual}"
}

test_success() {
	run 0 0 "CI is completed (success)" "$(ci_run completed success)"
	grep -qF "actions/workflows/ci.yml/runs -f head_sha=${commit} " "${CALLS}" ||
		fail "not the CI runs of the commit: $(cat "${CALLS}")"
	run 0 0 "success" "$(ci_run completed success "${early}" 1 workflow_dispatch)"
	ok "a successful push or manual run on main is accepted at once"

	run 0 4 "success" "" "$(ci_run queued none)" "$(ci_run in_progress none)" \
		"$(ci_run waiting none)" "$(ci_run completed success)"
	ok "a missing, queued or running CI run is waited for"
}

test_failure() {
	local conclusion
	for conclusion in failure cancelled timed_out startup_failure action_required skipped neutral stale; do
		run 1 0 "CI ended with ${conclusion}: https://example.org/1" "$(ci_run completed "${conclusion}")"
	done
	ok "every other result fails at once"
	run 1 1 "ended with failure" "$(ci_run in_progress none)" "$(ci_run completed failure)"
	ok "a run that fails while waiting stops the wait"
}

test_newest_run_decides() {
	local old_success old_failure
	old_success="$(ci_run completed success "${early}" 1)"
	old_failure="$(ci_run completed failure "${early}" 1)"
	run 1 0 "ended with failure" "$(ci_run completed failure "${late}" 2)
${old_success}"
	run 0 0 "success" "${old_failure}
$(ci_run completed success "${late}" 2)"
	run 0 1 "success" "$(ci_run in_progress none "${late}" 2)
${old_success}" "$(ci_run completed success "${late}" 2)"
	ok "the newest run decides, whatever the order of the list"

	run 0 0 "success" "$(ci_run completed failure "${early}" 9)
$(ci_run completed success "${late}" 8)"
	run 0 0 "success" "$(ci_run completed success "${early}" 10)
$(ci_run completed failure "${early}" 9)"
	ok "a re-run of an older run counts, the higher id breaks a tie"
}

test_other_runs_do_not_count() {
	run 1 9 "no CI run on main" "$(ci_run completed success "${early}" 1 pull_request)
$(ci_run completed success "${early}" 2 workflow_dispatch feature)
$(ci_run completed success "${early}" 3 schedule)"
	run 0 0 "success" "$(ci_run completed success "${early}" 1)
$(ci_run completed failure "${late}" 2 pull_request)"
	ok "runs of pull requests, other events and other branches are ignored"
}

test_limits() {
	run 1 9 "no CI run on main for ${commit}" ""
	ok "a run that never appears fails after 10 answers"

	run 1 119 "CI did not finish in time" "$(ci_run in_progress none)"
	[[ "$(grep -c '^gh ' "${CALLS}")" -eq 120 ]] || fail "not 120 questions"
	ok "a run that never ends fails after 120 answers"
}

test_request_errors() {
	local running
	running="$(ci_run in_progress none)"
	run 0 4 "success" error error error error "$(ci_run completed success)"
	run 1 4 "cannot read the CI runs" error
	ok "four failed requests in a row are tolerated, five are not"

	run 0 9 "success" error error error error "${running}" error error error error \
		"$(ci_run completed success)"
	run 0 12 "success" "" "" "" "" "" "" "${running}" "" "" "" "" "" "$(ci_run completed success)"
	ok "an answer resets the count of failed requests, a run that of missing ones"
}

test_usage() {
	local status arguments
	: >"${CALLS}"
	for arguments in "" "abc1234" "main" "${commit} ${commit}" "${commit}0"; do
		status=0
		# shellcheck disable=SC2086 # the words are separate arguments
		PATH="${work}/shims:${PATH}" "${script}" ${arguments} >/dev/null 2>&1 || status=$?
		[[ ${status} -eq 2 ]] || fail "'${arguments}': expected exit 2, got ${status}"
	done
	[[ ! -s "${CALLS}" ]] || fail "request sent despite a usage error"
	ok "anything but one full commit SHA is a usage error"
}

# Prints the longest timeout-minutes of a workflow.
longest_job() {
	sed -n 's/^ *timeout-minutes: \([0-9]\{1,\}\)$/\1/p' "$1" | sort -n | tail -n 1
}

# constant <name>: prints a number set at the top of the script.
constant() { sed -n "s/^readonly $1=\([0-9]\{1,\}\)\$/\1/p" "${script}"; }

test_workflow_limits() {
	local minutes ci docker
	minutes=$(($(constant pause_seconds) * $(constant max_polls) / 60))
	ci="$(longest_job "${workflows}/ci.yml")"
	docker="$(longest_job "${workflows}/docker.yml")"
	[[ ${minutes} -ge $((ci + 10)) ]] ||
		fail "waits ${minutes} min, but a CI job may take ${ci} min and has to start first"
	[[ ${docker} -ge $((minutes + 60)) ]] ||
		fail "the Docker job (${docker} min) leaves less than 60 min beside the wait (${minutes} min)"
	ok "the wait outlasts CI, and the Docker job outlasts the wait"
}

write_shims
test_success
test_failure
test_newest_run_decides
test_other_runs_do_not_count
test_limits
test_request_errors
test_usage
test_workflow_limits
echo "all wait_for_ci tests passed"

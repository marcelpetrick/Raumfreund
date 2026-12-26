#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests how localPipeline.sh runs its steps, one after another and in lanes:
# a failure reaches the exit code, a step whose needed step did not pass does
# not run, the summary keeps its order, the output of two failures is not
# mixed, a second run is refused, a lost result fails the run, and an
# interrupted run leaves no process behind. The steps are stubs in a copy of the
# script in a temporary folder.
#
# Usage: tool/tests/test_pipeline_lanes.sh [group]
# Without a group all of them run side by side, each in its own folder.
# Exit codes: 0 passed; 1 assertion failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

if [[ $# -eq 0 ]]; then
	pids=() status=0
	for group in 1-steps 2-results 3-host 4-gates 5-signals 6-stubborn; do
		"${BASH_SOURCE[0]}" "${group}" >"${work}/${group}" 2>&1 &
		pids+=($!)
	done
	for pid in "${pids[@]}"; do wait "${pid}" || status=1; done
	cat "${work}"/*
	exit "${status}"
fi
repo="${work}/repo"
export CALLS="${work}/calls"

fail() {
	echo "not ok - $*" >&2
	sed 's/^/  | /' "${work}/out" >&2 || true
	exit 1
}
ok() { echo "ok   - $*"; }

mkdir -p "${repo}/tool"
cp "${root_dir}/localPipeline.sh" "${repo}/"
git init -q "${repo}"
echo source >"${repo}/source.txt"
mapfile -t steps < <("${repo}/localPipeline.sh" --list)

# A stub notes its start and end, prints 200 lines and fails if FAIL names it.
# STUBBORN ignores TERM; DAEMON leaves a process behind and notes its number.
cat >"${work}/stub" <<'EOF'
#!/usr/bin/env bash
[[ -z "${STUBBORN:-}" ]] || trap '' TERM
if [[ -n "${DAEMON:-}" ]]; then
	setsid sleep 60 >/dev/null 2>&1 &
	echo $! >>"${DAEMON}"
fi
echo "start $1" >>"${CALLS}"
for ((i = 0; i < 200; i++)); do echo "output of $1"; done
[[ -z "${STUB_SECONDS:-}" ]] || sleep "${STUB_SECONDS}"
echo "end $1" >>"${CALLS}"
[[ ",${FAIL:-}," != *",$1,"* ]]
EOF
# Stands in for tool/docker_check.sh and notes its options.
cat >"${repo}/tool/docker_check.sh" <<'EOF'
#!/usr/bin/env bash
echo "docker_check $*" >>"${CALLS}"
EOF
# A fake Flutter that notes where it runs; its tests fail with FLUTTER_FAILS.
cat >"${repo}/tool/flutter.sh" <<'EOF'
#!/usr/bin/env bash
echo "flutter $1 in ${PWD}" >>"${CALLS}"
[[ "$1" == test ]] || exit 0
[[ -z "${FLUTTER_FAILS:-}" ]] || exit 1
mkdir -p coverage && echo "report of ${PWD}" >coverage/lcov.info
EOF
# The real script with every step but docker replaced by the stub.
{
	echo '#!/usr/bin/env bash'
	echo "source '${repo}/localPipeline.sh'"
	for step in "${steps[@]}"; do
		[[ "${step}" == docker ]] || echo "step_${step}() { run_logged ${step} '${work}/stub' ${step}; }"
	done
	echo 'main "$@"'
} >"${work}/pipeline"
chmod +x "${work}/stub" "${work}/pipeline" "${repo}"/tool/*.sh

# run <expected exit> <options>...: runs ${pipeline}.
pipeline="${work}/pipeline"
run() {
	local expected="$1" status=0
	shift
	: >"${CALLS}"
	"${pipeline}" "$@" >"${work}/out" 2>&1 || status=$?
	[[ ${status} -eq ${expected} ]] || fail "$*: expected exit ${expected}, got ${status}"
}

# with_functions <definitions> [pipeline]: writes ${work}/changed, a pipeline
# with these definitions added.
with_functions() {
	{
		sed '$d' "${2:-${work}/pipeline}"
		printf '%s\n' "$1" 'main "$@"'
	} >"${work}/changed"
	chmod +x "${work}/changed"
}

# start <count> <options>...: starts a run in the background, sets pid and waits
# until that many stubs run. Background jobs of a script ignore SIGINT, those of
# a terminal do not; hence env.
start() {
	local count="$1" attempt
	shift
	: >"${CALLS}"
	env --default-signal=INT "${work}/pipeline" "$@" >"${work}/out" 2>&1 &
	pid=$!
	for ((attempt = 0; attempt < 100; attempt++)); do
		[[ "$(grep -c '^start' "${CALLS}")" -lt ${count} ]] || return 0
		sleep 0.1
	done
	fail "the steps did not start"
}

# summary <step>: prints its line without the name.
summary() { sed -n "s/^$1 *: //p" "${work}/out"; }

# line <text>: prints the line number of a call.
line() { grep -nxF "$1" "${CALLS}" | cut -d: -f1; }

test_lists() {
	local listed
	# shellcheck disable=SC2016 # expanded by the inner shell
	listed="$(bash -c 'source "$1" && printf "%s\n" "${FIRST_STEPS[@]}" "${STATIC_LANE[@]}" \
		"${TEST_LANE[@]}" "${ANDROID_LANE[@]}" "${LAST_STEPS[@]}"' _ "${repo}/localPipeline.sh")"
	[[ "$(sort <<<"${listed}")" == "$(printf '%s\n' "${steps[@]}" | sort)" ]] ||
		fail "the lanes do not hold every step exactly once"
	ok "every step is in exactly one lane"
}

test_order() {
	local mode
	for mode in --sequential --parallel; do
		run 0 "${mode}"
		[[ "$(sed -n 's/^\([a-z]*\) *: PASS.*/\1/p' "${work}/out")" == "$(printf '%s\n' "${steps[@]}")" ]] ||
			fail "${mode}: wrong summary"
	done
	ok "the summary lists the steps in the fixed order"

	STUB_SECONDS=1 run 0 --parallel --only fnlen,test,native,sbom,docker
	[[ "$(line 'start test')" -lt "$(line 'end native')" && "$(line 'start fnlen')" -lt "$(line 'end native')" ]] ||
		fail "the lanes did not overlap: $(cat "${CALLS}")"
	[[ "$(line 'end sbom')" -lt "$(grep -n '^docker_check' "${CALLS}" | cut -d: -f1)" ]] ||
		fail "docker did not wait for the lanes"
	[[ -f "${repo}/build/pipeline-test/source.txt" ]] || fail "no copy of the sources for the tests"
	ok "the lanes overlap, docker follows them"

	run 0 --parallel --verbose
	[[ "$(line 'end native')" -lt "$(line 'start test')" ]] || fail "--verbose ran lanes"
	grep -qx 'output of native' "${work}/out" || fail "--verbose does not stream"
	ok "--verbose streams the output of one step after another"
}

test_failures() {
	local mode
	for mode in --sequential --parallel; do
		FAIL="test" run 1 "${mode}"
		[[ "$(summary test)" == FAIL* ]] || fail "${mode}: test is not reported"
		[[ "$(summary coverage)" == "SKIP needs test, which did not pass" ]] || fail "${mode}: coverage"
		[[ "$(summary sbom)" == PASS* ]] || fail "${mode}: another lane was stopped"
		grep -qx '  | output of test' "${work}/out" || fail "${mode}: no captured output"

		FAIL=deps run 1 "${mode}"
		[[ "$(summary privacy)" == SKIP*deps* && "$(summary sbom)" == SKIP*deps* ]] || fail "${mode}: chain"
		! grep -q 'start sbom' "${CALLS}" || fail "${mode}: sbom ran without its input"

		FAIL=privacy run 1 "${mode}" --only privacy,sbom,shell
		[[ "$(summary sbom)" == SKIP*privacy* && "$(summary shell)" == PASS* ]] || fail "${mode}: --only"
		[[ "$(summary docker)" == "SKIP not selected" ]] || fail "${mode}: docker was not skipped"
		run 0 "${mode}" --only sbom,shell
	done
	ok "a failure reaches the exit code and stops only the steps that need it"

	FAIL=fnlen,test,native run 1 --parallel
	[[ "$(grep '^  | output' "${work}/out" | uniq | wc -l)" -eq 3 ]] || fail "mixed output"
	ok "the output of failures in several lanes is not mixed"
}

# The real test step with the fake Flutter.
test_sources_copy() {
	local copy="${repo}/build/pipeline-test" pipeline="${work}/real_test"
	sed '/^step_test()/d' "${work}/pipeline" >"${pipeline}"
	echo '#!/usr/bin/env bash' >"${repo}/tool/generate_coverage_imports.sh"
	chmod +x "${pipeline}" "${repo}"/tool/*.sh
	echo "/ignored.txt" >"${repo}/.gitignore"
	touch "${repo}/ignored.txt" "${repo}/deleted.txt"
	git -C "${repo}" add deleted.txt
	rm "${repo}/deleted.txt"

	run 0 --parallel --only test,native
	grep -qx "flutter test in ${copy}" "${CALLS}" || fail "the tests ran in the shared tree"
	[[ "$(cat "${repo}/coverage/lcov.info")" == "report of ${copy}" ]] || fail "no coverage report"
	[[ -f "${copy}/source.txt" && ! -e "${copy}/ignored.txt" ]] || fail "wrong files in the copy"

	touch "${copy}/removed_test.dart"
	FLUTTER_FAILS=1 run 1 --parallel --only test,native
	[[ ! -e "${copy}/removed_test.dart" ]] || fail "a file of an earlier copy was kept"
	[[ ! -e "${repo}/coverage/lcov.info" ]] || fail "an earlier coverage report was kept"

	run 0 --only test
	[[ "$(cat "${CALLS}")" == "flutter test in ${repo}" ]] || fail "a needless copy was made"
	ok "beside Gradle the tests run in a fresh copy, alone in the tree itself"

	# The first tar copies everything and still fails, as with an unreadable file.
	# shellcheck disable=SC2016 # expanded by the changed pipeline
	with_functions 'tar() { command tar "$@" && [[ "$1" != -C ]]; }' "${pipeline}"
	pipeline="${work}/changed"
	run 1 --parallel --only test,native
	! grep -q '^flutter test' "${CALLS}" || fail "the tests ran in a partial copy"
	ok "a copy that failed is not tested"
}

test_missing_results() {
	local pipeline="${work}/changed"
	# shellcheck disable=SC2016 # expanded by the changed pipeline
	with_functions 'step_native() { kill -KILL "${BASHPID}"; }'
	run 1 --parallel
	[[ "$(summary native)" == "FAIL did not finish" ]] || fail "a dead lane is not reported"

	# A folder in place of the result file makes only this write fail.
	# shellcheck disable=SC2016 # expanded by the changed pipeline
	with_functions 'step_shell() { mkdir "${RESULT_DIR}/shell"; }'
	run 1 --only shell
	[[ "$(summary shell)" == "FAIL did not finish" ]] || fail "a lost result is not reported"
	TMPDIR="${work}/missing" run 3 --only fnlen
	[[ ! -s "${CALLS}" ]] || fail "a step ran without a folder for the results"
	ok "a step without a result fails the run"
}

test_single_run() {
	local pid mode status daemons="${work}/daemons"
	for mode in --sequential --parallel; do
		STUB_SECONDS=2 start 1 "${mode}" --only fnlen,native
		status=0
		"${work}/pipeline" --only shell >"${work}/second" 2>&1 || status=$?
		[[ ${status} -eq 3 ]] || fail "${mode}: expected exit 3 for a second run, got ${status}"
		grep -q 'Another pipeline run is active' "${work}/second" || fail "${mode}: no reason given"
		wait "${pid}" || fail "${mode}: the first run was disturbed"

		: >"${daemons}"
		DAEMON="${daemons}" run 0 "${mode}" --only fnlen,native
		status=0
		"${work}/pipeline" --only shell >"${work}/out" 2>&1 || status=$?
		xargs kill <"${daemons}" || fail "${mode}: the stubs left no process behind"
		[[ ${status} -eq 0 ]] || fail "${mode}: a process left behind holds the lock"
	done
	ok "a second run is refused; a process that outlives a run does not block the next"
}

# expect_lanes <0|1> <cores> <total GiB> <available GiB>: the lanes first ensure
# the SDK when toolchain is not selected, so that call shows whether they ran.
expect_lanes() {
	local pipeline="${work}/changed"
	with_functions "nproc() { echo $2; }
memory_gib() { case \"\$1\" in MemTotal) echo $3 ;; MemAvailable) echo $4 ;; esac; }"
	run 0 --only fnlen,native
	[[ "$(head -1 "${CALLS}" | grep -c '^flutter --ensure')" -eq $1 ]] ||
		fail "$2 cores, $3 GiB, $4 GiB available: expected lanes: $1"
}

test_host_size() {
	expect_lanes 1 8 22 12
	expect_lanes 0 7 64 60
	expect_lanes 0 16 21 20
	! grep -q 'one step after another' "${work}/out" || fail "a small host needs no explanation"
	expect_lanes 0 16 30 11
	grep -q 'one step after another: 11 GiB of memory available' "${work}/out" || fail "no explanation"
	ok "lanes need cores, total and available memory; a shortage is explained"
}

test_script_tests() {
	local name status=0
	mkdir -p "${repo}/tool/tests"
	for name in a b c; do
		printf '#!/bin/sh\necho ran %s\n[ %s != b ]\n' "${name}" "${name}" >"${repo}/tool/tests/test_${name}.sh"
	done
	chmod +x "${repo}"/tool/tests/*.sh
	# shellcheck disable=SC2016 # expanded by the inner shell
	bash -c 'source "$1" && run_script_tests' _ "${repo}/localPipeline.sh" >"${work}/out" 2>&1 || status=$?
	[[ ${status} -ne 0 ]] || fail "a failed script test passed"
	[[ "$(grep -c '^ran ' "${work}/out")" -eq 3 ]] || fail "not every script test ran"
	grep -q '^FAILED: .*/test_b.sh$' "${work}/out" || fail "the failed script test is not named"
	ok "a failed script test fails the step, the others still run"
}

test_image_gates() {
	local mode step
	for mode in --sequential --parallel; do
		run 0 "${mode}"
		grep -qx 'docker_check --skip-dart-gates' "${CALLS}" || fail "${mode}: gates repeated"
		FAIL=format run 1 "${mode}"
		grep -qx 'docker_check ' "${CALLS}" || fail "${mode}: gates skipped after a failure"
	done
	for step in toolchain deps format analyze test coverage; do
		run 0 --sequential --skip "${step}"
		grep -qx 'docker_check ' "${CALLS}" || fail "gates skipped without ${step}"
	done
	run 0 --only docker
	grep -qx 'docker_check ' "${CALLS}" || fail "an earlier run counted for the gates"
	ok "the image skips the Dart gates only after all of them passed in this run"
}

# interrupt <signal>...: sends them, a second apart, to a run with three lanes.
interrupt() {
	local pid status=0 signal
	STUB_SECONDS=30 start 3 --parallel --only fnlen,test,native
	pgrep -f "${work}/stub" >/dev/null || fail "no running stub found"
	for signal in "$@"; do
		kill "-${signal}" "${pid}" || fail "$*: the run ended too early"
		sleep 1
	done
	wait "${pid}" || status=$?
	[[ ${status} -eq 130 ]] || fail "$*: expected exit 130, got ${status}"
	! pgrep -f "${work}/stub" >/dev/null || fail "$*: steps still run after the interruption"
}

test_signals() {
	interrupt INT
	interrupt TERM
	interrupt HUP
	ok "Ctrl-C and the other signals end the lanes and their tools"
}

test_stubborn_tool() {
	STUBBORN=1 interrupt INT INT
	ok "a tool that ignores the signal is killed, also after a second Ctrl-C"
}

# Separate commands: "&&" would turn "set -e" off inside the tests.
case "$1" in
1-steps)
	test_lists
	test_order
	test_failures
	;;
2-results)
	test_sources_copy
	test_missing_results
	test_single_run
	;;
3-host)
	test_host_size
	test_script_tests
	;;
4-gates) test_image_gates ;;
5-signals) test_signals ;;
6-stubborn) test_stubborn_tool ;;
*) echo "unknown group '$1'" >&2 && exit 1 ;;
esac

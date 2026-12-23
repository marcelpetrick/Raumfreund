#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_publish_image.sh – tests tool/publish_image.sh with docker, git and
# sleep shims (retries, tag order, digest output, "latest" only for the head
# of main) and how .github/workflows/docker.yml uses it. Nothing is pushed.
#
# Usage:   tool/tests/test_publish_image.sh
# Exit codes: 0 all tests passed, 1 first failure or missing project venv.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${root_dir}/tool/publish_image.sh"
python="${root_dir}/.toolchain/venv/bin/python"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export CALLS="${work}/calls.log" FAILURES="${work}/failures"
export DIGESTS="${work}/digests" HEAD_LINE="${work}/head"

image="ghcr.io/example/app"
digest="sha256:$(printf 'a%.0s' {1..64})"
other="sha256:$(printf 'b%.0s' {1..64})"
tags="${image}:latest
${image}:sha-1234567
${image}:1.2.3"

fail() {
	echo "not ok - $*" >&2
	exit 1
}
ok() { echo "ok   - $*"; }

# Each shim logs its call; while the counter in FAILURES is above 0, a push or
# ls-remote uses one up and fails.
write_shims() {
	mkdir -p "${work}/shims"
	cat >"${work}/shims/flaky" <<'EOF'
#!/usr/bin/env bash
left="$(cat "${FAILURES}")"
[[ "${left}" -gt 0 ]] || exit 0
echo $((left - 1)) >"${FAILURES}"
echo "temporary registry error" >&2
exit 1
EOF
	cat >"${work}/shims/docker" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == inspect ]]; then cat "${DIGESTS}" && exit 0; fi
echo "docker $*" >>"${CALLS}"
echo "progress of $*"
flaky
EOF
	cat >"${work}/shims/git" <<'EOF'
#!/usr/bin/env bash
echo "git $*" >>"${CALLS}"
flaky && cat "${HEAD_LINE}"
EOF
	cat >"${work}/shims/sleep" <<'EOF'
#!/usr/bin/env bash
echo "sleep $*" >>"${CALLS}"
EOF
	chmod +x "${work}"/shims/*
}

# run <failures> <expected exit> <arguments…>: output in ${out}, messages in
# ${work}/stderr, calls in ${CALLS}.
run() {
	local failures="$1" expected="$2" status=0
	shift 2
	echo "${failures}" >"${FAILURES}"
	: >"${CALLS}"
	out="$(PATH="${work}/shims:${PATH}" "${script}" "$@" <<<"${tags}" 2>"${work}/stderr")" ||
		status=$?
	[[ "${status}" -eq "${expected}" ]] ||
		fail "$*: expected exit ${expected}, got ${status}: $(cat "${work}/stderr")"
}

expect_calls() {
	[[ "$(cat "${CALLS}")" == "$1" ]] || fail "unexpected calls: $(cat "${CALLS}")"
}

test_versioned() {
	run 0 0 versioned "${image}"
	expect_calls "docker push ${image}:sha-1234567
docker push ${image}:1.2.3"
	[[ "${out}" == "${digest}" ]] || fail "output is not just the digest: ${out}"
	ok "versioned tags are pushed in order, latest is not, the digest is printed"

	run 2 0 versioned "${image}"
	expect_calls "docker push ${image}:sha-1234567
sleep 10
docker push ${image}:sha-1234567
sleep 20
docker push ${image}:sha-1234567
docker push ${image}:1.2.3"
	[[ "${out}" == "${digest}" ]] || fail "wrong digest after a retry: ${out}"
	ok "a transient failure is retried with a growing pause"

	run 99 1 versioned "${image}"
	[[ "$(grep -c '^docker push' "${CALLS}")" -eq 3 ]] || fail "not three attempts"
	[[ -z "${out}" ]] || fail "digest printed after a failed push"
	ok "a permanent failure fails after three attempts without a digest"
}

test_digest_problems() {
	echo "app@${other}" >"${DIGESTS}"
	run 0 1 versioned "${image}"
	printf '%s@%s\n' "${image}" "${digest}" "${image}" "${other}" >"${DIGESTS}"
	run 0 1 versioned "${image}"
	[[ -z "${out}" ]] || fail "ambiguous digest printed"
	printf '%s\n' "app@${other}" "${image}@${digest}" >"${DIGESTS}"
	ok "a missing or ambiguous digest fails"
}

test_latest() {
	run 0 0 latest "${image}" c0ffee
	expect_calls "git ls-remote --exit-code origin refs/heads/main
docker push ${image}:latest"
	ok "the head of main moves latest"

	run 0 0 latest "${image}" 01dc0de
	! grep -q '^docker' "${CALLS}" || fail "older commit pushed latest"
	grep -q 'not the head of main' "${work}/stderr" || fail "no reason given"
	ok "an older commit leaves latest alone and succeeds"

	run 99 1 latest "${image}" c0ffee
	! grep -q '^docker' "${CALLS}" || fail "latest pushed without a known head"
	: >"${HEAD_LINE}"
	run 0 1 latest "${image}" c0ffee
	printf 'c0ffee\trefs/heads/main\n' >"${HEAD_LINE}"
	ok "an unknown head of main fails instead of being skipped"

	run 1 0 latest "${image}" c0ffee
	[[ "$(tail -1 "${CALLS}")" == "docker push ${image}:latest" ]] || fail "no push after a retry"
	tags="${image}:1.2.3" run 0 0 latest "${image}" c0ffee
	expect_calls ""
	ok "a build without the latest tag leaves latest alone"
}

test_latest_push_failure() {
	# Only the push fails: the head lookup must not use up the failures.
	cat >"${work}/shims/git" <<'EOF'
#!/usr/bin/env bash
cat "${HEAD_LINE}"
EOF
	run 99 1 latest "${image}" c0ffee
	[[ "$(grep -c '^docker push' "${CALLS}")" -eq 3 ]] || fail "latest not tried three times"
	ok "a permanent failure of latest fails the job"
}

test_usage() {
	run 0 2
	run 0 2 versioned
	run 0 2 latest "${image}"
	run 0 2 latest "${image}" ""
	run 0 2 other "${image}"
	tags="" run 0 2 versioned "${image}"
	tags="${image}:latest" run 0 2 versioned "${image}"
	tags="ghcr.io/example/other:1" run 0 2 versioned "${image}"
	expect_calls ""
	ok "usage errors and unusable tag lists are rejected before any push"
}

# The order of the workflow steps is what keeps an unchecked tag, a commit with
# failed CI or an unattested image away from the registry.
test_workflow() {
	[[ -x "${python}" ]] || fail "project venv missing (run tool/install_tools.sh)"
	"${python}" -I - "${root_dir}/.github/workflows/docker.yml" <<'EOF' || fail "docker.yml"
import sys

import yaml

with open(sys.argv[1], encoding="utf-8") as handle:
    jobs = yaml.safe_load(handle)["jobs"]
assert list(jobs) == ["image"], "another job could publish without the wait"
steps = jobs["image"]["steps"]


def find(text):
    hits = [i for i, step in enumerate(steps) if text in yaml.safe_dump(step, width=10**6)]
    assert len(hits) == 1, f"{text}: steps {hits}"
    return hits[0]


order = [
    find("tool/check_release_version.sh"),
    find("target: toolchain"),
    find("load: true"),
    find("tool/docker_check.sh"),
    find("tool/wait_for_ci.sh"),
    find("docker/login-action"),
    find("tool/publish_image.sh versioned"),
    find("actions/attest-build-provenance"),
    find("tool/publish_image.sh latest"),
]
assert order == sorted(order), f"wrong step order: {order}"
assert find("cache-to") == find("target: toolchain"), "only the toolchain step exports the cache"
for step in steps[find("tool/wait_for_ci.sh") :]:
    condition = step.get("if")
    assert condition == "github.event_name != 'pull_request'", f"condition of {step}"
permissions = jobs["image"]["permissions"]
assert permissions.get("actions") == "read", "the wait cannot read the CI runs"
metadata = steps[find("docker/metadata-action")]["with"]
assert metadata["flavor"].split() == ["latest=false"], "version tags must not move latest"
EOF
	ok "the workflow checks, builds, verifies, waits for CI, pushes, attests, then moves latest"
}

write_shims
printf '%s\n' "app@${other}" "${image}@${digest}" >"${DIGESTS}"
printf 'c0ffee\trefs/heads/main\n' >"${HEAD_LINE}"
test_versioned
test_digest_problems
test_latest
test_latest_push_failure
test_usage
test_workflow
echo "all publish_image tests passed"

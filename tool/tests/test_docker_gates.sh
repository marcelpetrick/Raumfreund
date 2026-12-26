#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests the build argument DART_GATES: a plain image build and a plain
# tool/docker_check.sh run the Dart gates, only the exact value "skip" leaves
# them out, and any other value or a failed gate stops the build. Uses the
# command of docker/Dockerfile with a stub pipeline and a docker shim; no image
# is built.
#
# Usage: tool/tests/test_docker_gates.sh
# Exit codes: 0 passed; 1 assertion failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
dockerfile="${root_dir}/docker/Dockerfile"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export CALLS="${work}/calls"

fail() { echo "not ok - $*" >&2 && exit 1; }
ok() { echo "ok   - $*"; }

mkdir "${work}/shims"
cat >"${work}/localPipeline.sh" <<'EOF'
#!/usr/bin/env bash
echo "gates $*" >>"${CALLS}"
exit "${GATES_EXIT:-0}"
EOF
# Notes the build and fails it, which ends docker_check.sh.
cat >"${work}/shims/docker" <<'EOF'
#!/usr/bin/env bash
echo "docker $*" >>"${CALLS}"
exit 1
EOF
chmod +x "${work}/localPipeline.sh" "${work}/shims/docker"

grep -qx 'ARG DART_GATES=run' "${dockerfile}" || fail "a plain build does not run the gates"
ok "a plain image build runs the Dart gates"

# The RUN command that evaluates the argument, without the word RUN.
sed -n '/^RUN case .*DART_GATES/,/^ *esac$/p' "${dockerfile}" | sed '1s/^RUN //' >"${work}/command"
[[ -s "${work}/command" ]] || fail "the command was not found in docker/Dockerfile"

# expect <value> <exit> <calls>
expect() {
	local status=0
	: >"${CALLS}"
	(cd "${work}" && DART_GATES="$1" sh "${work}/command" >/dev/null 2>&1) || status=$?
	[[ ${status} -eq $2 && "$(cat "${CALLS}")" == "$3" ]] ||
		fail "DART_GATES='$1': exit ${status}, calls '$(cat "${CALLS}")'"
}
gates="gates --only toolchain,deps,format,analyze,test,coverage"
expect run 0 "${gates}"
expect skip 0 ""
expect "" 1 ""
expect Skip 1 ""
GATES_EXIT=1 expect run 1 "${gates}"
ok "only 'skip' leaves the gates out; a failed gate stops the build"

# expect_build <argument of the build> <options of docker_check.sh>...
expect_build() {
	local wanted="$1"
	shift
	: >"${CALLS}"
	! PATH="${work}/shims:${PATH}" "${root_dir}/tool/docker_check.sh" "$@" >/dev/null 2>&1 ||
		fail "a failed image build passed"
	grep -q -- "^docker build .*--build-arg DART_GATES=${wanted} " "${CALLS}" ||
		fail "docker_check.sh $*: $(cat "${CALLS}")"
}
expect_build run
expect_build skip --skip-dart-gates
ok "docker_check.sh skips the gates only when asked"

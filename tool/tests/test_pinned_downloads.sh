#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests that flutter.sh and install_tools.sh use only downloads and SDKs that
# match their pins. Copies of the scripts run in temporary repositories with a
# curl shim: nothing is downloaded or installed.
#
# Usage:   tool/tests/test_pinned_downloads.sh
# Exit codes: 0 all tests passed, 1 first failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
repo="${work}/repo"
shims="${work}/shims"
calls="${work}/calls.log"
unset RAUMFREUND_FLUTTER_ROOT

fail() {
	echo "not ok - $*" >&2
	exit 1
}

# write_shim <name>: an executable stub with the script body from stdin.
write_shim() {
	{
		echo '#!/usr/bin/env bash'
		cat
	} >"${shims}/$1"
	chmod +x "${shims}/$1"
}

setup() {
	mkdir -p "${repo}/tool/node" "${shims}"
	cp "${root_dir}/tool/flutter.sh" "${root_dir}/tool/install_tools.sh" "${repo}/tool/"
	cp "${root_dir}/tool/requirements-dev.in" "${root_dir}/tool/requirements-dev.txt" "${repo}/tool/"
	cp "${root_dir}/tool/node/package.json" "${root_dir}/tool/node/package-lock.json" \
		"${repo}/tool/node/"
	echo 9.9.9 >"${repo}/.flutter-version"
	printf '%064d\n' 1 >"${repo}/.flutter-sha256"
	# Every download "succeeds" with content that matches no pin.
	write_shim curl <<'EOF'
echo "curl $*" >>"${CALLS}"
while [[ $# -gt 0 ]]; do
	[[ "$1" != -o ]] || echo tampered >"$2"
	shift
done
EOF
	write_shim uname <<'EOF'
if [[ "$1" == -s ]]; then echo Linux; else echo "${FAKE_MACHINE:-x86_64}"; fi
EOF
	write_shim node <<'EOF'
echo v24.0.0
EOF
	write_shim java </dev/null
	write_shim npm <<'EOF'
echo "npm $*" >>"${CALLS}"
EOF
}

# run <name> <expected exit> <message> <command...>
run() {
	local name="$1" want="$2" message="$3" status=0 out
	shift 3
	: >"${calls}"
	out="$(PATH="${shims}:${PATH}" CALLS="${calls}" "$@" 2>&1)" || status=$?
	[[ "${status}" -eq "${want}" ]] || fail "${name}: expected exit ${want}, got ${status}: ${out}"
	grep -qF -- "${message}" <<<"${out}" || fail "${name}: no '${message}' in: ${out}"
	echo "ok   - ${name}"
}

# fake_sdk <directory> <version>: an SDK whose flutter reports its arguments.
fake_sdk() {
	mkdir -p "$1/bin"
	echo "$2" >"$1/version"
	printf '#!/usr/bin/env bash\necho "flutter $*"\n' >"$1/bin/flutter"
	chmod +x "$1/bin/flutter"
}

test_flutter() {
	local sdk="${work}/sdk"
	fake_sdk "${sdk}" 9.9.8
	run "a given SDK of another version is refused" 2 "is not Flutter 9.9.9" \
		env RAUMFREUND_FLUTTER_ROOT="${sdk}" "${repo}/tool/flutter.sh" test
	[[ ! -s "${calls}" && -x "${sdk}/bin/flutter" ]] || fail "the given SDK was replaced"
	fake_sdk "${sdk}" 9.9.9
	run "a given SDK of the pinned version is used" 0 "flutter --suppress-analytics test" \
		env RAUMFREUND_FLUTTER_ROOT="${sdk}" "${repo}/tool/flutter.sh" test
	run "a tampered SDK archive is rejected" 2 "Checksum mismatch for Flutter 9.9.9" \
		"${repo}/tool/flutter.sh" --ensure
	[[ ! -e "${repo}/.toolchain/flutter" ]] || fail "a rejected archive was installed"
}

test_install_tools() {
	local tools="${repo}/tool/install_tools.sh"
	run "--check reports missing tools" 1 "missing or not at the pinned version" "${tools}" --check
	[[ ! -s "${calls}" ]] || fail "--check downloaded or installed: $(cat "${calls}")"
	run "a tampered tool download is rejected" 2 "SHA-256 mismatch" "${tools}"
	[[ -z "$(ls -A "${repo}/.toolchain/bin" 2>/dev/null)" ]] || fail "a rejected tool was installed"
	[[ -z "$(find "${repo}/.toolchain" -type f)" ]] || fail "a rejected download was kept"
	! grep -q '^npm ' "${calls}" || fail "the installation went on after a mismatch"
	run "another platform is refused" 2 "only Linux x86_64" env FAKE_MACHINE=aarch64 "${tools}"
	[[ ! -s "${calls}" ]] || fail "downloaded on an unsupported platform"
}

setup
test_flutter
test_install_tools
echo "all pinned download tests passed"

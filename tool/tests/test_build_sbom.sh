#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests build_sbom.sh in a temporary repository with a stub generator and a
# stub validator: arguments, exit codes, and that no invalid or outdated SBOM
# stays behind. The real generator and validator are tested together in
# tool/license_inventory/tests/test_generate_sbom.py.
# Usage: tool/tests/test_build_sbom.sh
# Exit codes: 0 passed; 1 assertion/script failure.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/build_sbom.sh"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
repo="${work}/repo"
output="${repo}/reports/app.spdx.json"
report="${repo}/build/app/outputs/sdk-dependencies/release/sdkDependencies.txt"
python="${repo}/.toolchain/venv/bin/python"
export RAUMFREUND_ROOT="${repo}"
mkdir -p "$(dirname "${report}")" "$(dirname "${python}")" "${repo}/tool/license_inventory"
touch "${report}" "${repo}/app.apk"

# The generator writes its arguments into the SBOM.
cat >"${repo}/tool/license_inventory/generate_sbom.py" <<'EOF'
import os
import pathlib
import sys

if os.environ.get("FAKE_GENERATOR_FAILS"):
    sys.exit("inputs differ")
target = pathlib.Path(sys.argv[sys.argv.index("--output") + 1])
target.write_text(" ".join(sys.argv[1:]), encoding="utf-8")
print("SBOM: 7 packages")
EOF
# "-I -c import" is the tool check, "-I -m … --infile FILE" the validation.
cat >"${python}" <<'EOF'
#!/usr/bin/env bash
[[ "$2" != -c ]] || exit "${FAKE_NO_VALIDATOR:-0}"
[[ -s "${!#}" && -z "${FAKE_INVALID:-}" ]]
EOF
chmod +x "${python}"
git init -q "${repo}"
printf '/build\n/reports\n/.toolchain\n' >"${repo}/.gitignore"
git -C "${repo}" add .
GIT_COMMITTER_DATE='2026-01-02T03:04:05Z' git -C "${repo}" -c user.name=test -c user.email=test@example.org \
	-c commit.gpgsign=false commit -qm test
commit="$(git -C "${repo}" rev-parse HEAD)"

# expect <case> <exit> <message> <command and env...>
expect() {
	local name="$1" want="$2" message="$3" out status=0
	shift 3
	out="$(env "$@" 2>&1)" || status=$?
	if [[ ${status} -ne ${want} ]] || ! grep -qF -- "${message}" <<<"${out}"; then
		echo "not ok - ${name}: want exit ${want} '${message}', got ${status}: ${out}" >&2
		exit 1
	fi
	echo "ok   - ${name}"
}
fail() { echo "not ok - $*" >&2 && exit 1; }

# No SBOM may remain, neither the older one nor a draft.
expect_no_sbom() { [[ -z "$(ls -A "$(dirname "${output}")")" ]] || fail "files left after $1"; }

expect "valid SBOM is written" 0 "SBOM: 7 packages, valid SPDX: reports/app.spdx.json" \
	"${script}" --artifact "${repo}/app.apk" --output "${output}"
grep -qF -- "--commit ${commit} --commit-time 1767323045 " "${output}" || fail "wrong commit or date"
grep -qF -- "--artifact ${repo}/app.apk" "${output}" || fail "artifact not passed on"
[[ "$(ls -A "$(dirname "${output}")")" == app.spdx.json ]] || fail "draft left behind"
ok_sbom="$(<"${output}")"

echo change >"${repo}/new.txt"
expect "uncommitted changes are marked" 0 "valid SPDX" "${script}" --output "${output}"
grep -qF -- "--commit ${commit}-dirty " "${output}" || fail "dirty checkout not marked"
rm "${repo}/new.txt"

echo "${ok_sbom}" >"${output}"
expect "invalid SBOM fails" 1 "not valid SPDX" FAKE_INVALID=1 "${script}" --output "${output}"
expect_no_sbom "a failed validation"
echo "${ok_sbom}" >"${output}"
expect "generator error fails" 1 "inputs differ" FAKE_GENERATOR_FAILS=1 "${script}" --output "${output}"
expect_no_sbom "a failed generation"

expect "tool check passes" 0 "" "${script}" --check
expect "missing validator" 2 "run tool/install_tools.sh" FAKE_NO_VALIDATOR=1 "${script}" --check
expect "missing validator stops the run" 2 "run tool/install_tools.sh" \
	FAKE_NO_VALIDATOR=1 "${script}" --output "${output}"
expect "wrong file name" 2 "must name a .spdx.json file" "${script}" --output "${repo}/sbom.json"
expect "missing output" 2 "must name a .spdx.json file" "${script}"
expect "unknown argument" 2 "--output" "${script}" --bogus
expect "help" 0 "Usage:" "${script}" --help
rm "${report}"
expect "no release build" 2 "build the release APK first" "${script}" --output "${output}"

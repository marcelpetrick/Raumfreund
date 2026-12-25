#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests build_sbom.sh in a temporary repository with a stub generator and a
# stub validators: arguments, exit codes, and that both files or neither appear and
# no invalid or outdated SBOM stays behind. The real generator and validators are
# tested together in
# tool/license_inventory/tests/test_generate_sbom.py.
# Usage: tool/tests/test_build_sbom.sh
# Exit codes: 0 passed; 1 assertion/script failure.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/build_sbom.sh"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
repo="${work}/repo"
output="${repo}/reports/app.spdx.json"
cyclonedx="${repo}/reports/app.cdx.json"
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
second = pathlib.Path(sys.argv[sys.argv.index("--cyclonedx") + 1])
second.write_text("cyclonedx", encoding="utf-8")
print("SBOM: 7 packages")
EOF
# "-I -c import" and "-I validate_cyclonedx.py --check" are the tool checks,
# "-I -m … --infile FILE" and "-I validate_cyclonedx.py FILE" the validations.
cat >"${python}" <<'EOF'
#!/usr/bin/env bash
[[ "$2" != -c ]] || exit "${FAKE_NO_VALIDATOR:-0}"
if [[ "$2" == */validate_cyclonedx.py ]]; then
	[[ "$3" != --check ]] || exit "${FAKE_NO_CYCLONEDX:-0}"
	[[ -s "$3" && "$3" == *.cdx.json && -z "${FAKE_INVALID_CYCLONEDX:-}" ]] || exit 1
	# The second file then cannot be moved into place.
	[[ -z "${FAKE_DRAFT_LOST:-}" ]] || rm "$3"
else
	[[ -s "${!#}" && -z "${FAKE_INVALID:-}" ]]
fi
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

# No SBOM may remain, neither the older ones nor a draft.
expect_no_sbom() { [[ -z "$(ls -A "$(dirname "${output}")")" ]] || fail "files left after $1"; }

expect "valid SBOMs are written" 0 \
	"SBOM: 7 packages, valid SPDX: reports/app.spdx.json, valid CycloneDX: reports/app.cdx.json" \
	"${script}" --artifact "${repo}/app.apk" --output "${output}"
grep -qF -- "--commit ${commit} --commit-time 1767323045 " "${output}" || fail "wrong commit or date"
grep -qF -- "--artifact ${repo}/app.apk" "${output}" || fail "artifact not passed on"
[[ "$(ls -A "$(dirname "${output}")")" == $'app.cdx.json\napp.spdx.json' ]] ||
	fail "want both SBOMs and no draft"
ok_sbom="$(<"${output}")"
# Puts an outdated pair where the next run writes.
old_sboms() { echo "${ok_sbom}" >"${output}" && echo old >"${cyclonedx}"; }

echo change >"${repo}/new.txt"
expect "uncommitted changes are marked" 0 "valid SPDX" "${script}" --output "${output}"
grep -qF -- "--commit ${commit}-dirty " "${output}" || fail "dirty checkout not marked"
rm "${repo}/new.txt"

old_sboms
expect "invalid SPDX fails" 1 "not valid SPDX" FAKE_INVALID=1 "${script}" --output "${output}"
expect_no_sbom "a failed SPDX validation"
old_sboms
expect "invalid CycloneDX fails" 1 "not valid CycloneDX" FAKE_INVALID_CYCLONEDX=1 \
	"${script}" --output "${output}"
expect_no_sbom "a failed CycloneDX validation"
old_sboms
expect "generator error fails" 1 "inputs differ" FAKE_GENERATOR_FAILS=1 "${script}" --output "${output}"
expect_no_sbom "a failed generation"

expect "tool check passes" 0 "" "${script}" --check
expect "missing validator" 2 "run tool/install_tools.sh" FAKE_NO_VALIDATOR=1 "${script}" --check
expect "missing CycloneDX validator" 2 "the CycloneDX validator is missing" \
	FAKE_NO_CYCLONEDX=1 "${script}" --check
expect "missing validator stops the run" 2 "run tool/install_tools.sh" \
	FAKE_NO_VALIDATOR=1 "${script}" --output "${output}"
expect "wrong file name" 2 "must name a .spdx.json file" "${script}" --output "${repo}/sbom.json"
expect "missing output" 2 "must name a .spdx.json file" "${script}"
expect "unknown argument" 2 "--output" "${script}" --bogus
expect "help" 0 "Usage:" "${script}" --help
old_sboms
expect "half a pair is removed" 1 "cannot put both SBOMs in place" FAKE_DRAFT_LOST=1 \
	"${script}" --output "${output}"
expect_no_sbom "a failed second move"

rm "${report}"
expect "no release build" 2 "build the release APK first" "${script}" --output "${output}"

#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests check_secrets.sh in a temporary repository with a stub gitleaks: which
# files reach the scan, deleted files, and the status of a finding.
# Usage: tool/tests/test_check_secrets.sh
# Exit codes: 0 passed; 1 assertion/script failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
repo="${work}/repo"
export SCANNED="${work}/scanned.txt"

fail() { echo "not ok - $*" >&2 && exit 1; }
ok() { echo "ok   - $*"; }

mkdir -p "${repo}/tool" "${repo}/.toolchain/bin"
cp "${root_dir}/tool/check_secrets.sh" "${repo}/tool/"
cat >"${repo}/.toolchain/bin/gitleaks" <<'EOF'
#!/usr/bin/env bash
# "dir" lists the scanned files; FAKE_FINDING makes that scan fail.
[[ "$1" == dir ]] || exit 0
(cd "${!#}" && find . -type f | sort) >"${SCANNED}"
[[ -z "${FAKE_FINDING:-}" ]]
EOF
chmod +x "${repo}/.toolchain/bin/gitleaks"
git init -q "${repo}"
echo '/.toolchain' >"${repo}/.gitignore"
touch "${repo}/a.txt" "${repo}/zz.txt"
git -C "${repo}" add .gitignore a.txt zz.txt tool

"${repo}/tool/check_secrets.sh" || fail "clean repository rejected"
grep -qx './zz.txt' "${SCANNED}" || fail "tracked file not scanned"
! grep -q 'toolchain' "${SCANNED}" || fail "ignored files scanned"
ok "tracked files are scanned, ignored ones are not"

# zz.txt is the last path git lists; it is deleted but still in the index.
rm "${repo}/zz.txt"
"${repo}/tool/check_secrets.sh" || fail "deleted, unstaged last file stops the scan"
grep -qx './a.txt' "${SCANNED}" || fail "remaining file not scanned"
ok "a deleted, unstaged last file is skipped"

if FAKE_FINDING=1 "${repo}/tool/check_secrets.sh"; then
	fail "finding ignored"
fi
ok "a finding fails the check"

rm "${repo}/.toolchain/bin/gitleaks"
status=0
"${repo}/tool/check_secrets.sh" 2>/dev/null || status=$?
[[ ${status} -eq 2 ]] || fail "missing gitleaks must exit 2, got ${status}"
ok "missing gitleaks is reported with exit 2"

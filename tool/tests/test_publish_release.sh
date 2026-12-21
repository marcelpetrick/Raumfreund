#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_publish_release.sh – tests tool/publish_release.sh with a gh shim:
# vX.Y.Z tags publish normally; prerelease and other tags are rejected before
# gh runs (policy in tool/lib/release_tag.sh). Nothing is published.
#
# Usage:   tool/tests/test_publish_release.sh
# Exit codes: 0 all tests passed, 1 first failure.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/publish_release.sh"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
calls="${work}/calls.log"
mkdir -p "${work}/shims" "${work}/dist"
printf '#!/usr/bin/env bash\necho "gh $*" >>"%s"\n' "${calls}" >"${work}/shims/gh"
chmod +x "${work}/shims/gh"
echo notes >"${work}/notes.md"
echo apk >"${work}/dist/raumfreund-1.2.3.apk"

fail() {
	echo "not ok - $*" >&2
	exit 1
}

# publish <tag> <expected exit>: runs the script and leaves the gh call in calls.
publish() {
	local status=0
	: >"${calls}"
	PATH="${work}/shims:${PATH}" "${script}" "$1" "${work}/notes.md" "${work}/dist" \
		>/dev/null 2>&1 || status=$?
	[[ "${status}" -eq "$2" ]] || fail "$1: expected exit $2, got ${status}"
}

publish v1.2.3 0
grep -q 'gh release create v1.2.3 .*--verify-tag' "${calls}" || fail "stable tag not published"
! grep -q -- '--prerelease' "${calls}" || fail "stable tag published as prerelease"
echo "ok   - stable tag is a normal release"

publish v1.3.0-rc.1 2
[[ ! -s "${calls}" ]] || fail "prerelease tag reached gh: $(cat "${calls}")"
echo "ok   - prerelease tag is rejected before gh"

publish 1.2.3 2
[[ ! -s "${calls}" ]] || fail "invalid tag reached gh"
echo "ok   - invalid tag is rejected before gh"
echo "all publish_release tests passed"

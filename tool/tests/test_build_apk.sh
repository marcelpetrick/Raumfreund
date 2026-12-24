#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# test_build_apk.sh – tests tool/build_apk.sh using a throw-away git repository
# with stub flutter and version tools. Commit identity: a clean tree embeds the
# commit, uncommitted or untracked changes add "-dirty", and an enclosing
# repository never marks a nested checkout dirty. Also the artifact names
# (debug-signed or not, --aab), their checksums and VERSION, that a failed build
# leaves no earlier artifacts, and that an unknown argument builds nothing.
#
# Usage:   tool/tests/test_build_apk.sh
# Exit codes: 0 all tests passed, 1 first failure.
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/build_apk.sh"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
repo="${work}/repo"
plain="${work}/plain"
calls="${work}/calls.log"

fail() {
	echo "not ok - $*" >&2
	exit 1
}

# Creates the stub tools build_apk.sh calls below the given root.
write_stubs() {
	mkdir -p "$1/tool"
	printf '#!/usr/bin/env bash\necho 1.2.3+45\n' >"$1/tool/bump_version.sh"
	cat >"$1/tool/flutter.sh" <<'EOF'
#!/usr/bin/env bash
echo "flutter $*" >>"${CALLS}"
[[ "${FAKE_BUILD_FAILS:-}" != 1 ]] || exit 1
if [[ "$2" == appbundle ]]; then
	mkdir -p build/app/outputs/bundle/release && echo aab >build/app/outputs/bundle/release/app-release.aab
else
	mkdir -p build/app/outputs/flutter-apk && echo apk >build/app/outputs/flutter-apk/app-release.apk
fi
EOF
	chmod +x "$1/tool/bump_version.sh" "$1/tool/flutter.sh"
	printf '/build/\n/dist/\n*.log\n' >"$1/.gitignore"
}

# expect_commit <name> <root> <expected GIT_COMMIT> [build_apk arguments...]
expect_commit() {
	local name="$1" root="$2" want="$3"
	shift 3
	: >"${calls}"
	CALLS="${calls}" RAUMFREUND_ROOT="${root}" "${script}" "$@" >/dev/null 2>&1 ||
		fail "${name}: build_apk.sh failed"
	grep -qx -- "flutter build apk --release --dart-define=GIT_COMMIT=${want}" "${calls}" ||
		fail "${name}: want GIT_COMMIT=${want}, got $(cat "${calls}")"
	echo "ok   - ${name}"
}

write_stubs "${repo}"
echo one >"${repo}/source.txt"
git -C "${repo}" init -q
git -C "${repo}" add -A
git -C "${repo}" -c user.email=t@t -c user.name=t commit -qm init
head="$(git -C "${repo}" rev-parse --short=12 HEAD)"

expect_commit "clean tree embeds the commit" "${repo}" "${head}"
echo ignored >"${repo}/build.log"
expect_commit "ignored files keep the tree clean" "${repo}" "${head}"
expect_commit "explicit commit on a clean tree" "${repo}" abc123 --commit abc123
echo two >"${repo}/source.txt"
expect_commit "tracked change marks the build dirty" "${repo}" "${head}-dirty"
expect_commit "explicit commit is marked dirty too" "${repo}" abc123-dirty --commit abc123
expect_commit "an existing dirty marker is not repeated" "${repo}" abc123-dirty --commit abc123-dirty
expect_commit "unknown stays unknown" "${repo}" unknown --commit unknown
git -C "${repo}" checkout -q -- source.txt
echo new >"${repo}/new.txt"
expect_commit "untracked file marks the build dirty" "${repo}" "${head}-dirty"

write_stubs "${plain}"
GIT_CEILING_DIRECTORIES="${work}" expect_commit "no repository keeps the given commit" "${plain}" abc123 --commit abc123

# A checkout inside another repository whose tracked file is modified; the
# nested directory is also untracked there, so the outer one is dirty twice.
outer="${work}/outer"
mkdir -p "${outer}" && echo one >"${outer}/outer.txt"
git -C "${outer}" init -q && git -C "${outer}" add -A
git -C "${outer}" -c user.email=t@t -c user.name=t commit -qm outer
echo two >"${outer}/outer.txt"
write_stubs "${outer}/archive"
expect_commit "outer repository does not mark a plain nested checkout dirty" \
	"${outer}/archive" abc123 --commit abc123
write_stubs "${outer}/nested"
git -C "${outer}/nested" init -q && git -C "${outer}/nested" add -A
git -C "${outer}/nested" -c user.email=t@t -c user.name=t commit -qm nested
expect_commit "outer repository does not mark a nested clean repository dirty" \
	"${outer}/nested" "$(git -C "${outer}/nested" rev-parse --short=12 HEAD)"
# expect_dist <name> <expected files, sorted> [build_apk arguments...]: dist
# holds exactly these, and SHA256SUMS covers the artifacts.
expect_dist() {
	local name="$1" want="$2" got
	shift 2
	CALLS="${calls}" RAUMFREUND_ROOT="${repo}" "${script}" "$@" >/dev/null 2>&1 ||
		fail "${name}: build_apk.sh failed"
	got="$(cd "${repo}/dist" && LC_ALL=C && printf '%s ' *)"
	[[ "${got% }" == "${want}" ]] || fail "${name}: dist holds '${got% }'"
	(cd "${repo}/dist" && sha256sum -c --strict --quiet SHA256SUMS) || fail "${name}: bad checksums"
	[[ "$(cat "${repo}/dist/VERSION")" == 1.2.3+45 ]] || fail "${name}: VERSION"
	echo "ok   - ${name}"
}

expect_dist "without a signing key the APK is named debug-signed" \
	"SHA256SUMS VERSION raumfreund-1.2.3-debugsigned.apk"
mkdir -p "${repo}/android" && : >"${repo}/android/key.properties"
expect_dist "with a signing key, --aab adds the app bundle" \
	"SHA256SUMS VERSION raumfreund-1.2.3.aab raumfreund-1.2.3.apk" --aab
grep -q 'raumfreund-1.2.3.aab$' "${repo}/dist/SHA256SUMS" || fail "bundle not in SHA256SUMS"

status=0
CALLS="${calls}" RAUMFREUND_ROOT="${repo}" FAKE_BUILD_FAILS=1 "${script}" >/dev/null 2>&1 || status=$?
[[ ${status} -eq 1 ]] || fail "failed build: want exit 1, got ${status}"
[[ -z "$(ls -A "${repo}/dist")" ]] || fail "a failed build left artifacts in dist"
echo "ok   - a failed build leaves no earlier artifacts behind"

: >"${calls}"
status=0
CALLS="${calls}" RAUMFREUND_ROOT="${repo}" "${script}" --bogus >/dev/null 2>&1 || status=$?
[[ ${status} -eq 2 && ! -s "${calls}" ]] || fail "unknown argument: exit ${status}"
echo "ok   - an unknown argument is a usage error and builds nothing"
echo "all build_apk tests passed"

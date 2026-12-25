#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests tool/release_debug.sh with PATH shims for git and gh and stub
# build/SDK tools: no network, no real build, nothing is tagged or published.
# The shims keep the local tag, the origin tags and the releases as files, so
# the failure paths can check what remains. Every run starts in an unrelated
# directory to prove that git and gh are bound to the checkout.
#
# Usage:   tool/tests/test_release_debug.sh
# Exit codes: 0 all tests passed, 1 first failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
script="${root_dir}/tool/release_debug.sh"
fake="${work}/repo"
shims="${work}/shims"
state="${work}/state"
elsewhere="${work}/elsewhere"
sdk="${work}/sdk/build-tools/36.0.0"
calls="${work}/calls.log"
tag="debug-v1.2.3-build45"
pin="0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
mkdir -p "${fake}/tool" "${fake}/config" "${shims}" "${state}" "${elsewhere}" "${sdk}"

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

# Writes an executable stub from stdin to the given path.
write_stub() {
	{
		echo '#!/usr/bin/env bash'
		cat
	} >"$1"
	chmod +x "$1"
}

# Writes the pinned certificate file of the fake repository.
write_pin() {
	printf '%s\n' '# pinned debug certificate' "$1" >"${fake}/config/debug-release-certificate.sha256"
}

setup_repo_stubs() {
	write_stub "${fake}/tool/bump_version.sh" <<'EOF'
[[ "${FAKE_NO_VERSION:-}" != 1 ]] || exit 2
echo 1.2.3+45
EOF
	write_stub "${fake}/tool/build_apk.sh" <<'EOF'
echo build_apk >>"${CALLS}"
mkdir -p "$(dirname "$0")/../dist" && cd "$(dirname "$0")/../dist"
echo apk >raumfreund-1.2.3-debugsigned.apk && echo 1.2.3+45 >VERSION
sha256sum raumfreund-1.2.3-debugsigned.apk >SHA256SUMS
[[ "${FAKE_APK_CHANGED:-}" != 1 ]] || echo changed >>raumfreund-1.2.3-debugsigned.apk
[[ "${FAKE_NO_APK:-}" != 1 ]] || rm raumfreund-1.2.3-debugsigned.apk
EOF
	write_stub "${fake}/tool/build_sbom.sh" <<'EOF'
echo "build_sbom $*" >>"${CALLS}"
[[ "$1" != --check ]] || exit "${FAKE_SBOM_CHECK:-0}"
[[ "${FAKE_SBOM_FAILS:-}" != 1 ]] || exit 1
[[ "$1 $3" == "--output --artifact" && -f "$4" ]] || exit 2
echo sbom >"$2" && echo cyclonedx >"${2%.spdx.json}.cdx.json"
EOF
	printf '%s\n' '# Changelog' '* v1.2.1 adds an old feature' \
		'* v1.2.2 adds a middle feature' '* v1.2.3 adds a test feature' >"${fake}/CHANGELOG.md"
	write_pin '01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF'
}

setup_gh_shim() {
	write_stub "${shims}/gh" <<'EOF'
echo "gh $* (cwd $PWD)" >>"${CALLS}"
case "$1 $2" in
auth*) [[ "${FAKE_NO_AUTH:-}" != 1 ]] ;;
"release create")
	[[ "${FAKE_RELEASE_DRAFT:-}" != 1 ]] || touch "${STATE}/release"
	[[ "${FAKE_RELEASE_FAILS:-}" != 1 ]] || exit 1
	touch "${STATE}/release" ;;
"release list")
	[[ "${FAKE_LIST_FAILS:-}" != 1 ]] || exit 1
	[[ ! -f "${STATE}/release" ]] || echo debug-v1.2.3-build45 ;;
*) exit 3 ;;
esac
EOF
}

# The git shim answers every query the script makes; tags live in STATE.
setup_git_shim() {
	write_stub "${shims}/git" <<'EOF'
echo "git $*" >>"${CALLS}"
[[ "$1" == -C ]] && shift 2
remote_tag() { [[ -n "${FAKE_REMOTE_TAG:-}" || -f "${STATE}/remote_tag" ]]; }
case "$1" in
branch) echo "${FAKE_BRANCH:-main}" ;;
status) [[ "${FAKE_STATUS_FAILS:-}" != 1 ]] || exit 128
	# *_LATE: only once the build has run.
	if grep -q '^build_apk$' "${CALLS}"; then
		[[ "${FAKE_STATUS_FAILS_LATE:-}" != 1 ]] || exit 128
		echo "${FAKE_DIRTY_LATE:-}"
	fi
	echo "${FAKE_DIRTY:-}" ;;
fetch) [[ "${FAKE_FETCH_FAILS:-}" != 1 ]] || exit 1 ;;
remote) echo "${FAKE_ORIGIN_URL:-https://github.com/marcelpetrick/Raumfreund.git}" ;;
rev-parse) case "$*" in
	*--verify*) [[ "${FAKE_LOCAL_TAG_FAILS:-}" != 1 ]] || exit 128
		[[ -n "${FAKE_LOCAL_TAG:-}" ]] ;;
	*refs/tags/*) echo tagobject ;;
	*origin/main*) [[ "${FAKE_ORIGIN_FAILS:-}" != 1 ]] || exit 128
		echo "${FAKE_ORIGIN:-aaaaaaaaaaaaaaaa}" ;;
	*) [[ "${FAKE_HEAD_FAILS:-}" != 1 ]] || exit 128
		# FAKE_HEAD_FAILS_LATE: only lookups after the first one fail.
		[[ "${FAKE_HEAD_FAILS_LATE:-}" != 1 || ! -f "${STATE}/head_read" ]] || exit 128
		touch "${STATE}/head_read"
		if [[ -n "${FAKE_HEAD_LATE:-}" ]] && grep -q '^build_apk$' "${CALLS}"; then
			[[ "${FAKE_HEAD_LATE}" != fails ]] || exit 128
			echo "${FAKE_HEAD_LATE}"
			exit 0
		fi
		echo "${FAKE_HEAD:-aaaaaaaaaaaaaaaa}" ;;
	esac ;;
ls-remote)
	[[ "${FAKE_ORIGIN_DOWN:-}" != 1 ]] || exit 128
	[[ "${FAKE_LS_REMOTE_FAILS:-}" != 1 || ! -f "${STATE}/push_tried" ]] || exit 128
	remote_tag || exit 2
	printf '%s\trefs/tags/debug-v1.2.3-build45\n' "${FAKE_REMOTE_SHA:-tagobject}" ;;
push) case "$*" in
	*--delete*) [[ "${FAKE_DELETE_FAILS:-}" != 1 ]] || exit 1
		rm -f "${STATE}/remote_tag" ;;
	*) touch "${STATE}/push_tried"
		[[ "${FAKE_PUSH_LANDS:-}" != 1 ]] || touch "${STATE}/remote_tag"
		[[ "${FAKE_PUSH_FAILS:-}" != 1 ]] || exit 1
		touch "${STATE}/remote_tag" ;;
	esac ;;
tag) case "$2" in
	-l) [[ "${FAKE_TAG_LIST_FAILS:-}" != 1 ]] || exit 128
		echo "${FAKE_PREV_TAG:-}" ;;
	-a) touch "${STATE}/local_tag" ;;
	-d) [[ "${FAKE_TAG_DELETE_FAILS:-}" != 1 ]] || exit 1
		rm -f "${STATE}/local_tag" ;;
	esac ;;
*) ;;
esac
EOF
}

setup_sdk_stubs() {
	write_stub "${sdk}/aapt2" <<'EOF'
echo "package: name='${FAKE_PACKAGE:-it.marcelpetrick.raumfreund}'" \
	"versionCode='${FAKE_CODE:-45}' versionName='${FAKE_NAME:-1.2.3}'"
[[ -z "${FAKE_PERMISSION:-}" ]] || echo "uses-permission: name='${FAKE_PERMISSION}'"
cat <<'OUT'
minSdkVersion:'24'
targetSdkVersion:'36'
uses-permission: name='android.permission.RECORD_AUDIO'
uses-permission: name='android.permission.VIBRATE'
uses-permission: name='it.marcelpetrick.raumfreund.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
OUT
EOF
	write_stub "${sdk}/apksigner" <<'EOF'
echo apksigner >>"${CALLS}"
[[ "${FAKE_APKSIGNER_FAILS:-}" != 1 ]] || exit 1
echo "Signer #1 certificate DN: ${FAKE_DN:-CN=Android Debug, O=Android, C=US}"
echo "Signer #1 certificate SHA-256 digest: ${FAKE_CERT:-0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef}"
[[ -z "${FAKE_SECOND_SIGNER:-}" ]] || echo "Signer #2 certificate SHA-256 digest: ${FAKE_SECOND_SIGNER}"
EOF
}

# run_release <expected exit> <expected output fragment> <command and env...>
run_release() {
	local want="$1" fragment="$2" status=0 out
	shift 2
	: >"${calls}"
	rm -f "${state:?}"/*
	out="$(cd "${elsewhere}" && env "$@" 2>&1)" || status=$?
	if [[ "${status}" -ne "${want}" ]] || ! grep -qF -- "${fragment}" <<<"${out}"; then
		echo "FAIL: want exit ${want} with '${fragment}', got ${status}:" >&2
		echo "${out}" >&2
		exit 1
	fi
	LAST_OUT="${out}"
}

# expect_state <local_tag|remote_tag|release> <present|absent>
expect_state() {
	if [[ -f "${state}/$1" ]]; then
		[[ "$2" == present ]] || fail "$1 should be absent: ${LAST_OUT}"
	else
		[[ "$2" == absent ]] || fail "$1 should be present: ${LAST_OUT}"
	fi
}

expect_call() { grep -qE -e "$1" "${calls}" || fail "no call matching '$1'"; }
expect_no_call() { ! grep -qE -e "$1" "${calls}" || fail "unexpected call matching '$1'"; }

test_precondition_failures() {
	run_release 0 'Usage:' "${env_base[@]}" "${script}" --help
	run_release 2 'Usage:' "${env_base[@]}" "${script}" --bogus
	run_release 1 'not on branch main' "${env_base[@]}" FAKE_BRANCH=dev "${script}"
	run_release 1 'working tree is not clean' "${env_base[@]}" FAKE_DIRTY=' M x' "${script}"
	run_release 1 'HEAD is not equal to origin/main' "${env_base[@]}" FAKE_ORIGIN=bbbb "${script}"
	run_release 1 "tag ${tag} already exists locally" \
		"${env_base[@]}" FAKE_LOCAL_TAG=1 "${script}"
	run_release 1 "tag ${tag} already exists on origin" \
		"${env_base[@]}" FAKE_REMOTE_TAG=1 "${script}"
	run_release 1 'gh is not authenticated' "${env_base[@]}" FAKE_NO_AUTH=1 "${script}"
	mkdir -p "${fake}/android" && touch "${fake}/android/key.properties"
	run_release 1 'production-signed' "${env_base[@]}" "${script}"
	rm -rf "${fake}/android"
}

# A git query that fails must stop the run before the build; it must never
# read as a clean tree, equal commits or an absent tag.
test_git_query_failures() {
	local case_env
	for case_env in "FAKE_STATUS_FAILS=1|cannot read the working tree status" \
		"FAKE_FETCH_FAILS=1|cannot fetch origin/main" \
		"FAKE_HEAD_FAILS=1|cannot resolve HEAD" \
		"FAKE_ORIGIN_FAILS=1|cannot resolve origin/main" \
		"FAKE_LOCAL_TAG_FAILS=1|cannot check the local tag ${tag}" \
		"FAKE_ORIGIN_DOWN=1|cannot query the tags on origin" \
		"FAKE_NO_VERSION=1|cannot read the version"; do
		run_release 1 "${case_env#*|}" "${env_base[@]}" "${case_env%%|*}" "${script}"
		expect_no_call '^build_apk$|git .*(tag -a|push)|gh release create'
	done
	# Both commits unreadable would compare equal as empty strings.
	run_release 1 'cannot resolve HEAD' "${env_base[@]}" FAKE_HEAD_FAILS=1 FAKE_ORIGIN_FAILS=1 "${script}"
	expect_no_call '^build_apk$'
	# HEAD readable for the precondition but not for the build commit.
	run_release 1 'cannot resolve HEAD' "${env_base[@]}" FAKE_HEAD_FAILS_LATE=1 "${script}"
	expect_no_call '^build_apk$'
}

# The release notes need the CHANGELOG entries; without them nothing is
# built, tagged, pushed or published.
test_changelog_failures() {
	local changelog="${fake}/CHANGELOG.md"
	cp "${changelog}" "${work}/CHANGELOG.bak"
	grep -vF '* v1.2.3 ' "${work}/CHANGELOG.bak" >"${changelog}"
	run_release 1 'CHANGELOG.md has no entry for v1.2.3' "${env_base[@]}" "${script}" --dry-run
	expect_no_call '^build_apk$'
	run_release 1 'CHANGELOG.md has no entry for v1.2.3' "${env_base[@]}" "${script}"
	expect_no_call '^build_apk$|git .*(tag -a|push)|gh release create'
	expect_state local_tag absent
	expect_state release absent
	cp "${work}/CHANGELOG.bak" "${changelog}"
	run_release 1 'cannot list the debug release tags' "${env_base[@]}" FAKE_TAG_LIST_FAILS=1 "${script}"
	expect_no_call '^build_apk$|git .*(tag -a|push)|gh release create'
}

test_dry_run() {
	local expected
	run_release 0 "dry run, would publish ${tag}" "${env_base[@]}" "${script}" --dry-run
	for expected in '# Raumfreund 1.2.3+45 — public debug APK' 'adds a test feature' \
		'Minimum Android: API 24' 'Target Android API: 36' 'microphone, vibration; no Internet' \
		"Signing certificate SHA-256: \`${pin}\`" "Source commit: \`aaaaaaaaaaaaaaaa\`" \
		"\`raumfreund-1.2.3.spdx.json\` is an SPDX 2.3" \
		"\`raumfreund-1.2.3.cdx.json\` holds the same content as CycloneDX 1.6"; do
		grep -qF -- "${expected}" <<<"${LAST_OUT}" || fail "notes lack '${expected}'"
	done
	expect_no_call 'git .*(tag -a|push)|gh release create'
	expect_call '^build_apk$'
	expect_call '^apksigner$'
}

# Notes list every CHANGELOG entry after the previous debug release.
test_changelog_range() {
	run_release 0 'adds a middle feature' "${env_base[@]}" \
		FAKE_PREV_TAG=debug-v1.2.1-build43 "${script}" --dry-run
	if ! grep -qF 'adds a test feature' <<<"${LAST_OUT}" ||
		grep -qF 'adds an old feature' <<<"${LAST_OUT}"; then
		fail "changelog range since debug-v1.2.1 is wrong"
	fi
	run_release 0 'adds an old feature' "${env_base[@]}" "${script}" --dry-run
	! grep -qF 'DYNAMIC_RECEIVER' <<<"${LAST_OUT}" || fail "app-internal permission listed in notes"
}

# Only the certificate of the published debug releases may sign a release.
test_certificate_pin() {
	run_release 1 'does not match the pinned debug certificate' "${env_base[@]}" \
		FAKE_CERT="abababababababababababababababababababababababababababababababab" "${script}" --dry-run
	run_release 1 'exactly one signer' "${env_base[@]}" FAKE_SECOND_SIGNER="${pin}" "${script}" --dry-run
	write_pin 'c5552941'
	run_release 1 'holds no SHA-256 fingerprint' "${env_base[@]}" "${script}" --dry-run
	expect_no_call 'build_apk|apksigner'
	rm "${fake}/config/debug-release-certificate.sha256"
	run_release 1 'config/debug-release-certificate.sha256 is missing' "${env_base[@]}" "${script}" --dry-run
	write_pin "${pin}"
	run_release 0 'dry run' "${env_base[@]}" "${script}" --dry-run
	write_pin '01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF'
}

# Whatever the build left in dist/ is published only if it is the expected,
# unchanged, offline, debug-signed APK; else nothing is tagged or pushed.
test_artifact_checks() {
	local case_env
	for case_env in "FAKE_NO_APK=1|was not built" \
		"FAKE_APK_CHANGED=1|SHA256SUMS check failed" \
		"FAKE_PACKAGE=com.example.other|unexpected package com.example.other" \
		"FAKE_CODE=44|versionCode 44 != 45" \
		"FAKE_NAME=1.2.2|versionName mismatch" \
		"FAKE_PERMISSION=android.permission.INTERNET|APK requests android.permission.INTERNET" \
		"FAKE_APKSIGNER_FAILS=1|apksigner verify failed" \
		"FAKE_DN=CN=Somebody Else|not signed with the Android debug certificate"; do
		run_release 1 "${case_env#*|}" "${env_base[@]}" "${case_env%%|*}" "${script}"
		expect_call '^build_apk$'
		expect_no_call '^build_sbom --output|git .*(tag -a|push)|gh release create'
	done
	run_release 0 'android.permission.CAMERA, microphone, vibration; no Internet' \
		"${env_base[@]}" FAKE_PERMISSION=android.permission.CAMERA "${script}" --dry-run
	chmod -x "${sdk}/aapt2"
	run_release 2 'aapt2/apksigner missing' "${env_base[@]}" "${script}"
	expect_no_call '^build_apk$'
	chmod +x "${sdk}/aapt2"
}

# Every release carries a validated SBOM of exactly its APK; without one
# nothing is tagged, pushed or published.
test_sbom() {
	run_release 2 '' "${env_base[@]}" FAKE_SBOM_CHECK=2 "${script}"
	expect_no_call '^build_apk$|git .*(tag -a|push)|gh release create'
	run_release 1 'no valid SBOM' "${env_base[@]}" FAKE_SBOM_FAILS=1 "${script}" --dry-run
	run_release 1 'no valid SBOM' "${env_base[@]}" FAKE_SBOM_FAILS=1 "${script}"
	expect_call '^build_apk$'
	expect_no_call 'git .*(tag -a|push)|gh release create'
	expect_state local_tag absent
	run_release 0 "published ${tag}" "${env_base[@]}" "${script}"
	expect_call '^build_sbom .*/raumfreund-1.2.3.spdx.json --artifact .*/raumfreund-1.2.3-debugsigned.apk$'
	expect_call 'gh release create .*/dist/raumfreund-1.2.3.spdx.json .*/dist/raumfreund-1.2.3.cdx.json '
	(cd "${fake}/dist" && sha256sum -c SHA256SUMS >/dev/null) || fail "SHA256SUMS is wrong"
	[[ "$(wc -l <"${fake}/dist/SHA256SUMS")" -eq 3 ]] || fail "SHA256SUMS must list APK and both SBOMs"
}

# gh must target origin's repository whatever the caller's directory is.
test_repository_binding() {
	run_release 1 'is not a GitHub repository' "${env_base[@]}" \
		FAKE_ORIGIN_URL=https://example.org/x/y.git "${script}" --dry-run
	run_release 0 "published ${tag}" "${env_base[@]}" \
		FAKE_ORIGIN_URL=git@github.com:marcelpetrick/Raumfreund.git "${script}"
	expect_call 'gh release create .*--repo marcelpetrick/Raumfreund'
	run_release 0 "published ${tag}" "${env_base[@]}" \
		FAKE_ORIGIN_URL=ssh://git@github.com/marcelpetrick/Raumfreund "${script}"
	expect_call 'gh release create .*--repo marcelpetrick/Raumfreund'
	run_release 1 'cannot derive the GitHub repository' "${env_base[@]}" \
		FAKE_ORIGIN_URL=https://github.com/a/b/c.git "${script}"
	expect_no_call '^build_apk$|gh release create'
}

# The build takes minutes; what changes meanwhile is never tagged.
test_changes_during_build() {
	local case_env
	for case_env in "FAKE_HEAD_LATE=cccc|HEAD changed during the build" \
		"FAKE_HEAD_LATE=fails|cannot resolve HEAD after the build" \
		"FAKE_DIRTY_LATE= M x|working tree changed during the build" \
		"FAKE_STATUS_FAILS_LATE=1|cannot read the working tree status after the build"; do
		run_release 1 "${case_env#*|}" "${env_base[@]}" "${case_env%%|*}" "${script}"
		expect_call '^build_apk$'
		expect_no_call 'git .*(tag -a|push)|gh release create'
	done
}

test_publish() {
	run_release 0 "published ${tag}" "${env_base[@]}" "${script}"
	expect_call "git -C .* tag -a ${tag} .* aaaaaaaaaaaaaaaa$"
	expect_call "gh release create ${tag} .* --latest"
	expect_call '--title Raumfreund 1.2.3\+45 – Debug APK'
	expect_call 'gh release create .*--repo marcelpetrick/Raumfreund'
	expect_no_call "gh release .*cwd ${elsewhere}"
	expect_state release present
}

# A failed tag push is recovered only when origin's state is known.
test_failed_push() {
	run_release 1 'origin does not have the tag, local tag removed' "${env_base[@]}" \
		FAKE_PUSH_FAILS=1 "${script}"
	expect_state local_tag absent
	expect_no_call 'gh release create'
	run_release 1 'local tag kept' "${env_base[@]}" FAKE_PUSH_FAILS=1 FAKE_LS_REMOTE_FAILS=1 "${script}"
	expect_state local_tag present
	run_release 1 'git tag -d' "${env_base[@]}" FAKE_PUSH_FAILS=1 FAKE_TAG_DELETE_FAILS=1 "${script}"
	expect_state local_tag present
	run_release 1 'origin has a different' "${env_base[@]}" FAKE_PUSH_FAILS=1 FAKE_PUSH_LANDS=1 \
		FAKE_REMOTE_SHA=other "${script}"
	expect_state local_tag present
	expect_state remote_tag present
	run_release 0 "published ${tag}" "${env_base[@]}" FAKE_PUSH_FAILS=1 FAKE_PUSH_LANDS=1 "${script}"
	expect_state release present
}

# A failed release creation deletes the tag only when no release uses it.
test_failed_release() {
	run_release 1 'no release uses' "${env_base[@]}" FAKE_RELEASE_FAILS=1 "${script}"
	expect_call "git -C .* push --quiet origin --delete refs/tags/${tag}"
	expect_call 'gh release list .*--repo marcelpetrick/Raumfreund'
	expect_state remote_tag absent
	expect_state local_tag absent
	run_release 1 "a release for ${tag} exists" "${env_base[@]}" FAKE_RELEASE_FAILS=1 \
		FAKE_RELEASE_DRAFT=1 "${script}"
	expect_no_call 'push --quiet origin --delete'
	expect_state remote_tag present
	expect_state local_tag present
	run_release 1 'cannot be listed' "${env_base[@]}" FAKE_RELEASE_FAILS=1 FAKE_LIST_FAILS=1 "${script}"
	expect_no_call 'push --quiet origin --delete'
	expect_state remote_tag present
	run_release 1 'deleting the tag on origin failed' "${env_base[@]}" FAKE_RELEASE_FAILS=1 \
		FAKE_DELETE_FAILS=1 "${script}"
	expect_state remote_tag present
	expect_state local_tag present
	run_release 1 'local tag could not be deleted' "${env_base[@]}" FAKE_RELEASE_FAILS=1 \
		FAKE_TAG_DELETE_FAILS=1 "${script}"
	expect_state remote_tag absent
	expect_state local_tag present
}

env_base=("PATH=${shims}:${PATH}" "RAUMFREUND_ROOT=${fake}" "CALLS=${calls}" "STATE=${state}"
	"ANDROID_HOME=${work}/sdk")
setup_repo_stubs
setup_gh_shim
setup_git_shim
setup_sdk_stubs
test_precondition_failures
test_git_query_failures
test_changelog_failures
test_dry_run
test_changelog_range
test_certificate_pin
test_artifact_checks
test_sbom
test_repository_binding
test_changes_during_build
test_publish
test_failed_push
test_failed_release
echo "all release_debug tests passed"

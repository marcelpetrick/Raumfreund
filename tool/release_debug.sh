#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# release_debug.sh – build, verify and publish the public debug APK release.
#
# Usage:   tool/release_debug.sh [--dry-run] [--help]
#
# Steps: check preconditions (on main, clean tree, HEAD pushed, gh logged in,
# origin is a GitHub repository, tag debug-v<X.Y.Z>-build<N> free locally and
# remotely, no android/key.properties, a valid pinned certificate; any git
# query that fails stops the run) -> collect the CHANGELOG entries since the
# previous debug release (missing entry stops the run) -> tool/build_apk.sh ->
# verify checksum, package, version, permissions and that the only signer is
# the pinned debug certificate -> SPDX and CycloneDX SBOM of this APK,
# validated and added to SHA256SUMS (tool/build_sbom.sh) -> render release
# notes -> create and push the annotated tag -> `gh release create --latest`.
# --dry-run does everything except tag, push and publish, and prints the notes.
# Every gh call names origin's repository (--repo), independent of the
# caller's directory.
#
# Failure recovery: a failed tag push or release creation inspects origin
# before deleting anything. A tag is deleted only when origin proves it absent
# (push) or a successful release listing, drafts included, proves that no
# release uses it; otherwise everything is kept and the message names the
# remaining state and the commands to finish or undo by hand.
#
# Why locally and not in CI: Android installs an update over an existing app
# only if the signing certificate matches. GitHub runners create a fresh debug
# keystore for every run, so a CI-built debug APK could never update an earlier
# one. Debug releases are therefore always signed with this machine's
# ~/.android/debug.keystore. config/debug-release-certificate.sha256 must hold
# the public SHA-256 fingerprint of that certificate as used by the published
# releases; without it the script stops, and any other signer is refused. RISK: if that keystore is lost,
# testers must uninstall the app once before updating.
#
# Environment: ANDROID_HOME / ANDROID_SDK_ROOT (else ~/Android/Sdk) locate
# aapt2 and apksigner; RAUMFREUND_ROOT overrides the repository root (tests).
# Exit codes: 0 success, 1 precondition, build, verification or publication
# failure, 2 usage error or required tool missing.
set -euo pipefail

root_dir="${RAUMFREUND_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
dist="${root_dir}/dist"
# shellcheck source=tool/lib/android_sdk.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/android_sdk.sh"
# shellcheck source=tool/lib/certificate_pin.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/certificate_pin.sh"
package_id="it.marcelpetrick.raumfreund"
cert_pin_file="config/debug-release-certificate.sha256" # relative to root_dir
dry_run=0
aapt2=""
apksigner=""
badging=""
certs=""
apk_sha=""
gh_repo=""    # OWNER/NAME of origin, set by resolve_github_repo
notes_file="" # removed by the EXIT trap

die() {
	echo "release_debug: $*" >&2
	exit 1
}

usage() {
	sed -n '5,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

parse_args() {
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--dry-run) dry_run=1 ;;
		--help | -h) usage && exit 0 ;;
		*) usage >&2 && exit 2 ;;
		esac
		shift
	done
}

# Prints the tag name for a "X.Y.Z+N" version string.
tag_for_version() {
	local version="$1"
	printf 'debug-v%s-build%s\n' "${version%+*}" "${version#*+}"
}

git_root() { git -C "${root_dir}" "$@"; }

# Runs gh in the checkout for origin's repository, whatever the caller's
# directory is; gh would otherwise resolve the repository from $PWD.
gh_repo_call() { (cd "${root_dir}" && gh "$@" --repo "${gh_repo}"); }

# Sets gh_repo from origin's GitHub URL (https, ssh or scp-like form).
resolve_github_repo() {
	local url path
	url="$(git_root remote get-url origin)" || die "no origin remote"
	case "${url}" in
	https://github.com/*) path="${url#https://github.com/}" ;;
	git@github.com:*) path="${url#git@github.com:}" ;;
	ssh://git@github.com/*) path="${url#ssh://git@github.com/}" ;;
	*) die "origin ${url} is not a GitHub repository" ;;
	esac
	path="${path%/}"
	path="${path%.git}"
	[[ "${path}" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] ||
		die "cannot derive the GitHub repository from origin ${url}"
	gh_repo="${path}"
}

# Prints the SHA of tag $1 on origin, "absent", or "unknown" if origin cannot
# be queried; only "absent" proves that origin lacks the tag.
remote_tag_state() {
	local out status=0
	out="$(git_root ls-remote --exit-code --tags origin "refs/tags/$1")" || status=$?
	case "${status}" in
	0) printf '%s\n' "${out%%[[:space:]]*}" ;;
	2) echo absent ;;
	*) echo unknown ;;
	esac
}

# Dies unless the checkout is a clean main whose HEAD equals origin/main.
# Every git query is checked: a failed one must not read as clean or equal.
check_git_state() {
	local changes head upstream
	[[ "$(git_root branch --show-current)" == "main" ]] || die "not on branch main"
	changes="$(git_root status --porcelain)" || die "cannot read the working tree status"
	[[ -z "${changes}" ]] || die "working tree is not clean"
	git_root fetch --quiet origin main || die "cannot fetch origin/main"
	head="$(git_root rev-parse HEAD)" || die "cannot resolve HEAD"
	upstream="$(git_root rev-parse origin/main)" || die "cannot resolve origin/main"
	[[ "${head}" == "${upstream}" ]] || die "HEAD is not equal to origin/main (push or pull first)"
}

# Dies if tag $1 exists locally; only exit status 1 of git rev-parse --verify
# proves the tag absent, any other failure stops the run.
check_local_tag_free() {
	local status=0
	git_root rev-parse -q --verify "refs/tags/$1" >/dev/null || status=$?
	case "${status}" in
	0) die "tag $1 already exists locally" ;;
	1) ;;
	*) die "cannot check the local tag $1 (git exit ${status})" ;;
	esac
}

check_preconditions() {
	local tag="$1"
	command -v gh >/dev/null || {
		echo "release_debug: gh is required" >&2
		exit 2
	}
	gh auth status >/dev/null 2>&1 || die "gh is not authenticated (gh auth login)"
	[[ ! -f "${root_dir}/android/key.properties" ]] ||
		die "android/key.properties exists: production-signed build, use the production release path"
	check_git_state
	check_local_tag_free "${tag}"
	case "$(remote_tag_state "${tag}")" in
	absent) ;;
	unknown) die "cannot query the tags on origin" ;;
	*) die "tag ${tag} already exists on origin" ;;
	esac
	resolve_github_repo
	read_certificate_pin "${root_dir}/${cert_pin_file}" >/dev/null || exit 1
	"${root_dir}/tool/build_sbom.sh" --check || exit 2
}

# Sets aapt2 and apksigner from the pinned build-tools directory.
locate_sdk_tools() {
	local pinned
	pinned="$(pinned_build_tools)" || exit 2
	aapt2="${pinned}/aapt2"
	apksigner="${pinned}/apksigner"
	[[ -x "${aapt2}" && -x "${apksigner}" ]] || {
		echo "release_debug: aapt2/apksigner missing in ${pinned}" >&2
		exit 2
	}
}

# Extracts a top-level badging value such as sdkVersion from ${badging}.
badging_value() {
	sed -n "s/^$1:'\([^']*\)'.*/\1/p" <<<"${badging}" | head -n 1
}

# Verifies the dist directory; fills badging, certs and apk_sha.
verify_artifacts() {
	local version="$1" apk name code
	apk="${dist}/raumfreund-${version%+*}-debugsigned.apk"
	[[ -f "${apk}" ]] || die "expected ${apk} was not built"
	(cd "${dist}" && sha256sum -c SHA256SUMS >/dev/null) || die "SHA256SUMS check failed"
	badging="$("${aapt2}" dump badging "${apk}")"
	name="$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"${badging}")"
	code="$(sed -n "s/^package: .*versionCode='\([^']*\)'.*/\1/p" <<<"${badging}")"
	[[ "${name}" == "${package_id}" ]] || die "unexpected package ${name}"
	[[ "${code}" == "${version#*+}" ]] || die "versionCode ${code} != ${version#*+}"
	grep -q "versionName='${version%+*}'" <<<"${badging}" || die "versionName mismatch"
	if grep -q "name='android.permission.INTERNET'" <<<"${badging}"; then
		die "APK requests android.permission.INTERNET"
	fi
	certs="$("${apksigner}" verify --print-certs "${apk}")" || die "apksigner verify failed"
	grep -q 'CN=Android Debug' <<<"${certs}" || die "APK is not signed with the Android debug certificate"
	verify_certificate
	apk_sha="$(sha256sum "${apk}" | cut -d' ' -f1)"
}

# Dies unless ${certs} lists exactly one signer and its certificate is the
# pinned one: Android refuses updates signed with a different certificate.
verify_certificate() {
	local pin digest
	pin="$(read_certificate_pin "${root_dir}/${cert_pin_file}")" || exit 1
	digest="$(single_signer_digest <<<"${certs}")" || exit 1
	[[ "${digest}" == "${pin}" ]] ||
		die "signing certificate ${digest} does not match the pinned debug certificate ${pin} (${cert_pin_file})"
}

# Prints the file names of the two SBOMs of a "X.Y.Z+N" version.
sbom_name() { printf 'raumfreund-%s.spdx.json' "${1%+*}"; }
cyclonedx_name() { printf 'raumfreund-%s.cdx.json' "${1%+*}"; }

# Writes the validated SBOMs of the verified APK and adds them to SHA256SUMS.
add_sbom() {
	local version="$1" name
	name="$(sbom_name "${version}")"
	"${root_dir}/tool/build_sbom.sh" --output "${dist}/${name}" \
		--artifact "${dist}/raumfreund-${version%+*}-debugsigned.apk" ||
		die "no valid SBOM; nothing tagged"
	(cd "${dist}" && sha256sum -- "${name}" "$(cyclonedx_name "${version}")" >>SHA256SUMS && sha256sum -c SHA256SUMS >/dev/null) ||
		die "SHA256SUMS check failed"
}

# Prints the badging permissions in plain words, comma separated.
permission_summary() {
	local out="" p word
	while read -r p; do
		case "${p}" in
		"${package_id}".*) continue ;; # app-internal, not user-facing
		android.permission.RECORD_AUDIO) word="microphone" ;;
		android.permission.VIBRATE) word="vibration" ;;
		*) word="${p}" ;;
		esac
		out+="${out:+, }${word}"
	done < <(sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" <<<"${badging}")
	printf '%s; no Internet permission' "${out:-none}"
}

# Renders the release notes (structure of debug-v0.1.2-build14) to stdout.
write_notes() {
	local version="$1" commit="$2" changelog="$3" apk_name cert_digest
	apk_name="raumfreund-${version%+*}-debugsigned.apk"
	cert_digest="$(sed -n 's/^Signer #1 certificate SHA-256 digest: *//p' <<<"${certs}" | head -n 1)"
	cat <<NOTES
# Raumfreund ${version} — public debug APK

> **Debug build for sideloading at your own risk.** This APK uses Android's
> standard debug certificate. It is not production-signed, not a Google Play
> build, and not intended for store distribution.

${changelog}

Raumfreund works fully offline, stores or transmits no audio, and is not a
calibrated sound-level meter.

## Installation

Download \`${apk_name}\` below and open it on an Android 7.0 or newer device.
Android may ask you to allow installation from this source. Updates install over
an earlier debug release only because all debug releases share one signing
certificate (see the certificate digest below).

## Verification

- Source commit: \`${commit}\`
- Version: \`${version%+*}\` (\`versionCode\` ${version#*+})
- Minimum Android: API $(badging_value minSdkVersion)
- Target Android API: $(badging_value targetSdkVersion)
- APK signature: valid, \`CN=Android Debug\`
- Signing certificate SHA-256: \`${cert_digest}\`
- APK SHA-256: \`${apk_sha}\`
- Permissions: $(permission_summary)

Use the attached \`SHA256SUMS\` file to verify the downloaded APK. The attached
\`$(sbom_name "${version}")\` is an SPDX 2.3 software bill of materials: it lists
every component of this APK with version and licence.
\`$(cyclonedx_name "${version}")\` holds the same content as CycloneDX 1.6.
NOTES
}

# Prints the CHANGELOG entries after the previous debug release up to and
# including X.Y.Z, as a Markdown list. One release usually spans several
# versions, so the notes list all of them, not only the newest line.
# Runs in a command substitution, where die ends only the subshell: the
# caller must check the exit status.
changelog_since_last_release() {
	local current="$1" previous lines
	# The whole list first: piping into head could kill git with SIGPIPE once
	# the list outgrows a pipe buffer, which pipefail would report as failure.
	previous="$(git_root tag -l 'debug-v*' --sort=-v:refname)" ||
		die "cannot list the debug release tags"
	previous="${previous%%$'\n'*}"
	previous="${previous#debug-v}"
	previous="${previous%-build*}"
	grep -q -F "* v${current} " "${root_dir}/CHANGELOG.md" ||
		die "CHANGELOG.md has no entry for v${current}"
	lines="$(awk -v prev="* v${previous} " -v cur="* v${current} " '
		index($0, "* v") != 1 { next }
		prev != "* v " && index($0, prev) == 1 { started = 1; next }
		prev == "* v " || started { print }
		index($0, cur) == 1 { exit }
	' "${root_dir}/CHANGELOG.md")"
	[[ -n "${lines}" ]] || lines="$(grep -m 1 -F "* v${current} " "${root_dir}/CHANGELOG.md")"
	printf '## Changes\n\n%s\n' "${lines}"
}

# Pushes tag $1; after a failed push, origin decides: absent -> local tag
# removed, same tag -> continue, different or unknown -> everything kept.
push_tag() {
	local tag="$1" state
	git_root push origin "refs/tags/${tag}" && return 0
	state="$(remote_tag_state "${tag}")"
	case "${state}" in
	absent)
		git_root tag -d "${tag}" >/dev/null ||
			die "tag push failed and origin does not have ${tag}, but the local tag could not be deleted; run git tag -d ${tag} before retrying"
		die "tag push failed; origin does not have the tag, local tag removed, nothing published; retry later"
		;;
	unknown)
		die "tag push failed and origin cannot be queried; local tag kept, nothing published. Check git ls-remote --tags origin refs/tags/${tag}: if absent, run git tag -d ${tag} and retry; if present, delete it there too (git push origin --delete refs/tags/${tag}) before retrying"
		;;
	"$(git_root rev-parse "refs/tags/${tag}")")
		echo "release_debug: push reported a failure, but origin has ${tag}; continuing" >&2
		;;
	*) die "tag push failed and origin has a different ${tag}; nothing deleted, inspect both tags by hand" ;;
	esac
}

# Prints "present" or "absent" for a release with tag $1 (drafts included),
# or "unknown" if the releases cannot be listed.
release_state() {
	local tags
	tags="$(gh_repo_call release list --limit 1000 --json tagName --jq '.[].tagName')" || {
		echo unknown
		return 0
	}
	if grep -qxF -- "$1" <<<"${tags}"; then echo present; else echo absent; fi
}

# After a failed gh release create: the release may exist as a draft or
# behind a lost response, so the tag is deleted only if none uses it.
recover_failed_release() {
	local tag="$1"
	case "$(release_state "${tag}")" in
	present)
		die "gh release create failed, but a release for ${tag} exists (possibly a draft); tag kept locally and on origin. Inspect it with gh release view ${tag} --repo ${gh_repo}, then publish or delete it by hand"
		;;
	unknown)
		die "gh release create failed and the releases of ${gh_repo} cannot be listed; tag ${tag} kept locally and on origin. If gh release list --repo ${gh_repo} shows no release for it, run git push origin --delete refs/tags/${tag} and git tag -d ${tag} before retrying"
		;;
	esac
	git_root push --quiet origin --delete "refs/tags/${tag}" ||
		die "gh release create failed and no release uses ${tag}, but deleting the tag on origin failed; tag kept. Run git push origin --delete refs/tags/${tag} and git tag -d ${tag} before retrying"
	git_root tag -d "${tag}" >/dev/null ||
		die "gh release create failed; ${tag} was deleted on origin, but the local tag could not be deleted; run git tag -d ${tag} before retrying"
	die "gh release create failed; no release uses ${tag}, tag removed locally and on origin; retry later"
}

# Dies unless the checkout still is what was built: the build takes minutes,
# and a commit or edit made meanwhile must not end up under the tag.
check_unchanged_since() {
	local commit="$1" changes head
	head="$(git_root rev-parse HEAD)" || die "cannot resolve HEAD after the build; nothing tagged"
	[[ "${head}" == "${commit}" ]] || die "HEAD changed during the build; nothing tagged, run again"
	changes="$(git_root status --porcelain)" || die "cannot read the working tree status after the build; nothing tagged"
	[[ -z "${changes}" ]] || die "the working tree changed during the build; nothing tagged"
}

# Tags commit $4, the one that was built, never whatever HEAD is by now.
publish() {
	local tag="$1" version="$2" notes="$3" commit="$4"
	git_root tag -a "${tag}" -m "Raumfreund ${version} debug APK" "${commit}" || die "cannot create tag ${tag}"
	push_tag "${tag}"
	gh_repo_call release create "${tag}" \
		"${dist}/raumfreund-${version%+*}-debugsigned.apk" "${dist}/SHA256SUMS" "${dist}/VERSION" \
		"${dist}/$(sbom_name "${version}")" "${dist}/$(cyclonedx_name "${version}")" \
		--title "Raumfreund ${version%+*}+${version#*+} – Debug APK" \
		--notes-file "${notes}" --latest --verify-tag ||
		recover_failed_release "${tag}"
}

main() {
	local version tag commit notes changelog
	parse_args "$@"
	version="$("${root_dir}/tool/bump_version.sh" --current)" ||
		die "cannot read the version from pubspec.yaml"
	tag="$(tag_for_version "${version}")"
	check_preconditions "${tag}"
	# Before the build and long before anything is tagged or pushed.
	changelog="$(changelog_since_last_release "${version%+*}")" || exit 1
	locate_sdk_tools
	commit="$(git_root rev-parse HEAD)" || die "cannot resolve HEAD"
	"${root_dir}/tool/build_apk.sh" --commit "${commit:0:12}" || die "build failed"
	verify_artifacts "${version}"
	add_sbom "${version}"
	notes="$(mktemp)"
	trap 'rm -f "${notes_file}"' EXIT
	notes_file="${notes}"
	write_notes "${version}" "${commit}" "${changelog}" >"${notes}"
	if [[ ${dry_run} -eq 1 ]]; then
		cat "${notes}"
		echo "release_debug: dry run, would publish ${tag}; nothing tagged or pushed" >&2
		return 0
	fi
	check_unchanged_since "${commit}"
	publish "${tag}" "${version}" "${notes}" "${commit}"
	echo "release_debug: published ${tag}"
}

main "$@"

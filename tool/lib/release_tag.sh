# shellcheck shell=bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# release_tag.sh – sourced release-tag policy shared by check_release_version.sh
# and publish_release.sh, so checking and publishing cannot disagree.
#
# Usage:   source tool/lib/release_tag.sh
#          version="$(release_tag_version v1.2.3)" || exit 1
# Policy: production release tags are exactly vX.Y.Z. Prerelease tags such as
# vX.Y.Z-rc.1 are rejected for now: tool/bump_version.sh reads and writes only
# X.Y.Z+N, so a prerelease version would give builds an empty version and
# artifact name, and the README download link follows /releases/latest.
# Supporting prereleases needs bump_version.sh support and a publication path
# that marks them as GitHub prereleases first.

release_semver='[0-9]+\.[0-9]+\.[0-9]+'

# Prints the version of a release tag (without "v"); returns 1 if the tag is
# not exactly vX.Y.Z.
release_tag_version() {
	[[ "$1" =~ ^v(${release_semver})$ ]] || return 1
	printf '%s\n' "${BASH_REMATCH[1]}"
}

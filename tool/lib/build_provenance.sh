# shellcheck shell=bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# build_provenance.sh – sourced helper that marks a build commit as dirty.
#
# Usage:   source tool/lib/build_provenance.sh
#          commit="$(build_commit_id <checkout-dir> <commit>)"
# Prints <commit>, with "-dirty" appended when <checkout-dir> is the top level
# of a git work tree with uncommitted tracked or untracked, non-ignored
# changes (`git status --porcelain`), because then the build contains source
# that the commit does not describe. "unknown" and an existing "-dirty" stay
# unchanged. An undeterminable state (git missing, no repository, unsafe
# ownership as in containers) leaves the commit unchanged and never fails.
# The changed paths are listed on stderr so a dirty marker can be explained.

build_commit_id() {
	local dir="$1" commit="$2" top here changes
	if [[ "${commit}" == unknown || "${commit}" == *-dirty ]]; then
		printf '%s\n' "${commit}"
		return 0
	fi
	here="$(cd "${dir}" 2>/dev/null && pwd -P)" || here=""
	top="$(git -C "${dir}" rev-parse --show-toplevel 2>/dev/null)" || top=""
	# Only the checkout's own repository counts, not one that encloses it.
	if [[ -n "${top}" && "${top}" == "${here}" ]] &&
		changes="$(git -C "${dir}" status --porcelain 2>/dev/null)" && [[ -n "${changes}" ]]; then
		commit+="-dirty"
		printf 'build commit marked dirty, uncommitted changes:\n%s\n' "${changes}" >&2
	fi
	printf '%s\n' "${commit}"
}

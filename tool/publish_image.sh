#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# publish_image.sh – push the verified Docker image to its registry.
#
# Usage:   tool/publish_image.sh versioned <image> <<<"${TAGS}"
#          tool/publish_image.sh latest <image> <commit> <<<"${TAGS}"
#
# Reads the full image tags (<image>:<tag>, one per line) from standard input;
# all of them must already exist locally. Two calls, so that the workflow can
# attest the digest before the public pointer moves:
#   versioned  pushes every tag except "latest" and prints the image digest
#   latest     pushes "latest" if it is listed and <commit> is still the head
#              of main on origin; otherwise says why not and succeeds
# Every registry and git request gets three attempts with a growing pause.
# Progress goes to standard error, so standard output holds only the digest.
#
# Exit codes: 0 done (or "latest" left alone on purpose), 1 a request failed
# three times or the digest is unknown, 2 usage error or unusable tag list.
set -euo pipefail

readonly attempts=3
readonly pause_seconds=10

usage() {
	echo "usage: $0 versioned <image> | latest <image> <commit>   (tags on stdin)" >&2
	exit 2
}

fail() {
	echo "image publication failed: $*" >&2
	exit 1
}

# retry <command…>: pauses 10 s, then 20 s between the attempts.
retry() {
	local attempt
	for ((attempt = 1; attempt <= attempts; attempt++)); do
		"$@" && return 0
		echo "attempt ${attempt} of ${attempts} failed: $*" >&2
		((attempt == attempts)) || sleep $((attempt * pause_seconds))
	done
	return 1
}

read_tags() {
	local tag
	while IFS= read -r tag; do
		[[ -n "${tag}" ]] || continue
		[[ "${tag}" == "${image}:"* ]] || {
			echo "'${tag}' is not a tag of ${image}" >&2
			exit 2
		}
		if [[ "${tag}" == "${image}:latest" ]]; then
			has_latest=1
		else
			versioned+=("${tag}")
		fi
	done
}

push_versioned() {
	local tag digests digest
	[[ ${#versioned[@]} -gt 0 ]] || {
		echo "no versioned tag to push" >&2
		exit 2
	}
	for tag in "${versioned[@]}"; do
		retry docker push "${tag}" >&2 || fail "cannot push ${tag}"
	done
	# The image also carries local names, so pick the digest of this registry.
	digests="$(docker inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' \
		"${versioned[0]}")" || fail "cannot inspect ${versioned[0]}"
	digest="$(sed -n "s|^${image}@\(sha256:[0-9a-f]\{64\}\)\$|\1|p" <<<"${digests}")"
	[[ "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]] ||
		fail "no single digest of ${image} known after the push"
	echo "${digest}"
}

push_latest() {
	local commit="$1" head
	if [[ ${has_latest} -eq 0 ]]; then
		echo "latest is not listed for this build and stays unchanged" >&2
		return 0
	fi
	head="$(retry git ls-remote --exit-code origin refs/heads/main)" ||
		fail "cannot read the head of main"
	head="${head%%[[:space:]]*}"
	[[ -n "${head}" ]] || fail "origin reports no head of main"
	if [[ "${head}" != "${commit}" ]]; then
		echo "latest stays unchanged: ${commit} is not the head of main (${head})" >&2
		return 0
	fi
	retry docker push "${image}:latest" >&2 || fail "cannot push ${image}:latest"
}

[[ $# -ge 2 && -n "$2" ]] || usage
image="$2"
has_latest=0
versioned=()
case "$1:$#" in
versioned:2)
	read_tags
	push_versioned
	;;
latest:3)
	[[ -n "$3" ]] || usage
	read_tags
	push_latest "$3"
	;;
*) usage ;;
esac

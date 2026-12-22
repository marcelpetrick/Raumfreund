# shellcheck shell=bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# certificate_pin.sh – sourced helper that compares signing certificates with
# the SHA-256 fingerprints pinned in config/, so debug and production releases
# apply the same rules.
#
# Usage:   source tool/lib/certificate_pin.sh
#          pin="$(read_certificate_pin config/<name>.sha256)" || exit 1
#          digest="$(single_signer_digest <<<"${apksigner_output}")" || exit 1
# A pin file holds one fingerprint, hex with or without colons; lines starting
# with # are ignored. Functions print the reason on stderr and return 1.

# Prints a SHA-256 digest in lowercase without colons and whitespace.
normalize_digest() {
	tr -d ':[:space:]' <<<"$1" | tr '[:upper:]' '[:lower:]'
}

# Prints the fingerprint pinned in file $1. A placeholder of one repeated
# digit is no fingerprint.
read_certificate_pin() {
	local file="$1" pin
	[[ -f "${file}" ]] || {
		echo "${file} is missing" >&2
		return 1
	}
	pin="$(normalize_digest "$(grep -v '^[[:space:]]*#' "${file}" || true)")"
	[[ "${pin}" =~ ^[0-9a-f]{64}$ && -n "${pin//"${pin:0:1}"/}" ]] || {
		echo "${file} holds no SHA-256 fingerprint" >&2
		return 1
	}
	printf '%s\n' "${pin}"
}

# Reads `apksigner verify --print-certs` output on stdin and prints the
# certificate digest of the only signer.
single_signer_digest() {
	local digests
	digests="$(sed -n 's/^Signer #[0-9]* certificate SHA-256 digest: *//p')"
	[[ -n "${digests}" && "${digests}" != *$'\n'* ]] || {
		echo "APK must have exactly one signer, apksigner reported: ${digests:-none}" >&2
		return 1
	}
	normalize_digest "${digests}"
}

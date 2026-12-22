#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# verify_upload_signature.sh – check that a production APK is signed with the
# pinned upload certificate and nothing else. An APK with another certificate
# could not update the installed app.
#
# Usage:   tool/verify_upload_signature.sh <apk>
#
# Compares the signer reported by the pinned apksigner with
# config/upload-certificate.sha256. The Release workflow runs it before the
# artifacts are attested. The AAB is covered by tool/write_signing_config.sh,
# which checks the keystore that signs both.
#
# Environment: ANDROID_HOME / ANDROID_SDK_ROOT (else ~/Android/Sdk) locate
# apksigner; RAUMFREUND_ROOT overrides the repository root (tests).
# Exit codes: 0 signed with the pinned certificate, 1 any other signature or
# no valid pin, 2 usage error or apksigner missing.
set -euo pipefail

lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib"
root_dir="${RAUMFREUND_ROOT:-$(cd "${lib_dir}/../.." && pwd)}"
# shellcheck source=tool/lib/android_sdk.sh
source "${lib_dir}/android_sdk.sh"
# shellcheck source=tool/lib/certificate_pin.sh
source "${lib_dir}/certificate_pin.sh"

[[ $# -eq 1 && -f "$1" ]] || {
	echo "usage: $0 <apk>" >&2
	exit 2
}
pin="$(read_certificate_pin "${root_dir}/config/upload-certificate.sha256")" || {
	echo "RELEASE BLOCKER: no pinned upload certificate (see docs/releasing.md)" >&2
	exit 1
}
apksigner="$(pinned_build_tools)/apksigner" || exit 2
certs="$("${apksigner}" verify --print-certs "$1")" || {
	echo "RELEASE BLOCKER: apksigner rejects $1" >&2
	exit 1
}
digest="$(single_signer_digest <<<"${certs}")" || exit 1
[[ "${digest}" == "${pin}" ]] || {
	echo "RELEASE BLOCKER: $1 is signed with ${digest}, not with the pinned upload certificate ${pin}" >&2
	exit 1
}
echo "signed with the pinned upload certificate: $1"

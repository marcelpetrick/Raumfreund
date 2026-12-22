#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests verify_upload_signature.sh with a stub apksigner; no Android SDK and no
# signing key are needed.
# Usage: tool/tests/test_verify_upload_signature.sh
# Exit codes: 0 passed; 1 assertion/script failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export RAUMFREUND_ROOT="${work}/repo" ANDROID_HOME="${work}/sdk"
tools="${ANDROID_HOME}/build-tools/36.0.0"
pin_file="${RAUMFREUND_ROOT}/config/upload-certificate.sha256"
apk="${work}/app.apk"
upload=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
other=abababababababababababababababababababababababababababababababab
mkdir -p "${tools}" "$(dirname "${pin_file}")"
touch "${apk}"

# signed_by <digest>...: the stub apksigner reports these signers.
signed_by() {
	local digest number=0
	{
		echo '#!/usr/bin/env bash'
		for digest in "$@"; do
			number=$((number + 1))
			echo "echo 'Signer #${number} certificate SHA-256 digest: ${digest}'"
		done
	} >"${tools}/apksigner"
	chmod +x "${tools}/apksigner"
}

# expect <case> <exit> <message> <args...>
expect() {
	local name="$1" want="$2" message="$3" out status=0
	shift 3
	out="$("${root_dir}/tool/verify_upload_signature.sh" "$@" 2>&1)" || status=$?
	if [[ ${status} -ne ${want} ]] || ! grep -qF -- "${message}" <<<"${out}"; then
		echo "not ok - ${name}: want exit ${want} '${message}', got ${status}: ${out}" >&2
		exit 1
	fi
	echo "ok   - ${name}"
}

signed_by "${upload}"
expect "missing pin" 1 "upload-certificate.sha256 is missing" "${apk}"
echo "TODO" >"${pin_file}"
expect "placeholder pin" 1 "holds no SHA-256 fingerprint" "${apk}"
echo "${upload}" >"${pin_file}"
expect "pinned certificate" 0 "signed with the pinned upload certificate" "${apk}"
signed_by "${other}"
expect "other certificate" 1 "not with the pinned upload certificate" "${apk}"
signed_by "${upload}" "${other}"
expect "second signer" 1 "exactly one signer" "${apk}"
signed_by
expect "no signer" 1 "exactly one signer" "${apk}"
printf '#!/usr/bin/env bash\nexit 1\n' >"${tools}/apksigner"
expect "invalid signature" 1 "apksigner rejects" "${apk}"
expect "missing APK" 2 "usage:" "${work}/none.apk"
expect "no argument" 2 "usage:"
rm -r "${tools}"
expect "missing build-tools" 2 "missing below" "${apk}"

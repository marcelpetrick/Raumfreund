#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests write_signing_config.sh in an isolated temporary signing directory with
# a throw-away key, including the comparison with the pinned certificate.
# Usage: tool/tests/test_write_signing_config.sh
# Exit codes: 0 passed; 1 assertion/script failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${root_dir}/tool/write_signing_config.sh"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export RAUMFREUND_SIGNING_DIR="${work}/target"
export RAUMFREUND_ROOT="${work}/repo"
pin_file="${RAUMFREUND_ROOT}/config/upload-certificate.sha256"
mkdir -p "${RAUMFREUND_ROOT}/config"

fail() { echo "not ok - $*" >&2 && exit 1; }
ok() { echo "ok   - $*"; }

if env -u ANDROID_KEYSTORE_BASE64 -u ANDROID_KEYSTORE_PASSWORD \
	-u ANDROID_KEY_ALIAS -u ANDROID_KEY_PASSWORD "${script}" 2>/dev/null; then
	fail "missing secrets accepted"
fi
[[ ! -e "${RAUMFREUND_SIGNING_DIR}/upload-keystore.jks" ]] || fail "partial key"
ok "missing secrets rejected without partial files"

if ANDROID_KEYSTORE_BASE64='!' ANDROID_KEYSTORE_PASSWORD=changeit \
	ANDROID_KEY_ALIAS=raumfreund ANDROID_KEY_PASSWORD=changeit \
	"${script}" 2>/dev/null; then
	fail "invalid base64 accepted"
fi
[[ ! -e "${RAUMFREUND_SIGNING_DIR}/upload-keystore.jks" ]] || fail "invalid key left"
ok "invalid base64 rejected without partial files"

keytool -genkeypair -keystore "${work}/source.jks" -storepass changeit \
	-keypass changeit -alias raumfreund -keyalg RSA -dname 'CN=Raumfreund Test' \
	-validity 1 >/dev/null 2>&1
encoded="$(base64 -w 0 "${work}/source.jks")"
fingerprint="$(keytool -list -v -keystore "${work}/source.jks" -storepass changeit \
	-alias raumfreund | sed -n 's/^[[:space:]]*SHA256: *//p')"

# write_config [alias]: run the script with the valid throw-away key.
write_config() {
	ANDROID_KEYSTORE_BASE64="${encoded}" ANDROID_KEYSTORE_PASSWORD=changeit \
		ANDROID_KEY_ALIAS="${1:-raumfreund}" ANDROID_KEY_PASSWORD=changeit "${script}"
}

# expect_blocked <case> <message> [alias]: the key must be refused, and nothing
# may be left in the signing directory.
expect_blocked() {
	local out status=0
	out="$(write_config "${3:-}" 2>&1)" || status=$?
	[[ ${status} -eq 1 ]] || fail "$1: want exit 1, got ${status}: ${out}"
	grep -qF -- "$2" <<<"${out}" || fail "$1: no '$2' in: ${out}"
	[[ -z "$(ls -A "${RAUMFREUND_SIGNING_DIR}" 2>/dev/null)" ]] || fail "$1: files left"
	ok "$1"
}

expect_blocked "missing pin blocks the release" "upload-certificate.sha256 is missing"
echo '# fingerprint follows once the key exists' >"${pin_file}"
expect_blocked "pin file without a value is refused" "holds no SHA-256 fingerprint"
printf '0%.0s' {1..64} >"${pin_file}"
expect_blocked "placeholder of zeros is refused" "holds no SHA-256 fingerprint"
echo 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef >"${pin_file}"
expect_blocked "a key with another certificate is refused" "does not match the pinned upload certificate"
expect_blocked "an unknown key alias is refused" "password or alias is invalid" nobody

printf '# upload certificate\n%s\n' "${fingerprint}" >"${pin_file}"
write_config >/dev/null
[[ -s "${RAUMFREUND_SIGNING_DIR}/upload-keystore.jks" ]] || fail "key missing"
grep -q '^keyAlias=raumfreund$' "${RAUMFREUND_SIGNING_DIR}/key.properties" ||
	fail "properties missing"
ok "keystore with the pinned certificate and properties written"

# A line break in a value would add a line to key.properties.
for variable in ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
	for break_char in $'\n' $'\r'; do
		rm -rf "${RAUMFREUND_SIGNING_DIR}"
		status=0
		out="$(env ANDROID_KEYSTORE_BASE64="${encoded}" ANDROID_KEYSTORE_PASSWORD=changeit \
			ANDROID_KEY_ALIAS=raumfreund ANDROID_KEY_PASSWORD=changeit \
			"${variable}=a${break_char}b" "${script}" 2>&1)" || status=$?
		[[ ${status} -eq 1 ]] || fail "${variable} with a line break: exit ${status}"
		grep -qF "${variable} contains a line break" <<<"${out}" || fail "wrong message: ${out}"
		[[ ! -e "${RAUMFREUND_SIGNING_DIR}/key.properties" ]] || fail "properties written"
	done
done
ok "line breaks in passwords and alias are refused"

# Gradle reads key.properties as a Java properties file: special characters
# must be escaped. The keystore password has to stay correct for keytool.
rm -rf "${RAUMFREUND_SIGNING_DIR}"
ANDROID_KEYSTORE_BASE64="${encoded}" ANDROID_KEYSTORE_PASSWORD=changeit \
	ANDROID_KEY_ALIAS=raumfreund ANDROID_KEY_PASSWORD='a b:c=d\e' "${script}" >/dev/null
grep -qxF 'keyPassword=a\ b\:c\=d\\e' "${RAUMFREUND_SIGNING_DIR}/key.properties" ||
	fail "password not escaped: $(cat "${RAUMFREUND_SIGNING_DIR}/key.properties")"
[[ "$(stat -c %a "${RAUMFREUND_SIGNING_DIR}/key.properties")" == 600 ]] ||
	fail "properties readable by others"
ok "special characters are escaped and the file is private"

for arguments in "--bogus" "--remove extra"; do
	status=0
	# shellcheck disable=SC2086 # split into the separate arguments on purpose
	"${script}" ${arguments} >/dev/null 2>&1 || status=$?
	[[ ${status} -eq 2 ]] || fail "'${arguments}': want exit 2, got ${status}"
	[[ -e "${RAUMFREUND_SIGNING_DIR}/key.properties" ]] || fail "'${arguments}' removed files"
done
ok "unknown arguments are a usage error and remove nothing"

"${script}" --remove
[[ ! -e "${RAUMFREUND_SIGNING_DIR}/key.properties" ]] || fail "remove failed"
ok "signing files removed"

#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# build_sbom.sh – write the SBOMs of a release build and validate them.
#
# Usage:   tool/build_sbom.sh --output <name>.spdx.json [--artifact <file>]...
#          tool/build_sbom.sh --check   (only check that the tools are there)
#
# Writes <name>.spdx.json (SPDX 2.3) and, beside it, <name>.cdx.json
# (CycloneDX 1.6) with the same content.
# The only way SBOMs are made: used by the pipeline step "sbom",
# tool/release_debug.sh and the Release workflow. It runs
# tool/license_inventory/generate_sbom.py with the commit and date of HEAD
# ("-dirty" for uncommitted changes) and the dependency report of the last
# release build, then the official validators (pyspdxtools, and
# cyclonedx-python-lib through validate_cyclonedx.py). Either both files
# appear, after both passed, or neither; older ones are removed first.
# Each --artifact (APK, AAB) is listed with its SHA-1 and SHA-256.
#
# Environment: RAUMFREUND_ROOT overrides the repository root (tests).
# Exit codes: 0 written and valid, 1 inputs contradictory or an SBOM invalid,
# 2 usage error, missing input or missing tool.
set -euo pipefail

root_dir="${RAUMFREUND_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=tool/lib/build_provenance.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/build_provenance.sh"
venv_python="${root_dir}/.toolchain/venv/bin/python"
sdk_dependencies="${root_dir}/build/app/outputs/sdk-dependencies/release/sdkDependencies.txt"
validator="spdx_tools.spdx.clitools.pyspdxtools"
cyclonedx_validator="${root_dir}/tool/license_inventory/validate_cyclonedx.py"
output=""
artifacts=()
drafts=() # removed by the EXIT trap

die_usage() {
	echo "build_sbom: $*" >&2
	exit 2
}

usage() {
	sed -n '7,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

check_tools() {
	command -v python3 >/dev/null || die_usage "python3 is required"
	"${venv_python}" -I -c "import ${validator}" 2>/dev/null ||
		die_usage "the SPDX validator is missing, run tool/install_tools.sh"
	"${venv_python}" -I "${cyclonedx_validator}" --check 2>/dev/null ||
		die_usage "the CycloneDX validator is missing, run tool/install_tools.sh"
}

parse_args() {
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--output) output="${2:?--output needs a file}" && shift ;;
		--artifact) artifacts+=(--artifact "${2:?--artifact needs a file}") && shift ;;
		--check) check_tools && exit 0 ;;
		--help | -h) usage && exit 0 ;;
		*) usage >&2 && exit 2 ;;
		esac
		shift
	done
	# The validator recognizes the format by this suffix.
	[[ "${output}" == *.spdx.json ]] || die_usage "--output must name a .spdx.json file"
}

main() {
	local commit time summary cyclonedx
	parse_args "$@"
	check_tools
	[[ -f "${sdk_dependencies}" ]] ||
		die_usage "${sdk_dependencies} is missing, build the release APK first"
	commit="$(git -C "${root_dir}" rev-parse HEAD)" || die_usage "cannot resolve HEAD"
	time="$(git -C "${root_dir}" show -s --format=%ct "${commit}")" || die_usage "cannot read the commit date"
	mkdir -p "$(dirname "${output}")"
	cyclonedx="${output%.spdx.json}.cdx.json"
	rm -f "${output}" "${cyclonedx}"
	drafts=("${output%.spdx.json}.draft.spdx.json" "${output%.spdx.json}.draft.cdx.json")
	trap 'rm -f "${drafts[@]}"' EXIT
	summary="$(python3 "${root_dir}/tool/license_inventory/generate_sbom.py" --root "${root_dir}" \
		--sdk-dependencies "${sdk_dependencies}" --commit "$(build_commit_id "${root_dir}" "${commit}")" \
		--commit-time "${time}" --output "${drafts[0]}" \
		--cyclonedx "${drafts[1]}" "${artifacts[@]}")"
	"${venv_python}" -I -m "${validator}" --infile "${drafts[0]}" || {
		echo "build_sbom: the SBOM is not valid SPDX, nothing written" >&2
		exit 1
	}
	"${venv_python}" -I "${cyclonedx_validator}" "${drafts[1]}" || {
		echo "build_sbom: the SBOM is not valid CycloneDX, nothing written" >&2
		exit 1
	}
	if ! { mv "${drafts[0]}" "${output}" && mv "${drafts[1]}" "${cyclonedx}"; }; then
		rm -f "${output}" "${cyclonedx}"
		echo "build_sbom: cannot put both SBOMs in place, nothing written" >&2
		exit 1
	fi
	echo "${summary}, valid SPDX: ${output#"${root_dir}"/}, valid CycloneDX: ${cyclonedx#"${root_dir}"/}"
}

main "$@"

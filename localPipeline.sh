#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# localPipeline.sh – the single local quality gate of Raumfreund.
#
# Every commit must pass this script. GitHub Actions call the same script (with
# --only/--skip to split it into parallel jobs), so CI never has its own
# commands: change the gate here. A new step must also be added to one of the
# --only lists in .github/workflows/ci.yml; tool/tests/test_pipeline_steps.sh
# fails until it is.
#
# Steps (in order, names usable with --only/--skip):
#   toolchain   ensure the pinned Flutter SDK (tool/flutter.sh)
#   tools       install/verify pinned lint and security tools (tool/install_tools.sh)
#   deps        flutter pub get --enforce-lockfile (app and tool packages)
#   format      dart format check (no changes allowed)
#   analyze     flutter analyze --fatal-infos --fatal-warnings
#   fnlen       100-physical-line limit per function (parser based)
#   shell       shellcheck + shfmt for all shell scripts
#   python      ruff lint/format, mypy --strict, pytest with line and branch
#               coverage gates (>= 99 % each) for the Python tooling
#   tooltests   tests of the repository scripts, and the Dart checker's tests
#               with line and branch coverage gates (>= 99 % each)
#   docs        markdownlint for all Markdown files, also below .github/
#   licenses    license inventory matches pubspec.lock and .flutter-version
#   yaml        yamllint (strict) + actionlint for GitHub workflows
#   secrets     gitleaks secret scan of the git history and working tree
#   vulns       osv-scanner on all lockfiles
#   kotlin      ktlint + detekt for native Android sources
#   native      JVM unit tests with line and branch coverage gates (>= 99 % each)
#               for the Kotlin host code, Android lint
#   test        flutter test with line and branch coverage
#   coverage    line and branch coverage gates (>= 99 % each) on own Dart code
#   apk         flutter build apk --debug
#   privacy     privacy gate: source scan + release APK permissions (tool/check_privacy.sh),
#               JNI symbol verification, then the Android license inventory
#   sbom        SPDX and CycloneDX SBOMs of that release APK, checked with the
#               official validators (tool/build_sbom.sh), into reports/sbom/;
#               needs the output of the tools, deps and privacy steps
#   docker      build the Docker image and verify it (tool/docker_check.sh)
#
# Usage:
#   ./localPipeline.sh                 run all steps
#   ./localPipeline.sh --only analyze,test
#   ./localPipeline.sh --skip apk
#   ./localPipeline.sh --verbose       stream command output instead of logging
#   ./localPipeline.sh --list          print step names
#
# Logs of each step go to reports/pipeline/<step>.log; on failure the log is
# printed. Exit codes: 0 all selected steps passed, 1 at least one step failed,
# 2 invalid arguments.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT_DIR="${ROOT_DIR}/reports/pipeline"
FLUTTER="${ROOT_DIR}/tool/flutter.sh"
TOOLS="${ROOT_DIR}/.toolchain/bin"
VENV="${ROOT_DIR}/.toolchain/venv/bin"
CHECKER_DIR="${ROOT_DIR}/tool/function_length/dart"
COVERAGE_DIR="${ROOT_DIR}/reports/coverage"
COVERAGE_MIN_LINE_PERCENT="99.0"
COVERAGE_MIN_BRANCH_PERCENT="99.0"
ALL_STEPS=(toolchain tools deps format analyze fnlen shell python tooltests docs licenses yaml secrets vulns kotlin native test coverage apk privacy sbom docker)
VERBOSE=0
ONLY=""
SKIP=""
FAILED=0
declare -a SUMMARY_LINES=()

print_usage() {
	sed -n '5,/^set -uo/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'
}

info() { printf '[INFO] %s\n' "$*"; }
error() { printf '[ERROR] %s\n' "$*" >&2; }

mark_result() {
	SUMMARY_LINES+=("$(printf '%-10s : %-4s %s' "$1" "$2" "$3")")
}

print_summary() {
	printf '\n========== Local Pipeline Summary ==========\n'
	printf '%s\n' "${SUMMARY_LINES[@]}"
	printf '============================================\n'
}

# run_logged <step> <command…>: run a command, logging to reports/pipeline.
run_logged() {
	local step="$1" log="${REPORT_DIR}/$1.log"
	shift
	if [[ ${VERBOSE} -eq 1 ]]; then
		"$@" 2>&1 | tee -a "${log}"
		return "${PIPESTATUS[0]}"
	fi
	if "$@" >>"${log}" 2>&1; then
		return 0
	fi
	error "${step} failed. Captured output (${log}):"
	sed 's/^/  | /' "${log}" >&2
	return 1
}

shell_scripts() {
	git -C "${ROOT_DIR}" ls-files --cached --others --exclude-standard '*.sh' |
		sed "s|^|${ROOT_DIR}/|"
}

step_toolchain() { run_logged toolchain "${FLUTTER}" --ensure; }
step_tools() { run_logged tools "${ROOT_DIR}/tool/install_tools.sh"; }

step_deps() {
	run_logged deps "${FLUTTER}" pub get --enforce-lockfile &&
		run_logged deps "${FLUTTER}" pub get --enforce-lockfile -C "${CHECKER_DIR}"
}

step_fnlen() { run_logged fnlen "${ROOT_DIR}/tool/check_function_length.sh"; }

step_python() {
	run_logged python "${VENV}/ruff" check tool &&
		run_logged python "${VENV}/ruff" format --check tool &&
		run_logged python "${VENV}/mypy" --config-file tool/pyproject.toml tool/function_length tool/demo \
			tool/license_inventory &&
		rm -f "${COVERAGE_DIR}/python.lcov" &&
		run_logged python "${VENV}/pytest" -q -c tool/pyproject.toml \
			--cov-report="lcov:${COVERAGE_DIR}/python.lcov" &&
		run_logged python "${ROOT_DIR}/tool/coverage_gate.sh" --include '(^|/)tool/' \
			"${COVERAGE_DIR}/python.lcov" "${COVERAGE_MIN_LINE_PERCENT}" "${COVERAGE_MIN_BRANCH_PERCENT}"
}

step_docs() {
	run_logged docs "${ROOT_DIR}/tool/node/node_modules/.bin/markdownlint" \
		--config "${ROOT_DIR}/config/markdownlint.jsonc" \
		--ignore-path "${ROOT_DIR}/config/markdownlintignore" '**/*.md' '.github/**/*.md'
}

# The inventory checker uses only the standard library, so it runs with the
# system python3: CI jobs without the "tools" step have no venv.
step_licenses() {
	run_logged licenses python3 "${ROOT_DIR}/tool/license_inventory/check_license_inventory.py" \
		--root "${ROOT_DIR}"
}

step_yaml() {
	run_logged yaml "${VENV}/yamllint" --strict -c "${ROOT_DIR}/config/yamllint.yaml" . &&
		run_logged yaml "${TOOLS}/actionlint" -shellcheck "${TOOLS}/shellcheck"
}

step_secrets() {
	run_logged secrets "${ROOT_DIR}/tool/check_secrets.sh"
}

step_vulns() {
	run_logged vulns "${TOOLS}/osv-scanner" scan source --lockfile pubspec.lock \
		--lockfile tool/function_length/dart/pubspec.lock \
		--lockfile tool/node/package-lock.json \
		--lockfile requirements.txt:tool/requirements-dev.txt
}

step_kotlin() { run_logged kotlin "${ROOT_DIR}/tool/kotlin_lint.sh"; }

step_native() {
	local report="${ROOT_DIR}/build/app/reports/coverage/test/debug/report.xml"
	local lcov="${COVERAGE_DIR}/kotlin.lcov"
	rm -f "${report}" "${lcov}"
	run_logged native "${ROOT_DIR}/android/gradlew" -p "${ROOT_DIR}/android" \
		testDebugUnitTest lintDebug :app:createDebugUnitTestCoverageReport &&
		"${ROOT_DIR}/tool/jacoco_to_lcov.sh" "${report}" android/app/src/main/kotlin \
			>"${lcov}" 2>>"${REPORT_DIR}/native.log" &&
		run_logged native "${ROOT_DIR}/tool/coverage_gate.sh" --include '/it/marcelpetrick/raumfreund/' \
			"${lcov}" "${COVERAGE_MIN_LINE_PERCENT}" "${COVERAGE_MIN_BRANCH_PERCENT}"
}

step_format() {
	local dart_bin dirs=(lib test tool)
	dart_bin="$("${FLUTTER}" --ensure)/bin/dart"
	[[ -d integration_test ]] && dirs+=(integration_test)
	run_logged format "${dart_bin}" format --output=none --set-exit-if-changed \
		"${dirs[@]}"
}

step_analyze() {
	# The git-ignored coverage import test lists every library below lib/;
	# regenerate it first so a stale copy cannot reference removed files.
	"${ROOT_DIR}/tool/generate_coverage_imports.sh" &&
		run_logged analyze "${FLUTTER}" analyze --fatal-infos --fatal-warnings &&
		# Excluded from the run above together with the rest of tool/.
		run_logged analyze "$("${FLUTTER}" --ensure)/bin/dart" analyze --fatal-infos \
			tool/demo tool/screenshots
}

step_shell() {
	local scripts=()
	mapfile -t scripts < <(shell_scripts)
	run_logged shell "${TOOLS}/shellcheck" --external-sources "${scripts[@]}" &&
		run_logged shell "${TOOLS}/shfmt" -d "${scripts[@]}"
}

step_tooltests() {
	local test_script status=0
	for test_script in "${ROOT_DIR}"/tool/tests/test_*.sh; do
		run_logged tooltests "${test_script}" || status=1
	done
	# A failed run must not leave an older report for the gate to accept.
	rm -f "${COVERAGE_DIR}/function_length_dart.lcov"
	(cd "${CHECKER_DIR}" && run_logged tooltests "$("${FLUTTER}" --ensure)/bin/dart" analyze --fatal-infos .) || status=1
	(cd "${CHECKER_DIR}" && run_logged tooltests "$("${FLUTTER}" --ensure)/bin/dart" test \
		--coverage-path="${COVERAGE_DIR}/function_length_dart.lcov" --branch-coverage) || status=1
	run_logged tooltests "${ROOT_DIR}/tool/coverage_gate.sh" --include '/tool/function_length/dart/lib/' \
		--sources "${CHECKER_DIR}/lib/src" \
		"${COVERAGE_DIR}/function_length_dart.lcov" "${COVERAGE_MIN_LINE_PERCENT}" \
		"${COVERAGE_MIN_BRANCH_PERCENT}" || status=1
	return "${status}"
}

step_test() {
	rm -f "${ROOT_DIR}/coverage/lcov.info"
	"${ROOT_DIR}/tool/generate_coverage_imports.sh" &&
		run_logged test "${FLUTTER}" test --coverage --branch-coverage --reporter expanded
}

step_coverage() {
	run_logged coverage "${ROOT_DIR}/tool/coverage_gate.sh" \
		"${ROOT_DIR}/coverage/lcov.info" "${COVERAGE_MIN_LINE_PERCENT}" "${COVERAGE_MIN_BRANCH_PERCENT}"
}

step_apk() { run_logged apk "${FLUTTER}" build apk --debug; }

# The debug APK of the apk step legitimately holds INTERNET (hot reload), so
# the permission proof builds the release variant it ships: without
# android/key.properties Gradle signs it with the debug key, which is fine here.
step_privacy() {
	local dexdump
	# shellcheck source=tool/lib/android_sdk.sh
	source "${ROOT_DIR}/tool/lib/android_sdk.sh"
	dexdump="$(pinned_build_tools)/dexdump" || return 2
	run_logged privacy "${ROOT_DIR}/tool/check_privacy.sh" --source-only &&
		run_logged privacy "${FLUTTER}" build apk --release &&
		run_logged privacy "${ROOT_DIR}/tool/check_privacy.sh" --apk-only &&
		run_logged privacy python3 "${ROOT_DIR}/tool/license_inventory/check_jni_symbols.py" \
			"${ROOT_DIR}/build/app/outputs/flutter-apk/app-release.apk" "${dexdump}" &&
		run_logged privacy python3 "${ROOT_DIR}/tool/license_inventory/check_license_inventory.py" \
			--root "${ROOT_DIR}" \
			--sdk-dependencies "${ROOT_DIR}/build/app/outputs/sdk-dependencies/release/sdkDependencies.txt"
}

step_sbom() {
	local version
	version="$("${ROOT_DIR}/tool/bump_version.sh" --current)" || return 1
	rm -rf "${ROOT_DIR}/reports/sbom"
	run_logged sbom "${ROOT_DIR}/tool/build_sbom.sh" \
		--artifact "${ROOT_DIR}/build/app/outputs/flutter-apk/app-release.apk" \
		--output "${ROOT_DIR}/reports/sbom/raumfreund-${version%+*}.spdx.json"
}

step_docker() { run_logged docker "${ROOT_DIR}/tool/docker_check.sh"; }

# Explicit dispatch (instead of calling "step_${step}") keeps every call
# visible to static analysis and makes typos fail loudly.
dispatch_step() {
	case "$1" in
	toolchain) step_toolchain ;;
	tools) step_tools ;;
	deps) step_deps ;;
	format) step_format ;;
	analyze) step_analyze ;;
	fnlen) step_fnlen ;;
	shell) step_shell ;;
	python) step_python ;;
	tooltests) step_tooltests ;;
	docs) step_docs ;;
	licenses) step_licenses ;;
	yaml) step_yaml ;;
	secrets) step_secrets ;;
	vulns) step_vulns ;;
	kotlin) step_kotlin ;;
	native) step_native ;;
	test) step_test ;;
	coverage) step_coverage ;;
	apk) step_apk ;;
	privacy) step_privacy ;;
	sbom) step_sbom ;;
	docker) step_docker ;;
	*) error "No implementation for step '$1'" && return 1 ;;
	esac
}

contains() { [[ ",$1," == *",$2,"* ]]; }

selected() {
	if [[ -n "${ONLY}" ]]; then contains "${ONLY}" "$1" && return 0 || return 1; fi
	! contains "${SKIP}" "$1"
}

# A list must be step names joined by commas only: selected() matches between
# commas, so "shell, yaml" would silently skip steps and still pass.
validate_steps() {
	local step
	[[ -z "$1" || "$1" =~ ^[a-z]+(,[a-z]+)*$ ]] || {
		error "Step list '$1' must be names joined by commas, without spaces."
		exit 2
	}
	for step in ${1//,/ }; do
		[[ " ${ALL_STEPS[*]} " == *" ${step} "* ]] || {
			error "Unknown step '${step}'. Use --list."
			exit 2
		}
	done
}

parse_args() {
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--only) ONLY="${2:?--only needs steps}" && shift ;;
		--skip) SKIP="${2:?--skip needs steps}" && shift ;;
		--verbose) VERBOSE=1 ;;
		--list) printf '%s\n' "${ALL_STEPS[@]}" && exit 0 ;;
		-h | --help) print_usage && exit 0 ;;
		*) error "Unknown argument '$1'" && print_usage >&2 && exit 2 ;;
		esac
		shift
	done
	validate_steps "${ONLY}"
	validate_steps "${SKIP}"
}

run_step() {
	local step="$1" started duration
	if ! selected "${step}"; then
		mark_result "${step}" "SKIP" "not selected"
		return
	fi
	info "Running ${step} …"
	: >"${REPORT_DIR}/${step}.log"
	started=${SECONDS}
	if dispatch_step "${step}"; then
		duration=$((SECONDS - started))
		mark_result "${step}" "PASS" "${duration}s$(step_details "${step}")"
	else
		FAILED=1
		mark_result "${step}" "FAIL" "see ${REPORT_DIR#"${ROOT_DIR}"/}/${step}.log"
	fi
}

step_details() {
	case "$1" in
	coverage | native) printf ' – %s' "$(tail -2 "${REPORT_DIR}/$1.log" | paste -sd ';' -)" ;;
	test) printf ' – %s' "$(grep -Eo '\+[0-9]+.*All tests passed!' "${REPORT_DIR}/test.log" | tail -1)" ;;
	sbom | docker) printf ' – %s' "$(tail -1 "${REPORT_DIR}/$1.log")" ;;
	esac
}

main() {
	parse_args "$@"
	cd "${ROOT_DIR}" || exit 1
	mkdir -p "${REPORT_DIR}" "${COVERAGE_DIR}"
	local step
	for step in "${ALL_STEPS[@]}"; do
		run_step "${step}"
	done
	print_summary
	exit "${FAILED}"
}

main "$@"

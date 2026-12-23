#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Tests that CI runs every step of localPipeline.sh. The CI jobs select steps
# with fixed --only lists, so a new step would otherwise be skipped there
# without a message. Exception: "docker", which docker.yml covers with
# tool/docker_check.sh. Also checks that the header of localPipeline.sh lists
# the steps in the order in which they run, that a malformed step list is
# refused instead of skipping steps, and that the docs step names every dot
# folder with Markdown files.
#
# Usage: tool/tests/test_pipeline_steps.sh
# Exit codes: 0 passed; 1 assertion failure.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pipeline="${root_dir}/localPipeline.sh"
workflows="${root_dir}/.github/workflows"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

fail() { echo "not ok - $*" >&2 && exit 1; }
ok() { echo "ok   - $*"; }

# Prints the steps of all --only lists in the given workflows, one per line.
# Joining the lines first also covers a list on the line after --only.
ci_steps() {
	sed 's/^[[:space:]]*#.*//' "$@" | tr -s '[:space:]' ' ' |
		grep -oE 'localPipeline\.sh --only [a-z,]+' | sed 's/.* //' | tr ',' '\n' | sort -u
}

# Prints the pipeline steps (except docker) that no --only list selects.
missing_steps() {
	comm -23 <("${pipeline}" --list | grep -vx docker | sort) <(ci_steps "$@")
}

missing="$(missing_steps "${workflows}"/*.yml)"
[[ -z "${missing}" ]] || fail "steps not run by any CI job: ${missing//$'\n'/, }"
ok "every pipeline step runs in CI"

unknown="$(comm -13 <("${pipeline}" --list | sort) <(ci_steps "${workflows}"/*.yml))"
[[ -z "${unknown}" ]] || fail "CI selects unknown steps: ${unknown//$'\n'/, }"
ok "CI selects only existing steps"

grep -q 'run: tool/docker_check.sh' "${workflows}/docker.yml" ||
	fail "docker.yml no longer runs tool/docker_check.sh"
ok "docker.yml covers the docker step"

# The check must notice a step that is dropped from a list.
sed 's/,vulns,/,/' "${workflows}/ci.yml" >"${work}/ci.yml"
[[ "$(missing_steps "${work}/ci.yml")" == vulns ]] || fail "dropped step not detected"
ok "a step missing in CI is reported"

for list in 'shell yaml' 'shell, yaml' ',' 'shell,' 'nosuchstep'; do
	for option in --only --skip; do
		status=0
		"${pipeline}" "${option}" "${list}" >/dev/null 2>&1 || status=$?
		[[ ${status} -eq 2 ]] || fail "${option} '${list}': expected exit 2, got ${status}"
	done
done
ok "malformed step lists are refused"

documented="$(sed -n '/^# Steps (in order/,/^# Usage:/s/^#   \([a-z]\{1,\}\) .*/\1/p' "${pipeline}")"
[[ "${documented}" == "$("${pipeline}" --list)" ]] ||
	fail "the header of localPipeline.sh does not list the steps in running order"
ok "the documented step order is the running order"

# markdownlint skips a folder that starts with a dot unless a pattern names it.
dot_folders="$(git -C "${root_dir}" ls-files '*.md' | sed -n 's|^\(\.[^/]*\)/.*|\1|p' | sort -u)"
[[ -n "${dot_folders}" ]] || fail "no dot folder with Markdown files found"
while IFS= read -r folder; do
	grep -qF "'${folder}/**/*.md'" "${pipeline}" ||
		fail "the docs step does not lint the Markdown files below ${folder}/"
done <<<"${dot_folders}"
ok "the docs step covers the Markdown files in dot folders"

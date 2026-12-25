#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Check a CycloneDX 1.6 JSON file with the official library's strict validator.

Needs cyclonedx-python-lib[json-validation] from the project venv;
tool/build_sbom.sh runs it with that interpreter.

Usage: validate_cyclonedx.py FILE | --check
--check only proves that the validator works, on a minimal document.
Exit codes: 0 valid, 1 invalid, 2 usage, unreadable file or missing library.
"""

from __future__ import annotations

import sys
from pathlib import Path

MINIMAL = '{"bomFormat": "CycloneDX", "specVersion": "1.6", "version": 1}'


def main(argv: list[str] | None = None) -> int:
    """Command line entry point; see the module docstring."""
    arguments = sys.argv[1:] if argv is None else argv
    if len(arguments) != 1:
        print("usage: validate_cyclonedx.py FILE | --check", file=sys.stderr)
        return 2
    try:
        # Imported here so that a missing library is an exit code, not a trace.
        from cyclonedx.exception import MissingOptionalDependencyException  # noqa: PLC0415
        from cyclonedx.schema import SchemaVersion  # noqa: PLC0415
        from cyclonedx.validation.json import JsonStrictValidator  # noqa: PLC0415
    except ImportError as error:
        print(f"CycloneDX validator: {error}", file=sys.stderr)
        return 2
    problem: object | None
    try:
        check = arguments[0] == "--check"
        text = MINIMAL if check else Path(arguments[0]).read_text(encoding="utf-8")
        # A parse error is raised, a schema error is returned.
        problem = JsonStrictValidator(SchemaVersion.V1_6).validate_str(text)
    except (OSError, MissingOptionalDependencyException) as error:
        print(f"CycloneDX validator: {error}", file=sys.stderr)
        return 2
    except ValueError as error:
        problem = error
    if problem is not None:
        print(f"CycloneDX validator: {problem}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

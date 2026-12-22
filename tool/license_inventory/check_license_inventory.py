#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Keep the third-party license inventory in step with the lockfile.

Purpose: docs/third-party-licenses.md lists every Dart package with its
exact version and license. A dependency update that forgets the inventory
would silently make the published license notice wrong, so this check
compares the document with pubspec.lock and .flutter-version:

  * every package in pubspec.lock has a row with the same version,
  * no row names a package that is no longer locked,
  * no package is listed twice with different versions,
  * the Flutter version in the introduction matches .flutter-version,
  * with --sdk-dependencies (the AGP report of a release build), every
    shipped Android library has a row with the same version and no row names
    a library that no longer ships.

Dart rows are table rows whose first cell is a backticked package name and
whose second cell is a version (Android rows name a Maven group and an
artifact instead, so they never match); Android rows are the ones with a
backticked group and a backticked artifact. generate_sbom.py reuses the parsers
here and also needs the licence and the last or source column of these rows.

Usage:      check_license_inventory.py [--root DIR] [--sdk-dependencies FILE]
Exit codes: 0 consistent, 1 mismatches found, 2 usage or missing input.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections.abc import Iterator
from dataclasses import dataclass
from pathlib import Path

INVENTORY = Path("docs/third-party-licenses.md")
LOCKFILE = Path("pubspec.lock")
FLUTTER_VERSION = Path(".flutter-version")

_LOCK_PACKAGE = re.compile(r"^  ([A-Za-z0-9_]+):\s*$")
_LOCK_FIELD = re.compile(r'^ {4,6}(source|sha256|url|version): "?([^"\s]+)"?\s*$')
_DOC_ROW = re.compile(
    r"^\| `([a-z0-9_]+)` \| ([0-9][^ |]*) \|(?: ([^|]+?) \|)?(?: [^|]+ \| ([^|]+?) \|)?"
)
_DOC_FLUTTER = re.compile(r"Flutter `([^`]+)`")
_DOC_ANDROID = re.compile(
    r"^\| `([\w.\-]+)` \| `([\w.\-]+)` \| ([^ |]+) \|(?: ([^|]+?) \|)?(?: ([^|]+?) \|)?",
    re.MULTILINE,
)
_DOC_SHIPPED = re.compile(r"^## What ships in the release APK$(.*?)(?=^## |\Z)", re.M | re.S)
_SDK_LIBRARY = re.compile(
    r'maven_library \{\s*groupId: "([^"]+)"\s*artifactId: "([^"]+)"\s*version: "([^"]+)"'
)


@dataclass(frozen=True)
class LockedPackage:
    """One package of pubspec.lock; fields the lockfile omits are empty."""

    version: str
    source: str
    url: str
    sha256: str


@dataclass(frozen=True)
class InventoryRow:
    """One table row; ``note`` is the Android use or the Maven repository."""

    version: str
    license: str
    note: str


def parse_lock_packages(text: str) -> dict[str, LockedPackage]:
    """Return every package of a pubspec.lock file with its origin."""
    packages: dict[str, LockedPackage] = {}
    current: str | None = None
    fields: dict[str, str] = {}
    for line in text.splitlines():
        if package := _LOCK_PACKAGE.match(line):
            current, fields = package.group(1), {}
        elif (field := _LOCK_FIELD.match(line)) and current is not None:
            fields[field.group(1)] = field.group(2)
            if field.group(1) == "version":  # pub writes the version last
                packages[current] = LockedPackage(
                    fields["version"],
                    fields.get("source", ""),
                    fields.get("url", ""),
                    fields.get("sha256", ""),
                )
                current = None
    return packages


def parse_lock(text: str) -> dict[str, str]:
    """Return ``{package: version}`` of a pubspec.lock file."""
    return {name: package.version for name, package in parse_lock_packages(text).items()}


def shipped_section(text: str) -> str:
    """Return the part of the inventory about the release APK's contents."""
    section = _DOC_SHIPPED.search(text)
    return section.group(1) if section else ""


def dart_rows(text: str) -> Iterator[tuple[str, InventoryRow]]:
    """Yield every Dart row as ``(package, row)`` in document order."""
    for line in text.splitlines():
        if row := _DOC_ROW.match(line):
            name, version, license_id, note = row.groups(default="")
            yield name, InventoryRow(version, license_id, note)


def android_rows(text: str) -> dict[tuple[str, str], InventoryRow]:
    """Return the Android rows as ``{(group, artifact): row}``."""
    return {
        (group, artifact): InventoryRow(version, license_id, repository)
        for group, artifact, version, license_id, repository in _DOC_ANDROID.findall(text)
    }


def parse_sdk_report(text: str) -> dict[tuple[str, str], str]:
    """Return ``{(group, artifact): version}`` of an AGP sdkDependencies.txt."""
    return {(g, a): version for g, a, version in _SDK_LIBRARY.findall(text)}


def parse_inventory(text: str) -> tuple[dict[str, str], list[str]]:
    """Return the Dart rows ``{package: version}`` and duplicate conflicts."""
    rows: dict[str, str] = {}
    problems: list[str] = []
    for name, row in dart_rows(text):
        version = row.version
        if rows.get(name, version) != version:
            problems.append(f"{name}: listed as {rows[name]} and {version}")
        rows.setdefault(name, version)
    return rows, problems


def compare(locked: dict[str, str], listed: dict[str, str]) -> list[str]:
    """Describe every difference between the lockfile and the inventory."""
    problems = [f"{name} {locked[name]}: missing" for name in sorted(locked.keys() - listed)]
    problems += [f"{name}: listed but not locked" for name in sorted(listed.keys() - locked)]
    problems += [
        f"{name}: listed as {listed[name]}, locked {locked[name]}"
        for name in sorted(locked.keys() & listed)
        if locked[name] != listed[name]
    ]
    return problems


def check_flutter(text: str, pinned: str) -> list[str]:
    """Check that the inventory names the pinned Flutter version."""
    found = _DOC_FLUTTER.search(text)
    if found is None:
        return ["the Flutter version is not stated"]
    if found.group(1) != pinned:
        return [f"Flutter: listed as {found.group(1)}, pinned {pinned}"]
    return []


def compare_android(sdk_report: str, inventory: str) -> list[str]:
    """Compare the shipped Android libraries with the inventory's rows."""
    shipped = parse_sdk_report(sdk_report)
    listed = {key: row.version for key, row in android_rows(inventory).items()}
    problems = [
        f"{g}:{a} {shipped[g, a]}: Android library missing"
        for g, a in sorted(shipped.keys() - listed)
    ]
    problems += [f"{g}:{a}: listed but not shipped" for g, a in sorted(listed.keys() - shipped)]
    problems += [
        f"{g}:{a}: listed as {listed[g, a]}, shipped {shipped[g, a]}"
        for g, a in sorted(shipped.keys() & listed)
        if shipped[g, a] != listed[g, a]
    ]
    return problems


def check(root: Path, sdk_dependencies: Path | None = None) -> list[str]:
    """Run every consistency check below ``root``."""
    inventory = (root / INVENTORY).read_text(encoding="utf-8")
    locked = parse_lock((root / LOCKFILE).read_text(encoding="utf-8"))
    pinned = (root / FLUTTER_VERSION).read_text(encoding="utf-8").strip()
    listed, problems = parse_inventory(inventory)
    problems += compare(locked, listed) + check_flutter(inventory, pinned)
    if sdk_dependencies is not None:
        report = sdk_dependencies.read_text(encoding="utf-8")
        problems += compare_android(report, inventory)
    return problems


def main(argv: list[str] | None = None) -> int:
    """Command line entry point; see the module docstring."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", type=Path, default=Path(), help="repository root")
    parser.add_argument(
        "--sdk-dependencies", type=Path, help="AGP sdkDependencies.txt of a release build"
    )
    args = parser.parse_args(argv)
    try:
        problems = check(args.root, args.sdk_dependencies)
    except OSError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    for problem in problems:
        print(f"{INVENTORY}: {problem}", file=sys.stderr)
    if problems:
        print("Update the inventory together with the dependencies.", file=sys.stderr)
        return 1
    print(f"{INVENTORY}: consistent with {LOCKFILE} and {FLUTTER_VERSION}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

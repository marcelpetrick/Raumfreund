#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Write the SPDX 2.3 JSON SBOM of what the release APK ships.

With --cyclonedx the same content is also written as CycloneDX 1.6 JSON
(cyclonedx_document.py).

Normally started by tool/build_sbom.sh, which adds commit, date and the check
with the official validators. Standard library only.

Contents: the app, the Dart runtime packages with their dependencies, the
Flutter framework, engine and Dart runtime, the Android libraries, the bundled
font, shaders and alarm sound, and every --artifact file with its checksums.

Versions and membership come from the build (pubspec.yaml, pubspec.lock,
.flutter-version, pub's package graph, AGP's report of a release build),
licences from docs/third-party-licenses.md. Every difference between the two
is an error, and so is a component without licence or version. Only the
alarm sound and its recordings have no version; checksums identify them.
The app's own bundled files must be known as well: res/raw, the flutter section
of pubspec.yaml and assets/licenses/. Assets inside packages are not compared.

The output depends only on the inputs: no clock, no host data, sorted lists.

Usage: generate_sbom.py --sdk-dependencies FILE --commit SHA --commit-time EPOCH
                        --output FILE [--cyclonedx FILE]
                        [--artifact FILE]... [--root DIR]
Exit codes: 0 written, 1 inputs incomplete or contradictory, 2 usage or
unreadable input.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Any
from urllib.parse import quote

import check_license_inventory as inventory
import cyclonedx_document

REPOSITORY = "https://github.com/marcelpetrick/Raumfreund"
OWNER = "Person: Marcel Petrick"
APP_LICENSE = "GPL-3.0-only"
PACKAGE_GRAPH = Path(".dart_tool/package_graph.json")
RAW_RESOURCES = Path("android/app/src/main/res/raw")
ALARM_SOUND = "alarm_too_loud.ogg"
PUBSPEC = Path("pubspec.yaml")
LICENSE_TEXTS = Path("assets/licenses")
# Every line pubspec.yaml may have below "flutter:". A new asset, font or
# shader needs a component here first.
PUBSPEC_ENTRIES = {
    "uses-material-design: true",  # the Material Icons font
    "generate: true",
    "assets:",
    f"- {LICENSE_TEXTS}/",
}
FLUTTER_GIT = "git+https://github.com/flutter/flutter.git"
DART_GIT = "git+https://github.com/dart-lang/sdk.git"

FRAMEWORK, ENGINE, DART = "Flutter framework", "Flutter engine", "Dart runtime"
SDK_ASSETS = ("Material Icons font", "Fragment shaders")
ENGINE_NOTICES = "LicenseRef-Flutter-Engine-Notices"
# Maven repositories by their name in the inventory; None is purl's default.
MAVEN_REPOSITORIES = {
    "Maven Central": None,
    "Google Maven": "https://maven.google.com",
    "Flutter engine Maven repository": "https://storage.googleapis.com/download.flutter.io",
}

_APP_VERSION = re.compile(r"^version: (\d+\.\d+\.\d+\+\d+)$", re.MULTILINE)
_DART_VERSION = re.compile(r'^  dart: "(\d+\.\d+\.\d+)"$', re.MULTILINE)
_YAML_COMMENT = re.compile(r"(?:^|[ \t]+)#.*$", re.MULTILINE)
_FLUTTER_SECTION = re.compile(r"^flutter:$(.*?)(?=^\S|\Z)", re.MULTILINE | re.DOTALL)
_LICENSE_TEXT = re.compile(rf"`({LICENSE_TEXTS}/[^`]+)`")
_FLUTTER_TABLE = re.compile(
    r"^### Flutter engine and framework$(.*?)(?=^### |\Z)", re.MULTILINE | re.DOTALL
)
_FLUTTER_ROW = re.compile(
    r"^\| ([A-Z][A-Za-z ]+?)(?: \([^|]*\))? \| `?([^|`]+?)`? \| ([^|]+?) \|", re.MULTILINE
)
_SOUND_ROW = re.compile(
    r"^\| \w+ \| \[([^\]]+)\]\((https://[^)]+)\) \| ([^|]+?) \| `([0-9a-f]{64})` \|", re.MULTILINE
)


class SbomError(Exception):
    """The inputs do not describe one consistent, complete product."""


@dataclass(frozen=True)
class Component:
    """One SPDX package; ``checksums`` maps algorithm names to hex digests."""

    spdx_id: str
    name: str
    version: str
    license: str
    download: str = "NOASSERTION"
    purl: str = ""
    checksums: tuple[tuple[str, str], ...] = ()
    comment: str = ""
    purpose: str = "LIBRARY"
    group: str = ""  # Maven group, which SPDX has as part of the name


Relationship = tuple[str, str, str]


def spdx_id(*parts: str) -> str:
    """Build an identifier from the characters SPDX allows."""
    return "SPDXRef-" + "-".join(re.sub(r"[^A-Za-z0-9.]+", "-", part) for part in parts)


def find(pattern: re.Pattern[str], text: str, what: str) -> str:
    """Return the first group of ``pattern`` or fail naming ``what``."""
    match = pattern.search(text)
    if match is None:
        raise SbomError(f"{what} not found")
    return match.group(1)


def digests(path: Path) -> tuple[tuple[str, str], ...]:
    """Return SHA-1 (which SPDX requires for files) and SHA-256 of a file."""
    data = path.read_bytes()
    sha1 = hashlib.sha1(data, usedforsecurity=False).hexdigest()
    return ("SHA1", sha1), ("SHA256", hashlib.sha256(data).hexdigest())


def runtime_graph(graph: dict[str, Any]) -> tuple[list[str], dict[str, list[str]]]:
    """Return the app's direct packages and ``{package: dependencies}``.

    Dev dependencies of the app are not followed: they never ship.
    """
    dependencies = {p["name"]: sorted(p["dependencies"]) for p in graph["packages"]}
    direct = dependencies[graph["roots"][0]]
    runtime: dict[str, list[str]] = {}
    pending = list(direct)
    while pending:
        name = pending.pop()
        if name not in runtime:
            runtime[name] = dependencies[name]
            pending += dependencies[name]
    return direct, runtime


class Sbom:
    """Collects components and relationships from the repository at ``root``."""

    def __init__(self, root: Path, sdk_report: Path, commit: str) -> None:
        """Read all inputs; raises if inventory and build already differ."""
        if problems := inventory.check(root, sdk_report):
            raise SbomError("\n".join(problems))
        self.root = root
        self.commit = commit
        self.lock_text = self._read(inventory.LOCKFILE)
        self.flutter = self._read(inventory.FLUTTER_VERSION).strip()
        self.version = find(_APP_VERSION, self._read(PUBSPEC), "app version")
        self.document = self._read(inventory.INVENTORY)
        self.shipped = inventory.shipped_section(self.document)
        self.android = inventory.parse_sdk_report(sdk_report.read_text(encoding="utf-8"))
        self.app = spdx_id("App")
        self.components: list[Component] = []
        self.resolved: set[str] = set()  # dependencies completely known
        self.relationships: set[Relationship] = {("SPDXRef-DOCUMENT", "DESCRIBES", self.app)}
        self._add_app()
        self._add_flutter()
        self._add_dart()
        self._add_android()
        self._check_assets()
        self._add_alarm_sound()

    def _read(self, path: Path) -> str:
        return (self.root / path).read_text(encoding="utf-8")

    def _add(self, component: Component) -> None:
        if component.license.strip() in ("", "NONE", "NOASSERTION"):
            raise SbomError(f"{component.name}: no licence in {inventory.INVENTORY}")
        if not component.version and not component.checksums:
            raise SbomError(f"{component.name}: neither version nor checksum")
        self.components.append(component)

    def _relate(self, origin: str, kind: str, target: str) -> None:
        self.relationships.add((origin, kind, target))

    def _add_app(self) -> None:
        clean = self.commit.removesuffix("-dirty")
        self._add(
            Component(
                self.app,
                "raumfreund",
                self.version,
                APP_LICENSE,
                f"git+{REPOSITORY}.git@{clean}",
                f"pkg:github/marcelpetrick/raumfreund@{clean}",
                purpose="APPLICATION",
            )
        )

    def _flutter_versions(self) -> dict[str, str]:
        """Return the versions the build uses for the rows of the SDK table."""
        revisions = {
            version.partition("-")[2]
            for (group, _), version in self.android.items()
            if group == "io.flutter"
        }
        if len(revisions) != 1:
            raise SbomError(f"expected one Flutter engine revision, found {sorted(revisions)}")
        return {
            FRAMEWORK: self.flutter,
            ENGINE: revisions.pop(),
            DART: find(_DART_VERSION, self.lock_text, "exact Dart version"),
            **dict.fromkeys(SDK_ASSETS, self.flutter),
        }

    def _add_flutter(self) -> None:
        versions = self._flutter_versions()
        table = find(_FLUTTER_TABLE, self.shipped, "Flutter SDK table")
        rows = {
            name: (version, license_id)
            for name, version, license_id in _FLUTTER_ROW.findall(table)
            if name != "Component"  # the header row
        }
        listed = {name: version for name, (version, _) in rows.items()}
        if listed != versions:
            raise SbomError(f"Flutter SDK rows: listed {listed}, built with {versions}")
        origin = {
            ENGINE: (
                f"{FLUTTER_GIT}@{self.flutter}#engine",
                f"flutter/flutter@{self.flutter}#engine",
            ),
            DART: (f"{DART_GIT}@{versions[DART]}", f"dart-lang/sdk@{versions[DART]}"),
            FRAMEWORK: (f"{FLUTTER_GIT}@{self.flutter}", f"flutter/flutter@{self.flutter}"),
        }
        for name, (version, license_id) in rows.items():
            download, github = origin.get(name, (origin[FRAMEWORK][0], ""))
            self._add(
                Component(
                    spdx_id(name),
                    name,
                    version,
                    license_id,
                    download,
                    f"pkg:github/{github}" if github else "",
                    purpose="FILE" if name in SDK_ASSETS else "FRAMEWORK",
                )
            )
        self._relate(self.app, "DEPENDS_ON", spdx_id(FRAMEWORK))
        self._relate(spdx_id(FRAMEWORK), "DEPENDS_ON", spdx_id(ENGINE))
        self._relate(spdx_id(ENGINE), "CONTAINS", spdx_id(DART))
        for name in SDK_ASSETS:
            self._relate(spdx_id(FRAMEWORK), "CONTAINS", spdx_id(name))

    def _add_dart(self) -> None:
        graph = json.loads(self._read(PACKAGE_GRAPH))
        direct, runtime = runtime_graph(graph)
        rows = dict(inventory.dart_rows(self.shipped))
        if differing := sorted(rows.keys() ^ runtime.keys()):
            raise SbomError(f"runtime packages differ from the shipped rows: {differing}")
        locked = inventory.parse_lock_packages(self.lock_text)
        for name in direct:
            self._relate(self.app, "DEPENDS_ON", spdx_id("Dart", name))
        for name, dependencies in runtime.items():
            self._add(self._dart_component(name, locked[name], rows[name]))
            self.resolved.add(spdx_id("Dart", name))
            for dependency in dependencies:
                self._relate(spdx_id("Dart", name), "DEPENDS_ON", spdx_id("Dart", dependency))
            if locked[name].source == "sdk":
                self._relate(spdx_id(FRAMEWORK), "CONTAINS", spdx_id("Dart", name))

    def _dart_component(
        self, name: str, locked: inventory.LockedPackage, row: inventory.InventoryRow
    ) -> Component:
        identifier = spdx_id("Dart", name)
        comment = f"Use in the Android build: {row.note}"
        if locked.source == "sdk":  # pub locks these as 0.0.0
            source = f"{FLUTTER_GIT}@{self.flutter}"
            return Component(identifier, name, self.flutter, row.license, source, comment=comment)
        if locked.source != "hosted" or locked.url != "https://pub.dev" or not locked.sha256:
            raise SbomError(f"{name}: not a pub.dev package with a checksum")
        return Component(
            identifier,
            name,
            locked.version,
            row.license,
            f"https://pub.dev/api/archives/{name}-{locked.version}.tar.gz",
            f"pkg:pub/{name}@{quote(locked.version)}",
            (("SHA256", locked.sha256),),
            comment,
        )

    def _add_android(self) -> None:
        rows = inventory.android_rows(self.shipped)
        if differing := sorted(rows.keys() ^ self.android.keys()):
            raise SbomError(f"Android libraries differ from the shipped rows: {differing}")
        for (group, artifact), version in self.android.items():
            row = rows[group, artifact]
            name = f"{group}:{artifact}"
            if row.note not in MAVEN_REPOSITORIES:
                raise SbomError(f"{name}: unknown Maven repository '{row.note}'")
            repository = MAVEN_REPOSITORIES[row.note]
            qualifier = f"?repository_url={quote(repository, safe='')}" if repository else ""
            purl = f"pkg:maven/{group}/{artifact}@{quote(version)}{qualifier}"
            identifier = spdx_id("Maven", group, artifact)
            self._add(Component(identifier, name, version, row.license, purl=purl, group=group))
            self._relate(self.app, "DEPENDS_ON", identifier)
            if group == "io.flutter":
                self._relate(spdx_id(ENGINE), "CONTAINS", identifier)

    def _check_assets(self) -> None:
        """Fail on assets and fonts nobody listed; licence texts are no components."""
        # Comments go first: one at the left margin does not end the section.
        pubspec = _YAML_COMMENT.sub("", self._read(PUBSPEC))
        section = find(_FLUTTER_SECTION, pubspec, f"flutter section of {PUBSPEC}")
        entries = {line.strip() for line in section.splitlines()} - {""}
        if differing := sorted(entries ^ PUBSPEC_ENTRIES):
            raise SbomError(f"unknown or missing flutter entries in {PUBSPEC}: {differing}")
        bundled = {f"{LICENSE_TEXTS}/{path.name}" for path in (self.root / LICENSE_TEXTS).iterdir()}
        if differing := sorted(bundled ^ set(_LICENSE_TEXT.findall(self.document))):
            raise SbomError(f"bundled files differ from {inventory.INVENTORY}: {differing}")

    def _add_alarm_sound(self) -> None:
        raw = self.root / RAW_RESOURCES
        if (found := sorted(path.name for path in raw.iterdir())) != [ALARM_SOUND]:
            raise SbomError(f"unknown bundled files in {RAW_RESOURCES}: {found}")
        recordings = _SOUND_ROW.findall(self.document)
        licenses = sorted({license_id for _, _, license_id, _ in recordings})
        sound = spdx_id("Asset", ALARM_SOUND)
        self._add(
            Component(
                sound,
                ALARM_SOUND,
                "",
                " AND ".join(licenses),
                f"git+{REPOSITORY}.git@{self.commit.removesuffix('-dirty')}#{RAW_RESOURCES}/{ALARM_SOUND}",
                checksums=digests(raw / ALARM_SOUND),
                comment="Cut and mixed from the recordings by tool/build_alarm_sound.sh",
                purpose="FILE",
            )
        )
        self._relate(self.app, "CONTAINS", sound)
        for title, page, license_id, sha256 in recordings:
            recording = spdx_id("Recording", title)
            checksum = (("SHA256", sha256),)
            self._add(
                Component(
                    recording, title, "", license_id, page, checksums=checksum, purpose="FILE"
                )
            )
            self._relate(sound, "GENERATED_FROM", recording)


def package_json(component: Component) -> dict[str, Any]:
    """Return the SPDX package object of a component."""
    package: dict[str, Any] = {
        "SPDXID": component.spdx_id,
        "name": component.name,
        "downloadLocation": component.download,
        "filesAnalyzed": False,
        "licenseConcluded": component.license,
        "licenseDeclared": component.license,
        "primaryPackagePurpose": component.purpose,
    }
    if component.version:
        package["versionInfo"] = component.version
    if component.purpose == "APPLICATION":
        package["supplier"] = OWNER
    if component.comment:
        package["comment"] = component.comment
    if component.checksums:
        package["checksums"] = checksums_json(component.checksums)
    if component.purl:
        package["externalRefs"] = [
            {
                "referenceCategory": "PACKAGE-MANAGER",
                "referenceType": "purl",
                "referenceLocator": component.purl,
            }
        ]
    return package


def checksums_json(checksums: Iterable[tuple[str, str]]) -> list[dict[str, str]]:
    """Return the SPDX form of ``(algorithm, digest)`` pairs."""
    return [{"algorithm": name, "checksumValue": value} for name, value in checksums]


def build_document(sbom: Sbom, created: datetime, artifacts: Iterable[Path]) -> dict[str, Any]:
    """Return the SPDX document; ``artifacts`` are the built APK or AAB files."""
    relationships = set(sbom.relationships)
    files = []
    namespace = f"{REPOSITORY}/spdx/{sbom.version.replace('+', '-build')}-{sbom.commit}"
    for artifact in sorted(artifacts):
        identifier = spdx_id("File", artifact.name)
        checksums = digests(artifact)
        files.append(
            {
                "SPDXID": identifier,
                "fileName": f"./{artifact.name}",
                "fileTypes": ["ARCHIVE", "BINARY"],
                "checksums": checksums_json(checksums),
            }
        )
        # A namespace names one document: two builds of a commit must differ.
        namespace += f"-{checksums[1][1][:16]}"
        relationships.add(("SPDXRef-DOCUMENT", "DESCRIBES", identifier))
        relationships.add((identifier, "GENERATED_FROM", sbom.app))
    document: dict[str, Any] = {
        "spdxVersion": "SPDX-2.3",
        "dataLicense": "CC0-1.0",
        "SPDXID": "SPDXRef-DOCUMENT",
        "name": f"raumfreund-{sbom.version}",
        "documentNamespace": namespace,
        "creationInfo": {
            "created": created.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "creators": [OWNER, f"Tool: raumfreund-generate-sbom-{sbom.version}"],
        },
        "hasExtractedLicensingInfos": [
            {
                "licenseId": ENGINE_NOTICES,
                "name": "Third-party code bundled in the Flutter engine",
                "extractedText": "The licence texts of the third-party code inside the Flutter "
                "engine are in the APK file assets/flutter_assets/NOTICES.Z.",
            }
        ],
        "packages": [
            package_json(component)
            for component in sorted(sbom.components, key=lambda component: component.spdx_id)
        ],
        "relationships": [
            {"spdxElementId": origin, "relationshipType": kind, "relatedSpdxElement": target}
            for origin, kind, target in sorted(relationships)
        ],
    }
    if files:
        document["files"] = files
    return document


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    """Parse the command line; see the module docstring."""
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--root", type=Path, default=Path(), help="repository root")
    parser.add_argument("--sdk-dependencies", type=Path, required=True, help="AGP report")
    parser.add_argument("--commit", required=True, help="full commit, -dirty if modified")
    parser.add_argument("--commit-time", type=int, required=True, help="commit date, Unix time")
    parser.add_argument("--artifact", type=Path, action="append", default=[], help="APK or AAB")
    parser.add_argument("--output", type=Path, required=True, help="SPDX JSON file to write")
    parser.add_argument("--cyclonedx", type=Path, help="CycloneDX JSON file to write")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    """Command line entry point; see the module docstring."""
    args = parse_args(argv)
    created = datetime.fromtimestamp(args.commit_time, UTC)
    try:
        sbom = Sbom(args.root, args.sdk_dependencies, args.commit)
        document = build_document(sbom, created, args.artifact)
        outputs = [(args.output, document)]
        if args.cyclonedx:
            tool = ("raumfreund-generate-sbom", sbom.version)
            second = cyclonedx_document.build_document(sbom, document, tool)
            outputs.append((args.cyclonedx, second))
        # Both are built and checked before the first is written.
        for path, content in outputs:
            text = json.dumps(content, indent=2, ensure_ascii=False) + "\n"
            path.write_text(text, encoding="utf-8")
    except (SbomError, cyclonedx_document.CycloneDxError) as error:
        print(f"SBOM: {error}", file=sys.stderr)
        return 1
    except OSError as error:
        print(f"SBOM: {error}", file=sys.stderr)
        return 2
    print(
        f"SBOM: {len(document['packages'])} packages, {len(args.artifact)} files, "
        f"{len(document['relationships'])} relationships"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

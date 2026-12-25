# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Tests for generate_sbom.py and cyclonedx_document.py, with the official validators.

The inputs are this repository's real lockfile, inventory and alarm sound. The
two files that only a build writes (package graph, AGP report) are derived from
the inventory; the pipeline step "sbom" checks the real ones.
"""

from __future__ import annotations

import hashlib
import json
import re
import runpy
import shutil
import subprocess
import sys
import uuid
from pathlib import Path
from typing import Any, NamedTuple

import pytest
from cyclonedx.exception import MissingOptionalDependencyException
from cyclonedx.validation.json import JsonStrictValidator

import check_license_inventory as inventory
import cyclonedx_document
import generate_sbom
import validate_cyclonedx

ROOT = Path(__file__).resolve().parents[3]
DOC = ROOT / inventory.INVENTORY
COMMIT = "0123456789abcdef0123456789abcdef01234567"
SPDX_VALIDATOR = "spdx_tools.spdx.clitools.pyspdxtools"
LICENSE_TEXTS = Path("assets/licenses")
LAST_ASSET = "    - assets/licenses/\n"


def shipped() -> str:
    """The part of the real inventory about the release APK."""
    return inventory.shipped_section(DOC.read_text(encoding="utf-8"))


@pytest.fixture
def repo(tmp_path: Path) -> Path:
    """A copy of the real inputs with a derived package graph and AGP report."""
    root = tmp_path / "repo"
    sound = generate_sbom.RAW_RESOURCES / generate_sbom.ALARM_SOUND
    for name in ("pubspec.yaml", "pubspec.lock", ".flutter-version", inventory.INVENTORY, sound):
        (root / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(ROOT / name, root / name)
    shutil.copytree(ROOT / LICENSE_TEXTS, root / LICENSE_TEXTS)
    names = sorted(name for name, _ in inventory.dart_rows(shipped()))
    packages: list[dict[str, Any]] = [
        {"name": name, "dependencies": ["flutter"] if name == "intl" else []} for name in names
    ]
    app = {"name": "raumfreund", "dependencies": names, "devDependencies": ["flutter_lints"]}
    packages += [app, {"name": "flutter_lints", "dependencies": ["lints"]}]
    graph = root / generate_sbom.PACKAGE_GRAPH
    graph.parent.mkdir()
    graph.write_text(json.dumps({"roots": ["raumfreund"], "packages": packages}), encoding="utf-8")
    report = "".join(
        f'library {{\n  maven_library {{\n    groupId: "{group}"\n    artifactId: "{artifact}"\n'
        f'    version: "{row.version}"\n  }}\n}}\n'
        for (group, artifact), row in inventory.android_rows(shipped()).items()
    )
    (root / "sdk.txt").write_text(report, encoding="utf-8")
    return root


def generate(repo: Path, *extra: str, commit: str = COMMIT) -> int:
    """Run the generator on ``repo``; the SBOM is ``repo/out.spdx.json``."""
    arguments = ["--root", str(repo), "--sdk-dependencies", str(repo / "sdk.txt")]
    arguments += ["--commit", commit, "--commit-time", "1797969265"]
    return generate_sbom.main([*arguments, "--output", str(repo / "out.spdx.json"), *extra])


def load(repo: Path) -> dict[str, Any]:
    """The SBOM written by generate()."""
    document: dict[str, Any] = json.loads((repo / "out.spdx.json").read_text(encoding="utf-8"))
    return document


def edit(path: Path, old: str, new: str) -> None:
    """Replace text that must be present, so a stale test cannot pass."""
    text = path.read_text(encoding="utf-8")
    assert old in text
    path.write_text(text.replace(old, new), encoding="utf-8")


def validate(repo: Path, document: dict[str, Any]) -> tuple[int, str]:
    """Run the official validator like tool/build_sbom.sh does."""
    path = repo / "check.spdx.json"
    path.write_text(json.dumps(document), encoding="utf-8")
    command = [sys.executable, "-m", SPDX_VALIDATOR, "--infile", str(path)]
    result = subprocess.run(command, capture_output=True, text=True, check=False)  # noqa: S603
    return result.returncode, result.stderr


def test_validator_accepts_the_sbom_and_rejects_broken_ones(repo: Path) -> None:
    apk = repo / "app.apk"
    apk.write_bytes(b"apk")
    assert generate(repo, "--artifact", str(apk)) == 0
    assert validate(repo, load(repo)) == (0, "")

    missing_field = load(repo)
    del missing_field["packages"][0]["downloadLocation"]
    bad_license = load(repo)
    bad_license["packages"][0]["licenseDeclared"] = "BSD-3-Clause plus other code"
    unknown_license = load(repo)
    unknown_license["packages"][0]["licenseConcluded"] = "No-Such-License"
    dangling = load(repo)
    dangling["relationships"][0]["relatedSpdxElement"] = "SPDXRef-Nowhere"
    for document, message in (
        (missing_field, "download_location"),
        (bad_license, "Error parsing LicenseExpression"),
        (unknown_license, "Unrecognized license reference: No-Such-License"),
        (dangling, 'did not find the referenced spdx_id "SPDXRef-Nowhere"'),
    ):
        status, output = validate(repo, document)
        assert (status, message in output) == (1, True), output


def test_sbom_and_inventory_list_the_same_components(repo: Path) -> None:
    assert generate(repo) == 0
    listed = {f"dart:{name}": row.license for name, row in inventory.dart_rows(shipped())}
    for (group, artifact), row in inventory.android_rows(shipped()).items():
        listed[f"{group}:{artifact}@{row.version}"] = row.license
    flutter = shipped().split("### Flutter engine and framework")[1].split("###")[0]
    for name, license_id in re.findall(
        r"(?m)^\| ([A-Z][a-zA-Z ]+?) \(.*?\) \| .*? \| (.*?) \|", flutter
    ):
        listed[name] = license_id
    sounds = DOC.read_text(encoding="utf-8").split("## Alarm sound")[1].split("\n## ")[0]
    listed |= dict(re.findall(r"(?m)^\| \w+ \| \[(.*?)\]\(.*?\) \| (.*?) \|", sounds))
    listed |= {"alarm_too_loud.ogg": "CC0-1.0", "raumfreund": "GPL-3.0-only"}

    found = {}
    for package in load(repo)["packages"]:
        key = package["name"]
        if package["SPDXID"].startswith("SPDXRef-Dart-") and key != "Dart runtime":
            key = f"dart:{key}"
        elif package["SPDXID"].startswith("SPDXRef-Maven-"):
            key = f"{key}@{package['versionInfo']}"
        found[key] = package["licenseDeclared"]
    assert found == listed
    assert "dart:flutter_lints" not in found


def test_every_component_is_reachable_from_the_document(repo: Path) -> None:
    assert generate(repo) == 0
    document = load(repo)
    reached = {"SPDXRef-DOCUMENT"}
    links = {(r["spdxElementId"], r["relatedSpdxElement"]) for r in document["relationships"]}
    while new := {target for origin, target in links if origin in reached} - reached:
        reached |= new
    assert reached == {p["SPDXID"] for p in document["packages"]} | {"SPDXRef-DOCUMENT"}
    assert ("SPDXRef-Dart-intl", "SPDXRef-Dart-flutter") in links


def test_packages_carry_exact_versions_checksums_and_purls(repo: Path) -> None:
    assert generate(repo) == 0
    packages = {package["SPDXID"]: package for package in load(repo)["packages"]}
    purls = {
        key: package["externalRefs"][0]["referenceLocator"]
        for key, package in packages.items()
        if "externalRefs" in package
    }
    locked = inventory.parse_lock_packages((ROOT / "pubspec.lock").read_text(encoding="utf-8"))
    intl = packages["SPDXRef-Dart-intl"]
    assert purls["SPDXRef-Dart-intl"] == f"pkg:pub/intl@{locked['intl'].version}"
    assert intl["checksums"] == [{"algorithm": "SHA256", "checksumValue": locked["intl"].sha256}]
    pinned = (ROOT / ".flutter-version").read_text(encoding="utf-8").strip()
    assert packages["SPDXRef-Dart-flutter"]["versionInfo"] == pinned
    assert "SPDXRef-Dart-flutter" not in purls
    assert re.fullmatch(
        r"pkg:maven/com\.squareup\.okio/okio@[\d.]+", purls["SPDXRef-Maven-com.squareup.okio-okio"]
    )
    assert purls["SPDXRef-Maven-androidx.core-core"].endswith(
        "?repository_url=https%3A%2F%2Fmaven.google.com"
    )
    unversioned = {package["name"] for package in packages.values() if "versionInfo" not in package}
    assert unversioned == {"alarm_too_loud.ogg", "Plastic Whistle #1", "Hush, long man"}


def test_artifacts_are_files_with_both_checksums(repo: Path) -> None:
    for name in ("b.aab", "a.apk"):
        (repo / name).write_bytes(name.encode())
    assert generate(repo, "--artifact", str(repo / "b.aab"), "--artifact", str(repo / "a.apk")) == 0
    document = load(repo)
    assert [file["fileName"] for file in document["files"]] == ["./a.apk", "./b.aab"]
    assert document["files"][0]["checksums"] == [
        {
            "algorithm": "SHA1",
            "checksumValue": hashlib.sha1(b"a.apk", usedforsecurity=False).hexdigest(),
        },
        {"algorithm": "SHA256", "checksumValue": hashlib.sha256(b"a.apk").hexdigest()},
    ]


def test_output_is_deterministic_and_named_after_the_build(repo: Path) -> None:
    assert generate(repo) == 0
    first = (repo / "out.spdx.json").read_bytes()
    assert generate(repo) == 0
    assert (repo / "out.spdx.json").read_bytes() == first
    document = load(repo)
    assert document["creationInfo"]["created"] == "2026-12-22T19:54:25Z"
    assert b"@marcelpetrick" not in first
    name, _, build = document["name"].removeprefix("raumfreund-").partition("+")
    assert document["documentNamespace"].endswith(f"/spdx/{name}-build{build}-{COMMIT}")

    assert generate(repo, commit=f"{COMMIT}-dirty") == 0
    dirty = load(repo)
    assert dirty["documentNamespace"].endswith("-dirty")
    app = next(package for package in dirty["packages"] if package["SPDXID"] == "SPDXRef-App")
    assert app["downloadLocation"].endswith(COMMIT)

    # Two builds of one commit are two documents.
    (repo / "a.apk").write_bytes(b"one")
    assert generate(repo, "--artifact", str(repo / "a.apk")) == 0
    one = load(repo)["documentNamespace"]
    (repo / "a.apk").write_bytes(b"two")
    assert generate(repo, "--artifact", str(repo / "a.apk")) == 0
    assert load(repo)["documentNamespace"] != one


INTL = next(line for line in shipped().splitlines() if line.startswith("| `intl` |"))
OKIO = next(line for line in shipped().splitlines() if "| `okio` |" in line)


@pytest.mark.parametrize(
    ("file", "change", "message"),
    [
        (inventory.INVENTORY, (INTL, INTL.replace("BSD-3-Clause", "NOASSERTION")), "intl: no lic"),
        (inventory.INVENTORY, (INTL, "| `intl` | 9.9.9 | MIT |"), "intl: listed as 9.9.9"),
        (inventory.INVENTORY, (OKIO, OKIO.replace("Apache-2.0", " ")), "okio: no licence"),
        (inventory.INVENTORY, (OKIO, OKIO.replace("Maven Central", "Elsewhere")), "unknown Maven"),
        (inventory.INVENTORY, ("| Dart runtime (", "| Dart engine ("), "Flutter SDK rows"),
        (inventory.INVENTORY, ("### Flutter engine and framework", "### SDK"), "table not found"),
        (inventory.INVENTORY, ("| CC0-1.0 |", "| |"), "alarm_too_loud.ogg: no licence"),
        (generate_sbom.PACKAGE_GRAPH, ('"intl"', '"async"'), "differ from the shipped rows"),
        ("pubspec.lock", ("https://pub.dev", "https://example.org"), "not a pub.dev package"),
        ("pubspec.lock", ('  dart: "', '  dart: ">='), "exact Dart version not found"),
        ("pubspec.yaml", ("\nversion: ", "\nversion: v"), "app version not found"),
        ("sdk.txt", ('groupId: "io.flutter"', 'groupId: "io.other"'), "io.other"),
    ],
)
def test_incomplete_or_contradictory_inputs_fail(
    repo: Path,
    capsys: pytest.CaptureFixture[str],
    file: str | Path,
    change: tuple[str, str],
    message: str,
) -> None:
    edit(repo / file, *change)
    assert generate(repo) == 1
    assert message in capsys.readouterr().err
    assert not (repo / "out.spdx.json").exists()


def test_android_rows_outside_the_shipped_section_do_not_count(
    repo: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    edit(repo / inventory.INVENTORY, OKIO + "\n", "")
    edit(repo / inventory.INVENTORY, "## Alarm sound", OKIO + "\n\n## Alarm sound")
    assert generate(repo) == 1
    assert "('com.squareup.okio', 'okio')" in capsys.readouterr().err


def test_mixed_engine_revisions_fail(repo: Path, capsys: pytest.CaptureFixture[str]) -> None:
    row = next(line for line in shipped().splitlines() if "`x86_64_release`" in line)
    version = row.split(" | ")[2]
    edit(repo / inventory.INVENTORY, row, row.replace(version, "1.0.0-other"))
    report = f'artifactId: "x86_64_release"\n    version: "{version}"'
    edit(repo / "sdk.txt", report, report.replace(version, "1.0.0-other"))
    assert generate(repo) == 1
    assert "one Flutter engine revision" in capsys.readouterr().err


def test_an_unlisted_bundled_file_fails(repo: Path, capsys: pytest.CaptureFixture[str]) -> None:
    (repo / generate_sbom.RAW_RESOURCES / "new.ogg").touch()
    assert generate(repo) == 1
    assert "new.ogg" in capsys.readouterr().err


@pytest.mark.parametrize(
    ("change", "message"),
    [
        ((LAST_ASSET, f"{LAST_ASSET}    - assets/sounds/\n"), "- assets/sounds/"),
        ((LAST_ASSET, f"{LAST_ASSET}  fonts:\n    - family: Comic\n"), "- family: Comic"),
        ((LAST_ASSET, f"{LAST_ASSET}  shaders:\n    - glow.frag\n"), "- glow.frag"),
        # A comment at the left margin does not end the section.
        ((LAST_ASSET, f"{LAST_ASSET}# more\n\n    - late.png\n"), "- late.png"),
        (("  assets:\n" + LAST_ASSET, "  assets: [assets/licenses/, a.png]\n"), "a.png"),
        ((LAST_ASSET, ""), "- assets/licenses/"),
        (("uses-material-design: true", "uses-material-design: false"), "design: false"),
        (("\nflutter:\n", "\nflutter: {assets: [a.png]}\nother:\n"), "pubspec.yaml not found"),
    ],
)
def test_an_unknown_pubspec_asset_or_font_fails(
    repo: Path, capsys: pytest.CaptureFixture[str], change: tuple[str, str], message: str
) -> None:
    edit(repo / "pubspec.yaml", *change)
    assert generate(repo) == 1
    assert message in capsys.readouterr().err


def test_comments_in_the_flutter_section_do_not_count(repo: Path) -> None:
    edit(repo / "pubspec.yaml", LAST_ASSET, f"# texts\n{LAST_ASSET.rstrip()} # licences\n\n")
    assert generate(repo) == 0


def test_an_asset_missing_in_the_inventory_fails(
    repo: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    (repo / LICENSE_TEXTS / "font.ttf").touch()
    assert generate(repo) == 1
    assert "assets/licenses/font.ttf" in capsys.readouterr().err


def test_an_inventory_asset_that_is_not_bundled_fails(
    repo: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    (repo / LICENSE_TEXTS / "apache-2.0.txt").unlink()
    assert generate(repo) == 1
    assert "assets/licenses/apache-2.0.txt" in capsys.readouterr().err


def test_a_component_needs_a_version_or_a_checksum(repo: Path) -> None:
    sbom = generate_sbom.Sbom(repo, repo / "sdk.txt", COMMIT)
    with pytest.raises(generate_sbom.SbomError, match="neither version nor checksum"):
        sbom._add(generate_sbom.Component("SPDXRef-x", "x", "", "MIT"))


def test_missing_input_is_an_input_error(repo: Path, capsys: pytest.CaptureFixture[str]) -> None:
    (repo / generate_sbom.PACKAGE_GRAPH).unlink()
    assert generate(repo) == 2
    assert "package_graph.json" in capsys.readouterr().err


def test_an_inventory_without_shipped_section_is_empty() -> None:
    assert inventory.shipped_section("# Nothing here") == ""


def test_runs_as_a_script(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(sys, "argv", ["generate_sbom.py", "--help"])
    with pytest.raises(SystemExit) as exit_info:
        runpy.run_path(generate_sbom.__file__, run_name="__main__")
    assert exit_info.value.code == 0
    assert "--sdk-dependencies" in capsys.readouterr().out


def generate_both(repo: Path, *extra: str, commit: str = COMMIT) -> int:
    """Run the generator for both formats; CycloneDX is ``repo/out.cdx.json``."""
    return generate(repo, "--cyclonedx", str(repo / "out.cdx.json"), *extra, commit=commit)


def load_cyclonedx(repo: Path) -> dict[str, Any]:
    """The CycloneDX SBOM written by generate_both()."""
    document: dict[str, Any] = json.loads((repo / "out.cdx.json").read_text(encoding="utf-8"))
    return document


def elements(document: dict[str, Any]) -> dict[str, dict[str, Any]]:
    """Every element with a bom-ref."""
    top = [document["metadata"]["component"], *document["components"]]
    return {c["bom-ref"]: c for c in cyclonedx_document.walk(top) if "bom-ref" in c}


def values(element: dict[str, Any], name: str) -> list[str]:
    """The values of an element's properties of that name."""
    return [p["value"] for p in element.get("properties", []) if p["name"] == name]


def edges(document: dict[str, Any], names: dict[str, str]) -> set[tuple[str, str, str]]:
    """Read the relationships back from a CycloneDX document."""
    found = {(cyclonedx_document.DOCUMENT, "DESCRIBES", "SPDXRef-App")}
    for entry in document["dependencies"]:
        found |= {(entry["ref"], "DEPENDS_ON", target) for target in entry["dependsOn"]}
    for ref, component in elements(document).items():
        if component["type"] == "file" and ref.startswith("SPDXRef-File-"):
            found.add((cyclonedx_document.DOCUMENT, "DESCRIBES", ref))
        containers = values(component, cyclonedx_document.CONTAINED_PROPERTY)
        found |= {(container, "CONTAINS", ref) for container in containers}
        for ancestor in component.get("pedigree", {}).get("ancestors", []):
            (origin,) = values(ancestor, cyclonedx_document.REF_PROPERTY) or [
                names[ancestor["name"]]
            ]
            found.add((ref, "GENERATED_FROM", origin))
    return found


def check_cyclonedx(repo: Path, document: dict[str, Any] | str) -> int:
    """Run the official strict validator like tool/build_sbom.sh does."""
    path = repo / "check.cdx.json"
    text = document if isinstance(document, str) else json.dumps(document)
    path.write_text(text, encoding="utf-8")
    return validate_cyclonedx.main([str(path)])


def test_strict_validator_accepts_the_cyclonedx_sbom_and_rejects_broken_ones(
    repo: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    (repo / "app.apk").write_bytes(b"apk")
    assert generate_both(repo, "--artifact", str(repo / "app.apk")) == 0
    assert check_cyclonedx(repo, load_cyclonedx(repo)) == 0

    missing_field = load_cyclonedx(repo)
    del missing_field["components"][0]["name"]
    unknown_field = load_cyclonedx(repo)
    unknown_field["components"][0]["colour"] = "red"
    unknown_license = load_cyclonedx(repo)
    unknown_license["components"][0]["licenses"] = [{"license": {"id": "No-Such-License"}}]
    bad_hash = load_cyclonedx(repo)
    bad_hash["metadata"]["component"]["hashes"] = [{"alg": "SHA256", "content": "0" * 64}]
    capsys.readouterr()
    broken: tuple[dict[str, Any] | str, ...] = (
        missing_field,
        unknown_field,
        unknown_license,
        bad_hash,
        "not JSON",
    )
    for document in broken:
        assert check_cyclonedx(repo, document) == 1, document
        assert "CycloneDX validator: " in capsys.readouterr().err


def test_both_documents_hold_the_same_content(repo: Path) -> None:
    (repo / "a.apk").write_bytes(b"apk")
    assert generate_both(repo, "--artifact", str(repo / "a.apk")) == 0
    spdx, cyclonedx = load(repo), load_cyclonedx(repo)
    found = elements(cyclonedx)
    packages = {package["SPDXID"]: package for package in spdx["packages"]}
    # The recordings do not ship: they are only ancestors of the alarm sound.
    sound = found["SPDXRef-Asset-alarm-too-loud.ogg"]
    recordings = {a["name"]: a for a in sound["pedigree"]["ancestors"]}
    names = {p["name"]: ref for ref, p in packages.items() if p["name"] in recordings}
    assert set(recordings) == {"Plastic Whistle #1", "Hush, long man"} == set(names)
    assert all("bom-ref" not in a and "properties" not in a for a in recordings.values())
    assert set(found) == set(packages) - set(names.values()) | {"SPDXRef-File-a.apk"}
    for ref, package in packages.items():
        component = found.get(ref) or recordings[package["name"]]
        full = ":".join(filter(None, (component.get("group"), component["name"])))
        assert full == package["name"]
        assert component["type"] == package["primaryPackagePurpose"].lower()
        assert component.get("version") == package.get("versionInfo")
        assert component.get("description") == package.get("comment")
        assert component.get("purl") == next(
            (r["referenceLocator"] for r in package.get("externalRefs", [])), None
        )
        (choice,) = component["licenses"]
        assert (
            choice.get("expression", choice.get("license", {}).get("id"))
            == (package["licenseDeclared"])
        )
        assert [(h["alg"].replace("-", ""), h["content"]) for h in component.get("hashes", [])] == [
            (c["algorithm"], c["checksumValue"]) for c in package.get("checksums", [])
        ]
        url = next((r["url"] for r in component.get("externalReferences", [])), "NOASSERTION")
        assert url == package["downloadLocation"]
    assert edges(cyclonedx, names) == {
        (r["spdxElementId"], r["relationshipType"], r["relatedSpdxElement"])
        for r in spdx["relationships"]
    }
    apk = found["SPDXRef-File-a.apk"]
    assert (apk["type"], apk["name"]) == ("file", "a.apk")
    assert apk["hashes"][1] == {"alg": "SHA-256", "content": hashlib.sha256(b"apk").hexdigest()}
    (app,) = apk["pedigree"]["ancestors"]
    assert values(app, cyclonedx_document.REF_PROPERTY) == ["SPDXRef-App"]


def test_cyclonedx_has_no_nested_components_and_splits_maven_names(repo: Path) -> None:
    assert generate_both(repo) == 0
    document = load_cyclonedx(repo)
    found = elements(document)
    everything = cyclonedx_document.walk(
        [document["metadata"]["component"], *document["components"]]
    )
    assert not [c for c in everything if "components" in c]
    contained = cyclonedx_document.CONTAINED_PROPERTY
    assert values(found["SPDXRef-Dart-runtime"], contained) == ["SPDXRef-Flutter-engine"]
    core = found["SPDXRef-Maven-androidx.core-core"]
    assert (core["group"], core["name"]) == ("androidx.core", "core")


def test_cyclonedx_dependencies_are_listed_only_where_known(repo: Path) -> None:
    assert generate_both(repo) == 0
    graph = {e["ref"]: e["dependsOn"] for e in load_cyclonedx(repo)["dependencies"]}
    dart = {f"SPDXRef-Dart-{name.replace('_', '-')}" for name, _ in inventory.dart_rows(shipped())}
    assert set(graph) == dart | {"SPDXRef-App", "SPDXRef-Flutter-framework"}
    assert graph["SPDXRef-Dart-characters"] == []
    assert graph["SPDXRef-Dart-intl"] == ["SPDXRef-Dart-flutter"]


@pytest.mark.parametrize("commit", [COMMIT, f"{COMMIT}-dirty"])
def test_cyclonedx_names_the_commit(repo: Path, commit: str) -> None:
    assert generate_both(repo, commit=commit) == 0
    metadata = load_cyclonedx(repo)["metadata"]
    assert values(metadata, cyclonedx_document.COMMIT_PROPERTY) == [commit]


def test_cyclonedx_licences_supplier_and_notices(repo: Path) -> None:
    assert generate_both(repo) == 0
    document = load_cyclonedx(repo)
    found = elements(document)
    engine = found["SPDXRef-Flutter-engine"]
    assert engine["licenses"] == [
        {"expression": "BSD-3-Clause AND LicenseRef-Flutter-Engine-Notices"}
    ]
    (notice,) = engine["properties"]  # nothing contains the engine
    assert notice["name"].endswith(":LicenseRef-Flutter-Engine-Notices")
    assert notice["value"] == load(repo)["hasExtractedLicensingInfos"][0]["extractedText"]
    assert found["SPDXRef-Dart-intl"]["licenses"] == [{"license": {"id": "BSD-3-Clause"}}]
    assert found["SPDXRef-App"]["supplier"] == {"name": "Marcel Petrick"}
    assert [ref for ref, c in found.items() if "supplier" in c] == ["SPDXRef-App"]
    assert "@marcelpetrick.it" not in json.dumps(document)
    assert cyclonedx_document.licenses_json("LicenseRef-x") == [{"expression": "LicenseRef-x"}]


def test_cyclonedx_output_is_deterministic_and_identified_by_the_build(repo: Path) -> None:
    assert generate_both(repo) == 0
    first = (repo / "out.cdx.json").read_bytes()
    assert generate_both(repo) == 0
    assert (repo / "out.cdx.json").read_bytes() == first
    document = load_cyclonedx(repo)
    assert document["metadata"]["timestamp"] == "2026-12-22T19:54:25Z"
    (tool,) = document["metadata"]["tools"]["components"]
    assert tool["name"] == "raumfreund-generate-sbom"
    namespace = load(repo)["documentNamespace"]
    expected = uuid.uuid5(uuid.NAMESPACE_URL, namespace)
    assert document["serialNumber"] == f"urn:uuid:{expected}"
    assert generate_both(repo, commit=f"{COMMIT}-dirty") == 0
    assert load_cyclonedx(repo)["serialNumber"] != document["serialNumber"]


APP = {"SPDXID": "SPDXRef-App", "supplier": generate_sbom.OWNER}


class Collected(NamedTuple):
    """A small hand-made stand-in for generate_sbom.Sbom."""

    components: list[generate_sbom.Component]
    app: str
    commit: str = COMMIT
    resolved: frozenset[str] = frozenset()


def convert(
    *relationships: tuple[str, str, str],
    app: str = "SPDXRef-App",
    refs: tuple[str, ...] = ("App", "a", "b"),
) -> dict[str, Any]:
    """Convert a small hand-made SBOM."""
    components = [
        generate_sbom.Component(f"SPDXRef-{ref}", ref, "1", "MIT", purpose="LIBRARY")
        for ref in refs
    ]
    spdx = {
        "documentNamespace": "https://example.org/x",
        "creationInfo": {"created": "2026-01-02T03:04:05Z"},
        "hasExtractedLicensingInfos": [],
        "packages": [APP],
        "relationships": [
            {"spdxElementId": source, "relationshipType": kind, "relatedSpdxElement": target}
            for source, kind, target in relationships
        ],
    }
    return cyclonedx_document.build_document(Collected(components, app), spdx, ("tool", "1"))


DOC_REF, A, B = "SPDXRef-DOCUMENT", "SPDXRef-a", "SPDXRef-b"


@pytest.mark.parametrize(
    ("relationships", "message"),
    [
        (((A, "DEPENDS_ON", "SPDXRef-x"),), "unknown element"),
        ((("SPDXRef-x", "DEPENDS_ON", A),), "unknown element"),
        (((DOC_REF, "DEPENDS_ON", A),), "unknown element"),
        (((DOC_REF, "DESCRIBES", A),), "neither app nor file"),
        (((A, "DESCRIBES", B),), "unsupported relationship type DESCRIBES"),
        (((A, "DYNAMIC_LINK", B),), "unsupported relationship type DYNAMIC_LINK"),
        (((A, "CONTAINS", B), ("SPDXRef-App", "CONTAINS", B)), "cannot be contained"),
        (((A, "CONTAINS", "SPDXRef-App"),), "cannot be contained"),
    ],
)
def test_relationships_that_would_be_lost_are_refused(
    relationships: tuple[tuple[str, str, str], ...], message: str
) -> None:
    with pytest.raises(cyclonedx_document.CycloneDxError, match=message):
        convert(*relationships)


def test_bad_components_are_refused() -> None:
    with pytest.raises(cyclonedx_document.CycloneDxError, match="used twice"):
        convert(refs=("App", "a", "a"))
    with pytest.raises(cyclonedx_document.CycloneDxError, match="is not a component"):
        convert(app="SPDXRef-x")
    odd = generate_sbom.Component("SPDXRef-a", "a", "1", "MIT", purpose="DEVICE")
    with pytest.raises(cyclonedx_document.CycloneDxError, match="unknown purpose"):
        cyclonedx_document.component_json(odd, {})


@pytest.mark.parametrize(
    ("components", "dependencies", "message"),
    [
        (["a", "a"], [], "used twice"),
        (["a"], [], "components missing"),
        (["a", "b"], [{"ref": "x", "dependsOn": []}], "unknown elements"),
        (["a", "b"], [{"ref": "a", "dependsOn": ["x"]}], "unknown elements"),
        (["a", "b+x"], [], "unknown elements"),
    ],
)
def test_reference_check(
    components: list[str], dependencies: list[dict[str, Any]], message: str
) -> None:
    document = {
        "metadata": {"component": {"bom-ref": "app"}},
        # "b+x" is element b, contained in the unknown element x.
        "components": [
            {
                "bom-ref": ref.partition("+")[0],
                "properties": [
                    {"name": cyclonedx_document.CONTAINED_PROPERTY, "value": value}
                    for value in ref.partition("+")[2:]
                    if value
                ],
            }
            for ref in components
        ],
        "dependencies": dependencies,
    }
    with pytest.raises(cyclonedx_document.CycloneDxError, match=message):
        cyclonedx_document.check_references(document, {"app", "a", "b"})


def test_a_failed_conversion_writes_neither_file(
    repo: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(cyclonedx_document, "TYPES", {})
    assert generate_both(repo) == 1
    assert "unknown purpose" in capsys.readouterr().err
    assert not (repo / "out.spdx.json").exists()
    assert not (repo / "out.cdx.json").exists()


def test_validator_exit_codes_for_problems_of_the_run(
    repo: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    assert validate_cyclonedx.main(["--check"]) == 0
    assert validate_cyclonedx.main([]) == 2
    assert validate_cyclonedx.main([str(repo / "none.cdx.json")]) == 2

    def no_extras(*_: object) -> None:
        raise MissingOptionalDependencyException("no json-validation")

    monkeypatch.setattr(JsonStrictValidator, "validate_str", no_extras)
    assert validate_cyclonedx.main(["--check"]) == 2
    monkeypatch.setitem(sys.modules, "cyclonedx.validation.json", None)
    assert validate_cyclonedx.main(["--check"]) == 2
    assert "no json-validation" in capsys.readouterr().err


def test_validator_runs_as_a_script(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(sys, "argv", ["validate_cyclonedx.py", "--check"])
    with pytest.raises(SystemExit) as exit_info:
        runpy.run_path(validate_cyclonedx.__file__, run_name="__main__")
    assert exit_info.value.code == 0

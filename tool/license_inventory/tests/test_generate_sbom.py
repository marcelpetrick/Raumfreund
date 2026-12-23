# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
"""Tests for generate_sbom.py, with the official SPDX validator.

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
from pathlib import Path
from typing import Any

import pytest

import check_license_inventory as inventory
import generate_sbom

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

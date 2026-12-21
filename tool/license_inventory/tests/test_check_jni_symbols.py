# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

"""Regression checks for release DEX JNI contract verification."""

import runpy
import sys
import zipfile
from pathlib import Path

import pytest
from check_jni_symbols import CLASSES, FLUTTER_ERROR, MEMBERS, REGISTRAR, missing_symbols


def _dump(owners: tuple[str, ...] = (*CLASSES, REGISTRAR, FLUTTER_ERROR)) -> str:
    chunks = []
    for index, owner in enumerate(owners):
        entries = "".join(
            f"      name          : '{name}'\n      type          : '{signature}'\n"
            for name, signature in sorted(MEMBERS.get(owner, set()))
        )
        if owner == "Lkotlin/coroutines/intrinsics/IntrinsicsKt;":
            entries += "      name          : 'getCOROUTINE_SUSPENDED'\n"
            entries += "      type          : '()Ljava/lang/Object;'\n"
        chunks.append(f"Class #{index}            -\n  Class descriptor  : '{owner}'\n{entries}")
    return "\n".join(chunks)


def test_all_required_symbols_pass() -> None:
    assert missing_symbols(_dump()) == []


def test_obfuscated_kotlin_class_is_detected() -> None:
    result = missing_symbols(_dump().replace("Lkotlin/Unit;", "La;"))
    assert "Lkotlin/Unit;" in result


def test_obfuscated_suspend_method_descriptor_is_detected() -> None:
    result = missing_symbols(_dump().replace("Lkotlin/coroutines/Continuation;)", "Lw4;)"))
    assert any("setString" in item for item in result)
    assert any("getAll" in item for item in result)


def test_missing_private_result_value_is_detected() -> None:
    result = missing_symbols(_dump().replace("name          : 'value'", "name          : 'a'"))
    assert any("value" in item for item in result)


def test_intrinsics_method_must_be_available_on_facade_or_superclass() -> None:
    dump = _dump().replace(
        "  Class descriptor  : 'Lkotlin/coroutines/intrinsics/IntrinsicsKt;'\n",
        "  Class descriptor  : 'Lkotlin/coroutines/intrinsics/IntrinsicsKt;'\n"
        "  Superclass        : 'LobfuscatedParent;'\n",
    )
    method = (
        "      name          : 'getCOROUTINE_SUSPENDED'\n"
        "      type          : '()Ljava/lang/Object;'\n"
    )
    dump = dump.replace(method, "")
    assert any("getCOROUTINE_SUSPENDED" in item for item in missing_symbols(dump))
    dump += "\nClass #99            -\n  Class descriptor  : 'LobfuscatedParent;'\n" + method
    assert missing_symbols(dump) == []


@pytest.fixture
def dexdump(tmp_path: Path) -> Path:
    """Provide a command that echoes controlled DEX disassembly from its input."""
    executable = tmp_path / "fake dexdump"
    executable.write_text(
        '#!/bin/sh\n[ "$#" -eq 2 ] && [ "$1" = -f ] || exit 64\ncat -- "$2"\n',
        encoding="utf-8",
    )
    executable.chmod(0o700)
    return executable


def _write_apk(apk: Path, entries: dict[str, str]) -> None:
    with zipfile.ZipFile(apk, "w") as archive:
        for name, contents in entries.items():
            archive.writestr(name, contents)


def _run_cli(monkeypatch: pytest.MonkeyPatch, apk: Path, dexdump: Path) -> int:
    script = Path(__file__).resolve().parents[1] / "check_jni_symbols.py"
    monkeypatch.setattr(sys, "argv", [str(script), str(apk), str(dexdump)])
    with pytest.raises(SystemExit) as result:
        runpy.run_path(str(script), run_name="__main__")
    assert isinstance(result.value.code, int)
    return result.value.code


def test_cli_checks_multiple_root_dex_files(
    tmp_path: Path,
    dexdump: Path,
    monkeypatch: pytest.MonkeyPatch,
    capsys: pytest.CaptureFixture[str],
) -> None:
    apk = tmp_path / "release with spaces.apk"
    _write_apk(
        apk,
        {
            "classes.dex": _dump(CLASSES[:4]),
            "classes2.dex": _dump((*CLASSES[4:], REGISTRAR, FLUTTER_ERROR)),
            # Including this entry would hide the real Unit contract.
            "classes-copy.dex": "Class #0            -\n  Class descriptor  : 'Lkotlin/Unit;'\n",
        },
    )

    assert _run_cli(monkeypatch, apk, dexdump) == 0
    captured = capsys.readouterr()
    assert "retains the required preferences JNI symbols" in captured.out
    assert captured.err == ""


def test_cli_reports_missing_contract_on_stderr(
    tmp_path: Path,
    dexdump: Path,
    monkeypatch: pytest.MonkeyPatch,
    capsys: pytest.CaptureFixture[str],
) -> None:
    apk = tmp_path / "missing-symbols.apk"
    _write_apk(apk, {"classes.dex": _dump().replace("Lkotlin/Unit;", "LobfuscatedUnit;")})

    assert _run_cli(monkeypatch, apk, dexdump) == 1
    captured = capsys.readouterr()
    assert captured.out == ""
    assert captured.err.splitlines() == ["Release APK is missing JNI symbols:", "Lkotlin/Unit;"]


@pytest.mark.parametrize(
    "case",
    [
        ("missing_apk", "No such file or directory"),
        ("bad_zip", "File is not a zip file"),
        ("no_dex", "APK contains no classes*.dex"),
        ("dump_error", "exit status 37"),
    ],
)
def test_cli_reports_invalid_input_and_dexdump_failures(
    tmp_path: Path,
    dexdump: Path,
    monkeypatch: pytest.MonkeyPatch,
    capsys: pytest.CaptureFixture[str],
    case: tuple[str, str],
) -> None:
    failure, message = case
    apk = tmp_path / "invalid.apk"
    if failure == "bad_zip":
        apk.write_bytes(b"not an APK")
    elif failure == "no_dex":
        _write_apk(apk, {"assets/classes.dex": _dump()})
    elif failure == "dump_error":
        _write_apk(apk, {"classes.dex": _dump()})
        dexdump.write_text("#!/bin/sh\nexit 37\n", encoding="utf-8")

    assert _run_cli(monkeypatch, apk, dexdump) == 2
    captured = capsys.readouterr()
    assert captured.out == ""
    assert captured.err.startswith("JNI check failed: ")
    assert message in captured.err

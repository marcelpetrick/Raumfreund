# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

"""Run the recording script against a simulated phone instead of an emulator."""

import json
import os
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "record_demo.sh"

# Stands in for adb: shows labelled rows from top to bottom and reacts to taps
# like the app. The label in "missing" is never on the screen.
FAKE_ADB = r"""
import json, sys
from pathlib import Path

STATE = Path(__file__).with_name("state.json")
args = sys.argv[1:]
if args[1:2] == ["screenrecord"]:
    sys.exit()  # Runs in the background and must not race for the state file.
state = json.loads(STATE.read_text())
if args[0] == "shell":
    args = args[1:]
state["log"].append(" ".join(args))


def shop_rows():
    rows = ["Du hast 14 Sterne", "Mia tanzt!", "Mia, die Katze", "Flocke, der Husky"]
    for item, price in (("Schleife", 3), ("Schal", 5), ("Partyhut", 8)):
        rows.append(f"{item}, {price} Sterne")
        worn, owned = item in state["worn"], item in state["owned"]
        rows.append("Wegnehmen" if worn else "Geben" if owned else "Kaufen")
    return rows


PAGES = {
    "home": ["Mia wartet", "Bereit: starte die Messung", "Messung starten"],
    "settings": [
        "Alarm-Wartezeit um 1 Sekunde verkürzen",
        "Schneller Stern-Testmodus&#10;Nach 5 Sekunden",
        "Löscht alle Sterne, gehört nicht zu Speichern",
        "Speichern",
    ],
    "about": ["Raumfreund", "Datenschutz&#10;Raumfreund arbeitet offline"],
}
page, _, item = state["page"].partition(":")
if page == "shop":
    labels = shop_rows()
elif page == "dialog":
    labels = [f"{item} für 3 Sterne kaufen?", "Abbrechen", "Kaufen"]
else:
    labels = PAGES[page]
rows = [
    (300 + 150 * index, label)
    for index, label in enumerate(labels)
    if not (state["missing"] and label.startswith(state["missing"]))
]


def tap(x, y):
    if y == 202:
        state["page"] = {74: "home", 754: "shop", 880: "settings", 1006: "about"}[x]
        return
    index = next((i for i, (top, _) in enumerate(rows) if top <= y <= top + 100), None)
    if index is None:
        return
    label, above = rows[index][1], rows[index - 1][1].partition(",")[0]
    if label == "Speichern":
        state["page"] = "home"
    elif page == "dialog" and label == "Kaufen":
        state["owned"].append(item)
        state["page"] = "shop"
    elif page == "shop" and label == "Kaufen":
        state["page"] = f"dialog:{above}"
    elif label == "Geben":
        state["worn"].append(above)


if args[0] == "cat":
    for top, label in rows:
        print(
            f'<node index="0" text="" class="android.view.View" content-desc="{label}" '
            f'bounds="[100,{top}][980,{top + 100}]" />'
        )
elif args[:2] == ["input", "tap"]:
    tap(int(args[2]), int(args[3]))
elif args[0] == "pull":
    Path(args[2]).touch()
STATE.write_text(json.dumps(state))
"""


@dataclass
class Phone:
    root: Path

    def record(self, missing: str = "") -> subprocess.CompletedProcess[str]:
        self._state.write_text(
            json.dumps({"page": "home", "owned": [], "worn": [], "log": [], "missing": missing}),
            encoding="utf-8",
        )
        path = f"{self.root / 'bin'}:{os.environ['PATH']}"
        return subprocess.run(  # noqa: S603
            [str(SCRIPT), str(self.root / "out")],
            env={**os.environ, "ANDROID_HOME": str(self.root), "PATH": path},
            capture_output=True,
            encoding="utf-8",
            check=False,
            timeout=300,
        )

    @property
    def _state(self) -> Path:
        return self.root / "platform-tools" / "state.json"

    def state(self, key: str) -> list[str]:
        values: list[str] = json.loads(self._state.read_text(encoding="utf-8"))[key]
        return values


def _executable(path: Path, text: str) -> None:
    path.parent.mkdir(exist_ok=True)
    path.write_text(text, encoding="utf-8")
    path.chmod(0o755)


@pytest.fixture
def phone(tmp_path: Path) -> Phone:
    _executable(tmp_path / "platform-tools" / "adb", f"#!{sys.executable} -IS\n{FAKE_ADB}")
    _executable(tmp_path / "bin" / "sleep", "#!/bin/sh\n")
    _executable(tmp_path / "bin" / "bc", "#!/bin/sh\ncat >/dev/null\necho 1\n")
    return Phone(tmp_path)


def test_mia_gets_the_bow_and_the_party_hat(phone: Phone) -> None:
    result = phone.record()
    assert result.returncode == 0, result.stderr
    assert phone.state("worn") == ["Schleife", "Partyhut"]
    assert (phone.root / "out" / "take.mp4").is_file()
    events = (phone.root / "out" / "events.log").read_text(encoding="utf-8")
    scenes = [line.split()[1] for line in events.splitlines()]
    assert scenes[-6:] == ["shop", "buybow", "buyhat", "run2", "about", "end"]


@pytest.mark.parametrize("label", ["Speichern", "Schleife"])
def test_a_missing_label_ends_the_recording_with_an_error(phone: Phone, label: str) -> None:
    result = phone.record(missing=label)
    assert result.returncode == 1
    assert f'not on the screen: "{label}' in result.stderr or f'below "{label}' in result.stderr
    assert "recorded" not in result.stdout
    assert not (phone.root / "out" / "take.mp4").exists()
    assert phone.state("log")[-1] == "pkill -INT screenrecord"

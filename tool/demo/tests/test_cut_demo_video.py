# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

"""Verify the demo cutter's file and command contracts without encoding video."""

import re
import runpy
import shutil
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

import cut_demo_video
import pytest


@dataclass
class RenderFixture:
    take: Path
    events: Path
    output: Path
    commands: list[list[str]] = field(default_factory=list)
    unavailable_tool: str | None = None
    failing_output: str | None = None

    def which(self, name: str) -> str | None:
        return None if name == self.unavailable_tool else f"/fixture tools/{name}"

    def run(self, command: list[str], *, check: bool) -> None:
        assert check is True
        self.commands.append(command)
        destination = Path(command[-1])
        if destination.name == self.failing_output:
            raise subprocess.CalledProcessError(37, command)
        destination.touch()

    def args(self) -> list[str]:
        return [str(self.take), str(self.events), str(self.output)]

    def command_for(self, name: str) -> list[str]:
        (command,) = [command for command in self.commands if Path(command[-1]).name == name]
        return command


@pytest.fixture
def render(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> RenderFixture:
    take = tmp_path / "demo take.mp4"
    take.touch()
    events = tmp_path / "events.log"
    events.write_text(
        "5 idle\n10 delay\n30 quickstars\n  \n40 run1\n80 shop\n110 run2\n120 about\n",
        encoding="utf-8",
    )
    fixture = RenderFixture(take, events, tmp_path / "4:5 output")
    monkeypatch.setattr(shutil, "which", fixture.which)
    monkeypatch.setattr(subprocess, "run", fixture.run)
    return fixture


def _option(command: list[str], flag: str) -> str:
    return command[command.index(flag) + 1]


def _captions(filter_graph: str, work: Path) -> list[str]:
    return [
        (work / filename).read_text(encoding="utf-8")
        for filename in re.findall(r"textfile='[^']*/(text\d+\.txt)'", filter_graph)
    ]


def test_cli_builds_two_candidates_in_their_intended_order(
    render: RenderFixture, capsys: pytest.CaptureFixture[str]
) -> None:
    assert cut_demo_video.main(render.args()) == 0
    captured = capsys.readouterr()
    outputs = [render.output / f"raumfreund_{variant}_4x5.mp4" for variant in ("A_story", "B_hook")]
    assert captured.out.splitlines() == [str(output) for output in outputs]
    assert captured.err == ""
    assert all(output.is_file() for output in outputs)

    story = ["idle", "limits", "quick", "green", "loud", "back", "shop", "run2", "about"]
    hook = ["loud", "back", "limits", "quick", "green", "shop", "run2", "about"]
    work = render.output / "work"
    expected_order = [
        "bg.png",
        "mask.png",
        "glow.png",
        "end.mp4",
        *(f"a_{clip}.mp4" for clip in story),
        *(f"b_{clip}.mp4" for clip in hook),
        *(output.name for output in outputs),
    ]
    assert [Path(command[-1]).name for command in render.commands] == expected_order
    assert (work / "raumfreund_A_story_4x5.txt").read_text(encoding="utf-8").splitlines() == [
        *(f"file '{work / f'a_{clip}.mp4'}'" for clip in story),
        f"file '{work / 'end.mp4'}'",
    ]
    assert (work / "raumfreund_B_hook_4x5.txt").read_text(encoding="utf-8").splitlines() == [
        *(f"file '{work / f'b_{clip}.mp4'}'" for clip in hook),
        f"file '{work / 'end.mp4'}'",
    ]

    for output in outputs:
        command = render.command_for(output.name)
        assert "-shortest" in command
        assert "anullsrc=r=48000:cl=stereo" in command
        assert _option(command, "-t") == "29.9"
        assert _option(command, "-c:v") == "copy"
        assert _option(command, "-c:a") == "aac"


def test_filters_use_mark_offsets_distinct_framing_and_first_hook_caption(
    render: RenderFixture,
) -> None:
    assert cut_demo_video.main(render.args()) == 0
    quick = render.command_for("a_quick.mp4")
    assert _option(quick, "-ss") == "29.600"
    assert _option(quick, "-to") == "32.000"
    assert _option(quick, "-i") == str(render.take)
    story_filter = _option(quick, "-filter_complex")
    assert "setpts=(PTS-STARTPTS)/1.2,fps=30,scale=540:1200" in story_filter
    assert "alphamerge" in story_filter
    assert "trim=duration=2.000" in story_filter
    assert r"4\:5 output" in story_filter
    assert "-an" in quick

    first_hook = render.command_for("b_loud.mp4")
    assert _option(first_hook, "-ss") == "53.060"
    assert _option(first_hook, "-to") == "66.460"
    hook_filter = _option(first_hook, "-filter_complex")
    assert "crop=1080:1140:0:480" in hook_filter
    assert "crop=1080:210:0:0" in hook_filter
    assert "vstack" in hook_filter
    work = render.output / "work"
    assert _captions(hook_filter, work) == ["Zu laut im Klassenzimmer?", "Mia merkt es zuerst."]
    back_filter = _option(render.command_for("b_back.mp4"), "-filter_complex")
    assert _captions(back_filter, work) == ["Wieder ruhig", "Mia kommt zurück"]


def test_cli_reports_missing_take_through_script_entry_point(
    render: RenderFixture, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    render.take.unlink()
    script = str(Path(cut_demo_video.__file__).resolve())
    monkeypatch.setattr(sys, "argv", [script, *render.args()])
    with pytest.raises(SystemExit) as result:
        runpy.run_path(script, run_name="__main__")

    assert result.value.code == 2
    captured = capsys.readouterr()
    assert captured.out == ""
    assert str(render.take) in captured.err
    assert render.commands == []


def test_cli_reports_missing_external_tool(
    render: RenderFixture, capsys: pytest.CaptureFixture[str]
) -> None:
    render.unavailable_tool = "magick"

    assert cut_demo_video.main(render.args()) == 2
    captured = capsys.readouterr()
    assert captured.out == ""
    assert captured.err == "error: magick is not installed\n"
    assert render.commands == []


@pytest.mark.parametrize(
    ("events_text", "error"),
    [
        ("bad-time idle\n", "could not convert string to float"),
        ("0 idle\n", "'delay'"),
    ],
)
def test_cli_reports_invalid_timeline(
    render: RenderFixture, capsys: pytest.CaptureFixture[str], events_text: str, error: str
) -> None:
    render.events.write_text(events_text, encoding="utf-8")

    assert cut_demo_video.main(render.args()) == 2
    captured = capsys.readouterr()
    assert captured.out == ""
    assert error in captured.err
    assert not list(render.output.glob("*.mp4"))


def test_cli_stops_when_ffmpeg_fails(
    render: RenderFixture, capsys: pytest.CaptureFixture[str]
) -> None:
    render.failing_output = "a_quick.mp4"

    assert cut_demo_video.main(render.args()) == 1
    captured = capsys.readouterr()
    assert captured.out == ""
    assert "a_quick.mp4" in captured.err
    assert "exit status 37" in captured.err
    assert Path(render.commands[-1][-1]).name == "a_quick.mp4"
    assert not list(render.output.glob("*.mp4"))

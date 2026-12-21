#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Builds the alarm sound (whistle, then a hushing "sch-sch-schhh") from its two
# CC0 source recordings. Only needed when the sound itself should change; the
# result is committed. Sources and licence: docs/third-party-licenses.md.
#
# Usage: tool/build_alarm_sound.sh <whistle 1017.flac> <hush 1077.flac>
# Needs: ffmpeg with libvorbis. Exit codes: 0 built, 1 wrong source or ffmpeg
# failure, 2 wrong usage.
set -euo pipefail

if [[ $# -ne 2 ]]; then
	echo "usage: $0 <whistle 1017.flac> <hush 1077.flac>" >&2
	exit 2
fi
out="$(cd "$(dirname "$0")/.." && pwd)/android/app/src/main/res/raw/alarm_too_loud.ogg"

sha256sum --check --quiet - <<SUMS
90e5a14ae2ab860a003f533a04a5e044b132c22cc60fdc1f329854d8e7fcf9f3  $1
30b20c9eeccee94d2b18c30b5ef75ae44ac75bf914cac6bb4e8722e1d3982e7b  $2
SUMS

mkdir -p "$(dirname "$out")"
# One trill of the whistle, kept below full scale so it does not startle; then
# the hush, compressed and raised so it stays audible in a noisy room.
ffmpeg -y -loglevel error -i "$1" -i "$2" -filter_complex "
  [0]atrim=5.36:5.82,asetpts=PTS-STARTPTS,volume=-4dB,
     afade=t=in:d=0.01,afade=t=out:st=0.40:d=0.06,apad=pad_dur=0.12[whistle];
  [1]atrim=2.92:3.52,asetpts=PTS-STARTPTS,highpass=f=300,
     acompressor=threshold=-24dB:ratio=4:attack=2:release=60:makeup=12dB,
     alimiter=limit=0.9:level=true,
     afade=t=in:d=0.01,afade=t=out:st=0.52:d=0.08[hush];
  [whistle][hush]concat=n=2:v=0:a=1[sound]" \
	-map "[sound]" -map_metadata -1 -ac 1 -ar 48000 -c:a libvorbis -q:a 5 \
	-fflags +bitexact -flags:a +bitexact "$out"
echo "built $out"

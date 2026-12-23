#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# record_demo.sh – record the storyboard of the demo video on an emulator.
#
# Usage:   tool/demo/record_demo.sh <output-dir>
#
# Needs a booted emulator (1080x2400; the host GPU, `-gpu host`, is stable
# where the software renderer crashed) with the demo build installed:
#   tool/flutter.sh build apk --debug -t tool/demo/demo_main.dart \
#     --dart-define=GIT_COMMIT=$(git rev-parse --short=12 HEAD)
# The app data is cleared first. The script then walks through Settings
# (alarm delay, star test mode, save), a measurement with the scripted noise
# curve, the shop (bow and party hat), a second measurement and About, while
# `screenrecord` captures the screen. Writes <output-dir>/take.mp4 and
# <output-dir>/events.log (seconds since recording start per scene), which
# tool/demo/cut_demo_video.py turns into the 4:5 candidates.
# Buttons are found by their German label. If one is not on the screen, the
# recording stops there, because the rest of the take would be useless.
#
# Exit codes: 0 recorded, 1 a label was not found, or recording or pulling
# failed, 2 usage error.
set -uo pipefail

out="${1:-}"
[[ -n "${out}" ]] || {
	echo "usage: $0 <output-dir>" >&2
	exit 2
}
mkdir -p "${out}"
adb="${ANDROID_HOME:-${HOME}/Android/Sdk}/platform-tools/adb"
pkg=it.marcelpetrick.raumfreund

stop_recording() { "${adb}" shell pkill -INT screenrecord; }

fail() {
	echo "error: $1" >&2
	stop_recording
	exit 1
}

# Prints the UI hierarchy of the current screen. The old file goes first, so a
# failed dump never shows an earlier screen.
dump() {
	"${adb}" shell rm -f /sdcard/ui.xml
	"${adb}" shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
	"${adb}" shell cat /sdcard/ui.xml
}

# locate <label> [item]: puts the centre of the first node whose label starts
# with <label> into "point". With [item], only the node right below the one
# starting with [item] counts, i.e. the button of that shop item. Ends the
# script if there is none.
point=""
locate() {
	point="$(dump | python3 -I -c '
import re, sys
xml, want, item = sys.stdin.read(), sys.argv[1], sys.argv[2]
node = r"<node [^>]*?text=\"([^\"]*)\"[^>]*?content-desc=\"([^\"]*)\"[^>]*?"
box = r"bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\""
nodes = sorted(
    (int(b), int(a), int(c), int(d), text or desc)
    for text, desc, a, b, c, d in re.findall(node + box, xml)
    if text or desc
)
if item:
    tops = [n[0] for n in nodes if n[4].startswith(item)]
    nodes = [n for n in nodes if tops and n[0] > tops[0]][:1]
hits = [((a + c) // 2, (b + d) // 2) for b, a, c, d, label in nodes if label.startswith(want)]
print(*hits[0] if hits else ())
' "$1" "${2:-}")"
	[[ -n "${point}" ]] || fail "not on the screen: \"$1\"${2:+ right below \"$2\"}"
}

# shellcheck disable=SC2086 # "x y" must split into two arguments.
tap_point() { "${adb}" shell input tap ${point}; }

# tap_text <label> [item]: taps what locate finds.
tap_text() {
	locate "$@"
	tap_point
}

tap() { "${adb}" shell input tap "$1" "$2"; }
swipe() { "${adb}" shell input swipe "$@"; }

t0=""
mark() {
	echo "$(echo "$(date +%s.%N) - ${t0}" | bc) $1" | tee -a "${out}/events.log"
}

settings_scene() {
	mark settings
	tap 880 202
	sleep 1.8
	swipe 540 1900 540 700 900
	sleep 1.5
	mark delay
	for _ in 1 2 3 4; do
		tap_text "Alarm-Wartezeit um 1 Sekunde verkürzen"
		sleep 0.3
	done
	sleep 0.8
	swipe 540 1900 540 900 700
	sleep 1.5
	mark quickstars
	tap_text "Schneller Stern-Testmodus"
	sleep 1.2
	swipe 540 1900 540 700 600
	sleep 1.5
	mark save
	tap_text "Speichern"
	sleep 2.5
}

# start_measurement <scene>: finding the button takes seconds, so the scene is
# marked after that, right before the tap; the cutter counts from the mark.
start_measurement() {
	locate "Messung starten"
	mark "$1"
	tap_point
}

measure_scene() {
	start_measurement run1
	sleep 3.5
	mark graph
	swipe 540 1700 540 900 700
	sleep 3.5
	swipe 540 900 540 1700 700
	mark loud
	sleep 30
}

# buy_item <item>: buys the item, confirms and gives it to Mia. The waits are
# short because finding each button takes about two seconds.
buy_item() {
	tap_text "Kaufen" "$1"
	sleep 0.2
	tap_text "Kaufen"
	sleep 0.2
	tap_text "Geben" "$1"
}

shop_scene() {
	mark shop
	tap 754 202
	sleep 1.2
	swipe 540 1900 540 1500 500
	sleep 0.5
	mark buybow
	buy_item "Schleife,"
	sleep 0.5
	swipe 540 1900 540 1200 600
	sleep 0.6
	mark buyhat
	buy_item "Partyhut,"
	sleep 0.4
	swipe 540 700 540 1900 600
	sleep 2
}

finale_scene() {
	tap 74 202
	sleep 1.2
	start_measurement run2
	sleep 7
	mark about
	tap 1006 202
	sleep 2.2
	swipe 540 1900 540 900 900
	sleep 2.2
	mark end
	locate "Datenschutz" # Only on the About page: proves that it was open.
	tap 74 202
	sleep 1.5
}

"${adb}" shell am force-stop "${pkg}"
"${adb}" shell pm clear "${pkg}" >/dev/null
"${adb}" shell monkey -p "${pkg}" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 5
"${adb}" shell rm -f /sdcard/demo.mp4
"${adb}" shell screenrecord --bit-rate 20000000 --time-limit 170 /sdcard/demo.mp4 &
recorder=$!
sleep 1
t0="$(date +%s.%N)"
: >"${out}/events.log"
mark idle
sleep 2.5
settings_scene
measure_scene
shop_scene
finale_scene
stop_recording
wait "${recorder}"
sleep 2
"${adb}" pull /sdcard/demo.mp4 "${out}/take.mp4" >/dev/null || exit 1
echo "recorded ${out}/take.mp4"

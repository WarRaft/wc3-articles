#!/bin/sh
# FireExplosion's demo: film.sh <folder for the frames> <out.mp4> [seconds]
# The built map played by wc3-run out of sight, by a script of clicks, a frame
# written every 33 ms (5 GB for the whole of it), then made a video.
# Under 20 MB: jsDelivr, whose link the article has, serves no bigger file.
# WC3_GAME: the 1.26a folder.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
G=${WC3_GAME:?the folder of Warcraft III 1.26a}
mkdir -p "$1"; D=$(cd "$1" && pwd); out=$2; secs=${3:-29}
rm -f "$D"/[0-9][0-9][0-9][0-9].bmp
cp "$here/../FireExplosion/build/FireExplotion.w3x" "$D/play.w3x"
steps=$(python3 - "$secs" <<'P'
import sys
# The camera by the minimap, the hero, the ogres and the murlocs in sight.
ev = [(10000, 'click 0.1 0.858'), (10400, 'move 0.42 0.4')]
def cast(t, a, b):
    ev.append((t, 'key 43'))  # C
    for i in range(1, 11):
        ev.append((t + 60 * i, f'move {a[0] + (b[0] - a[0]) * i / 10:.3f} {a[1] + (b[1] - a[1]) * i / 10:.3f}'))
    ev.append((t + 800, f'click {b[0]} {b[1]}'))
at = [(.42, .40), (.34, .12), (.38, .40), (.86, .30), (.40, .36)]
for i in range(4):
    cast(11600 + 7000 * i, at[i], at[i + 1])
for i in range(int(float(sys.argv[1]) * 1000 / 33)):
    ev.append((10700 + 33 * i, f'shot {i:04d}.bmp'))
print(';'.join(f'{t}ms:{e}' for t, e in sorted(ev, key=lambda e: e[0])))
P
)
steps=$(printf %s "$steps" | sed "s#shot #shot $D/#g")
cd "$G"
WC3RUN_BACKGROUND=1 WC3RUN_SIZE=720x540 WC3RUN_SCRIPT="$steps" "$HOME/.wc3/bin/wc3" run "$G/War3.exe" -window -loadfile "$D/play.w3x" > "$D/log" 2>&1 & p=$!
sleep $((secs + 13)); kill $p; wait $p 2>/dev/null || true
cd "$here/.."
swiftc -O shots/film.swift -o "$D/film"
"$D/film" "$D" "$out" 5000000

#!/bin/sh
# The article's pictures from what suite.js, site.js and the game's runs
# left in <shots>: the window's title bar cut off, empty parts too, made
# smaller, written to images/*.jpg. Only the pictures warraft.ru.txt2 names.
set -eu
cd "$(dirname "$0")/.."
S=${1:?the folder of the raw shots}
mkdir -p images
# put <name> <file> <crop, before the resize> [width]
put() { magick "$2" -crop "$3" +repage -background '#181818' -flatten -resize "${4:-1920}x>" -strip -quality 88 "images/$1.jpg"; }
for n in overview close night pathing info constants interface imports map help; do
    put "we-$n" "$S/xgm3/we-$n.png" 100%x100%+0+84
done
# A tool's panel is at the right, its text small: that part alone.
for n in tool-raise tool-texture tool-place tool-regions tool-cameras tool-sounds; do
    put "we-$n" "$S/xgm3/we-$n.png" 3000x2000+2120+84
done
put we-thing "$S/xgm4/we-thing.png" 2900x1900+2220+70
put we-hd "$S/xgm4/we-close.png" 100%x100%+0+70
for n in unit ability icons raw; do put "obj-$n" "$S/xgm3/obj-$n.png" 100%x100%+0+84; done
for n in tree one jass lua as; do put "trg-$n" "$S/xgm3/trg-$n.png" 100%x80%+0+100; done
for n in vjass error zinc lua as; do put "code-$n" "$S/xgm3/code-$n.png" 4096x2000+0+100; done
put code-hover "$S/xgm3/code-hover.png" 4000x1600+1000+100
put code-cjass "$S/xgm3/code-cjass.png" 100%x1500+0+100
for n in units info cameras strings replay; do put "txt-$n" "$S/xgm3/txt-$n.png" 4000x2500+0+112; done
for n in bni settings all; do put "project-$n" "$S/xgm3/project-$n.png" 100%x2400+0+112; done
put map-page "$S/xgm3/map-page.png" 4096x100%+0+112
put slk "$S/xgm3/slk.png" 100%x100%+0+112
put hex "$S/xgm3/hex.png" 100%x100%+0+112
for n in storage-paladin storage-icons ai-building ai-conditions; do put $n "$S/xgm3/$n.png" 100%x72%+0+100; done
put txt2 "$S/xgm3/txt2.png" 100%x100%+0+100
put img-blp "$S/xgm3/img-blp.png" 100%x100%+0+84
put img-edit "$S/xgm3/img-edit.png" 100%x100%+0+84
put img-icons "$S/xgm2/img-icons.png" 2600x1060+0+84
for n in cutout sticker grid; do put "img-$n" "$S/xgm3/img-$n.png" 100%x100%+0+84; done
for n in -materials -textures -sanity -particles -text; do put "model$n" "$S/xgm2/model$n.png" 100%x100%+0+84; done
for n in '' -bones -edit; do put "model$n" "$S/xgm2/model$n.png" 2800x1800+1160+650; done
put ui-fdf "$S/xgm2/ui-fdf.png" 100%x100%+0+84
put ui-console "$S/e2e-fm/03-console-paladin.png" 100%x100%+0+70
put pathing-shapes "$S/e2e-flat/01-shapes.png" 100%x100%+0+70
put pathing-operations "$S/e2e-flat/02-operations.png" 100%x100%+0+70
for n in map games models model textures native declarations book; do put "site-$n" "$S/site/site-$n.png" 100%x100%+0+0 1600; done
put launcher-games "$S/launcher-blurred.png" 100%x100%+0+0 1600
put game-after "$S/g/f-PIXEL_LIGHTS.bmp" 100%x100%+0+0 1280
put game-before "$S/g/before-msaa.bmp" 100%x100%+0+0 1280
put game-shadows "$S/tour.png" 100%x100%+0+0 1600
put game-frames "$S/g/scene.bmp" 100%x100%+0+0 1600
put game-layers "$S/g/slayers.layers.bmp" 100%x100%+0+0 1600
put ujapi-water "$S/shot-reflect-on.png" 1506x930+166+212 1506
put ujapi-chat "$S/chat-crop.png" 100%x100%+0+0
ls images | wc -l; du -sh images

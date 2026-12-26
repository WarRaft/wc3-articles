# wc3-articles

Articles about [WarRaft](https://github.com/WarRaft)'s tools for
Warcraft III: a map editor in VS Code, the original game on macOS, Windows
and Linux without Wine, a launcher with a lobby, and a site for maps,
models and documentation.

![A map in the World Editor inside VS Code](images/we-overview.jpg)

| Article | Language | File |
|---|---|---|
| WarRaft: Warcraft III from the editor to the lobby | Russian | [warraft.ru.txt2](warraft.ru.txt2), [on XGM](https://xgm.guru/p/wc3/warraft) |
| The same, for Hive | English | [warraft.en.txt2](warraft.en.txt2), [on Hive](https://www.hiveworkshop.com/threads/warraft.376614/) |
| Vibe coding step by step: a spell from the request to the map | Russian | [FireExplosion/fireball.ru.txt2](FireExplosion/fireball.ru.txt2), [video](FireExplosion/demo.mp4) |

The articles are written in `.txt2`, the markup of
[XGM](https://xgm.guru). GitHub shows it as plain text; the
[VS Code extension](https://marketplace.visualstudio.com/items?itemName=WarRaft.wc3)
shows it laid out.

## What it covers

| | |
|---|---|
| ![Selected object](images/we-thing.jpg) **World Editor**: terrain, pathing, objects, regions, cameras, sounds; classic and Reforged maps | ![Trigger](images/trg-jass.jpg) **Triggers and code**: GUI triggers, JASS, vJASS, Zinc, cJass, Lua, AngelScript |
| ![Model](images/model.jpg) **Models and textures**: viewer, editing, icons, background removal | ![The game's console](images/ui-console.jpg) **The game's interface**: FDF and frames drawn without starting the game |
| ![wc3-run](images/game-after.jpg) **wc3-run**: the original 1.26a with shadows, reflections and its own script VM | ![Site](images/site-models.jpg) **[warraft.org](https://warraft.org)**: maps, models, textures, a page for every native |

## Try the tools

- [The extension for VS Code](https://marketplace.visualstudio.com/items?itemName=WarRaft.wc3)
  ([wc3-rs](https://github.com/WarRaft/wc3-rs))
- [The launcher](https://github.com/WarRaft/wc3-launcher/releases/latest)
  ([wc3-launcher](https://github.com/WarRaft/wc3-launcher),
  [wc3-run](https://github.com/WarRaft/wc3-run))

## At a glance

- **Text:** `<article>.<language>.txt2`. A translation is a file beside
  the original with the same pictures.
- **Pictures:** `images/`, shared by all the articles and named in the
  text as XGM's attached files with a caption on the same line,
  `[файл: <name>.jpg] - caption`. XGM doesn't show pictures from GitHub: they're uploaded with
  the article, so **a picture's name is never changed**. `cover.jpg` (3:2)
  is the cover, `cover-square.jpg` Hive's, in English.
- **For [Hive](https://www.hiveworkshop.com/help/bb-codes/)** (BBCode) the
  English text is converted: `./hive.py warraft.en.txt2 > warraft.hive.txt`. There the
  pictures are links to this repository's `images/`, so they must be pushed
  before the post. A change in one language goes into the other too;
  chapter 18 (AI) is in the Russian one only.
- **XGM's tags are written in Russian** (`((кат`, `((плитка`, `((макет`,
  `((опрос`): its site doesn't read `((cut`.
- **Check:** the `wc3` MCP server's `txt2_check`.

## Rules

- **Written as finished:** an article describes the tools with what's
  planned done, so releases don't make it old. What's ahead of the code is
  listed below and leaves the list when it's done.
- **Real pictures only:** the programs' own windows, cropped. Obscene
  words in the site's chat are blurred.
- Decisions still open aren't promised.

## Ahead of the code

As of 2026-12-14:

| The article says | Now |
|---|---|
| `assets.bni`: a map's models and textures from the store, skins, credits, the launcher downloading them, the compatible build | designed, not all there ([website-rs](https://github.com/WarRaft/website-rs), "Asset store") |
| One window to pick a model anywhere: the game, the project, the store | planned |
| Players with wc3-run and with the original 1.26a play together | replays recorded on Windows play the same; a live mixed game is untested |

## Making the pictures again

With the repositories side by side, `<raw>` a folder for the uncropped
shots:

    cd wc3-rs/extension
    E2E_SUITE=../../../wc3-articles/shots/suite.js E2E_OUT=<raw>/xgm3 \
      XGM_PICTURE=<a picture> XGM_SHEET=<a sheet of icons> node e2e/run.js [steps]
    node ../../wc3-articles/shots/site.js <raw>/site
    ../../wc3-articles/shots/pictures.sh <raw>

`shots/pictures.sh` crops them into `images/` and says which raw file each
comes from: the editor's (`xgm2`, `xgm3`; `xgm4` is the Reforged map, with
`E2E_HD=1`), wc3-run's (`WC3RUN_SHOT`, `WC3RUN_LAYERS=1`; "before" has
`WC3RUN_SHADOWS`, `_CONTACT`, `_SSAO`, `_REFLECTIONS`, `_PIXEL_LIGHTS` and
`_A2C` at 0) and the launcher's window. Look at each one before publishing:
the site's chat and tags are written by its users.

FireExplosion's: the editor's by `shots/fire.js` (`E2E_OLD`: the old code, a
file taken out of the first map's `war3map.wct`), the video by `shots/film.sh`
(macOS; the map built first); its frames are the game's pictures.

    cd wc3-rs/extension
    E2E_SUITE=../../../wc3-articles/shots/fire.js E2E_OUT=<raw>/fire E2E_OLD=<old.j> \
      node e2e/run.js ../../wc3-articles/FireExplosion/FireExplotion.w3x
    WC3_GAME=<1.26a> ../../wc3-articles/shots/film.sh <frames> <out.mp4>

## License

The texts and scripts are [CC0 1.0](LICENSE). The pictures show
Warcraft III, whose art is Blizzard Entertainment's, and maps by their
authors, named at the article's end.

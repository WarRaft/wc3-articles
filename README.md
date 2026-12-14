# xgm

The article about the WarRaft toolchain for XGM, in Russian, in XGM's own
markup (`.txt2`), with its pictures.

## At a glance

- **`article.txt2`**: the article. Open it in VS Code with its preview;
  check it with the wc3 MCP's `txt2_check`.
- **`images/`**: its pictures, every one named by the article.
- **`shots/`**: how the pictures are made again.
- **Picture links** are `https://raw.githubusercontent.com/WarRaft/xgm/main/images/<name>.jpg`:
  they work once this folder is the public repo `WarRaft/xgm`. Uploaded to
  XGM instead, the part before `<name>.jpg` is replaced.
- **Status:** written, published nowhere.

## Rules

- **Written as finished.** The article says what the toolchain does with
  everything planned done, so it needs no edits as releases come. What's
  ahead of the code is listed below, and leaves the list when it's done.
- **Real pictures only.** A picture is the program's own window. Obscene
  words in the site's chat are blurred, nothing else is changed.
- Decisions still open (a language of our own, a campaign editor) aren't
  promised.

## Ahead of the code

Check this list before publishing (2026-12-14):

| The article says | Now |
|---|---|
| `assets.bni`: models and textures from the store by hash, skins, credits made by themselves, the launcher downloading them, the compatible build | designed (website-rs README, "Asset store"), not all there |
| One window to pick a model anywhere: the game, the project, the store | planned (wc3-rs README) |
| Players with wc3-run and with the original 1.26a play together | replays recorded on Windows play the same; a live mixed game is untested |

## Pictures again

    cd ../wc3-rs/extension
    E2E_SUITE=../../../xgm/shots/suite.js E2E_OUT=<raw>/xgm3 \
      XGM_PICTURE=<a picture> XGM_SHEET=<a sheet of icons> node e2e/run.js [steps]
    node ../../xgm/shots/site.js <raw>/site
    ../../xgm/shots/pictures.sh <raw>

`pictures.sh` names the raw file of each picture: the editor's
(`xgm2`, `xgm3`, `xgm4` the Reforged map with `E2E_HD=1`), wc3-run's
(`WC3RUN_SHOT`, `WC3RUN_LAYERS=1`; "before" is `WC3RUN_SHADOWS`,
`_CONTACT`, `_SSAO`, `_REFLECTIONS`, `_PIXEL_LIGHTS`, `_A2C` at 0), the
launcher's window. Look at each before publishing: the site's chat and
tags are its users'.

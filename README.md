# ProCut for Windows

Video editor. `main.js` is the window and the files, `app/` is the editor. Looks, transitions, fonts and music are shared with the phone app (branch `procut`).

Other people's work used here: Electron (MIT), Mediabunny (MPL-2.0), LAME (LGPL) inside its MP3 writer, transitions from gl-transitions (MIT), fonts from Google Fonts (OFL).

Film looks: slay (slaycamera.com) and GlassMeter by Glass Works (glass-works.ai), both CC BY 4.0, renamed and packed by ci/make_luts.py.

Some transitions in app/js/pro.js are adapted from HyperFrames by HeyGen (github.com/heygen-com/hyperframes, Apache License 2.0). Fonts are from Google Fonts (SIL Open Font License).

Telugu for Anu fonts: table "Telugu Unicode to Anu Script mapping" by Unicode to Non Unicode (https://unicodetononunicode.com/data/), CC BY 4.0, shortened to its Anu 7 column. The Anu fonts themselves are not part of ProCut; they are read from the computer.

More Telugu fonts: Vajram by Kinige and Lohit Telugu (OFL 1.1), Pothana2000 and Vemana2000 by K. Desikachary (GNU GPL v2 or later; source: https://www.kavya-nandanam.com). All are cut down to Telugu and Latin.

## Sounds and music
The 100 tunes `app/a/music/ic_*.m4a` are composed by `ci/make_bgm.py`; the instruments are single notes of FluidR3 GM by Frank Wen (CC BY 3.0, https://github.com/gleitz/midi-js-soundfonts). `ci/make_sounds.py` makes the sound effects; the nature and people sounds start from recordings that are all CC0 on freesound.org, found through the clip list of ESC-50 (https://github.com/karolpiczak/ESC-50).

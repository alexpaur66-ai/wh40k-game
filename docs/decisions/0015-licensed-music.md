# 0015: Music from freely licensed tracks, cut in by a tool

Date: 2026-12-04

## Decision

The game's music moves from code-synthesised tracks to freely licensed tracks by
other composers (CC BY 3.0 / 4.0, or CC0), one per music id. Saša picked this over
AI music tools and over more synthesis. Sound effects, ambience and short stings
stay synthesised for now.

- `tools/audio/music_sources.json` lists every outside track: the id it plays as,
  the source file, the cut (start, end, loop or sting) and its credit (title,
  author, licence, licence URL, source page).
- `tools/audio/import_music.py` finds a seamless loop (log-mel spectra compared
  over a few seconds, aligned to the sample, 1.5 s equal-power crossfade), levels
  it like the synthesised music (-16 LUFS loops, -15 stings, peak limiter) and
  writes `assets/audio/music/<id>.ogg`. It also writes `assets/audio/CREDITS.md`
  and `assets/audio/music_credits.json` from the manifest.
- The title screen has a Credits panel that reads `music_credits.json`, so the
  attribution the licences require always matches what ships.
  `test_music_credits` fails if a listed track is missing or uncredited.
- Source downloads are not committed; only the cut OGG files are.

## Why

Synthesised music was never judged by ear and has a low ceiling. On 2026-12-04
the AI tools were checked: Suno's free plan cannot download, Udio has downloads
switched off, ElevenMusic gives five free downloads a day.

## Licence notes

- No NoDerivatives (ND) licences: cutting a loop is an adaptation. This rules out
  James Kibbie's Bach organ recordings (CC BY-NC-ND), so there is no organ yet.
- Scott Buckley's tracks are CC BY 4.0 with an extra rule on his site: no
  reselling or re-uploading the music on its own; it must be synchronised with
  other media. Use inside the game fits that.
- The repo is public, so only licences that allow redistribution are used.

# 0015: Music from freely licensed tracks, cut in by a tool

Date: 2026-12-04

The Wesnoth track list below was replaced on 2026-12-11 by darker tracks (decision
0030); the tool, the manifest and the credits work as described here.

## Decision

The game's music moves from code-synthesised tracks to freely licensed tracks by
other composers, one per music id. Saša picked this over AI music tools and over
more synthesis, then asked Claude to choose the tracks without them.

First set (2026-12-04): fourteen loops and the win/lose stings from Battle for
Wesnoth's music (GNU GPL v2 or later; one Scott Buckley track under CC BY-SA 4.0),
picked by the descriptions on wiki.wesnoth.org/Available_Music and Wesnoth's own
faction themes (Loyalists for Space Marines, Northerners and Frantic for Orks,
undead and underground tracks for Chaos, Nunc Dimittis for Sororitas). Licence and
author per file come from Wesnoth's `copyrights.csv`. The cloud session can reach
GitHub but not OpenGameArt or composers' sites, which is why Wesnoth's repository
is the source. Sound effects, ambience and the other stings stay synthesised.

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

- GPL music: the looped OGG files are distributed under the GPL with the full
  licence text in `assets/audio/licenses/GPL-2.0.txt` (exported with the game) and a
  link to each original. The game's own code is a separate work; the music is
  aggregated with it, not linked.
- CC BY-SA: our cut of that track stays under CC BY-SA 4.0.
- No NoDerivatives (ND) licences: cutting a loop is an adaptation. This rules out
  James Kibbie's Bach organ recordings (CC BY-NC-ND), so there is no organ yet.
- Scott Buckley's tracks are CC BY 4.0 with an extra rule on his site: no
  reselling or re-uploading the music on its own; it must be synchronised with
  other media. Use inside the game fits that.
- The repo is public, so only licences that allow redistribution are used.

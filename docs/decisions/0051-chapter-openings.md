# 0051: Chapter openings played from the paintings

Date: 2026-12-12

## Decision

Idea T1 of the "far grander" list, option A ("shots played by the game from your paintings"),
which Saša chose on 12 December as the optional sixth thread of that night. Looks only: no rule
changes, nothing saved differently, no new paintings and no new music.

Every campaign chapter now opens with a short film before its chapter card, made by the game
from the chapter's painting (`screens/ch-<n>-<id>`, Saša's CH- paintings), and chapter 1 first
from the painting of Cindrael from orbit. Each film is four or five shots of 8 to 25 seconds,
40 to 73 seconds in all:

1. the chapter's number and name over a first camera move (the landers falling, the procession
   climbing to the fortress, the Sanctorum on its cliff, the forge with the chained thing, the
   Ancient asleep, the storm over the Null Spire, the burning horizon and the shining Sanctorum);
2. the chapter's epigraph and where it comes from, close on the painting's figures;
3. then its situation, sentence by sentence, as captions over two or three more shots, the last
   one pulling back to the whole painting.

The words are the chapter's own (`data/campaign.json` and the epigraph and situation in
`data/campaign_script.json`), told whole; nothing new is written. The per-faction openings stay
on the story cards after the handover, as before.

A click, Space, Enter or Escape ends a film at once (a short fade); it ends by itself after its
last shot and fades to black, and the chapter card fades in over that black. "Short great
scenes" (Prefs, decision 0036) keeps only the title shot. "Watch the opening" on the campaign
page plays the picked chapter's film again.

## How a still painting becomes a shot

- **Depth.** `tools/art/make_cinematic_depth.py` draws a grey map per painting
  (`assets/gen/cinematic/<art>_depth.webp`, half the painting's size, lossless): white is near,
  black far. It is a ramp down the picture (the ground comes nearer toward the bottom) with
  shapes laid over it, polygons and ellipses drawn by eye on the gridded paintings and listed in
  `tools/art/cinematic_depth.json` with their nearness. A shape marked `snap` is fitted to the
  painting's own edges with GrabCut (OpenCV, a classic algorithm, no learned model); where the
  fit loses most of the shape (thin staffs, chains) the drawn shape is kept with a soft edge.
  The grand-ideas doc had suggested the repo's cut-out tool or a depth model; a learned depth
  model (Depth Anything V2 Small, Apache 2.0, from GitHub) was tried and not used, since running
  a downloaded model was refused in this cloud session. A model's depth would be truer and can
  replace the drawn shapes later without any change to the game: the game only reads the maps.
- **The camera.** A shader (`ChapterCinematic._SHADER`) takes every pixel from where it stood
  before the camera moved, shifted by how near it is: a few fixed-point steps back from the
  screen, so near things slide against far ones and grow faster when the camera moves in. Each
  shot gives the view's path (`from`, `to`: middle and zoom), a sideways shift (`truck`) and a
  move in (`dolly`); the view always covers the window (any shape) and keeps a margin inside
  the painting. Shots dissolve into each other.
- **Light and air**, per painting (`data/cinematics.json` `arts`): mist that drifts and thickens
  with distance, fires and candles that breathe (`glows`), a procession's candles flickering along
  its road (`twinkles`), light falling from the sun (`shafts`), ash, snow, embers or dust in two
  depths that drift against the camera's pan (`motes`), and in chapter 6 lightning that flares the
  storm twice with thunder after. Black bars as in a film, a vignette and a little grain.
- **Music.** Each chapter plays a track the game already ships, from a chosen second, picked by
  mood and by its loudness so that it swells about when the title comes (not by ear):
  Landfall `map_sororitas` (Deep Choir) from 19 s; the Ash Choirs `battle_sororitas` (Fantasy
  Choir 3) from 4 s; the Sanctorum `title` (Toccata and Fugue) from the start; the Cinder Forges
  `map_space_marines` (Warzone 2100, Track 1) from 20 s; the Sleeping Ancient
  `town_space_marines` (Eclipse Legion) from 61 s; the Black Hour `map_chaos` (Ghosts in the
  Machine) from 22 s; the Crusade of Embers `battle` (Planetary Assault) from 10 s. The film
  plays it on its own player on the Music bus; whatever the game was playing is hushed
  (`Audio.hush`) and comes back after.

## How it fits

- `scripts/ui/chapter_cinematic.gd` (ChapterCinematic) holds the film: what it shows
  (`make_plan`, `words`, `camera`, `view_rect`; testable without a screen) and playing it
  (`play`, `lift`, `lift_slowly`). `CampaignUI.begin_chapter` plays it before the chapter card;
  `CampaignScreen` has the "Watch the opening" button. `main.gd` is not touched.
- `data/cinematics.json` is the shot list and the paintings' dressing; changing a shot needs no
  code. `tools/dev/film_cinematic.gd` films the openings (stills, frames, or with
  `--write-movie` a film with its sound).

## Scripts skip the films

A script that drives the game (the UI tests, the fuzzers, the reports) does not see the films
unless it asks (`ChapterCinematic.wanted`; `ChapterCinematic.plays()`), like the triumph
(decision 0037). `tests/ui_campaign.gd` checks every chapter's opening (paintings, depth maps and
dressing there, the chapter's words told whole and in time, the camera inside its painting on
four window shapes, a track long enough), that a script sees no film unless it asks, that
"Watch the opening" plays one and the page comes back, and that a campaign begun with the films
wanted still opens on its chapter card.

## Not done

- Openings for the endings, for each faction, and the monster lords' entrances, which the idea
  also lists: the endings and faction openings are per player, and a film both players watch at
  one PC needs words both may read. The player takes any painting, so they are a shot list each.
- Voice over the words (idea T2) waits for Saša's recordings.
- Wide paintings made for a shot (more room to move) would help the closest shots; none exist.

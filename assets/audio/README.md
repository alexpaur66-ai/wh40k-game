# Audio

Most files in this folder are synthesised from scratch by `tools/audio/make_audio.py`
(numpy and scipy; no samples, no downloads, no AI services). Rerunning that script
gives the same files (it is seeded).

The exceptions are the world map's place sounds (`ambience/map/`, built partly from CC0 recordings, see below) and music by other composers, used under free licences (GNU GPL v2+, CC BY, CC BY-SA or CC0): the Warzone 2100 soundtrack, Scott Buckley's tracks as kept in Battle for Wesnoth, and CC0 pieces from OpenGameArt (see `docs/decisions/0030-darker-music.md`). The GPL text is in `licenses/`.
Every such track is listed in `tools/audio/music_sources.json` and cut in by
`tools/audio/import_music.py`, which also writes `CREDITS.md` and `music_credits.json`
here (the in-game Credits panel reads the JSON). `make_audio.py` skips the ids listed
there unless you name them. See
`docs/decisions/0015-licensed-music.md` and `0030-darker-music.md`.

```
python3 tools/audio/import_music.py --src DIR --fetch      # every listed track, downloading missing sources
python3 tools/audio/import_music.py --src DIR map_orks     # only these ids
python3 tools/audio/import_music.py --src DIR --preview /tmp/joins   # also seam previews
```
`DIR` holds the downloaded originals (not committed); `--fetch` fills it from each entry's `download` URL and checks its `sha256`.

The battle's music states (`battle_<faction>_muster`, `battle_<faction>_last`, `battle_muster`,
`battle_last`) and the monster lords' themes (`lord_<unit id>`) are stretches of those tracks,
listed in `tools/audio/battle_cuts.json` and cut by `tools/audio/cut_battle_music.py`
(decision 0036); their credits copy the source track's. Run it after changing a range there
(`--preview DIR` writes seam previews, `--report` prints how busy each shipped loop is).

The world map's place sounds (`ambience/map/`, decision 0044) are made by
`tools/audio/map_sounds.py` from CC0 recordings listed in `tools/audio/map_sound_sources.json`
(OpenGameArt packs, taken from the zuujis-cc0 copy on GitHub, SHA-256 checked) layered with
the instruments of `synth.py`; it writes `ambience/map/CREDITS.md` too.

```
python3 tools/audio/map_sounds.py --src DIR --fetch   # every map sound, downloading missing recordings
```

```
pip install -r tools/requirements.txt      # numpy, scipy (and Pillow for the art tools)
python3 tools/audio/make_audio.py           # everything, about 3 minutes
python3 tools/audio/make_audio.py bolter map_orks   # only these ids
```
ffmpeg must be on PATH (loudness measurement and OGG encoding).

## What is here

| Folder | Files | Played by |
|---|---|---|
| `music/` | `title`, `map_<faction>`, `town_<faction>`, `battle`, `battle_<faction>` (loops) | `Audio.music(id)` |
| `music/` | `battle_<faction>_muster`, `battle_<faction>_last`, `battle_muster`, `battle_last`, `lord_<unit id>` (loops) | `BattleMusic` |
| `music/` | `win`, `lose`, `level_up`, `handover`, `new_week`, `spawn`, `victory`, `victory_<faction>` (stings) | `Audio.sting(id)` |
| `ambience/` | `amb_map`, `amb_town`, `amb_battle` (loops) | started by `Audio.music` to match the track |
| `ambience/map/` | the world map's place sounds (`forge`, `holy`, `hive`, `town_<faction>`, `bed_sludge`, ...) and calls (`crow_N`, `bell_N`, `growl_N`, `thunder_N`), mono | `MapSoundscape` (decision 0044), on the Ambience bus |
| `sfx/` | `<id>_<nn>.wav`, variants picked at random | `Audio.sfx(id)` |
| `sfx/hit_ms.json` | ms from file start to the audible hit, per id | `Audio.hit_delay(id)` |

Factions: `sororitas`, `space_marines`, `orks`, `chaos`.

## How it is made

- **Instruments** (`tools/audio/synth.py`): additive pipe organ, PolyBLEP (band-limited)
  saw choirs with male and female formants and breath noise, eight-player string section,
  low-string ostinato, additive brass, Karplus-Strong harp, timpani and rolls, taiko,
  toms, snare, cymbals and swells, bells with full partial series, whispers, roars,
  crowd shouts, chains, anvils, fire, wind.
- **Music** (`tools/audio/music.py`): map themes are about two minutes, in sections
  (intro, A, B, a quieter bridge, a fuller return, a quiet outro that flows back into
  the intro). All of them quote one five-note "Crusade" motif (stated in the title
  theme) in their own instruments: organ and women's choir (Sororitas), low brass and
  men's choir (Space Marines), tuned drums and scrap (Orks), detuned bells over a drone
  (Chaos). Map music keeps percussion light; battle themes drive.
- **Loops are seamless**: reverb tails fold back onto the start, and the EQ, compressor
  and limiter run with the loop's own end in front of it, so the first sample continues
  the last.
- **Mastering**: 28 Hz high-pass, low shelf, low-mid dip, presence and air lift, glue
  compression, gentle width, 14 kHz low-pass. Loudness is set with a static gain from an
  EBU R128 measurement (music -16 LUFS, stings -15, ambience -24), then a -1.5 dBFS
  limiter. OGG Vorbis q3 (ambience q1).
- **Effects** are levelled by family (peak dBFS): stings and big impacts -3/-4, weapons
  -6/-7, hits -9/-10, map and stronghold events -8/-9, small events -11, UI -11 to -13,
  hover -22. Impact sounds put their transient 12 ms in; `hit_ms.json` lists the rest.

## Mix in the game (`scripts/ui/audio.gd`)

Buses: Master (hard limiter) <- Music (ducks under the SFX bus by sidechain), Ambience,
SFX, UI. Stings duck music and ambience. Map music resumes where it stopped after a
battle or a stronghold visit. At most three copies of one effect play at once.
Volumes per bus and mute are saved in `user://settings.cfg`. `M` mutes, `F10` (or
`Audio.open_settings()`) opens the sound panel.

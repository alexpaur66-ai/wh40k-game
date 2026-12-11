# 0030: Darker music for the 41st millennium

Date: 2026-12-11

## Decision

The first set of licensed music (decision 0015) came almost all from Battle for
Wesnoth and sounded like high fantasy. On the project review (idea L3) Saša said
"yes that i want" to darker tracks: choir, organ, industrial. Claude picked the new
set alone; Saša listens and asks for swaps. All sixteen outside tracks were replaced.

| Music id | Track | Author | Licence | Why |
|---|---|---|---|---|
| `title` | Epic Version - Toccata and Fugue | Eldritch Grim | CC0 | Organ, the Imperium's sound |
| `map_sororitas` | Deep Choir | Zodik | CC0 | Choir |
| `town_sororitas` | When Angels Cry | Tsorthan Grove | CC0 | Slow, sacred |
| `battle_sororitas` | Fantasy Choir 3 | cesisco | CC0 | Choir over a driving orchestra |
| `map_space_marines` | Track 1 (Warzone 2100 OST) | Martin Severn | GPL v2+ | Dark industrial war music |
| `town_space_marines` | Eclipse Legion | vitalezzz | CC0 | Hybrid orchestral sci-fi |
| `battle_space_marines` | Juggernaut (louder version) | Scott Buckley | CC BY-SA 4.0 | Heavy and relentless |
| `map_orks` | Track 3 (Warzone 2100 OST) | Martin Severn | GPL v2+ | Heavy beat, scrap-metal feel |
| `town_orks` | Brute Force (loop version) | vitalezzz | CC0 | Pounding |
| `battle_orks` | Primal Carnage | Scott Buckley | CC BY-SA 4.0 | Big drums |
| `map_chaos` | Ghosts in the Machine | Ruskerdax | CC0 | Dark drone |
| `town_chaos` | Realm of Torment | vitalezzz | CC0 | Harsh and dark |
| `battle_chaos` | Unholy Surge | vitalezzz | CC0 | Dark hybrid orchestral |
| `battle` (fallback) | Planetary Assault | vitalezzz | CC0 | Sci-fi battle |
| `win` | Fantasy Choir 1, its last choir swell | cesisco | CC0 | Choir |
| `lose` | Epic Endgame Cinematic, its fading last chords | cynicmusic | CC0 | Choir fading out |

The other stings (`victory_<faction>`, `level_up`, `new_week`, `spawn`,
`handover`), the ambience and the sound effects stay synthesised.

## How the tracks were chosen

Claude cannot listen. Tracks were picked by title, author and how they are built:
`/tmp`-only scripts measured length, loudness, brightness, beat strength and drew a
spectrogram of each candidate, which shows sustained choir and organ chords, steady
drones, drum hits and dense electronic beats. Short loops and tracks that sounded
like chiptune, rock guitars or metal on the spectrograms were left out. Loops were
cut by `import_music.py` and kept only where its seam measure is at most 2x a normal
step (one track, Deep Choir, loops over its whole length because its sections change
abruptly).

## Where they come from (the cloud can only reach raw.githubusercontent.com)

- **Warzone 2100 soundtrack**: `github.com/Warzone2100/data-music-opus-hq`. Its
  `COPYING.README` puts the music under the GNU GPL v2 or later; its `COPYING.NONGPL`
  lists no exceptions.
- **Scott Buckley**: the copies inside Battle for Wesnoth's repository. Wesnoth's
  `copyrights.csv` lists them as CC BY-SA 4.0, so our cuts stay under CC BY-SA 4.0.
  (Scott Buckley publishes them as CC BY 4.0 and asks that the music is not resold
  or re-uploaded on its own; use inside a game fits.)
- **OpenGameArt, CC0**: OpenGameArt itself is blocked in the cloud, so the files come
  from the zuujis-cc0 mirror (`github.com/zuujis-cc0/opengameart-music-N`), which
  copies only OpenGameArt entries offered under CC0. Every file matched the SHA-256
  in the mirror's `MANIFEST.tsv`, whose last column names the original OpenGameArt
  file. The CC0 status is the mirror's record of each OpenGameArt page; the pages
  themselves could not be opened from the cloud. CC0 needs no credit; the credits
  name every author anyway.

No source uses NoDerivatives, NonCommercial or "do not redistribute" terms.

## Re-running and swapping

`tools/audio/music_sources.json` now gives each track a `download` URL and its
`sha256`, and `import_music.py --fetch` downloads whatever is missing from `--src`
before cutting, so the whole set can be rebuilt in any cloud session:

    python3 tools/audio/import_music.py --src /tmp/music_src --fetch

To swap a track, change its entry (file, cut, credit, download, sha256) and run the
command with that id. Candidates that were measured and kept in reserve:
Scott Buckley's Helios (loops cleanly from 40 s to 232 s, hopeful and heroic),
Decoherence and Phase Shift (both in Wesnoth's repository, CC BY-SA 4.0), Warzone
2100 Track 2, and vitalezzz's Devoted Guard, Steel Commander, The Last Stand,
Hostile Fleet Interception and Corrupted Minds (CC0).

## Size

`assets/audio/music` went from 41 MB to 27 MB and `assets/audio` from 54 MB to
39 MB: loops are 65 to 207 s at OGG Vorbis q3.

# 0036: Great powers as scenes, monster lords' entrances, and battle music that follows the fight

Date: 2026-12-11

## Decision

From the "make the game far grander" ideas, Saša chose Stage 1, "spectacle", for the
next build night: looks and sound only, no rule changes, no new art. This decision is
two of its ideas:

- **P1, option B.** The seven level 4 powers play as directed scenes of about four to
  five seconds: the field darkens, black bars close in, the camera draws back, the music
  stops, the thing arrives, and the ground keeps its mark for the rest of the battle.
  Each of the four monster lords makes an entrance, and a hero who falls gets a moment.
- **T3, option A.** The battle's music has three states, muster, clash and last stand,
  cut from tracks the game already ships. The music goes silent before a great power,
  and each monster lord has a theme of its own.

Nothing in the rules changed. The scenes only show what the battle's events already say
happened; `SAVE_VERSION` stays 8.

## The scenes

| Scene | What it shows |
|---|---|
| Orbital Bombardment | Red designator rings on every enemy, the sky lights up, lances of fire come down one after another, a crater under each |
| Vortex of Doom | The camera pushes in on the enemy's biggest unit, a rune circle, the warp hole opens over it, lightning pulls in, it implodes; a warp scar |
| Foot of Gork | A shadow grows over the enemy's biggest mob, the ground shakes once, twice, three times, the foot comes down, every figure on the field hops; a footprint |
| Gift of Chaos | Lightning and warp hands on the enemy hero, who writhes, then a burst of blood-light; an eight-pointed scar |
| Dark Apotheosis | The Chaos Lord rises into a pillar of red light, the sky splits with lightning, the void implodes around him, he lands; the scar under him |
| Spirit of the Martyr | A pillar of light on the Hospitaller, feathers, a shaft of light on each raised squad; holy ground where they stand |
| Green Tide | A "WAAAGH!" stamp, dust and rings along the Ork line, trampled ground, the boyz healed and back |
| A monster lord enters | Plague: miasma and bubbles, it rises from below. Cult: eyes in the dark, a silhouette that becomes the Patriarch. Necrons: green lightning and a teleport beam. Tyranids: a shadow, then it drops from the sky and lands |
| A hero falls | "<name> has fallen", the class and level under it, slow motion, a pale shaft of light, embers, a horn |

How they behave:

- A scene runs at the battle's pace but never faster than twice normal; "Finish now",
  Skip and the tests' high speed skip them altogether.
- **Space, Esc or Enter skip a scene.** Whatever it had in the air is cut, and its mark
  is still placed.
- **"Short great scenes"** (settings panel, "Screen and pace") plays a cut of about one
  and a half seconds without the bars.
- A power worked again in the same battle (the Vortex of Doom, the Foot of Gork and the
  Gift of Chaos are not once a battle, and the computer works them round after round)
  gets its full scene the first time a side works it and the short cut after that.
- The title (who works it, its name, its line from the game's own power text) goes to
  the half of the field away from where the scene is looking, and fades before the blow.
- Monster lords are kept off the field while the armies march in and then enter one by
  one.

## The music

| State | When | Music id, most fitting first |
|---|---|---|
| Muster | from the face-off to the first blow | `battle_<faction>_muster`, `battle_muster` |
| Clash | from the first blow | `battle_<faction>`, `battle` |
| Last stand | once either side is down to 30% of its strength by hit points (stays) | `battle_<faction>_last`, `battle_last` |
| A lord's theme | from a monster lord's entrance until it falls | `lord_<unit id>` |

The faction is `Audio.faction`, the one the rest of the game's music already follows. Changes of state
crossfade over 2.2 seconds. Before a great power the music and ambience drop to silence in
a third of a second and come back when the scene ends.

The fourteen new tracks are stretches of the shipped tracks, listed in
`tools/audio/battle_cuts.json` and cut into seamless loops by
`tools/audio/cut_battle_music.py` with the loop finder of `import_music.py`; their credits
copy the source track's title, author and licence, with a line saying what was changed.
No new music was downloaded.

| Id | Cut from | Why this stretch |
|---|---|---|
| `battle_sororitas_muster` | When Angels Cry (town) | Slow choir throughout; the Sisters' battle track has only 14 s of calm |
| `battle_space_marines_muster` | Juggernaut, opening | Dark and sparse |
| `battle_orks_muster` | Primal Carnage, opening | Low drums before the brass |
| `battle_chaos_muster` | Unholy Surge, its lull | The quiet middle and its slow climb |
| `battle_muster` | Planetary Assault | Fallback |
| `battle_sororitas_last` | Fantasy Choir 3 | Its fullest stretch |
| `battle_space_marines_last` | Juggernaut, climax | The busiest and brightest part |
| `battle_orks_last` | Primal Carnage | At full tilt |
| `battle_chaos_last` | Unholy Surge | Its surge |
| `battle_last` | Planetary Assault | Fallback |
| `lord_great_unclean_one` | Ghosts in the Machine (Chaos map) | Its heaviest, darkest, slowest part |
| `lord_patriarch` | Eclipse Legion (Space Marine town) | A hush that creeps up again |
| `lord_necron_overlord` | Warzone 2100 Track 1 (Space Marine map) | A steady machine drive |
| `lord_hive_tyrant` | Planetary Assault | The fallback battle track, which a game with factions never plays |

Claude cannot listen. The stretches were picked by measuring each track's busyness and
brightness in 5 second windows (spectral flux and centroid), and loops were kept only with
a seam ratio of 2.1 or less. Saša listens and asks for swaps: change a range in
`battle_cuts.json` and run the tool again.

## Where it lives

- `scripts/ui/set_pieces.gd` (SetPieces): every scene, the veil, the marks left on the
  ground (under the figures) and the lights (over the veil). TacticalScene calls it from
  a few hooks: `begin_battle`, `stages`/`power` in `_anim_power`, `hold_lords` and
  `lords_enter` around the march-in, `hero_fall` where a hero dies, `after_event` after
  every event, `skip` from the keys, `reset` when tweens are killed.
- `scripts/ui/set_piece_veil.gdshader`: the dark with pools of light on the caster and
  the target.
- `scripts/ui/battle_music.gd` (BattleMusic): the states and which track plays.
- `scripts/ui/audio.gd`: `has_music`, `hush`, `unhush`, `hushed`; lord themes take the
  battle ambience.
- `scripts/ui/stage_cam.gd`: `hold` and `release_hold`, a slow push-in or pull-back that
  lasts as long as the scene needs.
- `scripts/ui/prefs.gd` (`short_scenes`) and `scripts/ui/settings_panel.gd` (the
  checkbox, the skip keys in the key list).
- `tools/dev/film_battle.gd`: `great=1` has the attacker's hero work its level 4 power at
  the first chance, `short=1` films the short cut, `fall=1` plays a hero's fall.
- Tests: `tests/ui_tactical.gd` plays the Orbital Bombardment, skips a hero's fall, has a
  Hive Tyrant make its entrance in the short cut and checks the music;
  `tests/run_tests.gd` checks that every cut ships and is credited like its source.

## Not done or not known

- Heard by nobody yet: the cuts and the hush are measured, not listened to.
- Not seen on Windows. Filmed at 30 frames a second under xvfb; not measured on big
  battles with many effects.
- A hero's fall slows `Engine.time_scale` for half a second to a second; it is put back
  when the scene ends, is skipped, or the battlefield closes.
- The muster shot of decision 0035 plays before the lords enter; whichever of the two
  pull requests merges second lets "Short great scenes" shorten that shot too.

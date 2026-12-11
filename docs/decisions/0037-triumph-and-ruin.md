# 0037: Triumph and ruin

Date: 2026-12-11

## Decision

Idea T6 of the "far grander" list, option A, which Saša chose with the rest of Stage 1
("spectacle", looks only): a war won ends in a triumph, and a stronghold taken shows its
banners coming down. No rule changes and no new art: both scenes are played in the
stronghold town that is already drawn (decisions 0019, 0024, 0026), with the cut-outs and
pose sheets the battlefield already uses (decisions 0018, 0020).

**Banners.** A stronghold flies its holder's banners, in the faction's map colour with its
emblem, on the wall towers and on two new standards beside the gate (`TownLife.Standard`). A
neutral stronghold flies grey cloth with no emblem. `TownScene.set_flag` says whose they are;
the town window sets it from the town's owner.

**The fall** (`Triumph.play_fall`). When a person takes a stronghold, the "Stronghold taken"
message becomes a scene in that town: the old banners are torn from the standards and the
towers one after another, burn and tumble away, the taker's are hoisted and unfurl, and the
taker's hero walks in through the gate at the head of up to three ranks. The message's text
is in the bottom bar. A person who loses a stronghold to the computer sees the same scene,
titled "Stronghold lost", during the computer's turn. Taking a stronghold from another
person in a hotseat game shows it once, to the taker.

**The triumph** (`Triumph.play_triumph`). When a war is won by a person, before the victory
window and the war record: the winner's most built-up stronghold, its garrison lining the
road and cheering, its champion (the highest-level living hero) marching out of the keep
down the main road with the army behind in ranks (big units alone, others in twos and
threes), the outer files of the first rank carrying standards; three craft fly over, the
guns fire a salute, and the herald reads who triumphs, the champion's name and level, the
war's deeds from the war record (battles won, foes slain, strongholds taken, lairs cleared)
and the faction's cry (new `"triumph"` line in `data/factions.json`, invented text in each
faction's voice). A war lost to the computer has no triumph. When allies win together, one side's host
marches (`Triumph.lead_of`: a person before a computer, the side whose move ended the war
first, one that holds a stronghold): its hero, faction, stronghold and banners, while the
herald names all the winners and reads the deeds of all of them. The triumph ends on black,
which stays under the victory window while that fades in; hints are put away when a war
ends, so none stays over the triumph, the victory or the war record.

Both scenes end by themselves, or at once with a click, Space, Enter, Escape or Continue.

## How it fits

- `GameState._capture_town` adds `town_id`, `from` and `to` to the "Stronghold taken"
  message. That is the only change in `scripts/core`; nothing is saved differently.
- `scripts/ui/triumph.gd` (Triumph) holds both scenes and what they show (`herald_lines`,
  `host_ranks`, `home_of`, `champion_of`), testable without a screen.
- `TownLife.fall` and `TownLife.parade` do the moving: they place everything with the town
  camera (`TownLife.project`) like the walkers.
- The herald reads the hero's advanced title where one is earned. The hero epithets of
  idea M2 (another Stage 1 thread) are to be added to the herald's lines when both are in.

## Scripts skip the scenes

A script that drives the game (the UI tests, the fuzzers, the reports) does not see the
scenes unless it asks (`Triumph.wanted`; `Triumph.plays()`), so the other tests' clicks and
frame counts stay as they were and the old "Stronghold taken" window still shows for them.
`tests/ui_triumph.gd` (run by `ui_smoke.gd`) asks and checks both scenes;
`tools/dev/film_triumph.gd` films them. `tests/triumph_tests.gd` checks the message's new keys.

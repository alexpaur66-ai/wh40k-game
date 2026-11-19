# 0006: Fights you can find, judge and watch

Date: 2026-11-19

## Decision
- **An easy lair in sight of each stronghold.** "Infested Hab-Block" (`hab_outbreak`, three stacks of 8 plague zombies, 1000 Requisition) sits where both starting heroes can see and reach it on day 1. `test_first_fight_in_sight` checks every faction and hero class wins it with the hero alive at least 95% of the time.
- **Attack or withdraw.** Stepping onto a guarded lair, an enemy hero or a garrisoned stronghold first shows both armies and a threat word (Easy, Favourable, Even, Risky, Deadly) from nine simulated auto-resolves (`GameState.battle_forecast`), with expected losses and a warning if the hero will likely fall. Withdrawing keeps the movement. Hovering a target with a hero selected shows "Click to attack · Threat: ..." (`GameState.threat_at`, cached per armies).
- **Battles are shown, not just reported.** The auto-resolver also returns structured `events`, and `scripts/ui/battle_scene.gd` plays them back (with speed and skip) before the report. The alpha stays auto-resolve; see `docs/battle-interface.md`.
- **The defender can watch.** In hotseat only the attacker is at the screen, so the last 3 battles fought against a player are kept in their save (`players[i].replays`, optional key, so no save version bump) and offered as "Watch the battle" with the turn-start news.
- **Skirmish on the title screen** stages a field battle between the two picked factions and hero classes at one of three scales (`Balance.SKIRMISH_STAGES`: level 2 / 6 / 12 heroes, 2500 / 9000 / 30000 Requisition per side). Nothing is saved.

## Why
- Saša could not find a fight in the first play-test: the nearest lair was out of sight and battles resolved instantly into a text box. Graphics and sound matter to them, so a fight has to be easy to reach and worth watching.
- Skirmish is the quickest way to try every faction's battles without playing a campaign up to them.

## Found while doing it
- `tools/skirmish_report.gd` shows hero classes are far apart at higher levels with the typical build (`Balance.typical_hero`): the Hospitaller wins about 91-93% of Warzone and Apocalypse match-ups, Librarian and Sorcerer about 11-20%. Not changed here; hero balance waits for Saša's play-test feedback.

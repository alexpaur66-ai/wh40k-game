# 0035: Hosts on the battlefield, heroes who look their legend

Date: 2026-12-11

Saša chose "Stage 1: spectacle" from the ideas to make the game grander, with my picks: S1 A (a stack drawn as a crowd that thins with losses, and a muster shot along both hosts when a battle opens) and M2 A (a hero drawn larger every five levels, with a richer frame, an aura, a banner bearer and honour guards, and epithets earned by deeds and read by a herald). Both are looks and words only: no rule changes, no new paintings. This records how they were built.

## The host (S1)

- **How many.** A stack shows one picture of its battle model for every picture's worth of models up to six, then fewer than that as it grows: `FigureRig.host_pictures` (6 + 9 ln(n/6) pictures for n pictures' worth, at most `HOST_MAX` 36). Saša's pose sheets paint a squad as a group of three, so a picture is three models, except the sheets that paint one model (`FigureRig.ONE_TO_A_PICTURE`: machines, monsters, the campaign's bosses). Big machines show at most `BIG_MAX` 4. So 6 Retributors stand as 2 pictures, 30 Seraphim as 10, 94 Battle Sisters as 17, 500 Gretchin as 36, 3 Exorcists as 3.
- **How large.** The more pictures, the smaller each (`FigureRig.size_k`: 1 alone, 0.82 for three, 0.47 for 36), so a few elite stand tall and a horde is a sea.
- **Where.** In ranks on the stack's hex: at most about 2.4 hexes wide and 1 deep, odd ranks set half a file over, each figure nudged a little. A stack still stands on one hex and fights as one. The block stands 0.2 hex toward the enemy (`HOST_LEAN`), because a side's back rank stands at the field's edge beside the panels. The ring on the ground grows to take in the ranks.
- **The leader** stands front and centre, a little larger, and is drawn as every figure was before (bent strip, outline, gold rim when it acts, smear of a lunge). The ranks behind are drawn as sheared rectangles: they breathe, sway, bob on the march, take up the stack's pose a moment late one after another (so a volley or a charge ripples through), follow the leader's path a moment late by rank (`RANK_LAG`), reel and flash when hit and lie down in the death pose and sink.
- **Losses.** Each time the stack loses its share of models one picture falls, in a random order with the leader last; a healed or raised stack stands its fallen up again (`FigureRig.standing`, `sync_losses`, as for squads of three since decision 0020).
- **The cost.** `tools/dev/host_bench.gd` draws 600 figures. On the cloud machine the script spends about 18.8 ms a frame when every figure is drawn the old way (5 draw calls each, 3,000 a frame), and 3.4 to 4.1 ms (two runs) as 17 real hosts of 36, in 119 draw calls; the soft shadow under each figure is about 0.6 ms of that. Bare rectangles alone take about 0.6 ms in a dozen draw calls, because the renderer batches rectangles of one picture. A battle of twelve full hosts is about 430 figures. The frame rate on a real PC has not been measured: the cloud renders in software.
- **The muster shot.** After the armies march in, the camera closes in (1.75x) and travels down the attacker's host, across the field and down the defender's, then draws back (`tactical_scene._muster`). It stops on each hero for a moment while the herald names it. About six seconds at speed 1, shorter at higher speeds, half as long with "Short great scenes" (decision 0036), cut short by any click or key (the key gives no order, and no hero is named after it: `tests/ui_muster.gd`, run by `ui_tactical.gd`). The camera may look up to 1.1 hexes above the field; the far layer of a painted backdrop moves less than the field (decision 0027), so `BattleBackdrop` lays the painting again upside down above its top edge, where the close camera found black. It runs at the end of `_march_in`, so whatever plays after the march (the great-powers thread's entrances) comes after it.

## Heroes of renown (M2)

- **Honours** (`scripts/ui/hero_honours.gd`, HeroHonours): one every five levels, and the hero stands 6% larger with each, on the battlefield and on the map.
  - level 5: a gilded frame. A gold ring with four studs at the hero's feet on the battlefield and the map, a second gilt line on its plate, and gilt studs and a diamond per honour on its portrait in the army row and on the hero screen.
  - level 10: an aura. A glow in the faction's light behind the hero and motes rising around it, on the battlefield and on the map.
  - level 15: a banner bearer. One of the faction's elite figures stands behind the hero with its standard: a cloth in the faction's colours with its emblem, rippling, swaying with the march.
  - level 20: two honour guards of the same elite figures at the hero's sides.
  The elite figure and the standard are `"honour_guard"` and `"banner"` in `data/factions.json`: Celestian Sacresants, Terminators, Nobz and Chosen, each the bodyguard its faction gives its leaders in the setting. The escort follows the hero's march and poses a moment late and falls with it. The hero's numbers are unchanged.
  The idea's list (larger, richer frame, aura, banner bearer, honour guards) has five steps; I gave the size to every step and the four honours to levels 5 to 20, because top heroes end at level 17 to 21 in the longest games and the campaign caps level 21, so a fifth step at 25 would never be seen.
- **Epithets** (`scripts/core/epithets.gd`, `data/epithets.json`): six deeds, each named in each faction's voice (invented, in the setting's manner): slay a monster lord, win a battle outnumbered two to one, win a battle in which the enemy's hero falls, take three strongholds, purge five lairs, win ten battles. "Outnumbered" compares what the two sides' stacks would cost to raise, each hero counting 150 Requisition a level. `GameState.finish_battle` and a walk into an empty stronghold count the deeds on the winning hero (`hero["deeds"]`, `hero["epithets"]`, optional keys read with `.get()`, so `SAVE_VERSION` stays 8; the campaign carries them from chapter to chapter with the hero's level).
- **The herald.** As the muster shot stops on a hero, the herald calls its name and its epithets (or its level and title while it has none) in the bottom bar, which is empty while the battle opens, with a horn. (Called under the field, the words covered the bottom stacks, and called as the camera passed, the hero was already under the top bar: play-test H1.) The battle's opening shows "Led by Canoness Aurelia, Bane of the Beast"; the battle report says "The heralds now name ... " for each epithet earned in it; the hero screen and the hero's tooltip list them; `WarRecord.report` gives each hero's epithets for the war's end (the triumph thread, decision 0037, reads them there).

## Tried and left

- 40 pictures for the largest host, smaller still: in a 1500-pixel window the figures were about 40 pixels tall and the host read as a dark mass. 36 a little larger read as ranks.
- Every figure of a host drawn like the leader (outline and bent strip): 18.8 ms a frame for 600 (above). The ranks as sheared rectangles keep most of the motion for about a fifth of that.

## Not done

- Volleys still fly from the stack's centre, not from figures across the ranks.
- No setting to turn the muster shot off; the great-powers thread adds a "short scenes" setting (decision 0036) that could skip it as well.

# 0012: Battles you play yourself

Date: 2026-12-03

## Decision
- **Battles are played on a hex battlefield, in the manner of Heroes 4.** Every stack and the hero stand on a 13 × 9 field and act in speed order. On its turn a unit moves, strikes hand to hand, shoots, uses the hero's power, waits (acts last this round) or defends (more defence until its next turn). Rules: `scripts/core/tactical_battle.gd`. Screen: `scripts/ui/tactical_scene.gd`. Numbers: `data/tactics.json`.
- **Quick battle stays.** "Attack!" plays the battle; "Quick battle" resolves it at once with `AutoResolver` and shows the old animated summary. `AutoResolver` still feeds the threat words, the forecasts and the computer's own planning.
- **Automate.** A player can hand their side to the battle AI at any moment (A) and take it back. Once nobody gives orders, "Finish now" ends the battle at once.
- **Same combat math as the quick battle.** `TacticalBattle` builds its combatants with `AutoResolver._build_side` and rolls damage with `AutoResolver._roll_damage`, so hero stats, skills, sub-faction bonuses and powers count the same in both. The battlefield only adds position:
  - a unit moves as many hexes as its speed; jump troops (Seraphim, Stormboyz, Raptors) leap over troops and wreckage;
  - a shooter with an enemy next to it cannot shoot, and fights hand to hand at 75%;
  - shots beyond 4 hexes do half damage;
  - a blow struck after a run of 3 or more hexes is a charge: +25%;
  - the target strikes back once a round, at the same moment, as before; a shot only draws return fire from a shooter free to shoot;
  - a psyker hero's warp blast strikes any enemy on the field and draws no blow in return. It is free once a round and leaves the hero its turn, as in the quick battle, where the blast comes before the blows and the hero still casts a power or strikes;
  - Acts of Faith heals at the end of each round, exactly as in a quick battle;
  - mirrored wreckage in the middle of the field; a siege puts a broken wall with breaches in front of the garrison.
- **Hero powers are cast by hand** (decision 0008; Saša, 2026-12-03: "picking each round first"). On the hero's turn the Powers button (C) lists every battle power with its price in the hero's points; one that cannot be cast is greyed out and says why. A power aimed at one unit then waits for a click on a friend or a foe, with a forecast; any other is cast at once. Casting is the hero's turn. The rules of each power are the spell rules' own (`Powers.can_cast`, `targets`, `apply`), so a power does the same on the battlefield as in a quick battle. What the battlefield adds:
  - a blessing of speed lets troops move further at once, and earlier from the next round;
  - a stack raised from the dead stands up where it fell, or on the nearest free hex, and acts from the next round;
  - a power switched off on the hero screen is held back from the officers (Automate, "Let the officers fight", Finish now), not from the player, who still finds it on the list.
- **Battle AI** (`scripts/core/battle_ai.gd`) commands neutral guards, computer players and automated sides. It reads the battle through the same calls as the screen and does not cheat. It scores every attack on offer as harm done minus harm taken, holds its line when its guns outweigh the enemy's, and keeps a wounded hero out of bad duels. A psyker unleashes the free warp blast first. For powers that cost points the AI asks the spell rules (`Powers.auto_pick`), the same judge the quick battle uses, which weighs a power against the hero's best blow, or against nothing when the hero has no good blow to give. A psyker hero fights from where it stands and does not walk into the enemy. Two rules were added after the campaign's guard report (see "The hero and the line" below): a hero whose troops can win without it stays out of harm, and a side holds its line only while its guns have a shot worth taking.
- **Who commands.** A person attacking chooses Attack! or Quick battle. A person who is attacked on someone else's turn is asked to take command or leave it to the officers (or accept a quick battle when the computer attacks). With two people in a played battle the mouse passes between them, as in hotseat Heroes.
- **A played battle returns the same result shape** (`docs/battle-interface.md`), marked `"tactical": true`, with its own events (`deploy`, `move`, `wait`, `defend` added). The defender's "Watch the battle" replays it on the battlefield.
- **Skirmish** now opens the battlefield: each side is commanded by a player or the computer.

## Why
- Saša, 2026-12-03: "fights i want to be playable like heroes 4 (option to automate could be added)". This replaces the earlier plan of auto-resolve only.
- Reusing the quick battle's math keeps one set of unit and hero numbers, one balance, and one result contract for the map game.

## How the numbers were picked
`tools/tactical_report.gd` plays every hero class against the other seven in the three Skirmish stages with the battle AI on both sides, and puts the quick battle beside it (`docs/tactical-report.md`). Seven rule sets were compared, 14 fights per pair each:
- With every trait first tried (Long range, Close quarters) Space Marines won 67-81% and Orks 18-30%. Those traits were pure upsides for shooters, so no unit has them now; the rules still understand them.
- Full-damage range 4 instead of 6, the charge bonus and shooters at 75% hand to hand brought the faction averages over the three stages to 46-56% (30 fights per pair, `docs/tactical-report.md`; regenerate with `-- n=30` to compare like with like).
- Weakening the warp blast to 70% did not narrow the spread, so it stays at 100%.

With hero powers in (2026-12-03, 20 fights per pair, `docs/tactical-report.md`):
- At first the warp blast used up the hero's turn, as it did before powers. A psyker then had to choose between the free blast and every power it pays for, and most of its powers lost that contest: Librarian, Weirdboy and Sorcerer won 14-44% in the three stages, while classes without a blast gained their powers for nothing. The quick battle never asks for that choice: its warp blast comes before the blows and the hero still casts or strikes. The battlefield now does the same (free once a round, the hero keeps its turn), and the three psykers win 27-72%.
- The spell rules weigh a power against the hero's own blow. On the battlefield a hero often has no good blow to give (nobody within reach, a psyker standing back, a hero kept out of harm), and then held its points for nothing. The battle AI now tells the spell rules so (`own_blow` false in `Powers.auto_pick`), and such a hero casts any power worth its points. On the same numbers the largest gap between two classes fell from 76 to 61 points at Border clash and from 74 to 62 at Warzone (38 and 39 at Apocalypse).
- Faction averages are now Border clash 65 / 47 / 58 / 35, Warzone 60 / 54 / 30 / 57, Apocalypse 39 / 51 / 55 / 53 (Sororitas / Space Marines / Orks / Chaos), with the class numbers of decision 0014.

## The hero and the line
The campaign's guard report (`docs/campaign/guard-report.md`, with the campaign) showed level 1 heroes falling in battles their army wins; the survivors of a fallen attacker scatter, so the whole army is lost. Played by the battle AI, the chapter 1 Ash Choir Band (50 pilgrims, 24 wardens) against a level 1 hero with the first week's recruits cost the hero in 0 / 28 / 18 / 0% of the battles (Sororitas / Space Marines / Orks / Chaos), every one of them won. Two causes, two rules:
- **A hero whose troops can win without it stays out of harm.** While its troops alone weigh as much as the whole enemy (`HERO_GUARD`), the hero declines a blow whose return costs more than a fifth of its health (`HERO_BLOW`) and does not step to where the enemy could take half of it in a round (`HERO_SAFE`). In an even or losing fight it is needed, and fights as before. This took the Captain from 28% to 0%. Holding the hero back whenever any troops stand was tried and thrown out: it halved the wins in hard fights (Space Marines against the Great Congregation 97% to 52%) and pushed the class spread at Border clash from 70 to 85 points.
- **A side holds its line only while its guns have a shot worth taking.** The Ork hero fell because his side "held its line" on the weight of its Gretchin, whose every shot lost more to the return fire than it did: nobody moved for twenty rounds and more while the enemy shot. Now such a side closes in. This took the Warboss from 18% to 0%. A first version (hold only while the enemy has troops who must come to you) also sent the hand-to-hand troops of a side that truly out-shoots its enemy into the open, and cost the Sororitas 16 points at Apocalypse; it was thrown out.
- With both rules the same row reads 0 / 0 / 0 / 0 and the class table moves by at most 6 points. In the first two chapters a hero still falls in a battle won only where the army barely survives: the bare escort against that band (Space Marines win 43%, Chaos 48%, the hero is lost every time) and the Captain with one week's recruits against the Great Congregation (won 97%, 83% of the army lost, the hero falls in 30%).
- The quick battle has the same weakness for its own reasons (the hero strikes a random stack each round and takes the return blow). That fix belongs to `AutoResolver` (decision 0008's thread).

## Known gaps
- Played battles between two battle AIs are less even than quick battles. In the report single hero classes range from 18% (Chaos Lord, Border clash) to 83% (Canoness, Warzone); before powers it was 14% to 84%. The Canoness (76% and 83% in the first two stages) and the Warboss (79% at Border clash) stand out. A likely reason, not yet tested: their first power blesses one unit after another for the whole battle, and a played battle lasts about 11 rounds, while the spell rules price a lasting effect as if it mattered for 2.5 (`Powers.HORIZON`). A person at the controls matters more than these tilts, but the numbers want another pass once Saša has played.
- The battle AI's use of powers is simple: it trusts the spell rules' estimate, which knows nothing of position (a blessing on a unit that never reaches the enemy is wasted).
- No retreat or surrender from the battlefield yet; Withdraw is still decided before the battle.
- When the attacker picks Quick battle, a human defender is not asked.

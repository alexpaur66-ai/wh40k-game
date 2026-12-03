# 0012: Battles you play yourself

Date: 2026-12-03

## Decision
- **Battles are played on a hex battlefield, in the manner of Heroes 4.** Every stack and the hero stand on a 13 × 9 field and act in speed order. On its turn a unit moves, strikes hand to hand, shoots, uses the hero's power, waits (acts last this round) or defends (more defence until its next turn). Rules: `scripts/core/tactical_battle.gd`. Screen: `scripts/ui/tactical_scene.gd`. Numbers: `data/tactics.json`.
- **Quick battle stays.** "Attack!" plays the battle; "Quick battle" resolves it at once with `AutoResolver` and shows the old animated summary. `AutoResolver` still feeds the threat words, the forecasts and the computer's own planning.
- **Automate.** A player can hand their side to the battle AI at any moment (A) and take it back. Once nobody gives orders, "Finish now" ends the battle at once.
- **Same combat math as the quick battle.** `TacticalBattle` builds its combatants with `AutoResolver._build_side` and rolls damage with `AutoResolver._roll_damage`, so hero stats, skills, sub-faction bonuses and (later) powers count the same in both. The battlefield only adds position:
  - a unit moves as many hexes as its speed; jump troops (Seraphim, Stormboyz, Raptors) leap over troops and wreckage;
  - a shooter with an enemy next to it cannot shoot, and fights hand to hand at 75%;
  - shots beyond 4 hexes do half damage;
  - a blow struck after a run of 3 or more hexes is a charge: +25%;
  - the target strikes back once a round, at the same moment, as before; a shot only draws return fire from a shooter free to shoot;
  - a psyker hero's warp blast is their free ranged attack: any enemy on the field, no blow in return;
  - Acts of Faith heals at the end of each round, exactly as in a quick battle;
  - mirrored wreckage in the middle of the field; a siege puts a broken wall with breaches in front of the garrison.
- **Battle AI** (`scripts/core/battle_ai.gd`) commands neutral guards, computer players and automated sides. It reads the battle through the same calls as the screen and does not cheat. It scores every attack on offer as harm done minus harm taken, holds its line when its guns outweigh the enemy's, and keeps a wounded hero out of bad duels.
- **Who commands.** A person attacking chooses Attack! or Quick battle. A person who is attacked on someone else's turn is asked to take command or leave it to the officers (or accept a quick battle when the computer attacks). With two people in a played battle the mouse passes between them, as in hotseat Heroes.
- **A played battle returns the same result shape** (`docs/battle-interface.md`), marked `"tactical": true`, with its own events (`deploy`, `move`, `wait`, `defend` added). The defender's "Watch the battle" replays it on the battlefield.
- **Skirmish** now opens the battlefield: each side is commanded by a player or the computer.

## Why
- Saša, 2026-12-03: "fights i want to be playable like heroes 4 (option to automate could be added)". This replaces the earlier plan of auto-resolve only.
- Reusing the quick battle's math keeps one set of unit and hero numbers, one balance, and one result contract for the map game.

## How the numbers were picked
`tools/tactical_report.gd` plays every hero class against the other seven in the three Skirmish stages with the battle AI on both sides, and puts the quick battle beside it (`docs/tactical-report.md`). Seven rule sets were compared, 14 fights per pair each:
- With every trait first tried (Long range, Close quarters) Space Marines won 67-81% and Orks 18-30%. Those traits were pure upsides for shooters, so no unit has them now; the rules still understand them.
- Full-damage range 4 instead of 6, the charge bonus and shooters at 75% hand to hand brought the faction averages over the three stages to 45-56% (30 fights per pair, `docs/tactical-report.md`).
- Weakening the warp blast to 70% did not narrow the spread, so it stays at 100%.

## Known gaps
- Played battles between two battle AIs are less even than quick battles. In the report single hero classes range from 10% (Chaos Lord, Border clash) to 84% (Sorcerer, Apocalypse), and Chaos wins 75% at Apocalypse. A person at the controls matters more than these tilts, but the numbers want another pass once Saša has played.
- Hero powers beyond the warp blast arrive with the spell rules (`scripts/core/powers.gd`, decision 0008): the Power button, the battle AI and the `power` event are ready for them.
- No retreat or surrender from the battlefield yet; Withdraw is still decided before the battle.
- When the attacker picks Quick battle, a human defender is not asked.

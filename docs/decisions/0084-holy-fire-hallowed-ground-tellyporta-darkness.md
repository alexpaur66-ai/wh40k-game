# 0084: More powers that work the ground: holy fire, hallowed ground, the Tellyporta and darkness

Date: 2026-12-22. Played battles only: the quick battle has no ground, and nothing in it changes.

## Why

Decision 0082 gave five powers something to do to the battlefield itself, and all five belonged to the Librarian, the Captain, the Weirdboy and the Sorcerer. The Canoness, the Hospitaller, the Warboss and the Chaos Lord had none: its "Still wrong" said so. This piece gives each of them one, and with them three more things a power can leave on the ground.

## What changes

Three more kinds of `"ground"` in a power's `"effect"` in `data/powers.json`, and one more key of a gate; `_effects` there describes them. 173 powers, two of them new.

- **`"ground": {"kind": "fire", "rounds"}`: Purge the Unclean (Canoness, Acts of Faith, level 2).** It burns the enemy it falls on and those beside it as before, and the hexes under them burn on for 2 rounds: an enemy of the caster that ends its move on one catches the power's own burn, for as many rounds as the power gives (`TacticalBattle.fire_for`, `_step_on_ground`; the event `ground` with `"what": "takes"`, `"kind": "fire"`). Her own troops cross it unharmed. `hazard_at` counts it, so the battle AI walks around burning ground as it walks around cursed earth.
- **`"ground": {"kind": "hallowed", "radius", "rounds", "pct"}`: Divine Ministration (Hospitaller, Hymns and Rites, level 1).** It heals and cleanses one stack as before, and that stack's hex and the six around it stay hallowed for 2 rounds: when each round ends, every unit of her side standing there is cleansed of curses, burns and stuns and healed for 50% of what the hymn heals, never past what it has lost (`hallowed_for`, `hallow_amount`, `_ground_round_end`; the event's `"what": "mends"`). It mends after the army's Acts of Faith and before the burns bite, so a burn laid on hallowed ground is lifted before it costs anything.
- **`"gate": {"keep", "big"}`: the Tellyporta (Warboss, Da Boss's Orders, level 3, new).** A gate like Da Jump, at least 3 hexes from every enemy, and with `"big"` it takes vehicles and monsters: the Warboss's Deff Dreads and Killa Kans, which no other gate carries (`gate_cells`). The Warboss himself stays where he is. It is a battle power only.
- **`"ground": {"kind": "dark", "radius", "rounds", "within"}`: Dark Obscuration (Chaos Lord, Dark Pacts and Prayers, level 2, new).** Darkness lies on the hex of one of his units and the six around it for 2 rounds. Troops standing in it are shot at, answered and struck by a free warp blast only from 2 hexes or nearer; they fire out of it as ever, and so what they fire at from afar does not answer (`dark_at`, `_dark`; `TacticalBattle.blocker`, which decides every line of sight, names the darkened hex as it names a hex of smoke). Weapons that fire indirectly still fall into it, as they fall behind a ruin. It hides whoever stands in it, friend or foe.

**The quick battle** has no hexes. The Tellyporta and Dark Obscuration work the field alone (`Powers.field_only`), find no target there and are never cast; Purge the Unclean and Divine Ministration do there exactly what they did. The quick column of the tactical report is unchanged, and so the skirmish report was not run again.

**The battle AI.** The Tellyporta goes through the gate's weighing of decision 0082 (`BattleAI._field_power`: blades or machines that cannot land a blow on foot this turn, set down where their next blow is worth a tenth of the enemy's strength). Darkness is laid at most once a battle (`DARK_CASTS`), over a stack of guns that is not the hero, where it spares the side `DARK_WORTH`, three tenths, of that stack's strength in fire from the enemy's guns and psykers still to act this round (`_dark_worth`: each enemy's best shot before and after, so a gun that simply aims at another stack spares nothing), and only when that is worth more than the Chaos Lord's own blow. The AI walks around burning ground. It does not seek hallowed ground.

**The screen.** Burning ground is drawn as flames on red hexes, hallowed ground as a gold glow with rising motes, darkness as a pool of night with a violet rim; each is outlined and says how many rounds it stays (`TacticalScene._zone_color`, `ZONE_NAMES`, `_paint_zones`, `_anim_ground`). Aiming Divine Ministration or Dark Obscuration lights the seven hexes; the plate says "The ground burns on for 2 rounds", "The ground stays hallowed for 2 rounds" and what the darkness does. An enemy in the darkness hovered from afar reads "Out of sight: Darkness hides it from here. Only from 2 hexes or nearer", with the red dashed line that stops at it. A move that would end on burning ground says "Burning ground" and what the fire costs. Cards say "In darkness" and "Hallowed ground"; "Catches fire!" and "Hallowed ground" rise over the stacks. The Tellyporta is aimed as the gates are: the stack, then a hex with a blue mark. `Spellbook.kind_name` calls the darkness Darkness.

**The codex** page "Powers that work the ground" has four more paragraphs with the data's numbers. **The showcase** `holy_ground` in What's new has a variant for each of the four heroes.

## Sources

The names are the tabletop's; what each does on this game's hexes is the game's own reading, as for every power since decision 0008. Pages read through a tool that sums up a page and marks what it quotes; the lines in quotation marks are the ones the tool gave as quoted, the rest is its summary.

- **Tellyporta** (`"source": "O8"`): Frontline Gaming's review of the Ork codex's stratagems, 2018-11-20 (https://frontlinegaming.org/2018/11/20/ork-codex-review-stratagems/, read 2026-12-22; the page does not name the edition, and its rules are the 8th edition's). "Tellyporta (2CP)". "Use during deployment." "Set up an Ork unit with a power rating of 20 or less in reserve." "At the end of your movement phase, you can set up the unit anywhere on the battlefield at least 9″ from an enemy unit." On the tabletop the unit waits off the field and arrives later. A Tellyporta that lifts a mob or a machine off the field in the middle of a battle and sets it down at once is the game's own reading; that it takes machines where Da Jump does not follows the stratagem, which takes any Ork unit.
- **Dark Obscuration** (`"source": "CSM10"`): a Bolter and Chainsword forum thread (https://bolterandchainsword.com/topic/379990-becoming-untargetable-after-being-selected-as-a-target, read 2026-12-22), in the tool's summary and with no line given as quoted: a stratagem of the 10th edition's Chaos Space Marines Index, used in the opponent's Shooting phase just after an enemy unit has selected its targets; until the end of the phase the unit has Stealth, and a Nurgle unit can only be selected as the target of a ranged attack by a model within 12". The game takes the second half for every warband: darkness on seven hexes for two rounds, with a line of sight of 2 hexes into it, is the game's own reading, and so is a Chaos Lord who lays it on his own turn for his own points. The Index itself was not read and the page gave no line as quoted, so the power's `"lore"` is `unverified`.
- **Purge the Unclean** and **Divine Ministration** have been in the game since decisions 0008 and 0046 (`"source": "L"`). Fire that stays on the ground and ground that stays hallowed are the game's own readings.
- A name for the Chaos Lord's power was first sought as "Benediction of Darkness"; no page read had it, so it was dropped.

## What was measured

Read the margins as decision 0061 says: two battle AIs play the same armies nearly the same way every time.

The tactical report, played win % of each class at Border clash / Warzone / Apocalypse, with its margin in brackets (before: main after decision 0082; the interface of decision 0083 changes no rule):

| class | before | after |
|---|---|---|
| Canoness | 59 (-10) / 64 (-7) / 51 (-7) | 59 (-10) / 64 (-8) / 51 (-8) |
| Hospitaller | 49 (+11) / 36 (+1) / 52 (+13) | 49 (+11) / 36 (+1) / 54 (+15) |
| Captain | 58 (+7) / 55 (-3) / 36 (-8) | 58 (+7) / 57 (-3) / 36 (-8) |
| Librarian | 36 (-4) / 32 (-1) / 54 (+10) | 36 (-4) / 33 (-1) / 56 (+10) |
| Warboss | 47 (-7) / 51 (-4) / 39 (-1) | 47 (-7) / 51 (-4) / 41 (+0) |
| Weirdboy | 55 (+2) / 54 (+7) / 51 (+8) | 55 (+2) / 54 (+7) / 52 (+9) |
| Chaos Lord | 46 (-8) / 42 (-7) / 56 (-10) | 46 (-8) / 44 (-6) / 56 (-9) |
| Sorcerer | 53 (+8) / 50 (+7) / 57 (-1) | 51 (+7) / 52 (+7) / 52 (-3) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 54 (+1) / 50 (-3) / 52 (+3) | 54 (+1) / 50 (-4) / 53 (+4) |
| Space Marines | 47 (+2) / 44 (-2) / 45 (+1) | 47 (+2) / 45 (-2) / 46 (+1) |
| Orks | 51 (-3) / 53 (+2) / 45 (+4) | 51 (-3) / 53 (+2) / 47 (+5) |
| Chaos Space Marines | 50 (+0) / 46 (+0) / 57 (-6) | 49 (-1) / 48 (+1) / 54 (-6) |

Pairings won or lost outright, of 56 at each stage: 2 / 2 / 1 before, 2 / 2 / 1 after. The quick battle's column is the same number for number.

Every class stays where it was against the band of 35 to 65%: the Librarian at Warzone was under it before (32) and is under it now (33); nobody else is outside it.

**How often the computer casts them** (`tools/dev/pairings.gd -- count=...`, each hero's own 140 fights at a stage):

| power | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| Purge the Unclean (Canoness) | 0 | 0 | 0 |
| Divine Ministration (Hospitaller) | 71 | 38 | 89 |
| Tellyporta (Warboss) | 0 | 0 | 4 |
| Dark Obscuration (Chaos Lord) | 0 | 39 | 97 |

The counts of a row include the few casts of the same power by an enemy hero in those fights.

The report's Canoness never learns Purge the Unclean and its Warboss knows the Tellyporta only at Apocalypse, so the first is not in these numbers at all and the second barely. The spell rules choose Divine Ministration as they did: only the ground it leaves is new.

**What moved, and why.**

From `tools/dev/pairings.gd`, a class's own 140 fights at a stage (wins of 20 against one class):

- The Sorcerer at Apocalypse, 57 to 52: the Chaos Lord's darkness over his Cultists in the round of the first volley, against an army that is the twin of his own (15 of 20 against the Chaos Lord became 8; in the Chaos Lord's own row 4 of 20 against the Sorcerer became 9).
- The Sorcerer at Border clash, 53 to 51: hallowed ground under the Hospitaller's line (9 of 20 against her became 6).
- The Chaos Lord's own rows: 46 / 42 / 56 before, 46 / 44 / 56 after.
- The Hospitaller at Apocalypse, 52 to 54, the Librarian there, 54 to 56, the Warboss there, 39 to 41, and at Warzone the Captain, 55 to 57, and the Sorcerer, 50 to 52: one to three fights each against the Chaos Lord, whose turn the darkness took.
- Nobody else moves by more than a point.

**The darkness was measured four ways** (`tools/dev/pairings.gd`, the Chaos Lord's own 140 fights at Warzone / Apocalypse; main is 42 / 56):

| how the computer's Chaos Lord lays it | Warzone | Apocalypse | casts in those fights |
|---|---|---|---|
| over any stack worth a tenth of its strength, as often as it pays | 52 | 47 | 184 / not counted |
| once a battle, over guns, a tenth | 44 | 56 | 87 / 128 |
| once a battle, over guns, only when the spell rules offer no other power | 43 | 51 | 15 / 18 |
| once a battle, over guns, three tenths (as built) | 44 | 56 | 39 / 97 |

- Laid as often as it paid, it took the Chaos Lord's turn in round after round: the turn in which he blesses his whole army with The Long War, or strikes.
- Laid only after his other powers, it was cast late, in place of his blow, and cost him five points at Apocalypse.
- Once a battle and over guns it is an even trade in his own fights. In the other heroes' fights against him it cost him at Apocalypse while the bar was a tenth (the Librarian won 15 of 20 against him where main has 9, the Warboss 14 where main has 7); with the bar at three tenths the same rows are 11 and 9, and what the darkness wins him against the Sorcerer's twin army stays (the Sorcerer's 15 of 20 against him became 8).

**A darkness that costs no turn** was built and taken out again. On the tabletop Dark Obscuration is a stratagem, played in the enemy's phase; so the power was given a key that left the Chaos Lord his turn, once a round. The Chaos Lord's own 140 fights, Warzone / Apocalypse:

| darkness that costs no turn | Warzone | Apocalypse |
|---|---|---|
| seven hexes, two rounds | 51 | 69 |
| one hex, two rounds | 50 | 71 |
| seven hexes, one round | 51 | 69 |
| one hex, one round | 51 | 67 |

Even one hex for one round put him over the band at Apocalypse. The logs say why: the armies of that stage open with volleys of two hundred Cultists, and a stack that cannot be shot at in the round of the first volley, and is not answered when it fires, decides the exchange. For the price of his turn that is a fair trade, measured above; for nothing it is not. So Dark Obscuration takes the hero's turn like every other power, the Captain's Smokescreen among them.

## Tests

`tests/tactical_tests.gd`: `test_holy_fire_stays` (the burning hexes, what an enemy has to fear there, the fire taking hold of troops that walk onto it, the Canoness's own unharmed, the ground cold again after its rounds), `test_hallowed_ground` (the seven hexes, the mending when a round ends with its cleansing, troops off the ground left as they were, the ground plain again), `test_tellyporta` (the hexes it offers machines, Da Jump refusing the same machines, the AI's Warboss who sends his Deff Dreads through, nothing to work on in a quick battle), `test_dark_obscuration` (the seven hexes, sight into it from afar and from near, the Havocs firing out unanswered, the forecast, the refused shot, indirect fire, the AI's Chaos Lord who lays it over Havocs under guns still to act and keeps his points when they have fired, the darkness lifting). `tests/ui_hallowed.gd`, run by `tests/ui_tactical.gd` (alone: `-- only=hallowed`), casts all four on the battlefield screen. `tests/showcase_tests.gd` `_holy_ground` checks the showcase's numbers against the data, that each hero has the power and something to use it on, and that the hero wins. `tests/ui_explain.gd` checks the codex page's four new paragraphs.

## Still wrong

- The computer's Canoness in the reports never learns Purge the Unclean, and its Warboss learns the Tellyporta only at level 12: their rows say little about either. A person's Canoness and Warboss will use them far more.
- The battle AI does not keep its wounded on hallowed ground or walk them onto it, and its enemies do not know that a stack on hallowed ground will be mended.
- The darkness hides whoever stands in it. Enemy blades that charge the Chaos Lord's guns stand in his darkness too, and his other guns do not see them from afar. A darkness that hides only its own side needs lines of sight that know who is looking, which `blocker` does not.
- The Chaos Lord's rows in other heroes' fights still lose a little to the computer's darkness at Apocalypse. A hero's turn and a power that works the ground are weighed on different scales: the spell rules cannot weigh a hex, and `_field_power` cannot weigh a blessing.
- Burning ground, hallowed ground and darkness are drawn in code; none has a painted effect. The two new powers' icons are engraved badges.
- Summoned troops wait for painted daemons, as Saša chose for the spells thread. Kunnin' Fog, Miasma of Pestilence and Shrouding are still blessings and curses on units.

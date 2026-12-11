# 0033: A Hard computer that plays better instead of earning more

Date: 2026-12-11

Saša's answers to the project review's computer ideas (C1, C2 and C4: "yes to all").

## Decision
- **The computer uses relics, the Relic Vault and the map powers** (C2). `relics` in `data/ai.json`: Easy 0 (wears what falls into a free slot, as before), Normal 1 (wears the best it carries, slot by slot), Hard 2 (also sells what it does not wear and buys better pieces in the vault while `vault_keep` Requisition and the price of the next building stay in the coffers). `map_powers` (Hard): before a march it casts a march power when the goal lies just beyond today's march, and a teleport when that shortens the way by `teleport_min_gain`; the hero that leads the army keeps `pp_keep` of its points for battle. Each of these calls the GameState method a person's click calls.
- **Hard earns what a person earns** (C1). Its income bonus is gone. A fourth level, **Merciless**, plays like Hard and keeps the 125% income. A level can now say `"like": "<level>"` and list only what it changes.
- **The computer speaks** (C4). When it takes a person's site, beats a person in battle or sets out for a person's stronghold (once a week for each stronghold), the person reads a line in the faction's voice with the news at their next turn, and with one person in the game the banner of the computer's turn shows it at once. Lines are in `data/ai.json` (`taunts`); they change nothing in play, and nothing is said between two computers. The line about the march is a warning the person would not otherwise get: that is meant.

## Measured
`tools/ai_duel.gd` (new) plays one level against another: every faction pairing, each with the same dice twice, once with each level in each seat. 128 games a row unless noted; nobody earns more unless noted.

| | Wins |
|---|---|
| Hard as it was, with its 125% income, against Normal (64 games) | 44 to 20 |
| Hard as it was, without the income bonus, against Normal (64 games) | 35 to 29 |
| Hard now against Normal | 89 to 39 |
| Merciless against Normal | 95 to 33 |
| Merciless against Hard | 70 to 58 |
| Normal against Easy (64 games) | 60 to 3, 1 undecided |

So relics, the vault and map powers are worth about what the quarter more income was worth, and Hard beats Normal in 7 games of 10 on a person's income. Normal wears the best relics it finds as well, so that part of the gain is not in the difference between the two.

## Tried and taken out again
Each of these was built, measured against Normal over 64 or 128 games and removed, because it won no more games or lost some. They are listed so that nobody builds them again without a new idea:

- **Remembering the enemy** (where each enemy hero was last seen and with what army, who held each stronghold, which heroes fell) and using it to judge danger and to decide a march without a look: 79 and 82 of 128 against 89 without it.
- **A scout**: a lesser hero that searches for the enemy's stronghold and looks at it every other day, so that the army marches on what was seen: 42 of 64 against 44 to 46 without.
- **A home watch**: the army sleeps in its stronghold, or within a day of it, while an enemy it knows of could take it. 28 to 41 of 64 depending on how strict. A fight ends a hero's march for the day, so an army that fights sleeps where it fought; an army that may not fight falls behind in levels (2.9 against 3.8 by day 21) and loses the siege it waited for. And a fallen hero returns only in an empty stronghold, which an army that sleeps there never leaves empty.
- **Closing on a stronghold unseen** (stopping for the night outside its sight, storming in the morning): no difference.
- **Settings**: fewer losses accepted in lair fights, a later first march, a smaller vault reserve, two heroes instead of three, the vault and power halls earlier in the build order, taking every tier into the field: all within 42 to 46 of 64.

What the measurements say about this map: both sides' armies are capped by weekly growth, not by money (Normal sits on 9,000 Requisition on day 14 and 18,000 on day 21), so whatever turns spare money into strength wins games, and relics are the one thing that does. The other thing that decides a game is who is away from home when the other arrives; no rule tried here judged that better than the plain rules the computer already had.

## Still open
- Whether Hard's new strength and the lines suit a person's game is for Saša's play.
- The story objectives of the campaign (C3) wait for Saša's play as before.
- A larger map with two strongholds a side (the review's G1) would change what a home watch and a scout are worth; measure them again there before building them.

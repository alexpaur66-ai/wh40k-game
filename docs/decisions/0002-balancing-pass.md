# 0002: First balancing pass

Date: 2026-10-31

## Decision
- **Battle math follows Heroes 4** as its community documents it (research notes, `heroes4/towns-map-spells-combat.md` §7): damage = base × stack × attack/defence, clamped to 0.25–4, with simultaneous strike-back once per round. Shooters only draw return fire from other shooters, so ranged units matter.
- **Unit prices are tuned by simulation.** `tools/tune_costs.gd` finds, tier by tier, the budget at which each faction ties the Space Marines, then one price multiplier per faction for mixed armies. `tools/balance_report.gd` writes `docs/balance-report.md`.
- **Fairness target:** with equal budgets and no heroes, every faction pair needs 90–110% of the other's budget to win half the fights, in early, mid and late game. One cell is at 112% (Chaos vs Orks, early game). `tests/run_tests.gd` fails if mid-game pairs drift outside 85–118%.
- **Experience table:** Heroes 4's confirmed points (level 4 = 3,200, level 5 = 4,600) and the Heroes 3 table it appears to reuse, then +20% per level. Heroes level much faster than before (level 10 at 14,700 XP instead of 45,000).
- **Seraphim** became shooters (bolt pistols) with slightly better stats, because no price made the melee version fair.
- **Orks pay in Teef**, which is canon Ork money.

## Why
- Saša wants heroes to be the stars, so unit balance should be fair underneath them. Fair units make hero skill and choices decide games, not faction picks.
- Equal-budget fights are very sensitive: a 5–10% edge in value wins most fights (armies snowball). So the report measures how much budget each side needs to tie, which is stable, rather than win rates at exactly equal budgets, which swing.

## Not changed yet (wait for play-testing)
- Hero power. Warrior heroes at level 20 beat about 30,000–45,000 Requisition of Genestealers alone (report §3). That matches "a master hero wins fights almost alone", but play-testing should confirm it feels right.
- Economy pacing (income, building costs, weekly growth).
- Morale and luck from Heroes 4 (we have no morale system yet).

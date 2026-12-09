# 0009: Relics that heroes carry

Date: 2026-12-03

## Decision
Heroes wear **relics** (the game's artifacts) in five slots: weapon, armour, standard and two wargear. Spares travel in a pack with no limit. A relic's effects use the same keys as skills, titles, boons and sub-factions (`HeroStats.EFFECT_KEYS`), so one worn relic changes the hero, its army, its powers or its income through the rules that were already there. The data is `data/artifacts.json` (48 relics); the rules are in `GameState` (`give_artifact`, `equip_artifact`, `unequip_artifact`, `buy_artifact`, `sell_artifact`).

- **Rarity.** 14 common (worth 1,500 to 3,000 Requisition), 27 rare (4,500 to 6,000) and 7 legendary (10,500 to 12,000): Shokk Attack Gun, Daemon Weapon, Armour Indomitus, Standard of the Emperor Ascendant, Shield Eternal, Brazier of Holy Fire, Resurrection Orb.
- **Who can use what.** Most relics belong to one or two factions; three suit anyone. A few need a psyker. A relic a hero cannot use goes to the pack, to be sold or handed over. A hero never benefits from two of the same relic, and a Chaos Spawn wears nothing (what it wore drops into its pack).
- **Where relics come from.**
  - *Lost wargear* on the map: the first hero to reach it takes it. The Ember Reach has a common piece a short walk from each stronghold and a rare one in the contested middle.
  - *Lairs*: the Plague Pit holds a common relic, the Genestealer Lair a common or rare one, the Necron Tomb a rare or legendary one. The hero who clears the lair takes it; if that hero fell in the fight, the relic waits in the purged lair.
  - *Beaten heroes*: the victor takes the fallen hero's most valuable relic as a trophy.
  - *The Relic Vault*, a stronghold building (Da Loot Pile for Orks, Trophy Vault for Chaos): three relics each week that the stronghold's faction can use, sold at their worth to a hero standing in the stronghold. It buys spares for half their worth.
- **Finding one.** A found relic is put on at once when the hero can use it and the slot is free; otherwise it goes to the pack. A relic that waits at a place or with a guard is drawn, when it is taken, from those the finder can wear: its faction's, and a relic for psykers only if the finder is a psyker. (Until 2026-12-09 it was drawn from everything the finder's faction can use; see decision 0013, "Relics with the guards".) A Relic Vault stocks what its faction can use, whoever comes to buy.

New effect keys came with this pass and are open to skills, titles and sub-factions too, among them `hero_ward_pct` (the hero takes less damage), `raise_pct` (after a won battle, that share of the losses returns to the ranks), `power_points` and `power_pct` (a bigger pool, stronger powers) and `loot_pct` (more spoils).

## Names and where they come from
As with powers (decision 0008), **what each relic does here is our own design**; only the names are taken from the setting. Each relic has a `lore` field.

- **canon (45):** found in the project's sourced research notes (`/mnt/project-files/research/wh40k/`), or checked on the web on 2026-12-03: Artificer Armour, Psychic Hood, Storm Shield, Iron Halo and Jump Pack on the [Lexicanum list of Space Marine equipment](https://wh40k.lexicanum.com/wiki/Space_Marine_Equipment_(List)); Kustom Force Field as a [Wahapedia datasheet](https://wahapedia.ru/wh40k10ed/factions/orks/Big-Mek-With-Kustom-Force-Field); Attack Squig from the name of the "Ork Warboss with Attack Squig" kit; Resurrection Orb as a [Lexicanum page](https://wh40k.lexicanum.com/wiki/Resurrection_Orb).
- **unverified (2):** Force Staff and Boss Pole. Both are believed to be established wargear, but neither was confirmed in this pass.
- **invented (1):** Noctilith Shard. Noctilith (blackstone) is an established material that deadens the warp; a shard of it as a hero's relic is ours.

The Relic Vault is our own building. Its Ork and Chaos names are our wording.

## Still open
- The computer opponent picks up relics and wears what fits a free slot, but does not swap, buy or sell.
- No sets and no relics that grant a power yet.
- Icons are code-drawn (26 shapes shared by the 48 relics) until painted art replaces them.

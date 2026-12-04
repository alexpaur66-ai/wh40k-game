# 0011: Sub-factions as packages, and faction names for buildings

Date: 2026-12-03

## Decision
A sub-faction used to give every hero one small bonus. It is now a **package** that shapes how a player's whole side plays (`data/subfactions.json`). A package can hold four things:

- `effects`: bonuses for every hero of the player, with the same keys as skills and relics.
- `units`: favoured troops. Single unit types get attack, defence, speed, health or damage in battle, in armies and garrisons alike.
- `growth`: single unit types muster faster each week.
- `power`: a signature power that only this sub-faction's heroes learn.

There are 20, three of them new (Order of the Sacred Rose, Order of the Ebon Chalice, Deathskulls). Chaos Undivided is now the first choice for Chaos, because Khorne weakens the player's own powers and should be picked on purpose.

| Faction | Sub-faction | What it gives |
|---|---|---|
| Adepta Sororitas | Order of Our Martyred Lady | +4% healing each round; 8% of losses return after a won battle; Battle Sisters grow 15% faster |
| | Order of the Valorous Heart | Army +2 defence, 15% less harm from enemy powers; Celestian Sacresants and Retributors +2 defence more |
| | Order of the Bloody Rose | Army +1 attack and +1 speed; close-combat troops +2 attack more; Seraphim deal 10% more damage |
| | Order of the Argent Shroud | Heroes +2 attack, +2 defence, +1 speed and 10% more experience |
| | Order of the Sacred Rose | Shooting troops +2 attack; Retributors and Exorcists deal 10% more damage |
| | Order of the Ebon Chalice | Heroes hold 6 more Faith; Acts of Faith are 20% stronger |
| Space Marines | Ultramarines | Army +1 attack and +1 defence; 10% more experience; Tactical Marines and Intercessors +1 attack more |
| | Blood Angels | Army +1 attack; close-combat troops +2 more; Assault Intercessors +1 speed; Librarians learn Unleash Rage |
| | Space Wolves | Heroes +3 attack, 10% more health and damage; Scouts +1 attack and speed; Librarians learn Living Lightning |
| | White Scars | Heroes move +4 a day and have +2 speed in battle; army +1 speed |
| Orks | Goffs | Army +2 attack; Boyz 10% more health and grow 10% faster |
| | Evil Sunz | Heroes move +3 a day; army +1 speed; Stormboyz +1 attack and speed more |
| | Bad Moons | +400 Teef per hero per day; shooting troops +1 attack |
| | Blood Axes | Heroes see +2 further; army +1 defence and takes 5% less damage |
| | Deathskulls | 40% more spoils from caches and lairs; Killa Kans and Deff Dreads +1 attack and defence |
| Chaos Space Marines | Chaos Undivided | Heroes and army +1 attack and +1 defence; 10% more experience |
| | Khorne | Army +2 attack, close-combat troops +1 more, heroes +1 attack; 25% less harm from enemy powers; own powers 30% weaker |
| | Nurgle | Army +1 defence and 10% more health; heroes 15% more health; Sorcerers learn Miasma of Pestilence |
| | Tzeentch | Every hero hurls warpflame each round, holds 6 more points and casts 10% stronger; Sorcerers learn Weaver of Fates |
| | Slaanesh | Army +2 speed; heroes move +2 a day and have +2 speed in battle; Raptors +1 attack; Sorcerers learn Delightful Agonies |

In a battle each side carries its player's sub-faction (`side["subfaction"]`), so a garrison without a hero still gets its favoured troops. Neutral guards have none.

## Faction names for buildings
Every stronghold building now has a name per faction (`faction_names` in `data/world.json`, read through `GameData.building_name`). The Space Marines raise a Company Barracks or an Assault Cloister where the Orks raise Da Mob Hut or a Burna Works. The pick-one-of-two choice itself is unchanged (decision 0003); the stronghold screen now shows each tier's two dwellings side by side with their troops' numbers, weekly growth and price, and asks before a choice rules the other out for good.

## Names and where they come from
- The names of the Orders, Chapters, clans and gods are established Warhammer 40,000 names from the project's sourced research notes (`/mnt/project-files/research/wh40k/`).
- **What each one gives here is our own design.** The short titles of the bonuses ("Deeds, Not Words", "Red Wunz Go Fasta" and so on) are our wording. Some repeat well-known phrases of the setting, but none was checked as a rule name.
- **Building names are our own wording**, built from terms that appear in the research notes (for example Schola Progenium, Reclusiam, Librarius, Teleportarium, Mek Shop, Bossbunka, Soul Forge, Noctilith Crown). The notes do not say that these are the buildings where such troops are raised; that link is ours.

## Balance
The class table in decision 0008 was measured with the first sub-faction of each faction. `tools/skirmish_report.gd` does not yet compare sub-factions with each other, so their relative strength rests on judgement and waits for play-testing.

# Working title: Crusade of Embers (placeholder name)

One-page design for the alpha. Turn-based strategy for two players, hotseat on one Windows PC. Inspired by the hero-and-town map genre, set in Warhammer 40,000. Private, non-commercial fan project.

## The fantasy
Each player leads a warlord at the edge of a dying sector. You march across a war-torn world, seize shrines, forges and promethium wells, raise armies in your stronghold, and crush your rival. Lore flavour goes in names, unit text, and short event vignettes.

## Factions (alpha: 4)
| Faction | Hero examples | Feel |
|---|---|---|
| Adepta Sororitas | Canoness, Hospitaller | Faith-powered, strong defence, healing |
| Space Marines | Captain, Librarian | Elite and few, expensive, balanced |
| Orks | Warboss, Weirdboy | Many cheap units, gets stronger when winning |
| Chaos Space Marines | Chaos Lord, Sorcerer | Strong but risky, sacrifices for power |

Each faction has 1 stronghold type, 2 hero classes, and 4 unit tiers in the alpha.

**Pick one of two dwellings** (as in Heroes 4): every tier has two units. The Muster Hall recruits both tier 1 units. For tiers 2 to 4 each stronghold has two dwellings, and building one rules out the other for good, so each player shapes their army (for example Space Marines choose Tactical Marines or Assault Intercessors, Terminators or Hellblasters, a Dreadnought or a Land Raider). Both choices of a tier are priced to be worth the same; they differ in style (shooting or melee, few and tough or many and cheap). The full lists are `units` and `alt_units` in `data/factions.json`.

Every building carries its faction's own name (the Space Marines raise a Company Barracks or an Assault Cloister, the Orks Da Mob Hut or a Burna Works), and the stronghold screen shows each tier's two dwellings side by side with their troops before the player chooses.

Each faction also has **one building of its own** (decision 0034): the Sisters' Ossuary of the Martyrs turns the fallen into Relics, the Space Marines' Apothecarion brings a quarter of a hero's fallen Marines back to its garrison, the Orks' Waaagh! Banner musters more boyz for every battle won that week, and the Chaos Altar of Sacrifice gives their heroes more Gifts of the Dark Gods for the blood they spill.

**Sub-factions:** at setup each player also picks a Sororitas Order, Space Marine Chapter, Ork clan or Chaos patron god. Each is a package that shapes the whole side: bonuses for every hero, favoured troops that fight better, troops that muster faster, and for some a signature power (for example Blood Angels: army +1 attack, close-combat troops +2 more, and Librarians learn Unleash Rage; Deathskulls: 40% more spoils, better Killa Kans and Deff Dreads). The 20 packages are in `data/subfactions.json` (decision 0011).

## The map
- Hex grid, one shared map, fog of war per player (allies share theirs).
- **Four skirmish maps** to pick from at setup (decision 0029): Ash Crossing (small, two players, a quick game), The Ember Reach (medium, two players), Sundered Bastions (large, two players with two strongholds each and two neutral strongholds between them, a long game) and The Four Spires (large, four strongholds in four corners, for two against two or everyone alone). `tools/make_skirmish_maps.py` makes the three new ones and checks that every seat is as far from its stronghold's riches and dangers as the others.
- **Neutral strongholds**: a stronghold nobody holds (the map leaves it free, or nobody takes its seat) is defended by a garrison of its faction, two or three weeks of its first two tiers. Storm it and it is yours, with the faction's dwellings.
- Heroes move a set number of hexes per day and stop at objects.
- Objects: resource sites (capture for daily income), shrines (one-off boosts), ruins with neutral guardians (fight for loot), and each player's stronghold.
- **Places in the manner of Heroes 4** (decision 0034): a Proving Ground (+2 attack, once), a Ruined Scholam that sells a level, a Wayside Shrine and an Abandoned Motor Pool whose blessings last until the week ends (Orks and Chaos desecrate the shrine instead), a Muster Camp that hires the first two tiers of the hero's own faction, a Rogue Trader Outpost that trades Requisition, Promethium and Relics, an Auspex Relay that uncovers the land around it and a Warp Nexus that refills a hero's power points once a day.
- **Neutral monsters** (decision 0023): four families hold the wilds, each with three tiers and a boss: the Plague of Nurgle (Great Unclean One), a Genestealer Cult (Patriarch), Necrons (Overlord) and Tyranids (Hive Tyrant). They guard lairs, and on the skirmish map also resource sites, caches and relic finds, which must be fought for before they are taken. Their guards grow every week for a while. Each boss holds a lair with a legendary relic and has a rule of its own in battle; beaten, it rises again four weeks later, stronger, with a new relic. Monsters that roam, flee or join come later.

## Resources (3)
- **Requisition**: general currency, earned daily.
- **Promethium**: fuel for vehicles and higher tiers.
- **Relics**: rare, for top-tier units and hero upgrades.

## A turn
1. Collect income.
2. Build one structure in your stronghold and recruit units.
3. Move heroes, capture sites, fight.
4. End turn; screen hides the map and passes to the other player.

## Battles (played on a battlefield, quick battle as an option)
When armies meet, the player chooses. **Attack!** opens a hex battlefield in the manner of Heroes 4: every stack and the hero act in speed order and move, charge, shoot, wait or defend, and the hero casts powers picked from a list each round; the side can be handed to its officers with Automate at any time. **Quick battle** simulates the fight at once from the same numbers (unit stats, the hero's own combat stats, hero skills and faction bonuses). Either way a short battle report follows (who died, experience gained). **Retreat** (decision 0029): a hero who is losing can sound the retreat on the battlefield, and a hero who is attacked can retreat before battle is joined. The hero escapes to the nearest stronghold of its side and lives to fight again; the army it led is lost. The defenders of a stronghold stand or fall with its walls. The computer retreats too, when the fight is lost beyond saving. Both ways sit behind one result contract (`docs/battle-interface.md`), so the map game does not care how a battle was fought. See decision 0012.

## Heroes (the heart of the game)
Heroes are the most important piece on the board. They fight in battles themselves, as a unit with their own attack, defence and health, and they can die. In a quick battle the troops screen their hero and a hero among its troops avoids blows that would be answered hard, so a beginner rarely falls in a fight its army wins (decision 0014). A fallen hero can be revived for free in any of your strongholds (one hero per stronghold per day), as in Heroes 4.
- Experience comes from battles and some map sites. Levels need more experience each time but keep coming, so a veteran hero is a real threat.
- Each level-up offers a choice of 2 skills. Skills have ranks (Basic, Advanced, Expert, Master), so a hero can specialise deeply.
- Skill families: Combat (the hero's own fighting power), Command (boosts the army), Faith or Psyker or Waaagh! or Dark Gods (faction powers), Logistics (map movement), Scouting.
- Each class favours its six skills and its faction's special (Martyrdom, Codex Tactics, Da Big Mob, Veterans of the Long War); now and then a level-up offers one of the shared skills it does not favour instead (Fire Discipline, Shock Assault, Warding, Recruitment, Supply Lines and the old common ones), so two heroes of one class grow apart (decision 0034).
- A fully grown hero with a matching army should be able to beat a much bigger army led by a weak hero, and a master combat hero can win fights almost alone.
- **Advanced titles** (as in Heroes 4's advanced classes): when two of a hero's skills reach Advanced, the hero earns a canon title with one bonus, for example Chapter Champion (Close Combat + Fortitude: hero +5 attack), Missionary (Acts of Faith + Logistics: +4 movement), Speedboss, Warphead, Exalted Champion or Dark Apostle. The top titles, Chapter Master and Ork Warlord, need both skills at Expert. A hero holds one title at a time: the pair with the highest ranks. The level-up screen says when a choice earns one. The full list is in `data/titles.json`.
- **Powers** (the game's spells, decision 0008): every hero class has one discipline of powers, driven by one of its skills: Acts of Faith, Librarius, Rites of Battle, Power of the Waaagh!, Da Boss's Orders, Dark Hereticus or Dark Pacts. The skill's rank opens stronger powers and a bigger pool of points (Faith, Warp Charge, Command, Waaagh! Energy, Favour). A hero starts with one power and studies the rest in its stronghold's shrines. Most powers are cast in battle, in place of the hero's own blow; a few move the hero on the map. A master caster turns a battle a beginner would lose.
- **Relics** (decision 0009): a hero wears a weapon, an armour, a standard and two pieces of wargear, and carries spares in a pack. Relics lie on old battlefields and in lairs, are taken from beaten heroes and are sold at a Relic Vault.
- An army has 7 slots: the hero plus up to 6 unit stacks. (Heroes 4 also let several heroes share one army; that comes after the alpha.)
- **Chaos heroes** (Chaos Lord, Sorcerer) receive a random Gift of the Dark Gods on every level-up (+attack, +defence, +health, +damage, +movement or +army attack). Each level-up also carries a 3% chance that the gifts overwhelm them and they become a **Chaos Spawn**: much tougher in a fight and still growing, but they lose their skills and never learn another.

## Players, teams and handicap
- **Hotseat for two to four** (decision 0029): each seat of a map is played by a person at this PC, the computer at a level, or nobody (seats 3 and 4), which leaves its stronghold to a neutral garrison.
- **Teams**: on four-seat maps players form teams (Team 1 to 3, or alone). Allies share their sight, never fight each other, cannot walk into each other's heroes or strongholds and win together. Two people on one team play against the computers on one open map.
- **Handicap**: each player's daily income (75 to 150 percent) and starting army (usual, half as large again, or double), so a less practised player can be given an edge.

## Winning
Capture every stronghold of the other side. When only one team (or one player alone) is left standing, it wins; an ally who fell on the way shares the victory.

## Alpha scope (step 3)
- 1 handmade map for 2 players, any 2 of the 4 factions. (Since 11 Dec 2026: four maps, two to four players, teams; see above.)
- Placeholder art: coloured hexes, faction-coloured icons and text labels.
- Save and load.
- Windows .exe built automatically.

## Not in the alpha
AI opponent, campaigns, real art, sound, online play.

## Decided for after the alpha (Saša, 30 Oct 2026)
- Keep 4 skill ranks (Basic to Master) for the alpha; add more ranks after it.
- Heroes 4 style "advanced titles" earned from skill pairs. (Built early, 31 Oct 2026, in its own pull request; see Heroes above.)
- Heroes 4 style "pick one of two" dwellings for tiers 2 to 4 in strongholds. (Built early, 31 Oct 2026, in its own pull request; see above.)
- Several heroes travelling in one army (7 slots including heroes).
- A balancing pass using the Heroes 4 research in `/mnt/project-files/research/`, after the first play-test.

## The campaign (begun 3 Dec 2026)
"Crusade of Embers": seven linked chapters for two players on the shrine world Cindrael; one of the two can be the computer, so a person can also play it alone. Each player leads one hero through all of them; the hero keeps level, skills, the powers learned, the relics worn and the Legends won, while armies and resources start afresh in every chapter. Each side reads the story in its own faction's voice. The outline and Saša's choices are in `/mnt/project-files/design/campaign-outline.md`, the script and map briefs in `docs/campaign/`, and how it is built in `docs/decisions/0013-campaign.md`.

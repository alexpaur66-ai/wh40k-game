# 0004: Advanced hero titles

Date: 2026-10-31

## Decision
- Heroes earn a **title** from a pair of skills, like Heroes 4's advanced classes. In Heroes 4 the two strongest skill groups set one of about 36 classes, and each class gives one signature bonus (research notes, `heroes4/heroes-and-skills.md` §2).
- We have single skills, not skill groups, so a pair counts once **both skills are at Advanced** (rank 2 of 4). The two top titles, Chapter Master and Ork Warlord, need both at Expert.
- A hero holds **one title**: the qualifying pair with the highest combined rank, with ties going to the title listed first. Titles are worked out from the skills each time, so nothing new is saved and old saves still load.
- **15 titles**, all canon ranks, listed in `data/titles.json`:
  - Adepta Sororitas: Palatine, Celestian Superior, Canoness Superior, Missionary.
  - Space Marines: Chapter Master, Chapter Champion, Master of the Fleet, Chief Librarian, Epistolary.
  - Orks: Warlord, Beastboss, Speedboss, Warphead.
  - Chaos Space Marines: Exalted Champion, Dark Apostle, Exalted Sorcerer.
  - Which pair gives which title is a design choice, not lore. The names follow `/mnt/project-files/research/mapping-heroes4-to-factions.md` §4.
- **Bonuses** are one signature effect each, in the same keys as skills, at about Heroes 4's size (Warlord there is +5 melee attack): hero +5 attack, army +2 attack, +4 movement, warp blast +40, and so on.
- A Chaos Spawn loses its skills, so it holds no title.

## Effect on balance
- Faction duels have no heroes, so they don't change.
- The hero curve (balance report §3) rises up to 7% for classes whose typical build earns a title.

## Later
- The research suggests Daemon Prince as the end of a Chaos champion's path. That needs its own design (a level cap or a special event), so it is not part of this change.

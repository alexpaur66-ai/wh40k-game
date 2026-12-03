# All game art: asset list for wiring

331 images to make (87 of them sheets holding 516 pieces), 760 game pictures in all.

Written 3 Dec 2026. Companion to [all-art-prompt.txt](all-art-prompt.txt), which is the text Saša pastes into ChatGPT. Same items, same order, same file names. Machine-readable copy: [all-art-assets.json](all-art-assets.json).

## How the game loads art
- `scripts/ui/art.gd` looks for `res://assets/art/<kind>/<id>.png` first and falls back to the code-drawn `res://assets/gen/<kind>/<id>.png` (list of those in `assets/art-manifest.json`). So anything marked *replaces code-drawn* only needs cropping, resizing and copying to the **Game file** path below.
- Items marked *new* have no slot in the game yet. They need code (a later thread): GUI frames and buttons (the UI is drawn by `scripts/ui/ui_kit.gd` today), one icon per power and per relic (PR #15 tints six power-kind and 27 relic-kind icons), building cards, town backdrops, battle obstacles and effects, campaign chapter art.
- Sheets: cut each cell into its own file named by the cell id, then treat it like a single item. Cells are counted left to right, top to bottom.
- `H-canoness-01` is already done (uploads/art/H-canoness-01.png) and is the style anchor, so it is not in the prompt.
- Sources: *main* = on main (d25fa16); *PR #12* tactical battles; *PR #14* campaign chapters 1 to 5; *PR #15* powers, relics, sub-factions, dwelling choice; *GUI* = interface art the game does not use yet; *planned* = campaign chapters 6 and 7 (not built yet; chapter 6 sites from design/campaign/chapter-6-black-hour.md).
- Text-free: every button, banner and frame is blank. The game writes the words with its own fonts (Cinzel, EB Garamond).

## Part 1. Game interface (frames, bars, buttons, cursors)

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 1 | `G-WINDOW-FRAME.png` | Square | new | 9-slice, corners about 96 px | GUI | new GUI art, needs code |
| 2 | `G-CARD-FRAME.png` | Square | new | 9-slice, corners about 24 px | GUI | new GUI art, needs code |
| 3 | `G-PANEL-TEXTURE.png` | Square | new | 512 tile | GUI | new GUI art, needs code |
| 4 | `G-PARCHMENT-TEXTURE.png` | Square | new | 512 tile | GUI | new GUI art, needs code |
| 5 | `G-SCROLL.png` | Tall | new | about 600 x 900 | GUI | new GUI art, needs code (event news, story text, week report) |
| 6 | `G-TOP-BAR.png` | Wide | new | stretched to 1600 x 56 | GUI | new GUI art, needs code |
| 7 | `G-RESOURCE-PLAQUE.png` | Wide | new | about 200 x 48 | GUI | new GUI art, needs code |
| 8 | `G-BOTTOM-BAR.png` | Wide | new | stretched to 1600 x 64 | GUI | new GUI art, needs code |
| 9 | `G-SIDE-PANEL.png` | Tall | new | about 340 x 900, 9-slice | GUI | new GUI art, needs code |
| 10 | `G-MINIMAP-FRAME.png` | Square | new | about 260 x 260 | GUI | new GUI art, needs code |
| 11 | `G-PORTRAIT-FRAME.png` | Tall | new | frame for 512 x 640 portrait | GUI | new GUI art, needs code |
| 12 | `G-MEDALLION-RING.png` | Square | new | 128 x 128 | GUI | new GUI art, needs code |
| 13 | `SHEET-G-SLOTS.png` | Square | sheet, see cells below | about 96 x 96 | GUI | new GUI art, needs code |
| 14 | `SHEET-G-RARITY.png` | Square | sheet, see cells below | about 96 x 96 | GUI | new GUI art, needs code (relic rarity borders) |
| 15 | `SHEET-G-BUTTONS-WIDE.png` | Wide | sheet, see cells below | 9-slice, about 240 x 48 | GUI | new GUI art, needs code |
| 16 | `SHEET-G-BUTTONS-ROUND.png` | Wide | sheet, see cells below | about 64 x 64 | GUI | new GUI art, needs code |
| 17 | `SHEET-G-MAP-ICONS.png` | Square | sheet, see cells below | 48 x 48 | GUI | new GUI art, needs code |
| 18 | `SHEET-G-BATTLE-ICONS.png` | Square | sheet, see cells below | 48 x 48 | GUI | new GUI art, needs code |
| 19 | `SHEET-G-CURSORS.png` | Square | sheet, see cells below | 32 x 32 and 64 x 64 | GUI | new GUI art, needs code |
| 20 | `SHEET-G-CONTROLS.png` | Square | sheet, see cells below | 16 to 48 px | GUI | new GUI art, needs code |
| 21 | `G-SCROLL-TRACK.png` | Tall | new | stretched, 16 px wide | GUI | new GUI art, needs code |
| 22 | `G-SLIDER-TRACK.png` | Wide | new | stretched, 12 px high | GUI | new GUI art, needs code (sound settings) |
| 23 | `G-BAR-FRAME.png` | Wide | new | stretched, 12 px high | GUI | new GUI art, needs code |
| 24 | `SHEET-G-TABS.png` | Wide | sheet, see cells below | 9-slice, about 160 x 40 | GUI | new GUI art, needs code |
| 25 | `G-DIVIDER.png` | Wide | new | about 600 x 24 | GUI | new GUI art, needs code |
| 26 | `G-TITLE-RIBBON.png` | Wide | new | about 600 x 90 | GUI | new GUI art, needs code |
| 27 | `G-DAY-DIAL.png` | Square | new | about 96 x 96 | GUI | new GUI art, needs code |
| 28 | `G-TURN-BAR.png` | Wide | new | about 800 x 90 | GUI | new GUI art, needs code (tactical battles, PR #12) |
| 29 | `G-POWER-BOOK.png` | Wide | new | about 1200 x 800 | GUI | new GUI art, needs code (powers screen, like a spellbook) |
| 30 | `G-LOGO-ORNAMENT.png` | Wide | new | about 1200 x 400 | GUI | new GUI art, needs code (the title words are added in the game with its font) |
| 31 | `SHEET-G-FLAGS.png` | Square | sheet, see cells below | 48 x 64 | GUI | new GUI art, needs code (owner flags on captured map sites) |

**Sheet cells**

- `SHEET-G-SLOTS.png`: 1 `G-SLOT-ARMY`, 2 `G-SLOT-HERO`, 3 `G-SLOT-RELIC`, 4 `G-SLOT-LOCKED`
- `SHEET-G-RARITY.png`: 1 `G-RARITY-common`, 2 `G-RARITY-uncommon`, 3 `G-RARITY-rare`, 4 `G-RARITY-legendary`
- `SHEET-G-BUTTONS-WIDE.png`: 1 `G-BUTTON-normal`, 2 `G-BUTTON-lit`, 3 `G-BUTTON-pressed`
- `SHEET-G-BUTTONS-ROUND.png`: 1 `G-ROUND-normal`, 2 `G-ROUND-lit`, 3 `G-ROUND-pressed`
- `SHEET-G-MAP-ICONS.png`: 1 `G-ICON-end_turn`, 2 `G-ICON-next_hero`, 3 `G-ICON-stronghold`, 4 `G-ICON-hero_screen`, 5 `G-ICON-powers`, 6 `G-ICON-save`, 7 `G-ICON-load`, 8 `G-ICON-settings`, 9 `G-ICON-main_menu`
- `SHEET-G-BATTLE-ICONS.png`: 1 `G-ICON-auto_battle`, 2 `G-ICON-quick_battle`, 3 `G-ICON-wait`, 4 `G-ICON-defend`, 5 `G-ICON-retreat`, 6 `G-ICON-cast`, 7 `G-ICON-battle_log`, 8 `G-ICON-replay`, 9 `G-ICON-close`
- `SHEET-G-CURSORS.png`: 1 `G-CURSOR-pointer`, 2 `G-CURSOR-move`, 3 `G-CURSOR-attack`, 4 `G-CURSOR-shoot`, 5 `G-CURSOR-cast`, 6 `G-CURSOR-enter`, 7 `G-CURSOR-interact`, 8 `G-CURSOR-forbidden`, 9 `G-CURSOR-wait`
- `SHEET-G-CONTROLS.png`: 1 `G-CHECK-off`, 2 `G-CHECK-on`, 3 `G-RADIO-off`, 4 `G-RADIO-on`, 5 `G-ARROW-up`, 6 `G-ARROW-down`, 7 `G-SCROLL-thumb`, 8 `G-SLIDER-knob`, 9 `G-BADGE-count`
- `SHEET-G-TABS.png`: 1 `G-TAB-off`, 2 `G-TAB-on`
- `SHEET-G-FLAGS.png`: 1 `F-sororitas`, 2 `F-space_marines`, 3 `F-orks`, 4 `F-chaos`

## Part 2. Icons

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 32 | `SHEET-I-RESOURCES-STATS.png` | Wide | sheet, see cells below | 64 x 64 | main | replaces code-drawn icons (req, prom, relics, attack, defense, health, damage, speed, move, xp); teef and ranged are new |
| 33 | `SHEET-I-SKILLS.png` | Wide | sheet, see cells below | 64 x 64 | main | new: skills show as text today |
| 34 | `SHEET-I-BOONS.png` | Wide | sheet, see cells below | 64 x 64 | main | new |
| 35 | `SHEET-I-BATTLE-STATUS.png` | Wide | sheet, see cells below | 32 to 48 px | PR #12 | new (tactical battles) |
| 36 | `SHEET-I-POWER-POINTS.png` | Wide | sheet, see cells below | 32 x 32 | PR #15 | new |
| 37 | `SHEET-I-POWERS-1.png` | Square | sheet, see cells below | 96 x 96 | PR #15 | new: replaces the six tinted power-kind icons with one per power |
| 38 | `SHEET-I-POWERS-2.png` | Square | sheet, see cells below | 96 x 96 | PR #15 | new: replaces the six tinted power-kind icons with one per power |
| 39 | `SHEET-I-POWERS-3.png` | Square | sheet, see cells below | 96 x 96 | PR #15 | new: replaces the six tinted power-kind icons with one per power |
| 40 | `SHEET-I-POWERS-4.png` | Square | sheet, see cells below | 96 x 96 | PR #15 | new: replaces the six tinted power-kind icons with one per power |
| 41 | `SHEET-I-RELICS-1.png` | Wide | sheet, see cells below | 96 x 96 | PR #15 | new: one icon per relic instead of the shared tinted ones |
| 42 | `SHEET-I-RELICS-2.png` | Wide | sheet, see cells below | 96 x 96 | PR #15 | new: one icon per relic instead of the shared tinted ones |
| 43 | `SHEET-I-RELICS-3.png` | Wide | sheet, see cells below | 96 x 96 | PR #15 | new: one icon per relic instead of the shared tinted ones |
| 44 | `SHEET-I-RELICS-4.png` | Wide | sheet, see cells below | 96 x 96 | PR #15 | new: one icon per relic instead of the shared tinted ones |
| 45 | `SHEET-I-LEGENDS.png` | Wide | sheet, see cells below | 96 x 96 | PR #14 | new (campaign Legends; the Null Shard is chapter 6, planned) |
| 46 | `SHEET-E-FACTIONS.png` | Square | sheet, see cells below | 256 x 256 | main | replaces code-drawn emblems |
| 47 | `SHEET-E-ORDERS.png` | Wide | sheet, see cells below | 256 x 256 | main | new: sub-faction badges |
| 48 | `SHEET-E-CHAPTERS.png` | Square | sheet, see cells below | 256 x 256 | main | new: sub-faction badges |
| 49 | `SHEET-E-CLANS.png` | Wide | sheet, see cells below | 256 x 256 | main | new: sub-faction badges |
| 50 | `SHEET-E-GODS.png` | Wide | sheet, see cells below | 256 x 256 | main | new: sub-faction badges |

**Sheet cells**

- `SHEET-I-RESOURCES-STATS.png`: 1 `I-RES-req` → `assets/art/icons/I-RES-req.png`, 2 `I-RES-prom` → `assets/art/icons/I-RES-prom.png`, 3 `I-RES-relics` → `assets/art/icons/I-RES-relics.png`, 4 `I-RES-teef` → `assets/art/icons/I-RES-teef.png`, 5 `I-STAT-attack` → `assets/art/icons/I-STAT-attack.png`, 6 `I-STAT-defense` → `assets/art/icons/I-STAT-defense.png`, 7 `I-STAT-health` → `assets/art/icons/I-STAT-health.png`, 8 `I-STAT-damage` → `assets/art/icons/I-STAT-damage.png`, 9 `I-STAT-speed` → `assets/art/icons/I-STAT-speed.png`, 10 `I-STAT-move` → `assets/art/icons/I-STAT-move.png`, 11 `I-STAT-ranged` → `assets/art/icons/I-STAT-ranged.png`, 12 `I-STAT-xp` → `assets/art/icons/I-STAT-xp.png`
- `SHEET-I-SKILLS.png`: 1 `I-SKILL-close_combat` → `assets/art/icons/skill_I-SKILL-close_combat.png`, 2 `I-SKILL-fortitude` → `assets/art/icons/skill_I-SKILL-fortitude.png`, 3 `I-SKILL-command` → `assets/art/icons/skill_I-SKILL-command.png`, 4 `I-SKILL-logistics` → `assets/art/icons/skill_I-SKILL-logistics.png`, 5 `I-SKILL-scouting` → `assets/art/icons/skill_I-SKILL-scouting.png`, 6 `I-SKILL-requisition` → `assets/art/icons/skill_I-SKILL-requisition.png`, 7 `I-SKILL-acts_of_faith` → `assets/art/icons/skill_I-SKILL-acts_of_faith.png`, 8 `I-SKILL-psychic_mastery` → `assets/art/icons/skill_I-SKILL-psychic_mastery.png`, 9 `I-SKILL-waaagh` → `assets/art/icons/skill_I-SKILL-waaagh.png`, 10 `I-SKILL-marks_of_chaos` → `assets/art/icons/skill_I-SKILL-marks_of_chaos.png`
- `SHEET-I-BOONS.png`: 1 `I-BOON-daemonic_strength` → `assets/art/icons/boon_I-BOON-daemonic_strength.png`, 2 `I-BOON-iron_hide` → `assets/art/icons/boon_I-BOON-iron_hide.png`, 3 `I-BOON-unholy_vigour` → `assets/art/icons/boon_I-BOON-unholy_vigour.png`, 4 `I-BOON-daemon_weapon` → `assets/art/icons/boon_I-BOON-daemon_weapon.png`, 5 `I-BOON-unnatural_swiftness` → `assets/art/icons/boon_I-BOON-unnatural_swiftness.png`, 6 `I-BOON-dark_charisma` → `assets/art/icons/boon_I-BOON-dark_charisma.png`
- `SHEET-I-BATTLE-STATUS.png`: 1 `I-ST-defending` → `assets/art/icons/I-ST-defending.png`, 2 `I-ST-waiting` → `assets/art/icons/I-ST-waiting.png`, 3 `I-ST-blessed` → `assets/art/icons/I-ST-blessed.png`, 4 `I-ST-cursed` → `assets/art/icons/I-ST-cursed.png`, 5 `I-TRAIT-jump` → `assets/art/icons/I-TRAIT-jump.png`, 6 `I-TRAIT-long_range` → `assets/art/icons/I-TRAIT-long_range.png`, 7 `I-TRAIT-normal_melee` → `assets/art/icons/I-TRAIT-normal_melee.png`, 8 `I-ST-destroyed` → `assets/art/icons/I-ST-destroyed.png`
- `SHEET-I-POWER-POINTS.png`: 1 `I-PTS-faith` → `assets/art/icons/I-PTS-faith.png`, 2 `I-PTS-warp_charge` → `assets/art/icons/I-PTS-warp_charge.png`, 3 `I-PTS-command` → `assets/art/icons/I-PTS-command.png`, 4 `I-PTS-waaagh_energy` → `assets/art/icons/I-PTS-waaagh_energy.png`, 5 `I-PTS-favour` → `assets/art/icons/I-PTS-favour.png`
- `SHEET-I-POWERS-1.png`: 1 `I-POWER-divine_guidance` → `assets/art/icons/power_I-POWER-divine_guidance.png`, 2 `I-POWER-hand_of_the_emperor` → `assets/art/icons/power_I-POWER-hand_of_the_emperor.png`, 3 `I-POWER-light_of_the_emperor` → `assets/art/icons/power_I-POWER-light_of_the_emperor.png`, 4 `I-POWER-aegis_of_the_emperor` → `assets/art/icons/power_I-POWER-aegis_of_the_emperor.png`, 5 `I-POWER-the_passion` → `assets/art/icons/power_I-POWER-the_passion.png`, 6 `I-POWER-spirit_of_the_martyr` → `assets/art/icons/power_I-POWER-spirit_of_the_martyr.png`, 7 `I-POWER-smite` → `assets/art/icons/power_I-POWER-smite.png`, 8 `I-POWER-might_of_heroes` → `assets/art/icons/power_I-POWER-might_of_heroes.png`, 9 `I-POWER-veil_of_time` → `assets/art/icons/power_I-POWER-veil_of_time.png`
- `SHEET-I-POWERS-2.png`: 1 `I-POWER-null_zone` → `assets/art/icons/power_I-POWER-null_zone.png`, 2 `I-POWER-fury_of_the_ancients` → `assets/art/icons/power_I-POWER-fury_of_the_ancients.png`, 3 `I-POWER-gate_of_infinity` → `assets/art/icons/power_I-POWER-gate_of_infinity.png`, 4 `I-POWER-vortex_of_doom` → `assets/art/icons/power_I-POWER-vortex_of_doom.png`, 5 `I-POWER-unleash_rage` → `assets/art/icons/power_I-POWER-unleash_rage.png`, 6 `I-POWER-living_lightning` → `assets/art/icons/power_I-POWER-living_lightning.png`, 7 `I-POWER-oath_of_moment` → `assets/art/icons/power_I-POWER-oath_of_moment.png`, 8 `I-POWER-rites_of_battle` → `assets/art/icons/power_I-POWER-rites_of_battle.png`, 9 `I-POWER-combat_doctrines` → `assets/art/icons/power_I-POWER-combat_doctrines.png`
- `SHEET-I-POWERS-3.png`: 1 `I-POWER-orbital_bombardment` → `assets/art/icons/power_I-POWER-orbital_bombardment.png`, 2 `I-POWER-frazzle` → `assets/art/icons/power_I-POWER-frazzle.png`, 3 `I-POWER-warpath` → `assets/art/icons/power_I-POWER-warpath.png`, 4 `I-POWER-da_jump` → `assets/art/icons/power_I-POWER-da_jump.png`, 5 `I-POWER-eadbanger` → `assets/art/icons/power_I-POWER-eadbanger.png`, 6 `I-POWER-zzap` → `assets/art/icons/power_I-POWER-zzap.png`, 7 `I-POWER-power_vomit` → `assets/art/icons/power_I-POWER-power_vomit.png`, 8 `I-POWER-foot_of_gork` → `assets/art/icons/power_I-POWER-foot_of_gork.png`, 9 `I-POWER-get_stuck_in` → `assets/art/icons/power_I-POWER-get_stuck_in.png`
- `SHEET-I-POWERS-4.png`: 1 `I-POWER-waaagh_call` → `assets/art/icons/power_I-POWER-waaagh_call.png`, 2 `I-POWER-mob_rule` → `assets/art/icons/power_I-POWER-mob_rule.png`, 3 `I-POWER-green_tide` → `assets/art/icons/power_I-POWER-green_tide.png`, 4 `I-POWER-infernal_gaze` → `assets/art/icons/power_I-POWER-infernal_gaze.png`, 5 `I-POWER-prescience` → `assets/art/icons/power_I-POWER-prescience.png`, 6 `I-POWER-warptime` → `assets/art/icons/power_I-POWER-warptime.png`, 7 `I-POWER-death_hex` → `assets/art/icons/power_I-POWER-death_hex.png`, 8 `I-POWER-diabolic_strength` → `assets/art/icons/power_I-POWER-diabolic_strength.png`, 9 `I-POWER-gift_of_chaos` → `assets/art/icons/power_I-POWER-gift_of_chaos.png`, 10 `I-POWER-weaver_of_fates` → `assets/art/icons/power_I-POWER-weaver_of_fates.png`, 11 `I-POWER-miasma_of_pestilence` → `assets/art/icons/power_I-POWER-miasma_of_pestilence.png`, 12 `I-POWER-delightful_agonies` → `assets/art/icons/power_I-POWER-delightful_agonies.png`, 13 `I-POWER-dark_pact` → `assets/art/icons/power_I-POWER-dark_pact.png`, 14 `I-POWER-death_to_the_false_emperor` → `assets/art/icons/power_I-POWER-death_to_the_false_emperor.png`, 15 `I-POWER-the_long_war` → `assets/art/icons/power_I-POWER-the_long_war.png`, 16 `I-POWER-dark_apotheosis` → `assets/art/icons/power_I-POWER-dark_apotheosis.png`
- `SHEET-I-RELICS-1.png`: 1 `I-RELIC-power_fist` → `assets/art/icons/relic_I-RELIC-power_fist.png`, 2 `I-RELIC-blessed_blade` → `assets/art/icons/relic_I-RELIC-blessed_blade.png`, 3 `I-RELIC-eviscerator` → `assets/art/icons/relic_I-RELIC-eviscerator.png`, 4 `I-RELIC-thunder_hammer` → `assets/art/icons/relic_I-RELIC-thunder_hammer.png`, 5 `I-RELIC-crozius_arcanum` → `assets/art/icons/relic_I-RELIC-crozius_arcanum.png`, 6 `I-RELIC-mace_of_the_righteous` → `assets/art/icons/relic_I-RELIC-mace_of_the_righteous.png`, 7 `I-RELIC-force_staff` → `assets/art/icons/relic_I-RELIC-force_staff.png`, 8 `I-RELIC-power_klaw` → `assets/art/icons/relic_I-RELIC-power_klaw.png`, 9 `I-RELIC-shokk_attack_gun` → `assets/art/icons/relic_I-RELIC-shokk_attack_gun.png`, 10 `I-RELIC-axe_of_khorne` → `assets/art/icons/relic_I-RELIC-axe_of_khorne.png`, 11 `I-RELIC-accursed_crozius` → `assets/art/icons/relic_I-RELIC-accursed_crozius.png`, 12 `I-RELIC-daemon_weapon` → `assets/art/icons/relic_I-RELIC-daemon_weapon.png`
- `SHEET-I-RELICS-2.png`: 1 `I-RELIC-artificer_armour` → `assets/art/icons/relic_I-RELIC-artificer_armour.png`, 2 `I-RELIC-terminator_armour` → `assets/art/icons/relic_I-RELIC-terminator_armour.png`, 3 `I-RELIC-armour_indomitus` → `assets/art/icons/relic_I-RELIC-armour_indomitus.png`, 4 `I-RELIC-eavy_armour` → `assets/art/icons/relic_I-RELIC-eavy_armour.png`, 5 `I-RELIC-mega_armour` → `assets/art/icons/relic_I-RELIC-mega_armour.png`, 6 `I-RELIC-sacred_standard` → `assets/art/icons/relic_I-RELIC-sacred_standard.png`, 7 `I-RELIC-simulacrum_imperialis` → `assets/art/icons/relic_I-RELIC-simulacrum_imperialis.png`, 8 `I-RELIC-chapter_banner` → `assets/art/icons/relic_I-RELIC-chapter_banner.png`, 9 `I-RELIC-standard_of_the_emperor_ascendant` → `assets/art/icons/relic_I-RELIC-standard_of_the_emperor_ascendant.png`, 10 `I-RELIC-boss_pole` → `assets/art/icons/relic_I-RELIC-boss_pole.png`, 11 `I-RELIC-waaagh_banner` → `assets/art/icons/relic_I-RELIC-waaagh_banner.png`, 12 `I-RELIC-banner_of_blood` → `assets/art/icons/relic_I-RELIC-banner_of_blood.png`
- `SHEET-I-RELICS-3.png`: 1 `I-RELIC-blasted_standard` → `assets/art/icons/relic_I-RELIC-blasted_standard.png`, 2 `I-RELIC-plague_banner` → `assets/art/icons/relic_I-RELIC-plague_banner.png`, 3 `I-RELIC-rapturous_standard` → `assets/art/icons/relic_I-RELIC-rapturous_standard.png`, 4 `I-RELIC-purity_seals` → `assets/art/icons/relic_I-RELIC-purity_seals.png`, 5 `I-RELIC-auspex` → `assets/art/icons/relic_I-RELIC-auspex.png`, 6 `I-RELIC-jump_pack` → `assets/art/icons/relic_I-RELIC-jump_pack.png`, 7 `I-RELIC-rosarius` → `assets/art/icons/relic_I-RELIC-rosarius.png`, 8 `I-RELIC-narthecium` → `assets/art/icons/relic_I-RELIC-narthecium.png`, 9 `I-RELIC-psychic_hood` → `assets/art/icons/relic_I-RELIC-psychic_hood.png`, 10 `I-RELIC-storm_shield` → `assets/art/icons/relic_I-RELIC-storm_shield.png`, 11 `I-RELIC-praesidium_protectiva` → `assets/art/icons/relic_I-RELIC-praesidium_protectiva.png`, 12 `I-RELIC-iron_halo` → `assets/art/icons/relic_I-RELIC-iron_halo.png`
- `SHEET-I-RELICS-4.png`: 1 `I-RELIC-adamantine_mantle` → `assets/art/icons/relic_I-RELIC-adamantine_mantle.png`, 2 `I-RELIC-shield_eternal` → `assets/art/icons/relic_I-RELIC-shield_eternal.png`, 3 `I-RELIC-brazier_of_holy_fire` → `assets/art/icons/relic_I-RELIC-brazier_of_holy_fire.png`, 4 `I-RELIC-attack_squig` → `assets/art/icons/relic_I-RELIC-attack_squig.png`, 5 `I-RELIC-cybork_body` → `assets/art/icons/relic_I-RELIC-cybork_body.png`, 6 `I-RELIC-kustom_force_field` → `assets/art/icons/relic_I-RELIC-kustom_force_field.png`, 7 `I-RELIC-eyez_of_mork` → `assets/art/icons/relic_I-RELIC-eyez_of_mork.png`, 8 `I-RELIC-butchers_nails` → `assets/art/icons/relic_I-RELIC-butchers_nails.png`, 9 `I-RELIC-collar_of_khorne` → `assets/art/icons/relic_I-RELIC-collar_of_khorne.png`, 10 `I-RELIC-eye_of_tzeentch` → `assets/art/icons/relic_I-RELIC-eye_of_tzeentch.png`, 11 `I-RELIC-noctilith_shard` → `assets/art/icons/relic_I-RELIC-noctilith_shard.png`, 12 `I-RELIC-resurrection_orb` → `assets/art/icons/relic_I-RELIC-resurrection_orb.png`
- `SHEET-I-LEGENDS.png`: 1 `L-boots` → `assets/art/icons/legend_L-boots.png`, 2 `L-hymn` → `assets/art/icons/legend_L-hymn.png`, 3 `L-hand` → `assets/art/icons/legend_L-hand.png`, 4 `L-writ` → `assets/art/icons/legend_L-writ.png`, 5 `L-ancient` → `assets/art/icons/legend_L-ancient.png`, 6 `L-shard` → `assets/art/icons/legend_L-shard.png`
- `SHEET-E-FACTIONS.png`: 1 `E-sororitas` → `assets/art/emblems/E-sororitas.png`, 2 `E-space_marines` → `assets/art/emblems/E-space_marines.png`, 3 `E-orks` → `assets/art/emblems/E-orks.png`, 4 `E-chaos` → `assets/art/emblems/E-chaos.png`
- `SHEET-E-ORDERS.png`: 1 `E-martyred_lady` → `assets/art/emblems/E-martyred_lady.png`, 2 `E-valorous_heart` → `assets/art/emblems/E-valorous_heart.png`, 3 `E-bloody_rose` → `assets/art/emblems/E-bloody_rose.png`, 4 `E-argent_shroud` → `assets/art/emblems/E-argent_shroud.png`, 5 `E-sacred_rose` → `assets/art/emblems/E-sacred_rose.png`, 6 `E-ebon_chalice` → `assets/art/emblems/E-ebon_chalice.png`
- `SHEET-E-CHAPTERS.png`: 1 `E-ultramarines` → `assets/art/emblems/E-ultramarines.png`, 2 `E-blood_angels` → `assets/art/emblems/E-blood_angels.png`, 3 `E-space_wolves` → `assets/art/emblems/E-space_wolves.png`, 4 `E-white_scars` → `assets/art/emblems/E-white_scars.png`
- `SHEET-E-CLANS.png`: 1 `E-goffs` → `assets/art/emblems/E-goffs.png`, 2 `E-evil_sunz` → `assets/art/emblems/E-evil_sunz.png`, 3 `E-bad_moons` → `assets/art/emblems/E-bad_moons.png`, 4 `E-blood_axes` → `assets/art/emblems/E-blood_axes.png`, 5 `E-deathskulls` → `assets/art/emblems/E-deathskulls.png`
- `SHEET-E-GODS.png`: 1 `E-undivided` → `assets/art/emblems/E-undivided.png`, 2 `E-khorne` → `assets/art/emblems/E-khorne.png`, 3 `E-nurgle` → `assets/art/emblems/E-nurgle.png`, 4 `E-tzeentch` → `assets/art/emblems/E-tzeentch.png`, 5 `E-slaanesh` → `assets/art/emblems/E-slaanesh.png`

## Part 3. Hero portraits

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 51 | `H-canoness-02.png` | Tall | `assets/art/heroes/canoness_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 52 | `H-canoness-03.png` | Tall | `assets/art/heroes/canoness_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 53 | `H-hospitaller-01.png` | Tall | `assets/art/heroes/hospitaller.png (+ hospitaller_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 54 | `H-hospitaller-02.png` | Tall | `assets/art/heroes/hospitaller_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 55 | `H-hospitaller-03.png` | Tall | `assets/art/heroes/hospitaller_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 56 | `H-captain-01.png` | Tall | `assets/art/heroes/captain.png (+ captain_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 57 | `H-captain-02.png` | Tall | `assets/art/heroes/captain_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 58 | `H-captain-03.png` | Tall | `assets/art/heroes/captain_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 59 | `H-librarian-01.png` | Tall | `assets/art/heroes/librarian.png (+ librarian_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 60 | `H-librarian-02.png` | Tall | `assets/art/heroes/librarian_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 61 | `H-librarian-03.png` | Tall | `assets/art/heroes/librarian_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 62 | `H-warboss-01.png` | Tall | `assets/art/heroes/warboss.png (+ warboss_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 63 | `H-warboss-02.png` | Tall | `assets/art/heroes/warboss_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 64 | `H-warboss-03.png` | Tall | `assets/art/heroes/warboss_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 65 | `H-weirdboy-01.png` | Tall | `assets/art/heroes/weirdboy.png (+ weirdboy_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 66 | `H-weirdboy-02.png` | Tall | `assets/art/heroes/weirdboy_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 67 | `H-weirdboy-03.png` | Tall | `assets/art/heroes/weirdboy_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 68 | `H-chaos_lord-01.png` | Tall | `assets/art/heroes/chaos_lord.png (+ chaos_lord_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 69 | `H-chaos_lord-02.png` | Tall | `assets/art/heroes/chaos_lord_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 70 | `H-chaos_lord-03.png` | Tall | `assets/art/heroes/chaos_lord_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 71 | `H-sorcerer-01.png` | Tall | `assets/art/heroes/sorcerer.png (+ sorcerer_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |
| 72 | `H-sorcerer-02.png` | Tall | `assets/art/heroes/sorcerer_02.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 73 | `H-sorcerer-03.png` | Tall | `assets/art/heroes/sorcerer_03.png` | 512 x 640 | main | new: second and third face per class, needs code to pick one per hero |
| 74 | `H-chaos_spawn-01.png` | Tall | `assets/art/heroes/chaos_spawn.png (+ chaos_spawn_medallion.png, circle crop of the face)` | 512 x 640 | main | replaces code-drawn portrait |

## Part 4. Unit cards

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 75 | `U-battle_sisters.png` | Tall | `assets/art/units/battle_sisters.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 76 | `U-novitiates.png` | Tall | `assets/art/units/novitiates.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 77 | `U-seraphim.png` | Tall | `assets/art/units/seraphim.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 78 | `U-dominions.png` | Tall | `assets/art/units/dominions.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 79 | `U-retributors.png` | Tall | `assets/art/units/retributors.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 80 | `U-celestian_sacresants.png` | Tall | `assets/art/units/celestian_sacresants.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 81 | `U-exorcist.png` | Tall | `assets/art/units/exorcist.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 82 | `U-paragon_warsuits.png` | Tall | `assets/art/units/paragon_warsuits.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 83 | `U-scouts.png` | Tall | `assets/art/units/scouts.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 84 | `U-intercessors.png` | Tall | `assets/art/units/intercessors.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 85 | `U-tactical_marines.png` | Tall | `assets/art/units/tactical_marines.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 86 | `U-assault_intercessors.png` | Tall | `assets/art/units/assault_intercessors.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 87 | `U-terminators.png` | Tall | `assets/art/units/terminators.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 88 | `U-hellblasters.png` | Tall | `assets/art/units/hellblasters.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 89 | `U-dreadnought.png` | Tall | `assets/art/units/dreadnought.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 90 | `U-land_raider.png` | Tall | `assets/art/units/land_raider.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 91 | `U-gretchin.png` | Tall | `assets/art/units/gretchin.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 92 | `U-stormboyz.png` | Tall | `assets/art/units/stormboyz.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 93 | `U-boyz.png` | Tall | `assets/art/units/boyz.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 94 | `U-burna_boyz.png` | Tall | `assets/art/units/burna_boyz.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 95 | `U-nobz.png` | Tall | `assets/art/units/nobz.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 96 | `U-killa_kans.png` | Tall | `assets/art/units/killa_kans.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 97 | `U-deff_dread.png` | Tall | `assets/art/units/deff_dread.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 98 | `U-meganobz.png` | Tall | `assets/art/units/meganobz.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 99 | `U-cultists.png` | Tall | `assets/art/units/cultists.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 100 | `U-raptors.png` | Tall | `assets/art/units/raptors.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 101 | `U-chaos_marines.png` | Tall | `assets/art/units/chaos_marines.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 102 | `U-havocs.png` | Tall | `assets/art/units/havocs.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 103 | `U-possessed.png` | Tall | `assets/art/units/possessed.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 104 | `U-chosen.png` | Tall | `assets/art/units/chosen.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 105 | `U-helbrute.png` | Tall | `assets/art/units/helbrute.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 106 | `U-defiler.png` | Tall | `assets/art/units/defiler.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 107 | `U-plague_zombies.png` | Tall | `assets/art/units/plague_zombies.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 108 | `U-genestealers.png` | Tall | `assets/art/units/genestealers.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 109 | `U-necron_warriors.png` | Tall | `assets/art/units/necron_warriors.png` | 256 x 320 (painted 512 x 640) | main | replaces code-drawn card |
| 110 | `U-choir_pilgrims.png` | Tall | `assets/art/units/choir_pilgrims.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 111 | `U-choir_wardens.png` | Tall | `assets/art/units/choir_wardens.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 112 | `U-choir_cantors.png` | Tall | `assets/art/units/choir_cantors.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 113 | `U-repentia.png` | Tall | `assets/art/units/repentia.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 114 | `U-penitent_engine.png` | Tall | `assets/art/units/penitent_engine.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 115 | `U-chained_one.png` | Tall | `assets/art/units/chained_one.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 116 | `U-sentry_guns.png` | Tall | `assets/art/units/sentry_guns.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 117 | `U-lascannon_turrets.png` | Tall | `assets/art/units/lascannon_turrets.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 118 | `U-ancient.png` | Tall | `assets/art/units/ancient.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 119 | `U-ancient_at_stair.png` | Tall | `assets/art/units/ancient_at_stair.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 120 | `U-ancient_ork.png` | Tall | `assets/art/units/ancient_ork.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |
| 121 | `U-ancient_chaos.png` | Tall | `assets/art/units/ancient_chaos.png` | 256 x 320 (painted 512 x 640) | PR #14 | replaces code-drawn card (campaign) |

## Part 4b. Battle models with animation poses (2D sprites in a 3D-looking style)

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 122 | `BM-battle_sisters.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 123 | `BM-novitiates.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 124 | `BM-seraphim.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 125 | `BM-dominions.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 126 | `BM-retributors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 127 | `BM-celestian_sacresants.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 128 | `BM-exorcist.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 129 | `BM-paragon_warsuits.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 130 | `BM-scouts.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 131 | `BM-intercessors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 132 | `BM-tactical_marines.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 133 | `BM-assault_intercessors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 134 | `BM-terminators.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 135 | `BM-hellblasters.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 136 | `BM-dreadnought.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 137 | `BM-land_raider.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 138 | `BM-gretchin.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 139 | `BM-stormboyz.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 140 | `BM-boyz.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 141 | `BM-burna_boyz.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 142 | `BM-nobz.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 143 | `BM-killa_kans.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 144 | `BM-deff_dread.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 145 | `BM-meganobz.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 146 | `BM-cultists.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 147 | `BM-raptors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 148 | `BM-chaos_marines.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 149 | `BM-havocs.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 150 | `BM-possessed.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 151 | `BM-chosen.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 152 | `BM-helbrute.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 153 | `BM-defiler.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 154 | `BM-plague_zombies.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 155 | `BM-genestealers.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 156 | `BM-necron_warriors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | main | new: animated battlefield model; the tactical battle shows the card picture today, needs code |
| 157 | `BM-choir_pilgrims.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 158 | `BM-choir_wardens.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 159 | `BM-choir_cantors.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 160 | `BM-repentia.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 161 | `BM-penitent_engine.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 162 | `BM-chained_one.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 163 | `BM-sentry_guns.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 164 | `BM-lascannon_turrets.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 165 | `BM-ancient.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 166 | `BM-ancient_at_stair.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 167 | `BM-ancient_ork.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 168 | `BM-ancient_chaos.png` | Wide | sheet, see cells below | about 160 px tall, cut out | PR #14 | new: animated battlefield model (campaign), needs code |
| 169 | `BM-hero_canoness.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 170 | `BM-hero_hospitaller.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 171 | `BM-hero_captain.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 172 | `BM-hero_librarian.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 173 | `BM-hero_warboss.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 174 | `BM-hero_weirdboy.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 175 | `BM-hero_chaos_lord.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 176 | `BM-hero_sorcerer.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |
| 177 | `BM-hero_chaos_spawn.png` | Wide | sheet, see cells below | about 180 px tall, cut out | main | new: animated hero model for the battlefield and for the hero on the adventure map, needs code |

**Sheet cells**

- `BM-battle_sisters.png`: 1 `BM-battle_sisters-idle` → `assets/art/figures/battle_sisters_idle.png`, 2 `BM-battle_sisters-move` → `assets/art/figures/battle_sisters_move.png`, 3 `BM-battle_sisters-attack` → `assets/art/figures/battle_sisters_attack.png`, 4 `BM-battle_sisters-hit` → `assets/art/figures/battle_sisters_hit.png`, 5 `BM-battle_sisters-death` → `assets/art/figures/battle_sisters_death.png`
- `BM-novitiates.png`: 1 `BM-novitiates-idle` → `assets/art/figures/novitiates_idle.png`, 2 `BM-novitiates-move` → `assets/art/figures/novitiates_move.png`, 3 `BM-novitiates-attack` → `assets/art/figures/novitiates_attack.png`, 4 `BM-novitiates-hit` → `assets/art/figures/novitiates_hit.png`, 5 `BM-novitiates-death` → `assets/art/figures/novitiates_death.png`
- `BM-seraphim.png`: 1 `BM-seraphim-idle` → `assets/art/figures/seraphim_idle.png`, 2 `BM-seraphim-move` → `assets/art/figures/seraphim_move.png`, 3 `BM-seraphim-attack` → `assets/art/figures/seraphim_attack.png`, 4 `BM-seraphim-hit` → `assets/art/figures/seraphim_hit.png`, 5 `BM-seraphim-death` → `assets/art/figures/seraphim_death.png`
- `BM-dominions.png`: 1 `BM-dominions-idle` → `assets/art/figures/dominions_idle.png`, 2 `BM-dominions-move` → `assets/art/figures/dominions_move.png`, 3 `BM-dominions-attack` → `assets/art/figures/dominions_attack.png`, 4 `BM-dominions-hit` → `assets/art/figures/dominions_hit.png`, 5 `BM-dominions-death` → `assets/art/figures/dominions_death.png`
- `BM-retributors.png`: 1 `BM-retributors-idle` → `assets/art/figures/retributors_idle.png`, 2 `BM-retributors-move` → `assets/art/figures/retributors_move.png`, 3 `BM-retributors-attack` → `assets/art/figures/retributors_attack.png`, 4 `BM-retributors-hit` → `assets/art/figures/retributors_hit.png`, 5 `BM-retributors-death` → `assets/art/figures/retributors_death.png`
- `BM-celestian_sacresants.png`: 1 `BM-celestian_sacresants-idle` → `assets/art/figures/celestian_sacresants_idle.png`, 2 `BM-celestian_sacresants-move` → `assets/art/figures/celestian_sacresants_move.png`, 3 `BM-celestian_sacresants-attack` → `assets/art/figures/celestian_sacresants_attack.png`, 4 `BM-celestian_sacresants-hit` → `assets/art/figures/celestian_sacresants_hit.png`, 5 `BM-celestian_sacresants-death` → `assets/art/figures/celestian_sacresants_death.png`
- `BM-exorcist.png`: 1 `BM-exorcist-idle` → `assets/art/figures/exorcist_idle.png`, 2 `BM-exorcist-move` → `assets/art/figures/exorcist_move.png`, 3 `BM-exorcist-attack` → `assets/art/figures/exorcist_attack.png`, 4 `BM-exorcist-hit` → `assets/art/figures/exorcist_hit.png`, 5 `BM-exorcist-death` → `assets/art/figures/exorcist_death.png`
- `BM-paragon_warsuits.png`: 1 `BM-paragon_warsuits-idle` → `assets/art/figures/paragon_warsuits_idle.png`, 2 `BM-paragon_warsuits-move` → `assets/art/figures/paragon_warsuits_move.png`, 3 `BM-paragon_warsuits-attack` → `assets/art/figures/paragon_warsuits_attack.png`, 4 `BM-paragon_warsuits-hit` → `assets/art/figures/paragon_warsuits_hit.png`, 5 `BM-paragon_warsuits-death` → `assets/art/figures/paragon_warsuits_death.png`
- `BM-scouts.png`: 1 `BM-scouts-idle` → `assets/art/figures/scouts_idle.png`, 2 `BM-scouts-move` → `assets/art/figures/scouts_move.png`, 3 `BM-scouts-attack` → `assets/art/figures/scouts_attack.png`, 4 `BM-scouts-hit` → `assets/art/figures/scouts_hit.png`, 5 `BM-scouts-death` → `assets/art/figures/scouts_death.png`
- `BM-intercessors.png`: 1 `BM-intercessors-idle` → `assets/art/figures/intercessors_idle.png`, 2 `BM-intercessors-move` → `assets/art/figures/intercessors_move.png`, 3 `BM-intercessors-attack` → `assets/art/figures/intercessors_attack.png`, 4 `BM-intercessors-hit` → `assets/art/figures/intercessors_hit.png`, 5 `BM-intercessors-death` → `assets/art/figures/intercessors_death.png`
- `BM-tactical_marines.png`: 1 `BM-tactical_marines-idle` → `assets/art/figures/tactical_marines_idle.png`, 2 `BM-tactical_marines-move` → `assets/art/figures/tactical_marines_move.png`, 3 `BM-tactical_marines-attack` → `assets/art/figures/tactical_marines_attack.png`, 4 `BM-tactical_marines-hit` → `assets/art/figures/tactical_marines_hit.png`, 5 `BM-tactical_marines-death` → `assets/art/figures/tactical_marines_death.png`
- `BM-assault_intercessors.png`: 1 `BM-assault_intercessors-idle` → `assets/art/figures/assault_intercessors_idle.png`, 2 `BM-assault_intercessors-move` → `assets/art/figures/assault_intercessors_move.png`, 3 `BM-assault_intercessors-attack` → `assets/art/figures/assault_intercessors_attack.png`, 4 `BM-assault_intercessors-hit` → `assets/art/figures/assault_intercessors_hit.png`, 5 `BM-assault_intercessors-death` → `assets/art/figures/assault_intercessors_death.png`
- `BM-terminators.png`: 1 `BM-terminators-idle` → `assets/art/figures/terminators_idle.png`, 2 `BM-terminators-move` → `assets/art/figures/terminators_move.png`, 3 `BM-terminators-attack` → `assets/art/figures/terminators_attack.png`, 4 `BM-terminators-hit` → `assets/art/figures/terminators_hit.png`, 5 `BM-terminators-death` → `assets/art/figures/terminators_death.png`
- `BM-hellblasters.png`: 1 `BM-hellblasters-idle` → `assets/art/figures/hellblasters_idle.png`, 2 `BM-hellblasters-move` → `assets/art/figures/hellblasters_move.png`, 3 `BM-hellblasters-attack` → `assets/art/figures/hellblasters_attack.png`, 4 `BM-hellblasters-hit` → `assets/art/figures/hellblasters_hit.png`, 5 `BM-hellblasters-death` → `assets/art/figures/hellblasters_death.png`
- `BM-dreadnought.png`: 1 `BM-dreadnought-idle` → `assets/art/figures/dreadnought_idle.png`, 2 `BM-dreadnought-move` → `assets/art/figures/dreadnought_move.png`, 3 `BM-dreadnought-attack` → `assets/art/figures/dreadnought_attack.png`, 4 `BM-dreadnought-hit` → `assets/art/figures/dreadnought_hit.png`, 5 `BM-dreadnought-death` → `assets/art/figures/dreadnought_death.png`
- `BM-land_raider.png`: 1 `BM-land_raider-idle` → `assets/art/figures/land_raider_idle.png`, 2 `BM-land_raider-move` → `assets/art/figures/land_raider_move.png`, 3 `BM-land_raider-attack` → `assets/art/figures/land_raider_attack.png`, 4 `BM-land_raider-hit` → `assets/art/figures/land_raider_hit.png`, 5 `BM-land_raider-death` → `assets/art/figures/land_raider_death.png`
- `BM-gretchin.png`: 1 `BM-gretchin-idle` → `assets/art/figures/gretchin_idle.png`, 2 `BM-gretchin-move` → `assets/art/figures/gretchin_move.png`, 3 `BM-gretchin-attack` → `assets/art/figures/gretchin_attack.png`, 4 `BM-gretchin-hit` → `assets/art/figures/gretchin_hit.png`, 5 `BM-gretchin-death` → `assets/art/figures/gretchin_death.png`
- `BM-stormboyz.png`: 1 `BM-stormboyz-idle` → `assets/art/figures/stormboyz_idle.png`, 2 `BM-stormboyz-move` → `assets/art/figures/stormboyz_move.png`, 3 `BM-stormboyz-attack` → `assets/art/figures/stormboyz_attack.png`, 4 `BM-stormboyz-hit` → `assets/art/figures/stormboyz_hit.png`, 5 `BM-stormboyz-death` → `assets/art/figures/stormboyz_death.png`
- `BM-boyz.png`: 1 `BM-boyz-idle` → `assets/art/figures/boyz_idle.png`, 2 `BM-boyz-move` → `assets/art/figures/boyz_move.png`, 3 `BM-boyz-attack` → `assets/art/figures/boyz_attack.png`, 4 `BM-boyz-hit` → `assets/art/figures/boyz_hit.png`, 5 `BM-boyz-death` → `assets/art/figures/boyz_death.png`
- `BM-burna_boyz.png`: 1 `BM-burna_boyz-idle` → `assets/art/figures/burna_boyz_idle.png`, 2 `BM-burna_boyz-move` → `assets/art/figures/burna_boyz_move.png`, 3 `BM-burna_boyz-attack` → `assets/art/figures/burna_boyz_attack.png`, 4 `BM-burna_boyz-hit` → `assets/art/figures/burna_boyz_hit.png`, 5 `BM-burna_boyz-death` → `assets/art/figures/burna_boyz_death.png`
- `BM-nobz.png`: 1 `BM-nobz-idle` → `assets/art/figures/nobz_idle.png`, 2 `BM-nobz-move` → `assets/art/figures/nobz_move.png`, 3 `BM-nobz-attack` → `assets/art/figures/nobz_attack.png`, 4 `BM-nobz-hit` → `assets/art/figures/nobz_hit.png`, 5 `BM-nobz-death` → `assets/art/figures/nobz_death.png`
- `BM-killa_kans.png`: 1 `BM-killa_kans-idle` → `assets/art/figures/killa_kans_idle.png`, 2 `BM-killa_kans-move` → `assets/art/figures/killa_kans_move.png`, 3 `BM-killa_kans-attack` → `assets/art/figures/killa_kans_attack.png`, 4 `BM-killa_kans-hit` → `assets/art/figures/killa_kans_hit.png`, 5 `BM-killa_kans-death` → `assets/art/figures/killa_kans_death.png`
- `BM-deff_dread.png`: 1 `BM-deff_dread-idle` → `assets/art/figures/deff_dread_idle.png`, 2 `BM-deff_dread-move` → `assets/art/figures/deff_dread_move.png`, 3 `BM-deff_dread-attack` → `assets/art/figures/deff_dread_attack.png`, 4 `BM-deff_dread-hit` → `assets/art/figures/deff_dread_hit.png`, 5 `BM-deff_dread-death` → `assets/art/figures/deff_dread_death.png`
- `BM-meganobz.png`: 1 `BM-meganobz-idle` → `assets/art/figures/meganobz_idle.png`, 2 `BM-meganobz-move` → `assets/art/figures/meganobz_move.png`, 3 `BM-meganobz-attack` → `assets/art/figures/meganobz_attack.png`, 4 `BM-meganobz-hit` → `assets/art/figures/meganobz_hit.png`, 5 `BM-meganobz-death` → `assets/art/figures/meganobz_death.png`
- `BM-cultists.png`: 1 `BM-cultists-idle` → `assets/art/figures/cultists_idle.png`, 2 `BM-cultists-move` → `assets/art/figures/cultists_move.png`, 3 `BM-cultists-attack` → `assets/art/figures/cultists_attack.png`, 4 `BM-cultists-hit` → `assets/art/figures/cultists_hit.png`, 5 `BM-cultists-death` → `assets/art/figures/cultists_death.png`
- `BM-raptors.png`: 1 `BM-raptors-idle` → `assets/art/figures/raptors_idle.png`, 2 `BM-raptors-move` → `assets/art/figures/raptors_move.png`, 3 `BM-raptors-attack` → `assets/art/figures/raptors_attack.png`, 4 `BM-raptors-hit` → `assets/art/figures/raptors_hit.png`, 5 `BM-raptors-death` → `assets/art/figures/raptors_death.png`
- `BM-chaos_marines.png`: 1 `BM-chaos_marines-idle` → `assets/art/figures/chaos_marines_idle.png`, 2 `BM-chaos_marines-move` → `assets/art/figures/chaos_marines_move.png`, 3 `BM-chaos_marines-attack` → `assets/art/figures/chaos_marines_attack.png`, 4 `BM-chaos_marines-hit` → `assets/art/figures/chaos_marines_hit.png`, 5 `BM-chaos_marines-death` → `assets/art/figures/chaos_marines_death.png`
- `BM-havocs.png`: 1 `BM-havocs-idle` → `assets/art/figures/havocs_idle.png`, 2 `BM-havocs-move` → `assets/art/figures/havocs_move.png`, 3 `BM-havocs-attack` → `assets/art/figures/havocs_attack.png`, 4 `BM-havocs-hit` → `assets/art/figures/havocs_hit.png`, 5 `BM-havocs-death` → `assets/art/figures/havocs_death.png`
- `BM-possessed.png`: 1 `BM-possessed-idle` → `assets/art/figures/possessed_idle.png`, 2 `BM-possessed-move` → `assets/art/figures/possessed_move.png`, 3 `BM-possessed-attack` → `assets/art/figures/possessed_attack.png`, 4 `BM-possessed-hit` → `assets/art/figures/possessed_hit.png`, 5 `BM-possessed-death` → `assets/art/figures/possessed_death.png`
- `BM-chosen.png`: 1 `BM-chosen-idle` → `assets/art/figures/chosen_idle.png`, 2 `BM-chosen-move` → `assets/art/figures/chosen_move.png`, 3 `BM-chosen-attack` → `assets/art/figures/chosen_attack.png`, 4 `BM-chosen-hit` → `assets/art/figures/chosen_hit.png`, 5 `BM-chosen-death` → `assets/art/figures/chosen_death.png`
- `BM-helbrute.png`: 1 `BM-helbrute-idle` → `assets/art/figures/helbrute_idle.png`, 2 `BM-helbrute-move` → `assets/art/figures/helbrute_move.png`, 3 `BM-helbrute-attack` → `assets/art/figures/helbrute_attack.png`, 4 `BM-helbrute-hit` → `assets/art/figures/helbrute_hit.png`, 5 `BM-helbrute-death` → `assets/art/figures/helbrute_death.png`
- `BM-defiler.png`: 1 `BM-defiler-idle` → `assets/art/figures/defiler_idle.png`, 2 `BM-defiler-move` → `assets/art/figures/defiler_move.png`, 3 `BM-defiler-attack` → `assets/art/figures/defiler_attack.png`, 4 `BM-defiler-hit` → `assets/art/figures/defiler_hit.png`, 5 `BM-defiler-death` → `assets/art/figures/defiler_death.png`
- `BM-plague_zombies.png`: 1 `BM-plague_zombies-idle` → `assets/art/figures/plague_zombies_idle.png`, 2 `BM-plague_zombies-move` → `assets/art/figures/plague_zombies_move.png`, 3 `BM-plague_zombies-attack` → `assets/art/figures/plague_zombies_attack.png`, 4 `BM-plague_zombies-hit` → `assets/art/figures/plague_zombies_hit.png`, 5 `BM-plague_zombies-death` → `assets/art/figures/plague_zombies_death.png`
- `BM-genestealers.png`: 1 `BM-genestealers-idle` → `assets/art/figures/genestealers_idle.png`, 2 `BM-genestealers-move` → `assets/art/figures/genestealers_move.png`, 3 `BM-genestealers-attack` → `assets/art/figures/genestealers_attack.png`, 4 `BM-genestealers-hit` → `assets/art/figures/genestealers_hit.png`, 5 `BM-genestealers-death` → `assets/art/figures/genestealers_death.png`
- `BM-necron_warriors.png`: 1 `BM-necron_warriors-idle` → `assets/art/figures/necron_warriors_idle.png`, 2 `BM-necron_warriors-move` → `assets/art/figures/necron_warriors_move.png`, 3 `BM-necron_warriors-attack` → `assets/art/figures/necron_warriors_attack.png`, 4 `BM-necron_warriors-hit` → `assets/art/figures/necron_warriors_hit.png`, 5 `BM-necron_warriors-death` → `assets/art/figures/necron_warriors_death.png`
- `BM-choir_pilgrims.png`: 1 `BM-choir_pilgrims-idle` → `assets/art/figures/choir_pilgrims_idle.png`, 2 `BM-choir_pilgrims-move` → `assets/art/figures/choir_pilgrims_move.png`, 3 `BM-choir_pilgrims-attack` → `assets/art/figures/choir_pilgrims_attack.png`, 4 `BM-choir_pilgrims-hit` → `assets/art/figures/choir_pilgrims_hit.png`, 5 `BM-choir_pilgrims-death` → `assets/art/figures/choir_pilgrims_death.png`
- `BM-choir_wardens.png`: 1 `BM-choir_wardens-idle` → `assets/art/figures/choir_wardens_idle.png`, 2 `BM-choir_wardens-move` → `assets/art/figures/choir_wardens_move.png`, 3 `BM-choir_wardens-attack` → `assets/art/figures/choir_wardens_attack.png`, 4 `BM-choir_wardens-hit` → `assets/art/figures/choir_wardens_hit.png`, 5 `BM-choir_wardens-death` → `assets/art/figures/choir_wardens_death.png`
- `BM-choir_cantors.png`: 1 `BM-choir_cantors-idle` → `assets/art/figures/choir_cantors_idle.png`, 2 `BM-choir_cantors-move` → `assets/art/figures/choir_cantors_move.png`, 3 `BM-choir_cantors-attack` → `assets/art/figures/choir_cantors_attack.png`, 4 `BM-choir_cantors-hit` → `assets/art/figures/choir_cantors_hit.png`, 5 `BM-choir_cantors-death` → `assets/art/figures/choir_cantors_death.png`
- `BM-repentia.png`: 1 `BM-repentia-idle` → `assets/art/figures/repentia_idle.png`, 2 `BM-repentia-move` → `assets/art/figures/repentia_move.png`, 3 `BM-repentia-attack` → `assets/art/figures/repentia_attack.png`, 4 `BM-repentia-hit` → `assets/art/figures/repentia_hit.png`, 5 `BM-repentia-death` → `assets/art/figures/repentia_death.png`
- `BM-penitent_engine.png`: 1 `BM-penitent_engine-idle` → `assets/art/figures/penitent_engine_idle.png`, 2 `BM-penitent_engine-move` → `assets/art/figures/penitent_engine_move.png`, 3 `BM-penitent_engine-attack` → `assets/art/figures/penitent_engine_attack.png`, 4 `BM-penitent_engine-hit` → `assets/art/figures/penitent_engine_hit.png`, 5 `BM-penitent_engine-death` → `assets/art/figures/penitent_engine_death.png`
- `BM-chained_one.png`: 1 `BM-chained_one-idle` → `assets/art/figures/chained_one_idle.png`, 2 `BM-chained_one-move` → `assets/art/figures/chained_one_move.png`, 3 `BM-chained_one-attack` → `assets/art/figures/chained_one_attack.png`, 4 `BM-chained_one-hit` → `assets/art/figures/chained_one_hit.png`, 5 `BM-chained_one-death` → `assets/art/figures/chained_one_death.png`
- `BM-sentry_guns.png`: 1 `BM-sentry_guns-idle` → `assets/art/figures/sentry_guns_idle.png`, 2 `BM-sentry_guns-move` → `assets/art/figures/sentry_guns_move.png`, 3 `BM-sentry_guns-attack` → `assets/art/figures/sentry_guns_attack.png`, 4 `BM-sentry_guns-hit` → `assets/art/figures/sentry_guns_hit.png`, 5 `BM-sentry_guns-death` → `assets/art/figures/sentry_guns_death.png`
- `BM-lascannon_turrets.png`: 1 `BM-lascannon_turrets-idle` → `assets/art/figures/lascannon_turrets_idle.png`, 2 `BM-lascannon_turrets-move` → `assets/art/figures/lascannon_turrets_move.png`, 3 `BM-lascannon_turrets-attack` → `assets/art/figures/lascannon_turrets_attack.png`, 4 `BM-lascannon_turrets-hit` → `assets/art/figures/lascannon_turrets_hit.png`, 5 `BM-lascannon_turrets-death` → `assets/art/figures/lascannon_turrets_death.png`
- `BM-ancient.png`: 1 `BM-ancient-idle` → `assets/art/figures/ancient_idle.png`, 2 `BM-ancient-move` → `assets/art/figures/ancient_move.png`, 3 `BM-ancient-attack` → `assets/art/figures/ancient_attack.png`, 4 `BM-ancient-hit` → `assets/art/figures/ancient_hit.png`, 5 `BM-ancient-death` → `assets/art/figures/ancient_death.png`
- `BM-ancient_at_stair.png`: 1 `BM-ancient_at_stair-idle` → `assets/art/figures/ancient_at_stair_idle.png`, 2 `BM-ancient_at_stair-move` → `assets/art/figures/ancient_at_stair_move.png`, 3 `BM-ancient_at_stair-attack` → `assets/art/figures/ancient_at_stair_attack.png`, 4 `BM-ancient_at_stair-hit` → `assets/art/figures/ancient_at_stair_hit.png`, 5 `BM-ancient_at_stair-death` → `assets/art/figures/ancient_at_stair_death.png`
- `BM-ancient_ork.png`: 1 `BM-ancient_ork-idle` → `assets/art/figures/ancient_ork_idle.png`, 2 `BM-ancient_ork-move` → `assets/art/figures/ancient_ork_move.png`, 3 `BM-ancient_ork-attack` → `assets/art/figures/ancient_ork_attack.png`, 4 `BM-ancient_ork-hit` → `assets/art/figures/ancient_ork_hit.png`, 5 `BM-ancient_ork-death` → `assets/art/figures/ancient_ork_death.png`
- `BM-ancient_chaos.png`: 1 `BM-ancient_chaos-idle` → `assets/art/figures/ancient_chaos_idle.png`, 2 `BM-ancient_chaos-move` → `assets/art/figures/ancient_chaos_move.png`, 3 `BM-ancient_chaos-attack` → `assets/art/figures/ancient_chaos_attack.png`, 4 `BM-ancient_chaos-hit` → `assets/art/figures/ancient_chaos_hit.png`, 5 `BM-ancient_chaos-death` → `assets/art/figures/ancient_chaos_death.png`
- `BM-hero_canoness.png`: 1 `BM-hero_canoness-idle` → `assets/art/figures/hero_canoness_idle.png`, 2 `BM-hero_canoness-move` → `assets/art/figures/hero_canoness_move.png`, 3 `BM-hero_canoness-attack` → `assets/art/figures/hero_canoness_attack.png`, 4 `BM-hero_canoness-hit` → `assets/art/figures/hero_canoness_hit.png`, 5 `BM-hero_canoness-death` → `assets/art/figures/hero_canoness_death.png`
- `BM-hero_hospitaller.png`: 1 `BM-hero_hospitaller-idle` → `assets/art/figures/hero_hospitaller_idle.png`, 2 `BM-hero_hospitaller-move` → `assets/art/figures/hero_hospitaller_move.png`, 3 `BM-hero_hospitaller-attack` → `assets/art/figures/hero_hospitaller_attack.png`, 4 `BM-hero_hospitaller-hit` → `assets/art/figures/hero_hospitaller_hit.png`, 5 `BM-hero_hospitaller-death` → `assets/art/figures/hero_hospitaller_death.png`
- `BM-hero_captain.png`: 1 `BM-hero_captain-idle` → `assets/art/figures/hero_captain_idle.png`, 2 `BM-hero_captain-move` → `assets/art/figures/hero_captain_move.png`, 3 `BM-hero_captain-attack` → `assets/art/figures/hero_captain_attack.png`, 4 `BM-hero_captain-hit` → `assets/art/figures/hero_captain_hit.png`, 5 `BM-hero_captain-death` → `assets/art/figures/hero_captain_death.png`
- `BM-hero_librarian.png`: 1 `BM-hero_librarian-idle` → `assets/art/figures/hero_librarian_idle.png`, 2 `BM-hero_librarian-move` → `assets/art/figures/hero_librarian_move.png`, 3 `BM-hero_librarian-attack` → `assets/art/figures/hero_librarian_attack.png`, 4 `BM-hero_librarian-hit` → `assets/art/figures/hero_librarian_hit.png`, 5 `BM-hero_librarian-death` → `assets/art/figures/hero_librarian_death.png`
- `BM-hero_warboss.png`: 1 `BM-hero_warboss-idle` → `assets/art/figures/hero_warboss_idle.png`, 2 `BM-hero_warboss-move` → `assets/art/figures/hero_warboss_move.png`, 3 `BM-hero_warboss-attack` → `assets/art/figures/hero_warboss_attack.png`, 4 `BM-hero_warboss-hit` → `assets/art/figures/hero_warboss_hit.png`, 5 `BM-hero_warboss-death` → `assets/art/figures/hero_warboss_death.png`
- `BM-hero_weirdboy.png`: 1 `BM-hero_weirdboy-idle` → `assets/art/figures/hero_weirdboy_idle.png`, 2 `BM-hero_weirdboy-move` → `assets/art/figures/hero_weirdboy_move.png`, 3 `BM-hero_weirdboy-attack` → `assets/art/figures/hero_weirdboy_attack.png`, 4 `BM-hero_weirdboy-hit` → `assets/art/figures/hero_weirdboy_hit.png`, 5 `BM-hero_weirdboy-death` → `assets/art/figures/hero_weirdboy_death.png`
- `BM-hero_chaos_lord.png`: 1 `BM-hero_chaos_lord-idle` → `assets/art/figures/hero_chaos_lord_idle.png`, 2 `BM-hero_chaos_lord-move` → `assets/art/figures/hero_chaos_lord_move.png`, 3 `BM-hero_chaos_lord-attack` → `assets/art/figures/hero_chaos_lord_attack.png`, 4 `BM-hero_chaos_lord-hit` → `assets/art/figures/hero_chaos_lord_hit.png`, 5 `BM-hero_chaos_lord-death` → `assets/art/figures/hero_chaos_lord_death.png`
- `BM-hero_sorcerer.png`: 1 `BM-hero_sorcerer-idle` → `assets/art/figures/hero_sorcerer_idle.png`, 2 `BM-hero_sorcerer-move` → `assets/art/figures/hero_sorcerer_move.png`, 3 `BM-hero_sorcerer-attack` → `assets/art/figures/hero_sorcerer_attack.png`, 4 `BM-hero_sorcerer-hit` → `assets/art/figures/hero_sorcerer_hit.png`, 5 `BM-hero_sorcerer-death` → `assets/art/figures/hero_sorcerer_death.png`
- `BM-hero_chaos_spawn.png`: 1 `BM-hero_chaos_spawn-idle` → `assets/art/figures/hero_chaos_spawn_idle.png`, 2 `BM-hero_chaos_spawn-move` → `assets/art/figures/hero_chaos_spawn_move.png`, 3 `BM-hero_chaos_spawn-attack` → `assets/art/figures/hero_chaos_spawn_attack.png`, 4 `BM-hero_chaos_spawn-hit` → `assets/art/figures/hero_chaos_spawn_hit.png`, 5 `BM-hero_chaos_spawn-death` → `assets/art/figures/hero_chaos_spawn_death.png`

## Part 5. Strongholds: map tokens, town views and buildings

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 178 | `ST-sororitas.png` | Square | `assets/art/strongholds/sororitas_token.png` | 192 x 192 | main | replaces code-drawn token |
| 179 | `ST-space_marines.png` | Square | `assets/art/strongholds/space_marines_token.png` | 192 x 192 | main | replaces code-drawn token |
| 180 | `ST-orks.png` | Square | `assets/art/strongholds/orks_token.png` | 192 x 192 | main | replaces code-drawn token |
| 181 | `ST-chaos.png` | Square | `assets/art/strongholds/chaos_token.png` | 192 x 192 | main | replaces code-drawn token |
| 182 | `SS-sororitas.png` | Wide | `assets/art/screens/town_sororitas.jpg` | 1600 x 900 | main | new: town screen backdrop like Heroes 4 (needs the town window to show it) |
| 183 | `SS-space_marines.png` | Wide | `assets/art/screens/town_space_marines.jpg` | 1600 x 900 | main | new: town screen backdrop like Heroes 4 (needs the town window to show it) |
| 184 | `SS-orks.png` | Wide | `assets/art/screens/town_orks.jpg` | 1600 x 900 | main | new: town screen backdrop like Heroes 4 (needs the town window to show it) |
| 185 | `SS-chaos.png` | Wide | `assets/art/screens/town_chaos.jpg` | 1600 x 900 | main | new: town screen backdrop like Heroes 4 (needs the town window to show it) |
| 186 | `B-sororitas-dwelling_1.png` | Wide | `assets/art/buildings/sororitas_dwelling_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 187 | `B-sororitas-dwelling_2.png` | Wide | `assets/art/buildings/sororitas_dwelling_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 188 | `B-sororitas-dwelling_2b.png` | Wide | `assets/art/buildings/sororitas_dwelling_2b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 189 | `B-sororitas-dwelling_3.png` | Wide | `assets/art/buildings/sororitas_dwelling_3.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 190 | `B-sororitas-dwelling_3b.png` | Wide | `assets/art/buildings/sororitas_dwelling_3b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 191 | `B-sororitas-dwelling_4.png` | Wide | `assets/art/buildings/sororitas_dwelling_4.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 192 | `B-sororitas-dwelling_4b.png` | Wide | `assets/art/buildings/sororitas_dwelling_4b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 193 | `B-sororitas-treasury.png` | Wide | `assets/art/buildings/sororitas_treasury.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 194 | `B-sororitas-walls.png` | Wide | `assets/art/buildings/sororitas_walls.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 195 | `B-sororitas-power_hall_1.png` | Wide | `assets/art/buildings/sororitas_power_hall_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 196 | `B-sororitas-power_hall_2.png` | Wide | `assets/art/buildings/sororitas_power_hall_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 197 | `B-sororitas-relic_vault.png` | Wide | `assets/art/buildings/sororitas_relic_vault.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 198 | `B-space_marines-dwelling_1.png` | Wide | `assets/art/buildings/space_marines_dwelling_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 199 | `B-space_marines-dwelling_2.png` | Wide | `assets/art/buildings/space_marines_dwelling_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 200 | `B-space_marines-dwelling_2b.png` | Wide | `assets/art/buildings/space_marines_dwelling_2b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 201 | `B-space_marines-dwelling_3.png` | Wide | `assets/art/buildings/space_marines_dwelling_3.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 202 | `B-space_marines-dwelling_3b.png` | Wide | `assets/art/buildings/space_marines_dwelling_3b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 203 | `B-space_marines-dwelling_4.png` | Wide | `assets/art/buildings/space_marines_dwelling_4.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 204 | `B-space_marines-dwelling_4b.png` | Wide | `assets/art/buildings/space_marines_dwelling_4b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 205 | `B-space_marines-treasury.png` | Wide | `assets/art/buildings/space_marines_treasury.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 206 | `B-space_marines-walls.png` | Wide | `assets/art/buildings/space_marines_walls.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 207 | `B-space_marines-power_hall_1.png` | Wide | `assets/art/buildings/space_marines_power_hall_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 208 | `B-space_marines-power_hall_2.png` | Wide | `assets/art/buildings/space_marines_power_hall_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 209 | `B-space_marines-relic_vault.png` | Wide | `assets/art/buildings/space_marines_relic_vault.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 210 | `B-orks-dwelling_1.png` | Wide | `assets/art/buildings/orks_dwelling_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 211 | `B-orks-dwelling_2.png` | Wide | `assets/art/buildings/orks_dwelling_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 212 | `B-orks-dwelling_2b.png` | Wide | `assets/art/buildings/orks_dwelling_2b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 213 | `B-orks-dwelling_3.png` | Wide | `assets/art/buildings/orks_dwelling_3.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 214 | `B-orks-dwelling_3b.png` | Wide | `assets/art/buildings/orks_dwelling_3b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 215 | `B-orks-dwelling_4.png` | Wide | `assets/art/buildings/orks_dwelling_4.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 216 | `B-orks-dwelling_4b.png` | Wide | `assets/art/buildings/orks_dwelling_4b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 217 | `B-orks-treasury.png` | Wide | `assets/art/buildings/orks_treasury.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 218 | `B-orks-walls.png` | Wide | `assets/art/buildings/orks_walls.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 219 | `B-orks-power_hall_1.png` | Wide | `assets/art/buildings/orks_power_hall_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 220 | `B-orks-power_hall_2.png` | Wide | `assets/art/buildings/orks_power_hall_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 221 | `B-orks-relic_vault.png` | Wide | `assets/art/buildings/orks_relic_vault.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 222 | `B-chaos-dwelling_1.png` | Wide | `assets/art/buildings/chaos_dwelling_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 223 | `B-chaos-dwelling_2.png` | Wide | `assets/art/buildings/chaos_dwelling_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 224 | `B-chaos-dwelling_2b.png` | Wide | `assets/art/buildings/chaos_dwelling_2b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 225 | `B-chaos-dwelling_3.png` | Wide | `assets/art/buildings/chaos_dwelling_3.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 226 | `B-chaos-dwelling_3b.png` | Wide | `assets/art/buildings/chaos_dwelling_3b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 227 | `B-chaos-dwelling_4.png` | Wide | `assets/art/buildings/chaos_dwelling_4.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 228 | `B-chaos-dwelling_4b.png` | Wide | `assets/art/buildings/chaos_dwelling_4b.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 229 | `B-chaos-treasury.png` | Wide | `assets/art/buildings/chaos_treasury.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 230 | `B-chaos-walls.png` | Wide | `assets/art/buildings/chaos_walls.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 231 | `B-chaos-power_hall_1.png` | Wide | `assets/art/buildings/chaos_power_hall_1.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 232 | `B-chaos-power_hall_2.png` | Wide | `assets/art/buildings/chaos_power_hall_2.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |
| 233 | `B-chaos-relic_vault.png` | Wide | `assets/art/buildings/chaos_relic_vault.png` | about 400 x 225 | main + PR #15 | replaces the code-drawn building card in the town window |

## Part 6. Adventure map: terrain and sites

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 234 | `T-ASH_01.png` | Square | `assets/art/terrain/ash_plains_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 235 | `T-ASH_02.png` | Square | `assets/art/terrain/ash_plains_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 236 | `T-ASH_03.png` | Square | `assets/art/terrain/ash_plains_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 237 | `T-ROAD_01.png` | Square | `assets/art/terrain/imperial_road_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 238 | `T-ROAD_02.png` | Square | `assets/art/terrain/imperial_road_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 239 | `T-ROAD_03.png` | Square | `assets/art/terrain/imperial_road_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 240 | `T-RUIN_01.png` | Square | `assets/art/terrain/hive_ruins_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 241 | `T-RUIN_02.png` | Square | `assets/art/terrain/hive_ruins_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 242 | `T-RUIN_03.png` | Square | `assets/art/terrain/hive_ruins_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 243 | `T-HILL_01.png` | Square | `assets/art/terrain/hills_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 244 | `T-HILL_02.png` | Square | `assets/art/terrain/hills_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 245 | `T-HILL_03.png` | Square | `assets/art/terrain/hills_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 246 | `T-CRAG_01.png` | Square | `assets/art/terrain/crags_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 247 | `T-CRAG_02.png` | Square | `assets/art/terrain/crags_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 248 | `T-CRAG_03.png` | Square | `assets/art/terrain/crags_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 249 | `T-SLUDGE_01.png` | Square | `assets/art/terrain/toxic_sludge_01.png` | 256 x 256 | main | replaces code-drawn tile |
| 250 | `T-SLUDGE_02.png` | Square | `assets/art/terrain/toxic_sludge_02.png` | 256 x 256 | main | replaces code-drawn tile |
| 251 | `T-SLUDGE_03.png` | Square | `assets/art/terrain/toxic_sludge_03.png` | 256 x 256 | main | replaces code-drawn tile |
| 252 | `T-SHROUD.png` | Square | `assets/art/terrain/shroud.png` | 512 x 512 | main | replaces code-drawn tile |
| 253 | `O-MANU.png` | Square | `assets/art/objects/manufactorum.png` | 128 x 128 | main | replaces code-drawn site |
| 254 | `O-REFINE.png` | Square | `assets/art/objects/refinery.png` | 128 x 128 | main | replaces code-drawn site |
| 255 | `O-RELIQ.png` | Square | `assets/art/objects/reliquary.png` | 128 x 128 | main | replaces code-drawn site |
| 256 | `O-MEMORIAL.png` | Square | `assets/art/objects/memorial.png` | 128 x 128 | main | replaces code-drawn site |
| 257 | `O-WAYSTONE.png` | Square | `assets/art/objects/waystone.png` | 128 x 128 | main | replaces code-drawn site |
| 258 | `O-CACHE.png` | Square | `assets/art/objects/cache.png` | 128 x 128 | main | replaces code-drawn site |
| 259 | `O-HABBLOCK.png` | Square | `assets/art/objects/hab_outbreak.png` | 128 x 128 | main | replaces code-drawn site |
| 260 | `O-PLAGUEPIT.png` | Square | `assets/art/objects/zombie_pit.png` | 128 x 128 | main | replaces code-drawn site |
| 261 | `O-GSLAIR.png` | Square | `assets/art/objects/genestealer_lair.png` | 128 x 128 | main | replaces code-drawn site |
| 262 | `O-TOMB.png` | Square | `assets/art/objects/necron_tomb.png` | 128 x 128 | main | replaces code-drawn site |
| 263 | `O-WARGEAR.png` | Square | `assets/art/objects/lost_wargear.png` | 128 x 128 | PR #15 | replaces code-drawn site |
| 264 | `O-pilgrims_gate.png` | Square | `assets/art/objects/pilgrims_gate.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 265 | `O-candle_mile.png` | Square | `assets/art/objects/candle_mile.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 266 | `O-kneeling_stone.png` | Square | `assets/art/objects/kneeling_stone.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 267 | `O-choir_band.png` | Square | `assets/art/objects/choir_band.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 268 | `O-feral_camp.png` | Square | `assets/art/objects/feral_camp.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 269 | `O-turned_den.png` | Square | `assets/art/objects/turned_den.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 270 | `O-choir_watch.png` | Square | `assets/art/objects/choir_watch.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 271 | `O-great_congregation.png` | Square | `assets/art/objects/great_congregation.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 272 | `O-hymnal_wall.png` | Square | `assets/art/objects/hymnal_wall.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 273 | `O-lantern_stair.png` | Square | `assets/art/objects/lantern_stair.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 274 | `O-sanctorum.png` | Square | `assets/art/objects/sanctorum.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 275 | `O-penitent_gate.png` | Square | `assets/art/objects/penitent_gate.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 276 | `O-penitent_postern.png` | Square | `assets/art/objects/penitent_postern.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 277 | `O-field_of_staves.png` | Square | `assets/art/objects/field_of_staves.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 278 | `O-last_well.png` | Square | `assets/art/objects/last_well.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 279 | `O-great_forge.png` | Square | `assets/art/objects/great_forge.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 280 | `O-forge_door.png` | Square | `assets/art/objects/forge_door.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 281 | `O-works_gate.png` | Square | `assets/art/objects/works_gate.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 282 | `O-scrap_gate.png` | Square | `assets/art/objects/scrap_gate.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 283 | `O-muster_square.png` | Square | `assets/art/objects/muster_square.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 284 | `O-iron_graves.png` | Square | `assets/art/objects/iron_graves.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 285 | `O-sanctum_stair.png` | Square | `assets/art/objects/sanctum_stair.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 286 | `O-gun_gallery.png` | Square | `assets/art/objects/gun_gallery.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 287 | `O-sergeants_post.png` | Square | `assets/art/objects/sergeants_post.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 288 | `O-hall_of_slabs.png` | Square | `assets/art/objects/hall_of_slabs.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 289 | `O-sluice_gate.png` | Square | `assets/art/objects/sluice_gate.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 290 | `O-sump_tribe.png` | Square | `assets/art/objects/sump_tribe.png` | 128 x 128 | PR #14 | replaces code-drawn site (campaign) |
| 291 | `O-ring_wardens.png` | Square | `assets/art/objects/ring_wardens.png` | 128 x 128 | chapter 6 (planned) | new (campaign chapter 6, not built yet) |
| 292 | `O-standing_choir.png` | Square | `assets/art/objects/standing_choir.png` | 128 x 128 | chapter 6 (planned) | new (campaign chapter 6, not built yet) |
| 293 | `O-null_spire.png` | Square | `assets/art/objects/null_spire.png` | 128 x 128 | chapter 6 (planned) | new (campaign chapter 6, not built yet) |
| 294 | `SHEET-M-DECOR.png` | Square | sheet, see cells below | 64 to 128 px | GUI | new: decoration for empty map hexes, needs code |

**Sheet cells**

- `SHEET-M-DECOR.png`: 1 `M-dead_tree` → `assets/art/objects/decor_M-dead_tree.png`, 2 `M-tank_wreck` → `assets/art/objects/decor_M-tank_wreck.png`, 3 `M-fallen_statue` → `assets/art/objects/decor_M-fallen_statue.png`, 4 `M-skull_pile` → `assets/art/objects/decor_M-skull_pile.png`, 5 `M-bonfire` → `assets/art/objects/decor_M-bonfire.png`, 6 `M-broken_pipes` → `assets/art/objects/decor_M-broken_pipes.png`, 7 `M-burning_crater` → `assets/art/objects/decor_M-burning_crater.png`, 8 `M-roadside_shrine` → `assets/art/objects/decor_M-roadside_shrine.png`, 9 `M-gun_emplacement` → `assets/art/objects/decor_M-gun_emplacement.png`

## Part 7. Battles

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 295 | `S-BATTLE-field.png` | Wide | `assets/art/screens/battle_field.jpg` | 1600 x 900 | main | replaces code-drawn backdrop |
| 296 | `S-BATTLE-lair.png` | Wide | `assets/art/screens/battle_lair.jpg` | 1600 x 900 | main | replaces code-drawn backdrop |
| 297 | `S-BATTLE-siege.png` | Wide | `assets/art/screens/battle_siege.jpg` | 1600 x 900 | main | replaces code-drawn backdrop |
| 298 | `BO-rubble.png` | Square | `assets/art/battle/rubble.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 299 | `BO-crater.png` | Square | `assets/art/battle/crater.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 300 | `BO-wreck.png` | Square | `assets/art/battle/wreck.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 301 | `BO-ruin.png` | Square | `assets/art/battle/ruin.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 302 | `BO-bones.png` | Square | `assets/art/battle/bones.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 303 | `BO-siege_wall.png` | Square | `assets/art/battle/siege_wall.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 304 | `BO-siege_breach.png` | Square | `assets/art/battle/siege_breach.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 305 | `BO-siege_tower.png` | Square | `assets/art/battle/siege_tower.png` | 128 x 128 | PR #12 | new: obstacles on the tactical hex field (drawn as shapes today) |
| 306 | `SHEET-FX.png` | Square | sheet, see cells below | 128 to 256 px | PR #12 | new: battle effects (added with additive blending, so the black disappears) |

**Sheet cells**

- `SHEET-FX.png`: 1 `FX-muzzle_flash` → `assets/art/fx/FX-muzzle_flash.png`, 2 `FX-explosion` → `assets/art/fx/FX-explosion.png`, 3 `FX-flame` → `assets/art/fx/FX-flame.png`, 4 `FX-blood` → `assets/art/fx/FX-blood.png`, 5 `FX-holy_light` → `assets/art/fx/FX-holy_light.png`, 6 `FX-psychic_blue` → `assets/art/fx/FX-psychic_blue.png`, 7 `FX-waaagh_green` → `assets/art/fx/FX-waaagh_green.png`, 8 `FX-warp_purple` → `assets/art/fx/FX-warp_purple.png`, 9 `FX-heal` → `assets/art/fx/FX-heal.png`

## Part 8. Full screens

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 307 | `S-TITLE.png` | Wide | `assets/art/screens/title.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 308 | `S-HANDOVER.png` | Wide | `assets/art/screens/handover.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 309 | `S-SETUP.png` | Wide | `assets/art/screens/setup.jpg` | 1600 x 900 | main | new |
| 310 | `S-WEEK.png` | Wide | `assets/art/screens/week.jpg` | 1600 x 900 | main | new |
| 311 | `S-LEVEL.png` | Wide | `assets/art/screens/level_up.jpg` | 1600 x 900 | main | new |
| 312 | `S-SPAWN.png` | Wide | `assets/art/screens/spawn.jpg` | 1600 x 900 | main | new |
| 313 | `S-REVIVE.png` | Wide | `assets/art/screens/revive.jpg` | 1600 x 900 | main | new |
| 314 | `S-HERO.png` | Wide | `assets/art/screens/hero.jpg` | 1600 x 900 | main | new: hero screen backdrop |
| 315 | `S-BATTLE-sororitas.png` | Wide | `assets/art/screens/faction_sororitas.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 316 | `S-BATTLE-space_marines.png` | Wide | `assets/art/screens/faction_space_marines.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 317 | `S-BATTLE-orks.png` | Wide | `assets/art/screens/faction_orks.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 318 | `S-BATTLE-chaos.png` | Wide | `assets/art/screens/faction_chaos.jpg` | 1600 x 900 | main | replaces code-drawn screen |
| 319 | `S-VICTORY-sororitas.png` | Wide | `assets/art/screens/victory_sororitas.jpg` | 1600 x 900 | main | new |
| 320 | `S-VICTORY-space_marines.png` | Wide | `assets/art/screens/victory_space_marines.jpg` | 1600 x 900 | main | new |
| 321 | `S-VICTORY-orks.png` | Wide | `assets/art/screens/victory_orks.jpg` | 1600 x 900 | main | new |
| 322 | `S-VICTORY-chaos.png` | Wide | `assets/art/screens/victory_chaos.jpg` | 1600 x 900 | main | new |
| 323 | `S-DEFEAT.png` | Wide | `assets/art/screens/defeat.jpg` | 1600 x 900 | main | new |

## Part 9. Campaign: Crusade of Embers on Cindrael

| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |
|---|---|---|---|---|---|---|
| 324 | `CH-1-landfall.png` | Wide | `assets/art/screens/ch-1-landfall.jpg` | 1600 x 900 | PR #14 | new: chapter card art |
| 325 | `CH-2-ash_choirs.png` | Wide | `assets/art/screens/ch-2-ash_choirs.jpg` | 1600 x 900 | PR #14 | new: chapter card art |
| 326 | `CH-3-sanctorum.png` | Wide | `assets/art/screens/ch-3-sanctorum.jpg` | 1600 x 900 | PR #14 | new: chapter card art |
| 327 | `CH-4-cinder_forges.png` | Wide | `assets/art/screens/ch-4-cinder_forges.jpg` | 1600 x 900 | PR #14 | new: chapter card art |
| 328 | `CH-5-sleeping_ancient.png` | Wide | `assets/art/screens/ch-5-sleeping_ancient.jpg` | 1600 x 900 | PR #14 | new: chapter card art |
| 329 | `CH-6-black_hour.png` | Wide | `assets/art/screens/ch-6-black_hour.jpg` | 1600 x 900 | chapters 6-7 (planned) | new: chapter card art |
| 330 | `CH-7-crusade_of_embers.png` | Wide | `assets/art/screens/ch-7-crusade_of_embers.jpg` | 1600 x 900 | chapters 6-7 (planned) | new: chapter card art |
| 331 | `CMP-WORLD.png` | Wide | `assets/art/screens/campaign_world.jpg` | 1600 x 900 | PR #14 | new: campaign menu backdrop |


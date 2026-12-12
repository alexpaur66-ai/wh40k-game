# 0048: Spells seen and heard: every kind of power its own look, marks and sound

Date: 2026-12-12

Brief "Spells seen and heard" of the night of 12-13 December (Saša's yes to the overnight plan): a power should be recognisable on the battlefield by what it does. Each kind gets its own cast, travel, landing and lasting mark, and its own sound, in the colour family of its discipline; a burning unit visibly burns, a stunned one shows it, a ward and a guard stay visible while they last. No rule changes: `data/powers.json` and `scripts/core/powers.gd` are untouched.

## Before (main ba33bc2)
87 of the 96 powers work in battle (the other 9 only on the map). They had 33 different looks and sounds between them: **70 powers shared theirs with another**. Five sounds served them all (shrine 48 powers, warp_blast 18, chaos_gift 8, heal 7, explosion 6). Every blessing of a family showed that family's one "buff" sheet; a burn, a stun, a ward, a shield or a guard left nothing on the unit once the cast was over, except a word in the log.

## How a power is told apart now
`scripts/ui/fx_recipes.gd` (FxRecipes) works out a power's look from what its effect does (`kind_of`): how it **travels** (from its `target`), what **lands** (the strongest thing it does) and the **marks** it leaves, in its **family's colour**. `FxRecipes.POWERS` keeps an own look only for powers whose look tells them from others of their kind (Orbital Bombardment's lance and crater, Foot of Gork's stomp, the great scenes' powers and a few more); 15 entries that only repeated their family's look were removed.

**Families** (`FAMILY_COLOR`, by discipline; a list FxRecipes does not know takes its faction's): holy gold (Acts of Faith, Hymns and Rites), psychic blue (Librarius), command orange (Stratagems), Waaagh! green (Power of the Waaagh!, Da Boss's Orders), warp violet (Dark Hereticus, Dark Pacts and Prayers). Each family has its own cast sound (`pw_cast_<family>`), and the hero gathers the power (hostile) or a rising aura (friendly) in that colour.

**Travel** (`REACH`, `REACH_SFX`; drawn by `TacticalScene._power_travel`): a bolt flies to one foe; a touch runs a thread of light to one friend; a power on the hero flares about it (`land_self`); a line is a beam to the end of its length, each target struck as it passes (fire for burning lines); a chain leaps from foe to foe in turn, a spark at each (`land_chain`); an area burns a sigil on the ground the size of its radius, then falls outward from the aimed hex and scorches it; a nova rings out from the hero; a storm sweeps the field (lightning from above for blasts and stuns, rings on the ground for the rest); a wave rolls out from the hero to its own. Area, line, chain, nova, storm and wave each have a travel sound (`pw_area`, `pw_beam`, `pw_chain`, `pw_nova`, `pw_storm`, `pw_wave`).

**What lands** (`KIND_FX`): blast (the family's own blast, warp_blast or explosion), burn (a ring of fire, the warp's own fire for warp powers), stun (a thunderclap), drain (orbs fly back to the caster), curse, bless, ward (a divine shield), shield (a force dome), guard (a parry), acts again (time stops for a breath), turns powers aside (an implosion), wounds close (rising light), cleanse (a burst of feathers), revive (a beam from above; the holy and the Waaagh! families their own) and heal. Each has its own sound (`pw_burn`, `pw_stun`, `pw_drain`, `pw_curse`, `pw_bless`, `pw_ward`, `pw_shield`, `pw_guard`, `pw_again`, `pw_deny`, `pw_regen`, `pw_cleanse`; revive and heal keep theirs). A foe that turns a power aside shows the implosion instead of the hit. A blessing that adds something visible adds it after the glow (`BLESS_THEN`: burning shells, a parry for counter-blows and first strikes, a crit flash for armour piercing, blood for a price paid in wounds).

**Marks that last** (`scripts/ui/power_marks.gd`, PowerMarks, laid over the battlefield's units, under their number plates): burning (flames at the feet, as long as the burn lasts), stunned (stars about the head until the turn is lost), shield (a dome of force, brighter while the shield holds much), ward (a wall of glowing plates on the side facing the enemy), guarded (a gold chain from the hero who takes the blows, and a small kite shield), wounds closing (rising motes), turns powers aside (a turning ring of runes, its front over the unit), silenced (a seal), cursed (a turning sigil over the head and an ill smoke), blessed (a glow at the feet), bleeding (drops of blood), kept from death (a halo). Beside each unit a row of up to four small badges names the powers on it. Marks are set from the battle's events as they play and set again from the rules (`from_rules`: burns, stuns, shield left, powers still on the unit) whenever the battle waits for an order, so they never outlive the power.

## New sheets and sounds
- 19 battle sheets (`mark_burn`, `mark_burn_warp`, `mark_stun`, `mark_shield`, `mark_halo`, `mark_bleed`, `mark_curse`, `land_burn`, `land_burn_warp`, `land_stun`, `land_ward`, `land_guard`, `land_again`, `land_revive`, `land_regen`, `land_deny`, `land_cleanse`, `land_chain`, `land_self`) and 3 map sheets (`map_prepare_holy`, `map_prepare_warp`, `map_bless_town`) from pixelfx (MIT, commit 5294518, as decision 0018), listed in `tools/fx/sets/battle.json` and `map.json`. Most are baked in greys and take the family's colour when played (FxLayer's `tint`), so one sheet serves five families. 2.9 MB in `assets/fx`.
- 27 sounds synthesised by `tools/audio/power_sfx.py` (nothing sampled, nothing downloaded), written as OGG (`make_audio.py`, `sfx.OGG`) because the sound folder is over its size budget: 0.41 MB. `scripts/ui/audio.gd` now finds `<id>_NN.ogg` as well as `.wav`.
- Map powers: `FxRecipes.map_power(id)["sfx"]` gives a march, a teleport, a prayer before battle (Rites of Restoration, with its own rune circle) and a blessing on a stronghold (Blessings of the Faithful) their own sounds. `main._after_map_power` still plays shrine or warp_blast: changing that one line belongs to whoever holds `main.gd` (thread 3 tonight).

## After
82 different looks and sounds for the 87 battle powers. Ten powers share theirs in five pairs, and each pair does the same thing by the same reach in the same family: Aegis of the Emperor and Chorus of Spiritual Fortitude, Wrath of the Righteous and Psalm of Righteous Smiting, Verse of Holy Piety and Catechism of Repugnance, Warpath and Get Stuck In Ladz!, Prescience and Diabolic Strength. 26 sounds are in use (five before). Powers added later with no line in FxRecipes look like their kind.

## Tests and tools
- `tests/power_looks_tests.gd` (run by `run_tests.gd` as `test_power_looks`, 117 checks): every sheet FxRecipes can ask for is baked; every battle power has its cast, landing and travel sound and every map power its sound; each kind and reach has its own sheet and sound; two powers that do different things never look alike, at least four in five look like no other and at least 20 sounds are used; a new power looks like its kind; marks come and go with the events (a stun of two turns keeps its stars until both are lost) and with the rules.
- `tools/dev/power_looks.gd` prints the table below and the groups that still share a look (`-- md` for Markdown).
- `tools/dev/power_kinds.gd` stages 26 powers, one of each kind and reach, and takes stills through the cast and of the marks it leaves (`film=1` for every frame).

## Play-test F12
"Names cut in the turn order, orders lit before the battle starts" was already fixed on main by commit ac79bff (whole names on two lines, orders dimmed while the battle opens), merged with PR 52 on 2026-12-11. Checked again in tonight's stills.

## Which power shows what
"Travels" is the reach, "Lands" what lands, "Leaves" its marks; sheets are "what flies / what lands (+ what follows)"; sounds are cast, travel and landing.

| Discipline | Power | Travels | Lands | Leaves | Sheets (flies / lands) | Sounds |
|---|---|---|---|---|---|---|
| Acts of Faith | Aegis of the Emperor | wave | deny | deny | - / land_deny | pw_cast_holy, pw_wave, pw_deny |
| Acts of Faith | Blessed Radiance | nova | stun | stun | - / land_stun | pw_cast_holy, pw_nova, pw_stun |
| Acts of Faith | Divine Guidance | touch | bless | bless | - / pv_angel_feathers | pw_cast_holy, pw_bless |
| Acts of Faith | Divine Intervention | self | ward | ward, reprieve | - / land_ward | pw_cast_holy, pw_ward |
| Acts of Faith | Faith is Our Shield | wave | shield | shield | - / mark_shield | pw_cast_holy, pw_wave, pw_shield |
| Acts of Faith | Holy Fusillade | touch | again |  | - / land_again | pw_cast_holy, pw_again |
| Acts of Faith | Purge the Unclean | area | burn | burn | - / land_burn | pw_cast_holy, pw_area, pw_burn |
| Acts of Faith | Spirit of the Martyr | wave | revive |  | - / heal_holy | pw_cast_holy, pw_wave, revive |
| Acts of Faith | The Emperor's Wrath | line | blast |  | - / smite_holy | pw_cast_holy, pw_beam, explosion |
| Acts of Faith | The Passion | wave | bless | bless | - / cast_holy + landing | pw_cast_holy, pw_wave, pw_bless |
| Acts of Faith | Wrath of the Righteous | wave | bless | bless | - / cast_holy + land_guard | pw_cast_holy, pw_wave, pw_bless |
| Da Boss's Orders | Bigkilla Boss | self | regen | regen, bless | - / land_regen | pw_cast_waaagh, pw_regen |
| Da Boss's Orders | Breakin' 'Eads | wave | deny | deny | - / land_deny + land_cleanse | pw_cast_waaagh, pw_wave, pw_deny |
| Da Boss's Orders | Da Bigga Dey Iz | wave | bless | bless | - / buff_waaagh | pw_cast_waaagh, pw_wave, pw_bless |
| Da Boss's Orders | Get Stuck In, Ladz! | touch | bless | bless | - / buff_waaagh | pw_cast_waaagh, pw_bless |
| Da Boss's Orders | Hit 'Em Harder | touch | bless | bless | - / buff_waaagh + hit_crit | pw_cast_waaagh, pw_bless |
| Da Boss's Orders | More Dakka | wave | again |  | - / land_again | pw_cast_waaagh, pw_wave, pw_again |
| Da Boss's Orders | Unstoppable Green Tide | wave | revive |  | - / heal_green | pw_cast_waaagh, pw_wave, revive |
| Da Boss's Orders | WAAAGH! | wave | bless | bless | - / buff_waaagh + landing | pw_cast_waaagh, pw_wave, pw_bless |
| Dark Hereticus | Cursed Earth | area | burn | burn, curse | - / land_burn_warp | pw_cast_warp, pw_area, pw_burn |
| Dark Hereticus | Dark Flame | line | burn | burn | - / land_burn_warp | pw_cast_warp, pw_beam, pw_burn |
| Dark Hereticus | Death Hex | bolt | curse | curse | orb_warp / mark_warp + curse_warp | pw_cast_warp, pw_curse |
| Dark Hereticus | Delightful Agonies | wave | ward | ward, bless | - / land_ward | pw_cast_warp, pw_wave, pw_ward |
| Dark Hereticus | Diabolic Strength | touch | bless | bless | - / buff_warp | pw_cast_warp, pw_bless |
| Dark Hereticus | Gift of Chaos | bolt | blast |  | - / hands_warp + pv_blood_nova | pw_cast_warp, warp_blast |
| Dark Hereticus | Infernal Gaze | bolt | blast |  | orb_warp / burst_warp | pw_cast_warp, warp_blast |
| Dark Hereticus | Miasma of Pestilence | storm | curse | curse | - / miasma | pw_cast_warp, pw_storm, pw_curse |
| Dark Hereticus | Pact of Flesh | touch | bless | bless | - / buff_warp + hit_blood | pw_cast_warp, pw_bless |
| Dark Hereticus | Possession | self | shield | shield, silence, bless | - / pv_void_implosion | pw_cast_warp, pw_shield |
| Dark Hereticus | Prescience | touch | bless | bless | - / buff_warp | pw_cast_warp, pw_bless |
| Dark Hereticus | Warp Marked | bolt | curse | curse | orb_warp / curse_warp | pw_cast_warp, pw_curse |
| Dark Hereticus | Warptime | touch | again |  | - / land_again | pw_cast_warp, pw_again |
| Dark Hereticus | Weaver of Fates | wave | ward | ward | - / land_ward | pw_cast_warp, pw_wave, pw_ward |
| Dark Pacts and Prayers | Daemonforge | touch | bless | bless, bleed | - / buff_warp | pw_cast_warp, pw_bless |
| Dark Pacts and Prayers | Dark Apotheosis | self | ward | ward, bless | - / pv_void_implosion | pw_cast_warp, pw_ward |
| Dark Pacts and Prayers | Dark Pact | wave | bless | bless | - / buff_warp + hit_blood | pw_cast_warp, pw_wave, pw_bless |
| Dark Pacts and Prayers | Death to the False Emperor | wave | bless | bless | - / buff_warp | pw_cast_warp, pw_wave, pw_bless |
| Dark Pacts and Prayers | Hatred Eternal | wave | bless | bless | - / buff_warp + landing | pw_cast_warp, pw_wave, pw_bless |
| Dark Pacts and Prayers | Litany of Despair | nova | curse | curse | - / curse_warp | pw_cast_warp, pw_nova, pw_curse |
| Dark Pacts and Prayers | Soultearer Portent | nova | drain |  | - / hands_warp | pw_cast_warp, pw_nova, pw_drain |
| Dark Pacts and Prayers | The Long War | storm | curse | curse | - / curse_warp | pw_cast_warp, pw_storm, pw_curse |
| Dark Pacts and Prayers | Tide of Traitors | touch | revive |  | - / land_revive | pw_cast_warp, revive |
| Hymns and Rites | Catechism of Repugnance | wave | ward | ward | - / land_ward | pw_cast_holy, pw_wave, pw_ward |
| Hymns and Rites | Chorus of Spiritual Fortitude | wave | deny | deny | - / land_deny | pw_cast_holy, pw_wave, pw_deny |
| Hymns and Rites | Divine Ministration | touch | heal |  | - / heal_holy | pw_cast_holy, heal |
| Hymns and Rites | Final Redemption | touch | revive |  | - / raise_holy | pw_cast_holy, revive |
| Hymns and Rites | Light of the Emperor | wave | heal |  | - / heal_holy | pw_cast_holy, pw_wave, heal |
| Hymns and Rites | Litany of Enduring Faith | wave | regen | regen | - / land_regen | pw_cast_holy, pw_wave, pw_regen |
| Hymns and Rites | Psalm of Righteous Smiting | wave | bless | bless | - / cast_holy + land_guard | pw_cast_holy, pw_wave, pw_bless |
| Hymns and Rites | Pure Faith | wave | deny | deny | - / land_deny + land_cleanse | pw_cast_holy, pw_wave, pw_deny |
| Hymns and Rites | Refrain of Blazing Piety | wave | bless | bless | - / cast_holy + land_burn | pw_cast_holy, pw_wave, pw_bless |
| Hymns and Rites | Suffering and Sacrifice | touch | guard | guard | - / land_guard | pw_cast_holy, pw_guard |
| Hymns and Rites | Verse of Holy Piety | wave | ward | ward | - / land_ward | pw_cast_holy, pw_wave, pw_ward |
| Librarius | Force Dome | nova | shield | shield | - / mark_shield | pw_cast_psy, pw_nova, pw_shield |
| Librarius | Fury of the Ancients | line | blast |  | - / star_fall | pw_cast_psy, pw_beam, warp_blast |
| Librarius | Living Lightning | storm | blast |  | - / strike_psy | pw_cast_psy, pw_storm, warp_blast |
| Librarius | Machine Curse | bolt | stun | stun | orb_psy / land_stun | pw_cast_psy, pw_stun |
| Librarius | Might of Heroes | touch | ward | ward, bless | - / land_ward | pw_cast_psy, pw_ward |
| Librarius | Null Zone | storm | curse | curse | - / null_zone | pw_cast_psy, pw_storm, pw_curse |
| Librarius | Psychic Fortress | wave | deny | deny | - / land_deny | pw_cast_psy, pw_wave, pw_deny |
| Librarius | Psychic Scourge | bolt | drain |  | orb_psy / zap_psy | pw_cast_psy, pw_drain |
| Librarius | Quickening | self | again | bless | - / land_again | pw_cast_psy, pw_again |
| Librarius | Smite | bolt | blast |  | orb_psy / zap_psy | pw_cast_psy, warp_blast |
| Librarius | Storm of the Emperor's Wrath | storm | stun | stun | - / strike_psy + land_stun | pw_cast_psy, pw_storm, pw_stun |
| Librarius | The Avenger | line | burn | burn | - / land_burn | pw_cast_psy, pw_beam, pw_burn |
| Librarius | Unleash Rage | wave | bless | bless | - / buff_psy | pw_cast_psy, pw_wave, pw_bless |
| Librarius | Veil of Time | wave | ward | ward, bless | - / land_ward | pw_cast_psy, pw_wave, pw_ward |
| Librarius | Vortex of Doom | area | blast |  | - / vortex + blast_plasma | pw_cast_psy, pw_area, warp_blast |
| Power of the Waaagh! | 'Eadbanger | bolt | blast |  | - / burst_waaagh | pw_cast_waaagh, warp_blast |
| Power of the Waaagh! | Da Krunch | area | blast |  | - / stomp_gork | pw_cast_waaagh, pw_area, warp_blast |
| Power of the Waaagh! | Fists of Gork | self | bless | bless | - / buff_waaagh + hit_crit | pw_cast_waaagh, pw_bless |
| Power of the Waaagh! | Foot of Gork | area | stun | stun | - / stomp_gork + pv_ground_slam | pw_cast_waaagh, pw_area, pw_stun |
| Power of the Waaagh! | Frazzle | bolt | blast |  | orb_waaagh / zap_waaagh | pw_cast_waaagh, warp_blast |
| Power of the Waaagh! | Jabbin' Fingerz | chain | blast |  | - / zap_waaagh | pw_cast_waaagh, pw_chain, warp_blast |
| Power of the Waaagh! | Power Vomit | line | burn | burn | - / vomit + land_burn | pw_cast_waaagh, pw_beam, pw_burn |
| Power of the Waaagh! | Warpath | touch | bless | bless | - / buff_waaagh | pw_cast_waaagh, pw_bless |
| Power of the Waaagh! | Zzap | bolt | blast |  | - / strike_waaagh | pw_cast_waaagh, warp_blast |
| Stratagems | Armour of Contempt | touch | shield | shield | - / mark_shield | pw_cast_command, pw_shield |
| Stratagems | Combat Doctrines | wave | bless | bless | - / cast_command | pw_cast_command, pw_wave, pw_bless |
| Stratagems | Combat Revival | touch | revive |  | - / land_revive | pw_cast_command, revive |
| Stratagems | Hellfire Shells | touch | bless | bless | - / cast_command + land_burn | pw_cast_command, pw_bless |
| Stratagems | Honour the Chapter | touch | again |  | - / land_again | pw_cast_command, pw_again |
| Stratagems | Linebreaker Bombardment | area | blast |  | - / lance_orbital + pv_shrapnel | pw_cast_command, pw_area, explosion |
| Stratagems | Oath of Moment | bolt | curse | curse | - / mark_gold | pw_cast_command, pw_curse |
| Stratagems | Orbital Bombardment | area | blast |  | - / lance_orbital + pv_crater | pw_cast_command, pw_area, explosion |
| Stratagems | Rites of Battle | nova | bless | bless | - / cast_command | pw_cast_command, pw_nova, pw_bless |
| Stratagems | Transhuman Physiology | wave | ward | ward, deny | - / land_ward | pw_cast_command, pw_wave, pw_ward |

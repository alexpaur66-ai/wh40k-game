# The campaign: Crusade of Embers

Seven linked two-player chapters on the invented shrine world Cindrael. The story outline, and Saša's answers to its key choices, are in `/mnt/project-files/design/campaign-outline.md`. This folder holds the script and the map briefs, one file per chapter.

## Files

| File | What it is |
|---|---|
| `chapter-N-<name>.md` | One chapter: the story, the lore basis, the map brief, the map as built, and the full vignette script |
| `shared-texts.md` | Texts used in more than one chapter (camps that join a hero, the Chaos Lord's fall into Spawndom), and the endings |
| `guard-report.md` | How hard every guarded place on each map is for each faction, measured with the game's battle rules |
| `briefs/chapter-N.md` | The hand-written part of each chapter file (repository only) |

The chapter files are generated. The words the game shows are in `data/campaign_script.json`, the rules in `data/campaign.json`, and the maps come from `tools/campaign/make_maps.py`. After changing any of them, run:

```
python3 tools/campaign/make_maps.py
python3 tools/campaign/render_script.py --out /mnt/project-files/design/campaign
godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md
```

## Playing it

On the title screen choose **The campaign**. Two players pick two different factions and a sub-faction each, and may rename their hero. The campaign saves itself whenever a turn is handed over; **Continue the campaign** on the same screen carries on from there. The side panel shows the chapter's story objective, the Legends your hero holds, and a **Chronicle** button with everything your side has been told so far.

How it is built: `docs/decisions/0013-campaign.md`.

## Status

| # | Chapter | Script | Map | Playable in the game |
|---|---|---|---|---|
| 1 | Landfall | written | built | yes |
| 2 | The Ash Choirs | written | built | yes |
| 3 | The Sanctorum of Saint Ilsabet | written | built | yes |
| 4 | The Cinder Forges | written | built | yes |
| 5 | The Sleeping Ancient | written | built | yes |
| 6 | The Black Hour | written | built | yes |
| 7 | Crusade of Embers | not yet | not yet | not yet |

## How the story is told

- Each player sees only their own faction's texts, in that faction's voice: the Order's Hagiolater for the Sororitas, the Librarius battle record with Ezekar's notes for the Space Marines, Nizzit the grot for the Orks, Ahzrael's grimoire for Chaos.
- A text is two to five sentences. Chapter openings run a little longer than the outline's two to four, because they carry the set-up.
- **A long card is told in pages.** A card is made of such texts, and from chapter 4 on some cards are long. One that would stand taller than the window is split between paragraphs into pages of about equal length, with "Read on", "Back" and a page count. The Chronicle shows every card whole. The openings of chapter 6 are the longest so far, and no card of the campaign takes more than two pages.
- Many texts end with an extra paragraph that depends on who the other player is, so the two factions in play tell the story between them.
- From chapter 2 on, an opening starts with a paragraph for the player who won the last chapter or one for the player who lost it.
- **The Chaos story follows a Lord who becomes a Chaos Spawn.** In this game any level-up can turn a Chaos hero into a Spawn, and over seven chapters that is likely to happen to the campaign hero. When it does, the Chaos player reads "Paid in full" once, and from then on every Chaos text in which the Lord acts or speaks is replaced by a twin about what Ahzrael now leads on a chain. `render_script.py` refuses a Chaos text that has one of the two versions and not the other, and `render_script.py --look` lists the Chaos paragraphs that name the Lord and are shown either way.
- Tags in the briefs: **[canon]** published lore with its source, **[invented]** our own story, **[general knowledge, check]** setting vocabulary not checked against a source.

## Rules the script relies on

These are the readings of the outline the script was written to. Each is a number or a line in `data/campaign.json` and easy to change.

- **Who gets which opening.** From chapter 2 on, each opening has a paragraph for the player who won the previous chapter (took the last stronghold) and another for the player who lost it.
- **Story objective and Legend.** The objective is separate from winning the chapter. The first player to complete it gets the chapter's Legend, a relic the campaign hero keeps for the rest of the campaign (in chapter 5 a war machine that fights in the army). If nobody completes it, the chapter's winner takes the Legend, so every Legend always has a holder.
- **Holding a site** is checked when the holder's own turn begins, so the other player always has one turn to take it back. Chapter 3 asks for three such turns in a row; the other player is told on a card when the place is taken, and the side panel counts the turns left for both. A place of the story objective is lost with the hero who is beaten on it: it is nobody's until a hero walks in.
- **A hold can be counted from a given day.** The Null Spire of chapter 6 can be owned from the first week, and its three turns are counted only from day 15, when the Black Hour falls. Until then the side panel says when the count begins, and the other player gets no warning card. From day 15 on, a player whose turn begins while the other owns the Spire is told on a card, with the turns that are left.
- **A place can have a warden.** In chapter 4 the Chained One is bound to the Great Forge. It wakes when the Forge is taken and attacks the hero who stands there when the owner's next turn begins, before the objective is counted. The fight is settled by the quick-battle rules and shown to the player as a battle. A hero who wins has destroyed it for good; a beaten hero, or a Forge with no hero on it, loses the place, and the warden waits as strong as before. Both players are told what is coming: the one who takes the place at once, with a forecast of the fight, the other on a card ("It wakes") and in the side panel.
- **The places of a story objective are on both players' maps from day 1**, seen through the fog. Everything else has to be explored.
- **The companion** (Amalthea, Ezekar, Wazzdakka, Ahzrael) is not on the map at the start. The first hero of that class a player hires takes the companion's name.
- **Carry-over.** The campaign hero keeps level, experience, skills, Chaos boons and Legends. Armies, map bonuses and resources do not carry over. A level cap applies inside each chapter: 6, 9, 12, 15, 18, 21, and none in chapter 7.
- **Escorts of the same worth.** An ordinary game sizes a hero's escort by the weekly growth of the first unit, which makes it worth about 2,200 Requisition for the Sororitas and the Space Marines, about 1,800 for Chaos and about 900 for the Orks. In the campaign every faction's hero starts a chapter with the same worth instead: 2,200 Requisition in chapter 1 and 3,000 in chapter 2, 60% of it in the first unit and 40% in the second, then 3,800 in chapter 3, split 50, 30 and 20% over the first three units, then 4,600 in chapter 4, 5,400 in chapter 5 and 6,200 in chapter 6, each split 45, 30 and 25%. It is one line per chapter in `data/campaign.json` (`escort`); take the line out and the game's own escorts come back.
- **Camps that join.** Feral Orks join an Ork hero who beats them and the Turned join a Chaos hero, at half the camp's strength. A quarter of the Great Congregation of chapter 2 follows a Sororitas or Chaos hero who beats it, and a quarter of the Penitent of every beaten gate of chapter 3 follow a Sororitas hero. In chapter 4 a quarter of the keepers of a works gate or a forge door follow a Chaos hero, and a quarter of a scrap gate joins an Ork hero. In chapter 5 the same holds for a sluice gate and a sump tribe. In chapter 6 a quarter of the Ring Wardens of a beaten gap follow a Sororitas or Chaos hero. The Space Marines have no such camp; they lose the least against every guard.
- **A chapter can have one special rule.** Chapter 2 has the Vigil: every third day is dark, heroes move and see less, and whoever completes the story objective is spared. The chapter card states the rule, the side panel counts down to it, and the map is drawn dark on the day. Chapter 4's rule is its warden, the Chained One. Chapter 5's is the stair that mends. Chapter 6's is the Pall.
- **A dark that lies on every day, and deepens.** The Pall of chapter 6 costs heroes 3 movement and 1 sight from the first day, twice that from day 8 and three times that from day 15. It spares whoever owns the Null Spire, for as long as they own it, and it lifts for both players when the story objective is completed; both objective cards say so in their last line. Each player is told once when it deepens, and what it now costs them. The map is drawn darker at each step, and in full light for the owner of the Spire.
- **A guard can mend.** In an ordinary game a guarded place keeps its losses, so it can be worn down by one assault after another. The Sanctum Stair of chapter 5 is whole again after every failed assault, and the player is told so each time: it must be taken in one fight.
- **A Legend can be a unit.** The Ancient of chapter 5 joins the hero who won him, or the campaign hero, or the garrison of a stronghold if no army has room, and joins again at the start of every later chapter, even if he was destroyed in the last one. The card that announces the Legend says where he went.
- **Timed story moments.** A chapter can tell each player a text on a given day, on the first day of its special rule (the first Vigil), or when the other player takes the place the story objective asks them to hold ("They are inside", "It wakes"). A card for a given day can end with a line that says what the day changes in the rules ("The ringing stops" on day 15 of chapter 6).
- **What a place tells.** A named site shows its inscription once, to whoever captures it first. A site can also have a text in each faction's own voice, shown to each player the first time they capture it (the Sanctorum). The first camp of a kind that a player beats can have one too (the first Choir band, the first Penitent gate, the first Forge Door, in chapter 5 the first gun gallery, sump tribe and sluice gate, and in chapter 6 the first gap in the ring).
- **A text can depend on how a fight went.** In a chapter with a warden, a paragraph can be shown only while the warden stands or only once it is destroyed, and only if the reader's own campaign hero fell, or did not fall, in its last fight. So the player who lights the Great Forge reads the ending for a hero who stood or for one who was carried out, and a player who comes to the Forge second finds the wreck. In chapter 5 the fight that takes the stair is told the same way, and a campaign hero who is thrown back from the stair reads of it, once.
- **A text can look back at an earlier chapter's story objective**: whether this player completed it, the other player did, or nobody did. Holding a Legend does not say this, because a Legend that nobody won goes to the chapter's winner. Chapter 5 asks it about the Chained One, and chapter 6 about the Great Congregation, the Chained One and the Ancient.
- **No catch-up.** The loser of a chapter gets nothing extra. The player who moves first alternates from chapter to chapter.
- **The campaign's winner** is whoever wins chapter 7. The ending texts also look at who holds the Unburnt Hand, the Ancient and the Null Shard, and at how the campaign went.

## Names

All character and place names are our own. Three of them share or echo official names and were kept on Saša's decision of 3 Dec 2026: Warboss Grukk Skullsmasha (official: Grukk Face-Rippa), Weirdboy Wazzdakka (official: Wazdakka Gutsmek) and Sorcerer Ahzrael (official: Azrael of the Dark Angels). They are different characters.

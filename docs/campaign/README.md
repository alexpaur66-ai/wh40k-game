# The campaign: Crusade of Embers

Seven linked chapters on the invented shrine world Cindrael, for two players at one PC or for one person against the computer. The story outline, and Saša's answers to its key choices, are in `/mnt/project-files/design/campaign-outline.md`. This folder holds the script and the map briefs, one file per chapter.

## Files

| File | What it is |
|---|---|
| `chapter-N-<name>.md` | One chapter: the story, the lore basis, the map brief, the map as built, and the full vignette script. The file of chapter 7 also holds the campaign's endings |
| `shared-texts.md` | Texts used in more than one chapter (camps that join a hero, the Chaos Lord's fall into Spawndom) |
| `guard-report.md` | How hard every guarded place on each map is for each faction, measured with the game's quick battle |
| `computer-report.md` | The whole campaign played by two computer players, once for every two factions in each order: which chapters ended and when, who won, when the way between the strongholds was opened, who completed the story objective |
| `briefs/chapter-N.md` | The hand-written part of each chapter file (repository only) |

The chapter files are generated. The words the game shows are in `data/campaign_script.json`, the rules in `data/campaign.json`, and the maps come from `tools/campaign/make_maps.py`. After changing any of them, run:

```
python3 tools/campaign/make_maps.py
python3 tools/campaign/render_script.py --out /mnt/project-files/design/campaign
godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md
```

After changing a map or the computer player (`scripts/core/ai_player.gd`, `data/ai.json`), also run this one, which takes about five minutes, and read what it prints:

```
godot --headless --path . -s res://tools/campaign/computer_report.gd | grep -v "^Godot Engine" > docs/campaign/computer-report.md
```

`tools/campaign/hero_probe.gd` lets the two campaign heroes meet in the quick battle at a chapter's level, and says what a Legend changes in that fight. Its first lines list what it can be asked; `docs/decisions/0013-campaign.md` ("Measured again on main") was written from it.

## Playing it

On the title screen choose **The campaign**. Two players pick two different factions and a sub-faction each, and may rename their hero. One of the two can be given to the computer, at Easy, Normal or Hard; the other has to be a person. The campaign saves itself whenever a turn is handed over; **Continue the campaign** on the same screen carries on from there. The side panel shows the chapter's story objective, the Legends your hero holds, and a **Chronicle** button with everything your side has been told so far.

The campaign ends when the last stronghold of chapter 7 falls. Each player reads the ending of their own story, the loser first, and a closing card names the winner and counts the chapters that each player won. A finished campaign can be opened again with **Continue the campaign**, and tells its endings once more.

**Against the computer** the screen is the person's from the first day to the last: their bars, their side panel, their chronicle. Nothing is told to the computer. No card waits for it, it keeps no chronicle, a place's inscription stays for the person, and the campaign ends on one ending, the person's. In every second chapter the computer moves first: the person reads the chapter card and their opening, and then watches the computer's first move from their own side of the map. The campaign also saves itself when the computer's turn begins, so one left at that moment carries on with the computer's move.

The computer plays a chapter as it plays any other map (`docs/ai-opponent.md`): it explores, purges the guards of a pass when the fight is safe enough, marches through, searches for the other stronghold from the day it may attack one, and storms it when it likes its chances. It knows nothing of a chapter's story objective, Legend or special rule, and completes an objective only where the place is worth something to it as a place. `computer-report.md` shows how two computers get through all seven chapters.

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
| 7 | Crusade of Embers | written | built | yes |

## How the story is told

- Each player sees only their own faction's texts, in that faction's voice: the Order's Hagiolater for the Sororitas, the Librarius battle record with Ezekar's notes for the Space Marines, Nizzit the grot for the Orks, Ahzrael's grimoire for Chaos.
- A text is two to five sentences. Chapter openings run a little longer than the outline's two to four, because they carry the set-up.
- **A long card is told in pages.** A card is made of such texts, and from chapter 4 on some cards are long. One that would stand taller than the window is split between paragraphs into pages of about equal length, with "Read on", "Back" and a page count. The Chronicle shows every card whole. The openings of chapter 6 are the longest cards of the campaign (up to about 850 words), and the victories among the endings run to about 800. No card takes more than two pages.
- Many texts end with an extra paragraph that depends on who the other player is, so the two factions in play tell the story between them.
- From chapter 2 on, an opening starts with a paragraph for the player who won the last chapter or one for the player who lost it.
- **The Chaos story follows a Lord who becomes a Chaos Spawn.** In this game any level-up can turn a Chaos hero into a Spawn, and over seven chapters that is likely to happen to the campaign hero. When it does, the Chaos player reads "Paid in full" once, and from then on every Chaos text in which the Lord acts or speaks is replaced by a twin about what Ahzrael now leads on a chain. `render_script.py` refuses a Chaos text that has one of the two versions and not the other, and `render_script.py --look` lists the Chaos paragraphs that name the Lord and are shown either way.
- **The campaign ends on two cards**, or on one against the computer: only a person's ending is told. Each faction's story has a name ("The Pilgrimage of Embers", "The Debt of the Ancient", "Da Big Fizz", "The Eighth Hour") and two endings under it, a victory and a defeat. The loser's is told first. Each ending is put together from what this campaign did: who answered the Null Spire or whether nobody did, who holds the Unburnt Hand and the Ancient, whether the Chained One was destroyed, what became of the Chaos Lord, how the chapters went and how the hero came through them.
- **A card can be headed by a line of its own** in place of the narrator's usual one, and that line can depend on the state of the campaign. The defeat of Chaos is the one card that uses it: it is headed "From the grimoire of Ahzrael" if the Lord has become a Spawn, and "Written in the grimoire of Ahzrael, in another hand" if he has not.
- Tags in the briefs: **[canon]** published lore with its source, **[invented]** our own story, **[general knowledge, check]** setting vocabulary not checked against a source.

## Rules the script relies on

These are the readings of the outline the script was written to. Each is a number or a line in `data/campaign.json` and easy to change.

- **Who gets which opening.** From chapter 2 on, each opening has a paragraph for the player who won the previous chapter (took the last stronghold) and another for the player who lost it.
- **Story objective and Legend.** The objective is separate from winning the chapter. The first player to complete it gets the chapter's Legend, a relic the campaign hero keeps for the rest of the campaign (in chapter 5 a war machine that fights in the army). If nobody completes it, the chapter's winner takes the Legend, so every Legend always has a holder. Chapter 7 has no story objective and gives no Legend: all it asks for is the enemy's last stronghold.
- **Holding a site** is checked when the holder's own turn begins, so the other player always has one turn to take it back. Chapter 3 asks for three such turns in a row; the other player is told on a card when the place is taken, and the side panel counts the turns left for both. A place of the story objective is lost with the hero who is beaten on it: it is nobody's until a hero walks in.
- **A hold can be counted from a given day.** The Null Spire of chapter 6 can be owned from the first week, and its three turns are counted only from day 15, when the Black Hour falls. Until then the side panel says when the count begins, and the other player gets no warning card. From day 15 on, a player whose turn begins while the other owns the Spire is told on a card, with the turns that are left.
- **A place can have a warden.** In chapter 4 the Chained One is bound to the Great Forge. It wakes when the Forge is taken and attacks the hero who stands there when the owner's next turn begins, before the objective is counted. The fight is settled by the quick-battle rules and shown to the player as a battle. A hero who wins has destroyed it for good; a beaten hero, or a Forge with no hero on it, loses the place, and the warden waits as strong as before. Both players are told what is coming: the one who takes the place at once, with a forecast of the fight, the other on a card ("It wakes") and in the side panel.
- **The places of a story objective are on both players' maps from day 1**, seen through the fog. Everything else has to be explored.
- **The companion** (Amalthea, Ezekar, Wazzdakka, Ahzrael) is not on the map at the start. The first hero of that class a player hires takes the companion's name.
- **Carry-over.** The campaign hero keeps level, experience, skills, Chaos boons and Legends. Armies, map bonuses and resources do not carry over. What a hero keeps of powers and relics is one line, `"carry"`: as it stands, the powers learned (with the hall studied in and the powers held back) and the relics worn come along, and the pack stays behind. The chapter's card says so before the chapter begins, and the result card says it again. A Lord who has become a Spawn keeps no power and wears nothing. A level cap applies inside each chapter: 6, 9, 12, 15, 18, 21, and none in chapter 7.
- **Escorts of the same worth.** An ordinary game sizes a hero's escort by the weekly growth of the first unit, which makes it worth about 2,200 Requisition for the Sororitas and the Space Marines, about 1,800 for Chaos and about 900 for the Orks. In the campaign every faction's hero starts a chapter with the same worth instead: 2,200 Requisition in chapter 1 and 3,000 in chapter 2, 60% of it in the first unit and 40% in the second, then 3,800 in chapter 3, split 50, 30 and 20% over the first three units, then 4,600 in chapter 4, 5,400 in chapter 5, 6,200 in chapter 6 and 7,000 in chapter 7, each split 45, 30 and 25%. It is one line per chapter in `data/campaign.json` (`escort`); take the line out and the game's own escorts come back.
- **Camps that join.** Feral Orks join an Ork hero who beats them and the Turned join a Chaos hero, at half the camp's strength. A quarter of the Great Congregation of chapter 2 follows a Sororitas or Chaos hero who beats it, and a quarter of the Penitent of every beaten gate of chapter 3 follow a Sororitas hero. In chapter 4 a quarter of the keepers of a works gate or a forge door follow a Chaos hero, and a quarter of a scrap gate joins an Ork hero. In chapter 5 the same holds for a sluice gate and a sump tribe. In chapter 6 a quarter of the Ring Wardens of a beaten gap follow a Sororitas or Chaos hero. In chapter 7 a quarter of a Garrison Redoubt follows a Chaos hero and a quarter of a Feral Stockade joins an Ork hero. The Space Marines have no such camp; they lose the least against every guard.
- **A chapter can have one special rule.** Chapter 2 has the Vigil: every third day is dark, heroes move and see less, and whoever completes the story objective is spared. The chapter card states the rule, the side panel counts down to it, and the map is drawn dark on the day. Chapter 4's rule is its warden, the Chained One. Chapter 5's is the stair that mends. Chapter 6's is the Pall. Chapter 7 has none.
- **A dark that lies on every day, and deepens.** The Pall of chapter 6 costs heroes 3 movement and 1 sight from the first day, twice that from day 8 and three times that from day 15. It spares whoever owns the Null Spire, for as long as they own it, and it lifts for both players when the story objective is completed; both objective cards say so in their last line. Each player is told once when it deepens, and what it now costs them. The map is drawn darker at each step, and in full light for the owner of the Spire.
- **A guard can mend.** In an ordinary game a guarded place keeps its losses, so it can be worn down by one assault after another. The Sanctum Stair of chapter 5 is whole again after every failed assault, and the player is told so each time: it must be taken in one fight.
- **A Legend can be a unit.** The Ancient of chapter 5 joins the hero who won him, or the campaign hero, or the garrison of a stronghold if no army has room, and joins again at the start of every later chapter, even if he was destroyed in the last one. The card that announces the Legend says where he went.
- **Timed story moments.** A chapter can tell each player a text on a given day, on the first day of its special rule (the first Vigil), or when the other player takes the place the story objective asks them to hold ("They are inside", "It wakes"). A card for a given day can end with a line that says what the day changes in the rules ("The ringing stops" on day 15 of chapter 6). "The eighth day" of chapter 7 changes nothing in the rules: each side takes stock, a week into the last war. A chapter that ends before its day comes never shows the card.
- **What a place tells.** A named site shows its inscription once, to whoever captures it first. A site can also have a text in each faction's own voice, shown to each player the first time they capture it (the Sanctorum). The first camp of a kind that a player beats can have one too (the first Choir band, the first Penitent gate, the first Forge Door, in chapter 5 the first gun gallery, sump tribe and sluice gate, in chapter 6 the first gap in the ring, and in chapter 7 the first redoubt and the first stockade).
- **Places come back.** The map of chapter 7 is the northern half of Cindrael, from the Sanctorum to the forge-hive. Nine of its named places stood on the maps of chapters 1 to 4 (the Pilgrim's Gate, the Candle Mile, the Kneeling Stone, the Hymnal Wall, the Lantern Stair, the Field of Staves, the Last Well, the Muster Square and the Iron Graves), and each carries a new inscription for the last chapter. The Sanctorum has a new text in each faction's voice, and so has the Stair Head, which is new on this map: the head of the stair to the vault of chapter 5.
- **A text can depend on how a fight went.** In a chapter with a warden, a paragraph can be shown only while the warden stands or only once it is destroyed, and only if the reader's own campaign hero fell, or did not fall, in its last fight. So the player who lights the Great Forge reads the ending for a hero who stood or for one who was carried out, and a player who comes to the Forge second finds the wreck. In chapter 5 the fight that takes the stair is told the same way, and a campaign hero who is thrown back from the stair reads of it, once.
- **A text can look back at an earlier chapter's story objective**: whether this player completed it, the other player did, or nobody did. Holding a Legend does not say this, because a Legend that nobody won goes to the chapter's winner. Chapter 5 asks it about the Chained One, chapter 6 about the Great Congregation, the Chained One and the Ancient, and chapter 7 and the endings about the Chained One and the Null Spire.
- **No catch-up.** The loser of a chapter gets nothing extra. The player who moves first alternates from chapter to chapter, and has the first move and nothing else: on their first day both players have the starting resources and one day's income, counted for the campaign hero as carried over and for the Legends held, and both see what their hero and stronghold have in sight.
- **The campaign's winner** is whoever wins chapter 7, whatever the count of chapters before it. The chapter card says so before the first turn, the side panel keeps a line about it, and the closing card says it again when the winner has won fewer chapters than the loser.
- **What the endings count.** Besides the Legends and the story objectives, a text can ask how many chapters the reader has won (the endings tell a campaign with all seven, with four or more, and with three or fewer), how often the reader's campaign hero has fallen in battle over the whole campaign (the Canoness's endings turn on three), and whether the hero has reached the level that earns a title. That level is 20 (`title_level` in `data/campaign.json`), the cap of chapter 6 less one, so it can be reached before the last chapter begins. It makes the Captain Master of the Relief and the Warboss the Prophet of da Fizz, and it decides which of the ends of the Chaos story is told.
- **Fair maps.** Every map is its own mirror image under a half turn: a hex and its mirror image cost the same to cross, and whatever stands on one half has its twin on the other. They need not look the same, so the map of chapter 7 has hills and crags in its north and ruins and burning rifts in its south. The places of a story objective have no twin. One more place may stand alone on the middle hex if it has neither guards nor loot (the Candle Mile of chapter 7).

## Names

All character and place names are our own. Three of them share or echo official names and were kept on Saša's decision of 3 Dec 2026: Warboss Grukk Skullsmasha (official: Grukk Face-Rippa), Weirdboy Wazzdakka (official: Wazdakka Gutsmek) and Sorcerer Ahzrael (official: Azrael of the Dark Angels). They are different characters.

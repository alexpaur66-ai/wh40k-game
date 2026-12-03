# The campaign: Crusade of Embers

Seven linked two-player chapters on the invented shrine world Cindrael. The story outline, and Saša's answers to its key choices, are in `/mnt/project-files/design/campaign-outline.md`. This folder holds the script and the map briefs, one file per chapter.

## Files

| File | What it is |
|---|---|
| `chapter-N-<name>.md` | One chapter: the story, the lore basis, the map brief, the map as built, and the full vignette script |
| `shared-texts.md` | Texts used in more than one chapter, and the endings |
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
| 2 | The Ash Choirs | not yet | not yet | not yet |
| 3 | The Sanctorum of Saint Ilsabet | not yet | not yet | not yet |
| 4 | The Cinder Forges | not yet | not yet | not yet |
| 5 | The Sleeping Ancient | not yet | not yet | not yet |
| 6 | The Black Hour | not yet | not yet | not yet |
| 7 | Crusade of Embers | not yet | not yet | not yet |

## How the story is told

- Each player sees only their own faction's texts, in that faction's voice: the Order's Hagiolater for the Sororitas, the Librarius battle record with Ezekar's notes for the Space Marines, Nizzit the grot for the Orks, Ahzrael's grimoire for Chaos.
- A text is two to five sentences. Chapter openings run a little longer than the outline's two to four, because they carry the set-up.
- Many texts end with an extra paragraph that depends on who the other player is, so the two factions in play tell the story between them.
- Tags in the briefs: **[canon]** published lore with its source, **[invented]** our own story, **[general knowledge, check]** setting vocabulary not checked against a source.

## Rules the script relies on

These are the readings of the outline the script was written to. Each is a number or a line in `data/campaign.json` and easy to change.

- **Who gets which opening.** From chapter 2 on, each chapter has two openings per faction. The player who won the previous chapter (took the last stronghold) gets the first, the other player the second.
- **Story objective and Legend.** The objective is separate from winning the chapter. The first player to complete it gets the chapter's Legend, a relic the campaign hero keeps for the rest of the campaign. If nobody completes it, the chapter's winner takes the Legend, so every Legend always has a holder.
- **Holding a site** is checked when the holder's own turn begins, so the other player always has one turn to take it back.
- **The places of a story objective are on both players' maps from day 1**, seen through the fog. Everything else has to be explored.
- **The companion** (Amalthea, Ezekar, Wazzdakka, Ahzrael) is not on the map at the start. The first hero of that class a player hires takes the companion's name.
- **Carry-over.** The campaign hero keeps level, experience, skills, Chaos boons and Legends. Armies, map bonuses and resources do not carry over. A level cap applies inside each chapter: 6, 9, 12, 15, 18, 21, and none in chapter 7.
- **No catch-up.** The loser of a chapter gets nothing extra. The player who moves first alternates from chapter to chapter.
- **The campaign's winner** is whoever wins chapter 7. The ending texts also look at who holds the Unburnt Hand, the Ancient and the Null Shard, and at how the campaign went.

## Names

All character and place names are our own. Three of them share or echo official names and were kept on Saša's decision of 3 Dec 2026: Warboss Grukk Skullsmasha (official: Grukk Face-Rippa), Weirdboy Wazzdakka (official: Wazdakka Gutsmek) and Sorcerer Ahzrael (official: Azrael of the Dark Angels). They are different characters.

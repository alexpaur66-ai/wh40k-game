#!/usr/bin/env python3
"""Renders the campaign script and briefs into readable Markdown, one file per chapter.

The story texts live in data/campaign_script.json and the rules in data/campaign.json;
docs/campaign/briefs/chapter-N.md holds the hand-written brief of each chapter. This tool
joins them (and the map as built) so the document people read always matches the game.

Run from the repo root:
    python3 tools/campaign/render_script.py            # writes docs/campaign/chapter-*.md
    python3 tools/campaign/render_script.py --out DIR  # also copies them (and the README) to DIR
It also checks the script: every faction has every text, placeholders and conditions are
known, a place told when it is first sighted is on the chapter's map, every timed event
has both a trigger and texts, a chapter with a warden says what
its victory looks like, and every Chaos paragraph written for a Lord who is still a man
has a twin for one who has become a Chaos Spawn.
    python3 tools/campaign/render_script.py --look     # also lists the Chaos paragraphs that name
                                                       # the Lord and are shown either way, to be
                                                       # read with both a man and a Spawn in mind
"""
import json
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(__file__))
from make_maps import travel  # noqa: E402

FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]
PLACEHOLDERS = {"hero", "companion", "sub", "enemy_sub", "foe", "Foe", "foe_leader", "Foe_leader", "enemy_hero", "god"}
CONDITIONS = {"enemy", "sub", "enemy_sub", "absent", "present", "holds", "enemy_holds", "won_last", "min_level", "min_deaths", "max_deaths", "min_wins", "max_wins", "titled",
              "spawn", "enemy_spawn", "warden", "fell", "did", "enemy_did", "nobody_did"}
NUMBER_WORDS = ["One", "Two", "Three", "Four", "Five", "Six", "Seven"]
TERRAIN = {".": "ash plain", "=": "road", "r": "hive ruins", "h": "hills", "#": "crags (impassable)", "~": "burning sludge (impassable)"}

problems = []
looks = []
warden_now = None  # the warden of the chapter being rendered: its texts may ask about it
chapter_now = None  # the chapter being rendered: its texts may ask how its fight went, and about earlier chapters


def load(path):
    with open(path) as f:
        return json.load(f)


campaign = load("data/campaign.json")
script = load("data/campaign_script.json")
factions = load("data/factions.json")
subfactions = load("data/subfactions.json")
units = load("data/units.json")
artifact_rules = load("data/artifacts.json").get("rules", {})
units.update(campaign.get("units", {}))
world = load("data/world.json")
objects = dict(world["objects"])
objects.update(campaign.get("objects", {}))


def faction_name(fid):
    return factions[fid]["name"]


def id_names(value, table):
    ids = value if isinstance(value, list) else [value]
    return " or ".join(table(i) for i in ids)


def sub_name(sid):
    for f in subfactions.values():
        if isinstance(f, dict) and sid in f:
            return f[sid]["name"]
    problems.append("unknown sub-faction id %r" % sid)
    return sid


def legend_name(lid):
    if lid not in campaign["legends"]:
        problems.append("unknown Legend id %r" % lid)
        return lid
    return campaign["legends"][lid]["name"]


def condition_text(cond):
    parts = []
    for k, v in cond.items():
        if k not in CONDITIONS:
            problems.append("unknown condition %r" % k)
        if k == "enemy":
            parts.append("the other player is the " + id_names(v, faction_name))
        elif k == "sub":
            parts.append("this player chose " + id_names(v, sub_name))
        elif k == "enemy_sub":
            parts.append("the other player chose " + id_names(v, sub_name))
        elif k == "absent":
            parts.append("nobody plays the " + id_names(v, faction_name))
        elif k == "present":
            parts.append("somebody plays the " + id_names(v, faction_name))
        elif k == "holds":
            parts.append("this player holds " + legend_name(v))
        elif k == "enemy_holds":
            parts.append("the other player holds " + legend_name(v))
        elif k == "won_last":
            parts.append("this player %s the previous chapter" % ("won" if v else "lost"))
        elif k == "min_level":
            parts.append("the campaign hero is level %d or higher" % v)
        elif k == "min_deaths":
            parts.append("the campaign hero has fallen %d times or more" % v)
        elif k == "max_deaths":
            parts.append("the campaign hero has fallen %s" % ("%d times or fewer" % v if v else "not once"))
        elif k == "min_wins":
            total = campaign.get("chapters_total", len(campaign["chapters"]))
            parts.append("this player has won %s" % ("every chapter" if v >= total else "%d chapters or more" % v))
        elif k == "max_wins":
            parts.append("this player has won %d chapters or fewer" % v)
        elif k == "titled":
            parts.append("the campaign hero %s reached level %d" % ("has" if v else "has not", campaign["title_level"]))
        elif k == "spawn":
            parts.append("the Chaos Lord %s become a Chaos Spawn" % ("has" if v else "has not"))
        elif k == "enemy_spawn":
            parts.append("the other player's Chaos Lord %s become a Chaos Spawn" % ("has" if v else "has not"))
        elif k == "fell" and warden_now is None:
            ob = (chapter_now or {}).get("objective", {})
            if ob.get("type") != "defeat":
                problems.append("condition 'fell' in a text outside a chapter with a warden or a place to defeat")
                continue
            parts.append("this player's campaign hero %s in the fight for the %s" % ("fell" if v else "did not fall", objects[ob["lair"]]["name"]))
        elif k in ("warden", "fell"):
            if warden_now is None:
                problems.append("condition %r in a text outside a chapter with a warden" % k)
                continue
            if k == "warden":
                parts.append("%s %s" % (within(warden_now["name"]), "is not yet destroyed" if v else "has been destroyed"))
            else:
                parts.append("this player's campaign hero %s in the last fight with %s" % ("fell" if v else "did not fall", within(warden_now["name"])))
        elif k in ("did", "enemy_did", "nobody_did"):
            parts.append(deed_text(k, v))
    return ", and ".join(parts)


def deed_text(kind, chapter_id):
    """The conditions that ask who completed the story objective of an earlier chapter."""
    ids = [ch["id"] for ch in campaign["chapters"]]
    if chapter_id not in ids:
        problems.append("condition %r names an unknown chapter %r" % (kind, chapter_id))
        return "?"
    ch = campaign["chapters"][ids.index(chapter_id)]
    if "objective" not in ch:
        problems.append("condition %r names chapter %r, which has no story objective" % (kind, chapter_id))
        return "?"
    if chapter_now is not None and ids.index(chapter_id) >= ids.index(chapter_now["id"]):
        problems.append("condition %r in chapter %r asks about %r, which is not an earlier chapter" % (kind, chapter_now["id"], chapter_id))
    who = {"did": "this player completed", "enemy_did": "the other player completed", "nobody_did": "nobody completed"}[kind]
    return "%s the story objective of chapter %d (%s)" % (who, ids.index(chapter_id) + 1, ch["objective"]["title"].lower())


def check_text(text, where):
    for name in re.findall(r"\{(\w+)\}", text):
        if name not in PLACEHOLDERS:
            problems.append("%s: unknown placeholder {%s}" % (where, name))
    if "—" in text or "–" in text:
        problems.append("%s: contains a dash character the game font may lack" % where)


def render_text(value, where):
    """A text is a string or a list of paragraphs; a paragraph may carry a condition."""
    out = []
    parts = value if isinstance(value, list) else [value]
    for part in parts:
        if isinstance(part, dict) and "by" in part and "text" in part and "if" not in part:
            # A card with its own narrator's line, which may itself depend on conditions.
            for by in part["by"] if isinstance(part["by"], list) else [part["by"]]:
                if isinstance(by, dict):
                    out.append("*(Only if %s, the card is headed: %s)*" % (condition_text(by["if"]), by["text"]))
                else:
                    out.append("*(The card is headed: %s)*" % by)
            out.extend(render_text(part["text"], where))
            continue
        if isinstance(part, dict):
            check_text(part["text"], where)
            out.append("- *Only if %s:* %s" % (condition_text(part["if"]), part["text"]))
        else:
            check_text(part, where)
            out.append(part)
    return out


def check_spawn_twins(value, where):
    """A Chaos Lord may be a Chaos Spawn by now. A paragraph for one case needs its twin."""
    parts = value if isinstance(value, list) else [value]
    seen = {}
    for part in parts:
        if isinstance(part, dict) and "by" in part and "if" not in part:
            check_spawn_twins(part["text"], where)
            continue
        cond = part.get("if", {}) if isinstance(part, dict) else {}
        text = part["text"] if isinstance(part, dict) else part
        if "spawn" in cond:
            rest = json.dumps({k: v for k, v in cond.items() if k != "spawn"}, sort_keys=True)
            seen.setdefault(rest, []).append(bool(cond["spawn"]))
        elif re.search(r"\b[Mm]y lord\b|\{hero\}", text):
            looks.append("%s: %s" % (where, text[:90]))
    for rest, values in seen.items():
        if values.count(True) != values.count(False):   # a text may hold several such pairs
            problems.append("%s: a paragraph with a 'spawn' condition has no twin for the other case (other conditions: %s)" % (where, rest))


def by_faction(block, where, heading_level="####"):
    lines = []
    for fid in FACTIONS:
        if fid not in block:
            problems.append("%s: no text for %s" % (where, fid))
            continue
        if fid == "chaos":
            check_spawn_twins(block[fid], "%s/%s" % (where, fid))
        lines.append("%s %s" % (heading_level, faction_name(fid)))
        lines.append("")
        if not (isinstance(block[fid], dict) and "by" in block[fid]):
            lines.append("*%s*" % campaign["factions"][fid]["narrator"])
            lines.append("")
        for para in render_text(block[fid], "%s/%s" % (where, fid)):
            lines.append(para)
            lines.append("")
    return lines


def army_text(stacks, boss_pct=0):
    """The guards; a boss set to its chapter (boss_pct) says how strong it is."""
    return ", ".join("%d %s%s" % (n, units[u]["name"], " at %d%% strength" % (100 + boss_pct) if boss_pct and units[u].get("boss") else "") for u, n in stacks)


def loot_text(loot):
    names = {"req": "Requisition", "prom": "Promethium", "relics": "Relics"}
    return ", ".join("%d %s" % (v, "Relic" if k == "relics" and v == 1 else names.get(k, k)) for k, v in loot.items())


def render_map(map_id):
    path = "data/maps/%s.json" % map_id
    if not os.path.exists(path):
        return ["*The map `%s` is not built yet.*" % map_id]
    m = load(path)
    rows = m["rows"]
    towns = [tuple(o["pos"]) for o in m["objects"] if o["type"] == "town"]
    dist = [travel(rows, t) for t in towns]
    marks = {}
    for o in m["objects"]:
        kind = "town" if o["type"] == "town" else objects[o["type"]]["kind"]
        marks[tuple(o["pos"])] = {"town": "T", "site": "S", "shrine": "+", "cache": "c", "lair": "L"}[kind]
    lines = ["`%s`, %d by %d hexes. North is up; odd rows sit half a hex to the right." % (map_id, m["width"], m["height"]), "", "```"]
    for r, row in enumerate(rows):
        lines.append((" " if r & 1 else "") + " ".join(marks.get((c, r), ch) for c, ch in enumerate(row)))
    lines.append("```")
    lines.append("")
    lines.append("Legend: T stronghold, S site to capture, + shrine a hero visits once, c supply cache, L guarded lair, " + ", ".join("`%s` %s" % (k, v) for k, v in TERRAIN.items()) + ".")
    lines.append("")
    lines.append("| Object | Hex | Guards | Loot or effect | Travel cost from stronghold 1 / 2 |")
    lines.append("|---|---|---|---|---|")
    for o in sorted(m["objects"], key=lambda o: dist[0].get(tuple(o["pos"]), 0)):
        pos = tuple(o["pos"])
        if o["type"] == "town":
            name, effect = "Stronghold of player %d" % (o["player"] + 1), ""
        else:
            d = objects[o["type"]]
            name = d["name"]
            effect = d.get("text", "")
            if o.get("loot"):
                effect = "Loot: %s." % loot_text(o["loot"]) if d["kind"] != "lair" else "Loot: %s. %s" % (loot_text(o["loot"]), effect)
        if o.get("artifact"):
            effect += " Holds %s." % artifact_rules.get("pool_names", {}).get(o["artifact"], "a relic")
        lines.append("| %s | %d, %d | %s | %s | %d / %d |" % (name, pos[0], pos[1], army_text(o.get("guards", []), o.get("boss_pct", 0)), effect.strip(), dist[0][pos], dist[1][pos]))
    lines.append("")
    lines.append("Travel cost is in movement points: a hero has 18 a day before skills, road costs 1 a hex, ash plain 2, ruins and hills 3. Stronghold to stronghold is %d." % dist[0][towns[1]])
    return lines


def render_chapter(n, ch):
    global warden_now, chapter_now
    warden_now = ch.get("rules", {}).get("warden")
    chapter_now = ch
    try:
        return render_chapter_text(n, ch)
    finally:
        warden_now = None
        chapter_now = None


def render_chapter_text(n, ch):
    sc = script["chapters"].get(ch["id"])
    lines = ["# Chapter %s: %s" % (NUMBER_WORDS[n], ch["title"]), ""]
    lines.append("*Campaign \"%s\", chapter %d of %d. This file is generated by `tools/campaign/render_script.py` from the brief in `docs/campaign/briefs/`, the texts in `data/campaign_script.json` and the rules in `data/campaign.json`. Edit those, not this file.*" % (campaign["title"], n + 1, campaign.get("chapters_total", len(campaign["chapters"]))))
    lines.append("")
    brief = "docs/campaign/briefs/chapter-%d.md" % (n + 1)
    if os.path.exists(brief):
        lines.append(open(brief).read().strip())
        lines.append("")
    lines.append("## The map as built")
    lines.append("")
    lines.extend(render_map(ch["map"]))
    lines.append("")
    if sc is None:
        lines.append("*The script of this chapter is not written yet.*")
        return "\n".join(lines) + "\n"
    where = ch["id"]
    lines.append("## The script")
    lines.append("")
    lines.append("How to read it: each player sees only their own faction's texts, on a card, at the moment named in the heading. A line that starts with *Only if* is added as its own paragraph when the condition is true. Words in braces are filled in by the game: `{hero}` is the campaign hero's name, `{companion}` the story companion, `{sub}` and `{enemy_sub}` the chosen sub-factions, `{foe}` what this narrator calls the other side.")
    lines.append("")
    lines.append("### Chapter card (both players, before the first turn)")
    lines.append("")
    lines.append("> %s" % sc["epigraph"])
    lines.append("> *%s*" % sc["epigraph_source"])
    lines.append("")
    lines.append(sc["situation"])
    check_text(sc["epigraph"] + sc["situation"], where + "/card")
    lines.append("")
    if "objective" in ch:
        lines.append("**%s.** %s" % (ch["objective"]["title"], ch["objective"]["text"]))
        lines.append("")
        if "legend" in ch["objective"]:
            lines.append(legend_line(ch["objective"]["legend"]))
            lines.append("")
    rule = ch.get("rules", {}).get("gloom")
    if rule:
        lines.append("**Special rule: %s.** %s" % (rule["name"], rule["text"]))
        lines.append("")
    warden = ch.get("rules", {}).get("warden")
    if warden:
        lines.append("**Special rule: %s.** %s" % (warden["name"], warden["text"]))
        lines.append("")
        lines.append("It fights as %s." % " and ".join(warden_stack(u, n, where) for u, n in warden["guards"]))
        lines.append("")
        if warden["site"] not in ch.get("objective", {}).get("sites", []) or objects.get(warden["site"], {}).get("kind") != "site":
            problems.append("%s: the warden is bound to %r, which is not a site of the story objective" % (where, warden["site"]))
        if "warden_won" not in sc:
            problems.append("%s: no warden_won texts" % where)
    elif "warden_won" in sc:
        problems.append("%s: warden_won texts, and the chapter has no warden" % where)
    blocks = [
        ("opening", "Opening (at the start of each player's first turn)"),
        ("opening_won", "Opening for the player who won the previous chapter"),
        ("opening_lost", "Opening for the player who lost the previous chapter"),
        ("objective_won", "Story objective achieved (shown to the player who achieved it)"),
        ("objective_lost", "Story objective lost (shown to the other player)"),
        ("warden_won", "Beaten by %s (shown to the player whose hero it beat, after the battle; each time it happens)" % (within(warden["name"]) if warden else "the warden")),
    ]
    for key, title in blocks:
        if key in sc:
            lines.append("### %s" % title)
            lines.append("")
            lines.extend(by_faction(sc[key], "%s/%s" % (where, key)))
            lines.append("")
    for sid, block in sc.get("repulsed", {}).items():
        if sid not in objects or objects[sid]["kind"] != "lair":
            problems.append("%s: repulsed text for %r, which is not a guarded place" % (where, sid))
            continue
        lines.append("### Thrown back from the %s (shown once per player, when their campaign hero first falls in a failed assault on it)" % objects[sid]["name"])
        lines.append("")
        lines.extend(by_faction(block, "%s/repulsed/%s" % (where, sid)))
        lines.append("")
    if "opening" not in sc and not ("opening_won" in sc and "opening_lost" in sc):
        problems.append("%s: no openings" % where)
    if "objective" in ch:
        for key in ("objective_won", "objective_lost"):
            if key not in sc:
                problems.append("%s: no %s texts" % (where, key))
    if "sites" in sc:
        lines.append("### Named sites (shown once, to whoever captures the site first)")
        lines.append("")
        for sid, text in sc["sites"].items():
            if sid not in objects:
                problems.append("%s: site text for unknown object %r" % (where, sid))
                continue
            lines.append("**%s.** %s" % (objects[sid]["name"], " ".join(render_text(text, where + "/sites"))))
            lines.append("")
    on_map = set()
    if os.path.exists("data/maps/%s.json" % ch["map"]):
        on_map = {o["type"] for o in load("data/maps/%s.json" % ch["map"])["objects"]}
    for sid, block in sc.get("sighted", {}).items():
        if sid not in objects:
            problems.append("%s: sighted text for unknown object %r" % (where, sid))
            continue
        if on_map and sid not in on_map:
            problems.append("%s: sighted text for %r, which is not on the map" % (where, sid))
        lines.append("### %s sighted (shown once per player, the first time one comes into their sight)" % objects[sid].get("title", objects[sid]["name"]))
        lines.append("")
        lines.extend(by_faction(block, "%s/sighted/%s" % (where, sid)))
        lines.append("")
    for sid, block in sc.get("first_clear", {}).items():
        if sid not in objects:
            problems.append("%s: first_clear text for unknown object %r" % (where, sid))
            continue
        names = [objects[sid]["name"]] + [o["name"] for o in objects.values() if o.get("story_as") == sid]
        lines.append("### First %s beaten (shown once per player)" % " or ".join(names))
        lines.append("")
        lines.extend(by_faction(block, "%s/first_clear/%s" % (where, sid)))
        lines.append("")
    for sid, block in sc.get("first_capture", {}).items():
        if sid not in objects or objects[sid]["kind"] != "site":
            problems.append("%s: first_capture text for %r, which is not a site" % (where, sid))
            continue
        lines.append("### %s taken (shown once per player, the first time they capture it)" % objects[sid].get("title", objects[sid]["name"]))
        lines.append("")
        lines.extend(by_faction(block, "%s/first_capture/%s" % (where, sid)))
        lines.append("")
    triggers = {e["id"]: e for e in ch.get("events", [])}
    for key in triggers:
        if key not in sc.get("events", {}):
            problems.append("%s: event %r has a trigger in data/campaign.json and no texts" % (where, key))
    for key, block in sc.get("events", {}).items():
        lines.append("### Event: %s" % block.get("title", key))
        lines.append("")
        if key not in triggers:
            problems.append("%s: event %r has texts and no trigger in data/campaign.json" % (where, key))
        else:
            lines.append("*%s*" % event_when(ch, triggers[key], where))
            lines.append("")
        lines.extend(by_faction(block["texts"], "%s/events/%s" % (where, key)))
        lines.append("")
    if n == len(campaign["chapters"]) - 1 and n + 1 == campaign.get("chapters_total", n + 1):
        lines.extend(render_endings())
    return "\n".join(lines) + "\n"


def render_endings():
    """The two cards that end the campaign, told after the last chapter."""
    block = script.get("endings")
    if block is None:
        problems.append("endings: the last chapter is written and the campaign has no endings")
        return []
    lines = ["## The endings", ""]
    lines.append("Shown when the last stronghold falls, the loser's card first and then the winner's, each in its own narrator's voice. Whoever wins this chapter has won the campaign. A hero is given a title from level %d." % campaign["title_level"])
    lines.append("")
    for key, title in (("victory", "Victory (the player who wins this chapter)"), ("defeat", "Defeat (the player who loses this chapter)")):
        if key not in block:
            problems.append("endings: no %s texts" % key)
            continue
        lines.append("### %s: %s" % ("Ending", title))
        lines.append("")
        for fid in FACTIONS:
            if fid in block[key]:
                lines.append("*Card title: %s: %s*" % (campaign["factions"][fid]["arc"], key.capitalize()))
        lines.append("")
        lines.extend(by_faction(block[key], "endings/" + key))
        lines.append("")
    return lines


def within(name):
    """A name as it reads inside a sentence: "The Chained One" becomes "the Chained One"."""
    return "the " + name[4:] if name.startswith("The ") else name


def warden_stack(unit_id, count, where):
    """One stack of a chapter's warden with its numbers: the reader has no other place to see them."""
    if unit_id not in units:
        problems.append("%s: the warden has an unknown unit %r" % (where, unit_id))
        return unit_id
    u = units[unit_id]
    return "%d %s (attack %d, defence %d, health %s, damage %d to %d, speed %d)" % (
        count, u["name"], u["attack"], u["defense"], format(int(u["hp"]), ","), u["damage"][0], u["damage"][1], u["speed"])


def legend_line(lid):
    """The chapter's Legend: its name and effect, and what each faction calls it."""
    if lid not in campaign["legends"]:
        problems.append("unknown Legend id %r" % lid)
        return ""
    legend = campaign["legends"][lid]
    line = "**Legend: %s.** %s" % (legend["name"], legend["text"])
    for fid, text in legend.get("texts", {}).items():
        line += " For the %s instead: %s" % (faction_name(fid), text)
    names = ["%s for the %s" % (name, faction_name(fid)) for fid, name in legend.get("names", {}).items()]
    if names:
        line += " It is called %s." % ", ".join(names)
    if "unit" in legend:
        if "default" not in legend["unit"] and set(legend["unit"]) != set(FACTIONS):
            problems.append("legend %s: its unit needs a 'default' or one for every faction" % lid)
        # One sentence for each set of numbers: the unit may differ by faction in name alone.
        kinds = {}
        for fid in FACTIONS:
            uid = legend["unit"].get(fid, legend["unit"].get("default"))
            if uid is not None:
                stack = warden_stack(uid, legend.get("unit_count", 1), "legend " + lid)
                kinds.setdefault(stack[stack.find("("):], []).append((fid, stack))
        for numbers, users in kinds.items():
            if len(users) == len(FACTIONS):
                line += " In every army it is one unit %s." % numbers
            else:
                line += " In the army of the %s it is %s." % (" or the ".join(faction_name(f) for f, _ in users), users[0][1])
    for table in ("names", "texts", "faction_effects", "unit"):
        for fid in legend.get(table, {}):
            if fid not in FACTIONS and not (table == "unit" and fid == "default"):
                problems.append("legend %s: unknown faction %r in %s" % (lid, fid, table))
    if set(legend.get("texts", {})) != set(legend.get("faction_effects", {})):
        problems.append("legend %s: a faction with its own effects needs its own text, and the other way round" % lid)
    return line


def event_when(ch, ev, where):
    """When the game shows a timed event, in words."""
    if ev.get("on") == "gloom":
        rule = ch.get("rules", {}).get("gloom")
        if not rule:
            problems.append("%s: event %r waits for a special rule the chapter does not have" % (where, ev["id"]))
            return ""
        return "Shown once to each player, when their turn begins on the first day of %s (day %d)." % (rule["name"], rule.get("every", 1))
    if ev.get("on") == "day":
        when = "Shown once to each player, when their first turn on or after day %d begins." % ev.get("day", 1)
        if ev.get("footer"):
            when += " A line under the card says: \"%s\"" % ev["footer"]
        return when
    if ev.get("on") == "enemy_holds":
        ob = ch.get("objective", {})
        if ob.get("type") != "hold":
            problems.append("%s: event %r waits for the other player to hold the objective's sites, and the chapter has none to hold" % (where, ev["id"]))
            return ""
        place = "the " + objects[ob["sites"][0]]["name"] if len(ob["sites"]) == 1 else "every site of the story objective"
        warden = ch.get("rules", {}).get("warden")
        if warden:
            return "Shown once to each player, when their turn begins and the other player owns %s. A line under the card says that %s attacks the other player when their next turn begins, and that they complete the story objective if they beat it." % (place, within(warden["name"]))
        if ob.get("from_day"):
            # Before that day nothing is counted, so there is nothing yet to warn of.
            return "Shown once to each player, when their turn begins on or after day %d and the other player owns %s. A line under the card says how many turns are left to take it back." % (ob["from_day"], place)
        return "Shown once to each player, when their turn begins and the other player owns %s. A line under the card says how many turns are left to take it back." % place
    problems.append("%s: event %r has an unknown trigger %r" % (where, ev["id"], ev.get("on")))
    return ""


def render_shared():
    lines = ["# Texts used in every chapter", "", "*Generated by `tools/campaign/render_script.py`. Edit `data/campaign_script.json`, not this file.*", ""]
    lines.append("## When a beaten camp joins the hero")
    lines.append("")
    lines.append("Shown to the player whose hero the survivors join. The game picks the next unused line each time.")
    lines.append("")
    for oid, d in objects.items():
        if "join" in d and d.get("story_as", oid) not in script.get("joins", {}):
            problems.append("joins: %s joins a hero and has no lines" % oid)
        if "story_as" in d and d["story_as"] not in objects:
            problems.append("%s: tells the story of an unknown object %r" % (oid, d["story_as"]))
    for oid, block in script.get("joins", {}).items():
        if oid not in objects:
            problems.append("joins: unknown object %r" % oid)
            continue
        join = objects[oid].get("join", {})
        joiners = join.get("factions", [join["faction"]] if "faction" in join else [])
        for fid in joiners:
            if fid not in block:
                problems.append("joins: %s joins the %s and has no lines for them" % (oid, faction_name(fid)))
        for fid, texts in block.items():
            if fid not in joiners:
                problems.append("joins: lines for %s joining the %s, which the rules do not allow" % (oid, faction_name(fid)))
            names = [objects[oid]["name"]] + [o["name"] for o in objects.values() if o.get("story_as") == oid]
            lines.append("### %s joining the %s" % (" or ".join(names), faction_name(fid)))
            lines.append("")
            lines.append("*%s*" % campaign["factions"][fid]["narrator"])
            lines.append("")
            for i, t in enumerate(texts):
                where = "joins/%s/%s" % (oid, fid)
                if fid == "chaos":
                    check_spawn_twins(t, where)
                paras = render_text(t, where)
                lines.append("%d. %s" % (i + 1, paras[0][2:] if paras[0].startswith("- ") else paras[0]))
                for extra in paras[1:]:
                    lines.append("")
                    lines.append("   " + (extra[2:] if extra.startswith("- ") else extra))
            lines.append("")
    if "spawndom" in script:
        block = script["spawndom"]
        lines.append("## When the Chaos Lord becomes a Chaos Spawn")
        lines.append("")
        lines.append("A Chaos hero may be turned into a Chaos Spawn by any level-up. If it happens to the campaign hero, the Chaos player reads this once, at that moment. From then on every Chaos text in which the Lord acts or speaks is replaced by its twin (the lines marked *Only if the Chaos Lord has become a Chaos Spawn*).")
        lines.append("")
        lines.append("### %s" % block["title"])
        lines.append("")
        lines.append("*%s*" % campaign["factions"]["chaos"]["narrator"])
        lines.append("")
        for para in render_text(block["text"], "spawndom"):
            lines.append(para)
            lines.append("")
    if "endings" in script:
        last = campaign["chapters"][-1]
        lines.append("## Endings")
        lines.append("")
        lines.append("The two ending cards are part of the last chapter: see `chapter-%d-%s.md`." % (len(campaign["chapters"]), last["id"].replace("_", "-")))
        lines.append("")
    return "\n".join(lines) + "\n"


def main():
    out_dir = None
    if "--out" in sys.argv:
        out_dir = sys.argv[sys.argv.index("--out") + 1]
    written = []
    for n, ch in enumerate(campaign["chapters"]):
        if ch["id"] not in script["chapters"]:
            continue
        path = "docs/campaign/chapter-%d-%s.md" % (n + 1, ch["id"].replace("_", "-"))
        with open(path, "w") as f:
            f.write(render_chapter(n, ch))
        written.append(path)
    with open("docs/campaign/shared-texts.md", "w") as f:
        f.write(render_shared())
    written.append("docs/campaign/shared-texts.md")
    used = [ch.get("objective", {}).get("legend") for ch in campaign["chapters"]]
    for lid in campaign["legends"]:
        if lid not in used:
            legend_line(lid)  # checked even while no chapter gives it yet
    words = 0
    for path in written:
        words += len(open(path).read().split())
    print("wrote %d files, about %d words" % (len(written), words))
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        for path in written + ["docs/campaign/README.md", "docs/campaign/guard-report.md"]:
            if os.path.exists(path):
                shutil.copy(path, os.path.join(out_dir, os.path.basename(path)))
        print("copied to %s" % out_dir)
    if "--look" in sys.argv:
        for look in looks:
            print("LOOK: " + look)
    for p in problems:
        print("PROBLEM: " + p)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()

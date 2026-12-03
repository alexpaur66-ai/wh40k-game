#!/usr/bin/env python3
"""Renders the campaign script and briefs into readable Markdown, one file per chapter.

The story texts live in data/campaign_script.json and the rules in data/campaign.json;
docs/campaign/briefs/chapter-N.md holds the hand-written brief of each chapter. This tool
joins them (and the map as built) so the document people read always matches the game.

Run from the repo root:
    python3 tools/campaign/render_script.py            # writes docs/campaign/chapter-*.md
    python3 tools/campaign/render_script.py --out DIR  # also copies them (and the README) to DIR
It also checks the script: every faction has every text, placeholders are known, and so on.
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
CONDITIONS = {"enemy", "sub", "enemy_sub", "absent", "present", "holds", "enemy_holds", "won_last", "min_level", "min_deaths", "spawn"}
NUMBER_WORDS = ["One", "Two", "Three", "Four", "Five", "Six", "Seven"]
TERRAIN = {".": "ash plain", "=": "road", "r": "hive ruins", "h": "hills", "#": "crags (impassable)", "~": "burning sludge (impassable)"}

problems = []


def load(path):
    with open(path) as f:
        return json.load(f)


campaign = load("data/campaign.json")
script = load("data/campaign_script.json")
factions = load("data/factions.json")
subfactions = load("data/subfactions.json")
units = load("data/units.json")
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
        elif k == "spawn":
            parts.append("the Chaos Lord %s become a Chaos Spawn" % ("has" if v else "has not"))
    return ", and ".join(parts)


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
            out.append("*(%s)*" % part["by"])
            out.extend(render_text(part["text"], where))
            continue
        if isinstance(part, dict):
            check_text(part["text"], where)
            out.append("- *Only if %s:* %s" % (condition_text(part["if"]), part["text"]))
        else:
            check_text(part, where)
            out.append(part)
    return out


def by_faction(block, where, heading_level="####"):
    lines = []
    for fid in FACTIONS:
        if fid not in block:
            problems.append("%s: no text for %s" % (where, fid))
            continue
        lines.append("%s %s" % (heading_level, faction_name(fid)))
        lines.append("")
        lines.append("*%s*" % campaign["factions"][fid]["narrator"])
        lines.append("")
        for para in render_text(block[fid], "%s/%s" % (where, fid)):
            lines.append(para)
            lines.append("")
    return lines


def army_text(stacks):
    return ", ".join("%d %s" % (n, units[u]["name"]) for u, n in stacks)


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
        lines.append("| %s | %d, %d | %s | %s | %d / %d |" % (name, pos[0], pos[1], army_text(o.get("guards", [])), effect, dist[0][pos], dist[1][pos]))
    lines.append("")
    lines.append("Travel cost is in movement points: a hero has 18 a day before skills, road costs 1 a hex, ash plain 2, ruins and hills 3. Stronghold to stronghold is %d." % dist[0][towns[1]])
    return lines


def render_chapter(n, ch):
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
    blocks = [
        ("opening", "Opening (at the start of each player's first turn)"),
        ("opening_won", "Opening for the player who won the previous chapter"),
        ("opening_lost", "Opening for the player who lost the previous chapter"),
        ("objective_won", "Story objective achieved (shown to the player who achieved it)"),
        ("objective_lost", "Story objective lost (shown to the other player)"),
    ]
    for key, title in blocks:
        if key in sc:
            lines.append("### %s" % title)
            lines.append("")
            lines.extend(by_faction(sc[key], "%s/%s" % (where, key)))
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
    for sid, block in sc.get("first_clear", {}).items():
        if sid not in objects:
            problems.append("%s: first_clear text for unknown object %r" % (where, sid))
            continue
        lines.append("### First %s beaten (shown once per player)" % objects[sid]["name"])
        lines.append("")
        lines.extend(by_faction(block, "%s/first_clear/%s" % (where, sid)))
        lines.append("")
    for key, block in sc.get("events", {}).items():
        lines.append("### Event: %s" % block.get("title", key))
        lines.append("")
        if "when" in block:
            lines.append("*Shown %s.*" % block["when"])
            lines.append("")
        lines.extend(by_faction(block["texts"], "%s/events/%s" % (where, key)))
        lines.append("")
    return "\n".join(lines) + "\n"


def render_shared():
    lines = ["# Texts used in every chapter", "", "*Generated by `tools/campaign/render_script.py`. Edit `data/campaign_script.json`, not this file.*", ""]
    lines.append("## When a beaten camp joins the hero")
    lines.append("")
    lines.append("Shown to the player whose hero the survivors join. The game picks the next unused line each time.")
    lines.append("")
    for oid, block in script.get("joins", {}).items():
        if oid not in objects:
            problems.append("joins: unknown object %r" % oid)
            continue
        for fid, texts in block.items():
            lines.append("### %s joining the %s" % (objects[oid]["name"], faction_name(fid)))
            lines.append("")
            lines.append("*%s*" % campaign["factions"][fid]["narrator"])
            lines.append("")
            for i, t in enumerate(texts):
                check_text(t, "joins/%s/%s" % (oid, fid))
                lines.append("%d. %s" % (i + 1, t))
            lines.append("")
    if "endings" in script:
        lines.append("## Endings")
        lines.append("")
        for key, title in (("victory", "Victory (the player who wins chapter 7)"), ("defeat", "Defeat (the player who loses chapter 7)")):
            if key in script["endings"]:
                lines.append("### %s" % title)
                lines.append("")
                lines.extend(by_faction(script["endings"][key], "endings/" + key))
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
    for lid, legend in campaign["legends"].items():
        for fid in legend.get("names", {}):
            if fid not in FACTIONS:
                problems.append("legend %s: unknown faction %r" % (lid, fid))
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
    for p in problems:
        print("PROBLEM: " + p)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()

"""Where everything stands in a stronghold town (decision 0019).

Shared by the Blender scene (tools/town/make_town.py) and the game (it is written into
scripts/ui/town_layout.gd). World units (metres), camera at (0, 0, 24) looking along +Y.

A plot holds the buildings that can stand there. Two dwellings of the same tier share a
plot because a stronghold raises only one of them, and the Great Shrine of Powers
grows out of the Shrine, so it replaces it on the same plot (as Heroes 4's mage guild
grows a storey).
"""

# plot id: (x, y, facing degrees about Z, buildings in the order they replace each other)
PLOTS = {
    "keep": (0.0, 130.0, 0.0, ["keep"]),
    "power_hall": (-40.0, 108.0, 25.0, ["power_hall_1", "power_hall_2"]),
    "treasury": (40.0, 105.0, -25.0, ["treasury"]),
    "relic_vault": (21.0, 84.0, -12.0, ["relic_vault"]),
    "dwelling_1": (-33.0, 74.0, 22.0, ["dwelling_1"]),
    "dwelling_2": (-13.0, 62.0, 8.0, ["dwelling_2", "dwelling_2b"]),
    "dwelling_3": (13.0, 61.5, -8.0, ["dwelling_3", "dwelling_3b"]),
    "dwelling_4": (33.0, 71.0, -20.0, ["dwelling_4", "dwelling_4b"]),
}

# The walls run behind and beside the town; their own picture, drawn before the plots.
WALLS = "walls"

# Buildings are modelled at about life size and stand this much bigger in the town, as
# town screens draw them, so that they read beside the painted keep.
BUILDING_SCALE = 1.35

# Footprint (width across, metres, before BUILDING_SCALE) each plot is built for;
# painted art is scaled to it.
FOOT = {
    "keep": 44.0,
    "power_hall": 9.0,
    "treasury": 10.0,
    "relic_vault": 8.0,
    "dwelling_1": 10.0,
    "dwelling_2": 9.5,
    "dwelling_3": 9.5,
    "dwelling_4": 11.0,
}


def plot_of(building_id: str) -> str:
    for pid, (_, _, _, ids) in PLOTS.items():
        if building_id in ids:
            return pid
    return WALLS if building_id == WALLS else ""

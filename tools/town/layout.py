"""Where everything stands in a stronghold town (decision 0019).

Shared by the Blender scene (tools/town/make_town.py) and the game (it is written into
scripts/ui/town_layout.gd). World units (metres), camera at (0, 0, 24) looking along +Y.

A plot holds the buildings that can stand there. Two dwellings of the same tier share a
plot because a stronghold raises only one of them, and the Great Shrine of Powers
grows out of the Shrine, so it replaces it on the same plot (as Heroes 4's mage guild
grows a storey). The faction building plot holds the one building only that faction can
raise (decision 0034); each town has a model for its own only (decision 0050).

The plots stand where Saša's paintings of a fully built town leave every building at least
four fifths in view: the tall dwellings in front used to hide most of the relic vault and
the treasury (decision 0054). The treasury stands beside the keep, the relic vault behind
the fourth dwelling, the shrine of powers to the left behind the first.
"""

# plot id: (x, y, facing degrees about Z, buildings in the order they replace each other)
PLOTS = {
    "keep": (0.0, 130.0, 0.0, ["keep"]),
    "power_hall": (-37.0, 110.0, 25.0, ["power_hall_1", "power_hall_2"]),
    "treasury": (35.5, 128.0, -28.0, ["treasury"]),
    "relic_vault": (31.0, 83.0, -16.0, ["relic_vault"]),
    "dwelling_1": (-36.0, 73.0, 22.0, ["dwelling_1"]),
    "dwelling_2": (-13.0, 62.0, 8.0, ["dwelling_2", "dwelling_2b"]),
    "dwelling_3": (13.0, 61.5, -8.0, ["dwelling_3", "dwelling_3b"]),
    "dwelling_4": (39.5, 80.0, -20.0, ["dwelling_4", "dwelling_4b"]),
    # Before the keep, right of the main road: the one spot the dwellings in front do not
    # hide once they stand (decision 0050).
    "faction_building": (9.0, 103.0, -20.0, ["martyrs_ossuary", "apothecarion", "waaagh_banner", "altar_of_sacrifice"]),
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
    "faction_building": 8.0,
}


# The paved yard before the keep: centre (x, y), radius, how much it is squashed in y.
YARD = ((0.0, 96.0), 36.0, 0.78)

# Roads: (name, polyline of (x, y), width). The main road runs from the gate to the keep;
# the others branch off it to the plots (tools/town/make_ground.py paints them too).
ROADS = [
    ("road_main", [(0, 30), (0, 56), (0, 102)], 5.0),
    ("road_d2", [(-1, 56), (-13, 58)], 3.2),
    ("road_d3", [(1, 56), (13, 57.5)], 3.2),
    ("road_d1", [(-6, 72), (-33, 68)], 3.2),
    ("road_d4", [(6, 74), (36, 75)], 3.2),
    ("road_rv", [(3, 82), (28, 79)], 3.0),
    ("road_ph", [(-18, 99), (-33, 103)], 3.2),
    ("road_tr", [(17, 111), (31, 121)], 3.2),
]


def plot_of(building_id: str) -> str:
    for pid, (_, _, _, ids) in PLOTS.items():
        if building_id in ids:
            return pid
    return WALLS if building_id == WALLS else ""

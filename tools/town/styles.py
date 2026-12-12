"""Each faction's town look: light, fog, sky and materials (decision 0019).

Colours are linear (Blender's), not sRGB; AgX then maps them for the screen.
"""

STYLES = {
    "sororitas": {
        # Dusk over a shrine world: warm low sun from the left, rose-gold haze.
        "sun": ((-48.0, 24.0), (1.0, 0.7, 0.42), 5.0),
        "sky": ((0.32, 0.22, 0.2), 0.32),
        "fog": ((0.62, 0.36, 0.24), 110.0, 460.0),
        "sky_top": "#2a1d2e", "sky_mid": "#7a4a46", "sky_low": "#e0a070", "sun_glow": "#ffd59a",
        "clouds": "#3a2830",
        "rim": ((160.0, 12.0), (1.0, 0.72, 0.4), 1.5),
    },
    "space_marines": {
        # A fortress world under a storm: cold light, slate-blue haze.
        "sun": ((-40.0, 26.0), (0.95, 0.92, 0.95), 4.4),
        "sky": ((0.2, 0.25, 0.34), 0.4),
        "fog": ((0.3, 0.36, 0.46), 110.0, 460.0),
        "sky_top": "#141b28", "sky_mid": "#3b4a60", "sky_low": "#a4b0bc", "sun_glow": "#e8eef6",
        "clouds": "#232a36",
        "rim": ((165.0, 14.0), (0.62, 0.78, 1.0), 1.7),
    },
    "orks": {
        # Dust and smoke: a sick orange sun through soot.
        "sun": ((-55.0, 22.0), (1.0, 0.6, 0.3), 4.8),
        "sky": ((0.34, 0.22, 0.14), 0.34),
        "fog": ((0.6, 0.36, 0.18), 100.0, 440.0),
        "sky_top": "#2a1c14", "sky_mid": "#6e4426", "sky_low": "#d88a44", "sun_glow": "#ffc070",
        "clouds": "#2e2018",
        "rim": ((155.0, 12.0), (1.0, 0.62, 0.22), 1.3),
    },
    "chaos": {
        # The warp bleeds through: red and violet light, black stone.
        "sun": ((-35.0, 24.0), (1.0, 0.42, 0.34), 4.4),
        "sky": ((0.3, 0.1, 0.18), 0.34),
        "fog": ((0.36, 0.08, 0.1), 100.0, 440.0),
        "sky_top": "#14060e", "sky_mid": "#4a0e1e", "sky_low": "#c8402e", "sun_glow": "#ff9a6a",
        "clouds": "#1e0a14",
        "rim": ((165.0, 12.0), (0.72, 0.28, 1.0), 1.9),
    },
}


def palette(faction: str):
    from kit import Palette  # needs bpy; the rest of this file does not

    s = STYLES[faction]
    fog, f0, f1 = s["fog"]
    p = Palette(fog, f0, f1)
    if faction == "sororitas":
        p.masonry("stone", (0.66, 0.6, 0.5), (0.22, 0.18, 0.14))
        p.masonry("stone_dark", (0.32, 0.26, 0.2), (0.1, 0.08, 0.06))
        p.tiles("roof", (0.07, 0.07, 0.085), (0.02, 0.02, 0.025))
        p.metal("gold", (0.85, 0.56, 0.2), rough=0.3)
        p.metal("iron", (0.12, 0.11, 0.1), rough=0.5)
        p.paint("cloth", (0.38, 0.015, 0.02), rough=0.8, metallic=0.0)
        p.paint("cloth2", (0.75, 0.68, 0.55), rough=0.8, metallic=0.0)
        p.paint("armour", (0.03, 0.03, 0.035), rough=0.35, metallic=0.5)
        p.glow("glow", (1.0, 0.36, 0.06), 1.3)
        p.glow("glass", (0.85, 0.12, 0.04), 1.2)
        p.glow("holy", (1.0, 0.7, 0.3), 2.4)
        p.dark("void")
        p.earth("ground", (0.3, 0.23, 0.17), (0.12, 0.09, 0.07), (0.55, 0.5, 0.48))
        p.rough("hills", (0.25, 0.19, 0.15), (0.1, 0.08, 0.07), scale=0.15, bump=0.3)
        p.flags("paving", (0.36, 0.31, 0.25), (0.14, 0.11, 0.09))
        p.rough("rock", (0.36, 0.3, 0.24), (0.1, 0.08, 0.06), scale=1.2)
        p.masonry("far", (0.3, 0.24, 0.2), (0.12, 0.09, 0.07))
    elif faction == "space_marines":
        p.masonry("stone", (0.36, 0.36, 0.37), (0.1, 0.1, 0.11), brick=(0.7, 0.35))
        p.masonry("stone_dark", (0.17, 0.17, 0.19), (0.05, 0.05, 0.06), brick=(0.7, 0.35))
        p.tiles("roof", (0.1, 0.13, 0.17), (0.03, 0.04, 0.05))
        p.metal("gold", (0.8, 0.55, 0.22), rough=0.3)
        p.metal("iron", (0.16, 0.17, 0.19), rough=0.4)
        p.paint("cloth", (0.02, 0.06, 0.32), rough=0.8, metallic=0.0)
        p.paint("cloth2", (0.6, 0.5, 0.25), rough=0.8, metallic=0.0)
        p.paint("armour", (0.03, 0.08, 0.36), rough=0.35, metallic=0.4)
        p.paint("white", (0.66, 0.66, 0.63), rough=0.4, worn=0.3, metallic=0.2)  # the Apothecaries' ceramite
        p.paint("red", (0.5, 0.02, 0.02), rough=0.5, metallic=0.0)
        p.glow("glow", (1.0, 0.48, 0.14), 1.2)
        p.glow("glass", (0.18, 0.48, 1.0), 1.5)
        p.glow("holy", (0.45, 0.75, 1.0), 2.4)
        p.dark("void")
        p.earth("ground", (0.28, 0.28, 0.29), (0.09, 0.09, 0.1), (0.5, 0.52, 0.56))
        p.rough("hills", (0.36, 0.37, 0.4), (0.09, 0.09, 0.1), scale=0.15, bump=0.3)
        p.flags("paving", (0.26, 0.26, 0.27), (0.09, 0.09, 0.1))
        p.rough("rock", (0.3, 0.3, 0.32), (0.08, 0.08, 0.09), scale=1.2)
        p.masonry("far", (0.2, 0.21, 0.24), (0.06, 0.06, 0.07))
    elif faction == "orks":
        p.rough("stone", (0.4, 0.15, 0.05), (0.09, 0.09, 0.09), scale=5.0, rough=0.8)  # rust and bare steel
        p.rough("stone_dark", (0.12, 0.1, 0.08), (0.03, 0.025, 0.02), scale=5.0, rough=0.7)  # dark iron
        p.rough("roof", (0.3, 0.18, 0.08), (0.06, 0.04, 0.02), scale=7.0)  # corrugated scrap
        p.metal("gold", (0.55, 0.42, 0.2), rough=0.5, worn=0.6)  # brass bits
        p.metal("iron", (0.13, 0.12, 0.11), rough=0.55, worn=0.5)
        p.paint("cloth", (0.42, 0.03, 0.02), rough=0.8, metallic=0.0)  # red
        p.paint("cloth2", (0.25, 0.17, 0.08), rough=0.9, metallic=0.0)  # hide
        p.stripes("armour", (0.7, 0.42, 0.02), (0.02, 0.02, 0.02))  # hazard stripes
        p.rough("wood", (0.22, 0.13, 0.06), (0.06, 0.035, 0.02), scale=8.0)
        p.glow("glow", (1.0, 0.32, 0.04), 1.4)
        p.glow("glass", (0.3, 1.0, 0.08), 1.4)  # green mek light
        p.glow("holy", (1.0, 0.45, 0.06), 2.4)
        p.dark("void")
        p.earth("ground", (0.21, 0.17, 0.13), (0.08, 0.065, 0.05), (0.5, 0.45, 0.4))
        p.rough("hills", (0.26, 0.18, 0.11), (0.09, 0.07, 0.05), scale=0.15, bump=0.3)
        p.flags("paving", (0.16, 0.14, 0.12), (0.05, 0.045, 0.04))
        p.rough("rock", (0.3, 0.2, 0.12), (0.08, 0.06, 0.04), scale=1.2)
        p.rough("far", (0.25, 0.14, 0.07), (0.06, 0.04, 0.03), scale=1.2)
    elif faction == "chaos":
        p.masonry("stone", (0.07, 0.06, 0.065), (0.015, 0.012, 0.013), brick=(0.6, 0.3), rough=0.55)
        p.masonry("stone_dark", (0.035, 0.03, 0.032), (0.008, 0.006, 0.007), brick=(0.6, 0.3), rough=0.5)
        p.tiles("roof", (0.05, 0.03, 0.035), (0.012, 0.008, 0.009), rough=0.45)
        p.metal("gold", (0.62, 0.34, 0.1), rough=0.32, worn=0.5)  # brass
        p.metal("iron", (0.09, 0.08, 0.08), rough=0.4)
        p.paint("cloth", (0.3, 0.01, 0.012), rough=0.8, metallic=0.0)
        p.paint("cloth2", (0.12, 0.03, 0.08), rough=0.8, metallic=0.0)
        p.paint("armour", (0.06, 0.012, 0.012), rough=0.35, metallic=0.5)
        p.paint("blood", (0.22, 0.0, 0.006), rough=0.12, worn=0.0, metallic=0.0)  # the altar's channels
        p.glow("glow", (1.0, 0.12, 0.02), 1.6)
        p.glow("glass", (0.5, 0.08, 1.0), 1.6)  # warp violet
        p.glow("holy", (1.0, 0.25, 0.05), 2.6)
        p.dark("void", (0.01, 0.002, 0.003))
        p.earth("ground", (0.13, 0.07, 0.06), (0.03, 0.018, 0.016), (0.45, 0.35, 0.4))
        p.rough("hills", (0.1, 0.06, 0.06), (0.025, 0.015, 0.015), scale=0.15, bump=0.3)
        p.flags("paving", (0.08, 0.06, 0.06), (0.02, 0.015, 0.015))
        p.rough("rock", (0.1, 0.07, 0.07), (0.02, 0.015, 0.015), scale=1.2)
        p.masonry("far", (0.06, 0.04, 0.045), (0.015, 0.01, 0.012))
    return p

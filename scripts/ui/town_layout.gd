## Where each stronghold picture goes on the town screen (decision 0019).
## Written by tools/town/finish.py from the Blender renders; do not edit by hand.
## Positions are in the 1600 x 900 game screen. "rect" is where the picture is drawn,
## "anchor" the foot of the building (where painted art stands), "foot" its width
## there, "z" the draw order (far first), and the fires, smoke, glows and sparks
## are where the town's effects play once the building stands.

const PLOTS := {
	"keep": {
		"buildings": ["keep"],
		"foot": 44.0
	},
	"power_hall": {
		"buildings": ["power_hall_1", "power_hall_2"],
		"foot": 9.0
	},
	"treasury": {
		"buildings": ["treasury"],
		"foot": 10.0
	},
	"relic_vault": {
		"buildings": ["relic_vault"],
		"foot": 8.0
	},
	"dwelling_1": {
		"buildings": ["dwelling_1"],
		"foot": 10.0
	},
	"dwelling_2": {
		"buildings": ["dwelling_2", "dwelling_2b"],
		"foot": 9.5
	},
	"dwelling_3": {
		"buildings": ["dwelling_3", "dwelling_3b"],
		"foot": 9.5
	},
	"dwelling_4": {
		"buildings": ["dwelling_4", "dwelling_4b"],
		"foot": 11.0
	},
	"faction_building": {
		"buildings": ["martyrs_ossuary", "apothecarion", "waaagh_banner", "altar_of_sacrifice"],
		"foot": 8.0
	},
	"walls": {
		"buildings": ["walls"],
		"foot": 0.0
	}
}

const TOWNS := {
	"sororitas": {
		"buildings": {
			"dwelling_1": {
				"anchor": Vector2(172.3, 583.1),
				"fires": [Vector2(110.0, 572.3), Vector2(276.1, 555.2)],
				"foot_px": 235.4,
				"glows": [],
				"rect": Rect2(0.0, 260.0, 475.8, 364.2),
				"smokes": [],
				"sparks": [],
				"z": -84.9
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(453.2, 647.2), Vector2(607.0, 639.7)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(390.0, 178.3, 366.7, 545.0),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_2b": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(370.8, 398.3, 494.2, 309.2),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_3": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [Vector2(1016.0, 654.1), Vector2(1132.6, 660.0)],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(944.2, 281.7, 470.8, 431.7),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_3b": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(960.0, 345.0, 393.3, 357.5),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_4": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [Vector2(1330.1, 525.6), Vector2(1561.6, 545.7)],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1297.5, 202.5, 302.5, 380.8),
				"smokes": [],
				"sparks": [],
				"z": -92.4
			},
			"dwelling_4b": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1313.3, 285.8, 286.7, 294.2),
				"smokes": [Vector2(1387.0, 301.8), Vector2(1518.8, 335.1)],
				"sparks": [Vector2(1440.0, 542.1)],
				"z": -92.4
			},
			"martyrs_ossuary": {
				"anchor": Vector2(913.5, 464.3),
				"fires": [Vector2(880.0, 462.6), Vector2(922.1, 466.0)],
				"foot_px": 136.2,
				"glows": [],
				"rect": Rect2(799.2, 220.8, 327.5, 269.2),
				"smokes": [],
				"sparks": [],
				"z": -106.1
			},
			"power_hall_1": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [Vector2(339.2, 438.0)],
				"foot_px": 143.9,
				"glows": [],
				"rect": Rect2(285.0, 187.5, 220.8, 272.5),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"power_hall_2": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [Vector2(335.8, 436.5), Vector2(398.0, 431.3)],
				"foot_px": 143.9,
				"glows": [],
				"rect": Rect2(268.3, 34.2, 267.5, 427.5),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"relic_vault": {
				"anchor": Vector2(1279.4, 534.5),
				"fires": [Vector2(1239.8, 524.2), Vector2(1333.4, 530.9)],
				"foot_px": 167.0,
				"glows": [],
				"rect": Rect2(1202.5, 396.7, 273.3, 164.2),
				"smokes": [],
				"sparks": [],
				"z": -91.8
			},
			"treasury": {
				"anchor": Vector2(1163.7, 406.2),
				"fires": [],
				"foot_px": 138.3,
				"glows": [],
				"rect": Rect2(1099.2, 305.8, 207.5, 116.7),
				"smokes": [Vector2(1213.7, 308.1)],
				"sparks": [],
				"z": -135.0
			},
			"walls": {
				"anchor": Vector2(800.0, 6464.3),
				"fires": [Vector2(-238.5, 233.3), Vector2(-179.8, 233.3), Vector2(162.7, 229.3), Vector2(218.4, 229.3), Vector2(535.1, 227.5), Vector2(589.5, 227.5), Vector2(1010.5, 227.5), Vector2(1064.9, 227.5), Vector2(1381.6, 229.3), Vector2(1437.3, 229.3), Vector2(1779.8, 233.3), Vector2(1838.5, 233.3)],
				"foot_px": 0.0,
				"glows": [],
				"rect": Rect2(0.0, 135.0, 1600.0, 229.2),
				"smokes": [],
				"sparks": [],
				"z": -9999.0
			}
		},
		"keep": {
			"anchor": Vector2(800.0, 389.0),
			"width": 444.1
		}
	},
	"space_marines": {
		"buildings": {
			"apothecarion": {
				"anchor": Vector2(913.5, 464.3),
				"fires": [Vector2(877.1, 452.4), Vector2(924.8, 456.1)],
				"foot_px": 136.2,
				"glows": [Vector2(905.7, 265.1)],
				"rect": Rect2(805.8, 246.7, 298.3, 233.3),
				"smokes": [],
				"sparks": [],
				"z": -106.1
			},
			"dwelling_1": {
				"anchor": Vector2(172.3, 583.1),
				"fires": [],
				"foot_px": 235.4,
				"glows": [],
				"rect": Rect2(3.3, 360.8, 439.2, 257.5),
				"smokes": [],
				"sparks": [],
				"z": -84.9
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(392.4, 646.0)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(372.5, 319.2, 508.3, 372.5),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_2b": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(339.2, 441.7, 509.2, 321.7),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_3": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [],
				"foot_px": 262.1,
				"glows": [Vector2(1073.9, 451.3)],
				"rect": Rect2(946.7, 400.8, 402.5, 334.2),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_3b": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(933.3, 388.3, 483.3, 326.7),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_4": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [Vector2(1366.1, 528.2), Vector2(1521.8, 541.7)],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1308.3, 325.8, 291.7, 259.2),
				"smokes": [],
				"sparks": [],
				"z": -92.4
			},
			"dwelling_4b": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1320.0, 283.3, 280.0, 331.7),
				"smokes": [Vector2(1383.2, 285.7), Vector2(1413.0, 316.9), Vector2(1531.0, 303.6)],
				"sparks": [Vector2(1440.0, 547.7)],
				"z": -92.4
			},
			"power_hall_1": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [Vector2(324.7, 434.3)],
				"foot_px": 143.9,
				"glows": [],
				"rect": Rect2(268.3, 192.5, 261.7, 269.2),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"power_hall_2": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [],
				"foot_px": 143.9,
				"glows": [Vector2(341.6, 167.7)],
				"rect": Rect2(287.5, 150.0, 234.2, 306.7),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"relic_vault": {
				"anchor": Vector2(1279.4, 534.5),
				"fires": [],
				"foot_px": 167.0,
				"glows": [],
				"rect": Rect2(1201.7, 392.5, 242.5, 171.7),
				"smokes": [],
				"sparks": [],
				"z": -91.8
			},
			"treasury": {
				"anchor": Vector2(1163.7, 406.2),
				"fires": [],
				"foot_px": 138.3,
				"glows": [],
				"rect": Rect2(1074.2, 300.8, 231.7, 121.7),
				"smokes": [],
				"sparks": [],
				"z": -135.0
			},
			"walls": {
				"anchor": Vector2(800.0, 6464.3),
				"fires": [Vector2(-238.5, 233.3), Vector2(-179.8, 233.3), Vector2(162.7, 229.3), Vector2(218.4, 229.3), Vector2(535.1, 227.5), Vector2(589.5, 227.5), Vector2(1010.5, 227.5), Vector2(1064.9, 227.5), Vector2(1381.6, 229.3), Vector2(1437.3, 229.3), Vector2(1779.8, 233.3), Vector2(1838.5, 233.3)],
				"foot_px": 0.0,
				"glows": [],
				"rect": Rect2(0.0, 207.5, 1600.0, 181.7),
				"smokes": [],
				"sparks": [],
				"z": -9999.0
			}
		},
		"keep": {
			"anchor": Vector2(800.0, 389.0),
			"width": 444.1
		}
	},
	"orks": {
		"buildings": {
			"dwelling_1": {
				"anchor": Vector2(172.3, 583.1),
				"fires": [Vector2(63.7, 564.0)],
				"foot_px": 235.4,
				"glows": [],
				"rect": Rect2(34.2, 494.2, 381.7, 158.3),
				"smokes": [],
				"sparks": [],
				"z": -84.9
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(385.9, 536.6), Vector2(662.1, 526.1)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(354.2, 432.5, 512.5, 284.2),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_2b": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(434.9, 411.9), Vector2(564.9, 612.8)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(390.0, 408.3, 511.7, 289.2),
				"smokes": [Vector2(434.9, 411.9)],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_3": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [Vector2(956.6, 554.3), Vector2(1196.2, 564.0)],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(930.8, 464.2, 446.7, 242.5),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_3b": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(921.7, 480.0, 468.3, 258.3),
				"smokes": [],
				"sparks": [Vector2(1070.4, 652.7)],
				"z": -67.3
			},
			"dwelling_4": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [Vector2(1382.9, 285.3)],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1325.0, 282.5, 275.0, 292.5),
				"smokes": [Vector2(1382.9, 285.3), Vector2(1412.7, 316.4), Vector2(1520.4, 302.8)],
				"sparks": [Vector2(1439.6, 546.4)],
				"z": -92.4
			},
			"dwelling_4b": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [Vector2(1527.5, 530.8)],
				"foot_px": 237.7,
				"glows": [],
				"rect": Rect2(1330.0, 405.0, 270.0, 173.3),
				"smokes": [],
				"sparks": [],
				"z": -92.4
			},
			"power_hall_1": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [],
				"foot_px": 143.9,
				"glows": [Vector2(348.5, 262.0)],
				"rect": Rect2(300.0, 230.0, 202.5, 250.8),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"power_hall_2": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [Vector2(303.4, 443.0), Vector2(426.9, 432.6), Vector2(302.7, 434.8), Vector2(426.4, 424.7)],
				"foot_px": 143.9,
				"glows": [Vector2(347.1, 248.5)],
				"rect": Rect2(255.0, 217.5, 320.8, 255.0),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"relic_vault": {
				"anchor": Vector2(1279.4, 534.5),
				"fires": [],
				"foot_px": 167.0,
				"glows": [],
				"rect": Rect2(1194.2, 409.2, 270.0, 150.8),
				"smokes": [],
				"sparks": [],
				"z": -91.8
			},
			"treasury": {
				"anchor": Vector2(1163.7, 406.2),
				"fires": [Vector2(1122.4, 349.0), Vector2(1197.1, 354.0)],
				"foot_px": 138.3,
				"glows": [],
				"rect": Rect2(1085.0, 310.0, 226.7, 110.8),
				"smokes": [],
				"sparks": [],
				"z": -135.0
			},
			"waaagh_banner": {
				"anchor": Vector2(913.5, 464.3),
				"fires": [Vector2(844.8, 447.4), Vector2(960.5, 456.3), Vector2(934.8, 188.4)],
				"foot_px": 136.2,
				"glows": [],
				"rect": Rect2(815.0, 175.8, 279.2, 305.0),
				"smokes": [],
				"sparks": [],
				"z": -106.1
			},
			"walls": {
				"anchor": Vector2(800.0, 6464.3),
				"fires": [Vector2(-238.5, 233.3), Vector2(-179.8, 233.3), Vector2(162.7, 229.3), Vector2(218.4, 229.3), Vector2(535.1, 227.5), Vector2(589.5, 227.5), Vector2(1010.5, 227.5), Vector2(1064.9, 227.5), Vector2(1381.6, 229.3), Vector2(1437.3, 229.3), Vector2(1779.8, 233.3), Vector2(1838.5, 233.3)],
				"foot_px": 0.0,
				"glows": [],
				"rect": Rect2(0.0, 149.2, 1600.0, 213.3),
				"smokes": [],
				"sparks": [],
				"z": -9999.0
			}
		},
		"keep": {
			"anchor": Vector2(800.0, 389.0),
			"width": 444.1
		}
	},
	"chaos": {
		"buildings": {
			"altar_of_sacrifice": {
				"anchor": Vector2(913.5, 464.3),
				"fires": [Vector2(843.8, 433.1), Vector2(966.0, 442.1)],
				"foot_px": 136.2,
				"glows": [Vector2(917.2, 409.0), Vector2(921.1, 323.0)],
				"rect": Rect2(813.3, 269.2, 289.2, 211.7),
				"smokes": [],
				"sparks": [],
				"z": -106.1
			},
			"dwelling_1": {
				"anchor": Vector2(172.3, 583.1),
				"fires": [Vector2(112.6, 518.0), Vector2(201.9, 510.0)],
				"foot_px": 235.4,
				"glows": [],
				"rect": Rect2(5.0, 412.5, 425.0, 203.3),
				"smokes": [],
				"sparks": [],
				"z": -84.9
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(385.4, 648.4), Vector2(670.8, 634.5)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(365.0, 425.0, 530.0, 269.2),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_2b": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(385.8, 489.2, 435.8, 187.5),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_3": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [Vector2(1013.0, 655.1), Vector2(1136.0, 661.3)],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(910.8, 244.2, 481.7, 468.3),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_3b": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(916.7, 390.0, 415.0, 314.2),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_4": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [],
				"foot_px": 237.7,
				"glows": [Vector2(1434.0, 531.2)],
				"rect": Rect2(1299.2, 355.0, 260.0, 225.0),
				"smokes": [],
				"sparks": [Vector2(1434.0, 531.2)],
				"z": -92.4
			},
			"dwelling_4b": {
				"anchor": Vector2(1432.3, 547.9),
				"fires": [],
				"foot_px": 237.7,
				"glows": [Vector2(1441.4, 529.1)],
				"rect": Rect2(1325.0, 259.2, 275.0, 331.7),
				"smokes": [Vector2(1385.1, 268.8), Vector2(1527.8, 295.0)],
				"sparks": [Vector2(1440.0, 547.7)],
				"z": -92.4
			},
			"power_hall_1": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [Vector2(331.4, 433.1)],
				"foot_px": 143.9,
				"glows": [],
				"rect": Rect2(277.5, 180.0, 230.0, 280.0),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"power_hall_2": {
				"anchor": Vector2(361.8, 445.5),
				"fires": [],
				"foot_px": 143.9,
				"glows": [Vector2(337.8, 116.0)],
				"rect": Rect2(261.7, 90.8, 267.5, 365.0),
				"smokes": [],
				"sparks": [],
				"z": -118.5
			},
			"relic_vault": {
				"anchor": Vector2(1279.4, 534.5),
				"fires": [Vector2(1230.7, 519.8), Vector2(1342.7, 527.7)],
				"foot_px": 167.0,
				"glows": [],
				"rect": Rect2(1206.7, 367.5, 289.2, 195.0),
				"smokes": [],
				"sparks": [],
				"z": -91.8
			},
			"treasury": {
				"anchor": Vector2(1163.7, 406.2),
				"fires": [Vector2(1104.8, 351.0), Vector2(1220.1, 358.9)],
				"foot_px": 138.3,
				"glows": [],
				"rect": Rect2(1098.3, 310.0, 160.0, 110.0),
				"smokes": [],
				"sparks": [],
				"z": -135.0
			},
			"walls": {
				"anchor": Vector2(800.0, 6464.3),
				"fires": [Vector2(-238.5, 233.3), Vector2(-179.8, 233.3), Vector2(162.7, 229.3), Vector2(218.4, 229.3), Vector2(535.1, 227.5), Vector2(589.5, 227.5), Vector2(1010.5, 227.5), Vector2(1064.9, 227.5), Vector2(1381.6, 229.3), Vector2(1437.3, 229.3), Vector2(1779.8, 233.3), Vector2(1838.5, 233.3)],
				"foot_px": 0.0,
				"glows": [],
				"rect": Rect2(0.0, 145.0, 1600.0, 257.5),
				"smokes": [],
				"sparks": [],
				"z": -9999.0
			}
		},
		"keep": {
			"anchor": Vector2(800.0, 389.0),
			"width": 444.1
		}
	}
}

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
	"walls": {
		"buildings": ["walls"],
		"foot": 0.0
	}
}

const TOWNS := {
	"sororitas": {
		"buildings": {
			"dwelling_1": {
				"anchor": Vector2(231.8, 577.7),
				"fires": [Vector2(176.2, 566.5), Vector2(337.4, 549.9)],
				"foot_px": 232.4,
				"glows": [],
				"rect": Rect2(50.0, 259.2, 479.2, 359.2),
				"smokes": [],
				"sparks": [],
				"z": -84.5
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
				"rect": Rect2(370.8, 398.3, 494.2, 316.7),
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
				"rect": Rect2(948.3, 345.0, 405.0, 385.8),
				"smokes": [],
				"sparks": [],
				"z": -67.3
			},
			"dwelling_4": {
				"anchor": Vector2(1390.5, 594.3),
				"fires": [Vector2(1274.4, 570.9), Vector2(1532.5, 596.3)],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1241.7, 209.2, 358.3, 445.8),
				"smokes": [],
				"sparks": [],
				"z": -81.9
			},
			"dwelling_4b": {
				"anchor": Vector2(1390.5, 594.3),
				"fires": [],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1274.2, 315.8, 325.8, 323.3),
				"smokes": [Vector2(1340.0, 319.1), Vector2(1486.4, 357.0)],
				"sparks": [Vector2(1397.2, 590.1)],
				"z": -81.9
			},
			"power_hall_1": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [Vector2(292.8, 443.3)],
				"foot_px": 146.4,
				"glows": [],
				"rect": Rect2(260.0, 200.0, 203.3, 265.8),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"power_hall_2": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [Vector2(289.3, 441.7), Vector2(353.5, 436.4)],
				"foot_px": 146.4,
				"glows": [],
				"rect": Rect2(254.2, 47.5, 240.0, 446.7),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"relic_vault": {
				"anchor": Vector2(1121.1, 530.3),
				"fires": [Vector2(1079.6, 521.0), Vector2(1169.3, 525.9)],
				"foot_px": 165.1,
				"glows": [],
				"rect": Rect2(1030.0, 374.2, 286.7, 193.3),
				"smokes": [],
				"sparks": [],
				"z": -89.8
			},
			"treasury": {
				"anchor": Vector2(1295.2, 458.7),
				"fires": [],
				"foot_px": 167.1,
				"glows": [],
				"rect": Rect2(1220.0, 337.5, 250.8, 145.0),
				"smokes": [Vector2(1354.7, 340.0)],
				"sparks": [],
				"z": -114.9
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
			"dwelling_1": {
				"anchor": Vector2(231.8, 577.7),
				"fires": [],
				"foot_px": 232.4,
				"glows": [],
				"rect": Rect2(74.2, 358.3, 422.5, 254.2),
				"smokes": [],
				"sparks": [],
				"z": -84.5
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(392.4, 646.0)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(372.5, 319.2, 508.3, 406.7),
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
				"anchor": Vector2(1390.5, 594.3),
				"fires": [Vector2(1314.4, 574.1), Vector2(1488.0, 591.2)],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1267.5, 366.7, 332.5, 274.2),
				"smokes": [],
				"sparks": [],
				"z": -81.9
			},
			"dwelling_4b": {
				"anchor": Vector2(1390.5, 594.3),
				"fires": [],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1252.5, 284.2, 347.5, 359.2),
				"smokes": [Vector2(1336.1, 301.1), Vector2(1369.3, 336.0), Vector2(1500.0, 321.6)],
				"sparks": [Vector2(1397.0, 596.5)],
				"z": -81.9
			},
			"power_hall_1": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [Vector2(277.9, 439.5)],
				"foot_px": 146.4,
				"glows": [],
				"rect": Rect2(223.3, 193.3, 264.2, 274.2),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"power_hall_2": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [],
				"foot_px": 146.4,
				"glows": [Vector2(295.3, 168.0)],
				"rect": Rect2(211.7, 139.2, 268.3, 322.5),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"relic_vault": {
				"anchor": Vector2(1121.1, 530.3),
				"fires": [],
				"foot_px": 165.1,
				"glows": [],
				"rect": Rect2(1043.3, 390.0, 270.0, 167.5),
				"smokes": [],
				"sparks": [],
				"z": -89.8
			},
			"treasury": {
				"anchor": Vector2(1295.2, 458.7),
				"fires": [],
				"foot_px": 167.1,
				"glows": [],
				"rect": Rect2(1196.7, 333.3, 246.7, 148.3),
				"smokes": [],
				"sparks": [],
				"z": -114.9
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
				"anchor": Vector2(231.8, 577.7),
				"fires": [Vector2(126.2, 558.7)],
				"foot_px": 232.4,
				"glows": [],
				"rect": Rect2(81.7, 458.3, 390.0, 166.7),
				"smokes": [],
				"sparks": [],
				"z": -84.5
			},
			"dwelling_2": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(385.9, 536.6), Vector2(662.1, 526.1)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(370.8, 465.0, 495.8, 251.7),
				"smokes": [],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_2b": {
				"anchor": Vector2(536.3, 653.1),
				"fires": [Vector2(434.9, 411.9), Vector2(564.9, 612.8)],
				"foot_px": 260.2,
				"glows": [],
				"rect": Rect2(371.7, 408.3, 530.0, 290.8),
				"smokes": [Vector2(434.9, 411.9)],
				"sparks": [],
				"z": -67.7
			},
			"dwelling_3": {
				"anchor": Vector2(1065.7, 656.8),
				"fires": [Vector2(956.6, 554.3), Vector2(1196.2, 564.0)],
				"foot_px": 262.1,
				"glows": [],
				"rect": Rect2(930.8, 464.2, 446.7, 245.8),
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
				"anchor": Vector2(1390.5, 594.3),
				"fires": [Vector2(1335.9, 300.6)],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1254.2, 283.3, 345.8, 359.2),
				"smokes": [Vector2(1335.9, 300.6), Vector2(1369.0, 335.4), Vector2(1488.3, 320.7)],
				"sparks": [Vector2(1396.7, 594.9)],
				"z": -81.9
			},
			"dwelling_4b": {
				"anchor": Vector2(1390.5, 594.3),
				"fires": [Vector2(1494.8, 578.4)],
				"foot_px": 265.7,
				"glows": [],
				"rect": Rect2(1274.2, 434.2, 325.8, 201.7),
				"smokes": [],
				"sparks": [],
				"z": -81.9
			},
			"power_hall_1": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [],
				"foot_px": 146.4,
				"glows": [Vector2(303.0, 264.0)],
				"rect": Rect2(255.8, 231.7, 205.0, 231.7),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"power_hall_2": {
				"anchor": Vector2(317.9, 450.7),
				"fires": [Vector2(256.2, 448.4), Vector2(383.7, 437.6), Vector2(255.4, 440.0), Vector2(383.1, 429.5)],
				"foot_px": 146.4,
				"glows": [Vector2(301.6, 250.2)],
				"rect": Rect2(191.7, 220.0, 344.2, 264.2),
				"smokes": [],
				"sparks": [],
				"z": -117.6
			},
			"relic_vault": {
				"anchor": Vector2(1121.1, 530.3),
				"fires": [],
				"foot_px": 165.1,
				"glows": [],
				"rect": Rect2(1038.3, 430.8, 252.5, 128.3),
				"smokes": [],
				"sparks": [],
				"z": -89.8
			},
			"treasury": {
				"anchor": Vector2(1295.2, 458.7),
				"fires": [Vector2(1250.0, 391.0), Vector2(1345.8, 397.7)],
				"foot_px": 167.1,
				"glows": [],
				"rect": Rect2(1229.2, 344.2, 235.8, 160.8),
				"smokes": [],
				"sparks": [],
				"z": -114.9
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
		"keep": {
			"anchor": Vector2(800.0, 389.0),
			"width": 444.1
		},
		"buildings": {
			"power_hall_1": {
				"rect": Rect2(232.5, 181.7, 232.5, 284.2),
				"anchor": Vector2(317.9, 450.7),
				"foot_px": 146.4,
				"z": -117.6,
				"fires": [Vector2(284.9, 438.2)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"power_hall_2": {
				"rect": Rect2(215.8, 90.0, 271.7, 404.2),
				"anchor": Vector2(317.9, 450.7),
				"foot_px": 146.4,
				"z": -117.6,
				"fires": [],
				"smokes": [],
				"glows": [Vector2(291.0, 115.3)],
				"sparks": []
			},
			"treasury": {
				"rect": Rect2(1193.3, 330.0, 217.5, 155.0),
				"anchor": Vector2(1295.2, 458.7),
				"foot_px": 167.1,
				"z": -114.9,
				"fires": [Vector2(1227.9, 393.4), Vector2(1376.0, 403.9)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"relic_vault": {
				"rect": Rect2(1029.2, 367.5, 252.5, 187.5),
				"anchor": Vector2(1121.1, 530.3),
				"foot_px": 165.1,
				"z": -89.8,
				"fires": [Vector2(1070.9, 516.8), Vector2(1178.3, 522.6)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_1": {
				"rect": Rect2(74.2, 409.2, 406.7, 203.3),
				"anchor": Vector2(231.8, 577.7),
				"foot_px": 232.4,
				"z": -84.5,
				"fires": [Vector2(178.1, 513.0), Vector2(264.8, 505.2)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_2": {
				"rect": Rect2(355.8, 425.0, 539.2, 270.0),
				"anchor": Vector2(536.3, 653.1),
				"foot_px": 260.2,
				"z": -67.7,
				"fires": [Vector2(385.4, 648.4), Vector2(670.8, 634.5)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_2b": {
				"rect": Rect2(385.8, 489.2, 440.8, 190.8),
				"anchor": Vector2(536.3, 653.1),
				"foot_px": 260.2,
				"z": -67.7,
				"fires": [],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_3": {
				"rect": Rect2(910.0, 244.2, 489.2, 469.2),
				"anchor": Vector2(1065.7, 656.8),
				"foot_px": 262.1,
				"z": -67.3,
				"fires": [Vector2(1013.0, 655.1), Vector2(1136.0, 661.3)],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_3b": {
				"rect": Rect2(914.2, 390.0, 420.8, 317.5),
				"anchor": Vector2(1065.7, 656.8),
				"foot_px": 262.1,
				"z": -67.3,
				"fires": [],
				"smokes": [],
				"glows": [],
				"sparks": []
			},
			"dwelling_4": {
				"rect": Rect2(1243.3, 378.3, 356.7, 275.8),
				"anchor": Vector2(1390.5, 594.3),
				"foot_px": 265.7,
				"z": -81.9,
				"fires": [],
				"smokes": [],
				"glows": [Vector2(1392.4, 575.8)],
				"sparks": [Vector2(1392.4, 575.8)]
			},
			"dwelling_4b": {
				"rect": Rect2(1257.5, 271.7, 342.5, 375.0),
				"anchor": Vector2(1390.5, 594.3),
				"foot_px": 265.7,
				"z": -81.9,
				"fires": [],
				"smokes": [Vector2(1337.9, 282.3), Vector2(1496.3, 312.1)],
				"glows": [Vector2(1398.7, 575.6)],
				"sparks": [Vector2(1397.0, 596.5)]
			},
			"walls": {
				"rect": Rect2(0.0, 145.0, 1600.0, 215.0),
				"anchor": Vector2(800.0, 6464.3),
				"foot_px": 0.0,
				"z": -9999.0,
				"fires": [Vector2(-238.5, 233.3), Vector2(-179.8, 233.3), Vector2(162.7, 229.3), Vector2(218.4, 229.3), Vector2(535.1, 227.5), Vector2(589.5, 227.5), Vector2(1010.5, 227.5), Vector2(1064.9, 227.5), Vector2(1381.6, 229.3), Vector2(1437.3, 229.3), Vector2(1779.8, 233.3), Vector2(1838.5, 233.3)],
				"smokes": [],
				"glows": [],
				"sparks": []
			}
		}
	}
}

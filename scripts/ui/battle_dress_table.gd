## The battlefield's obstacles cut from the paintings: where each stands and where its fires burn.
## Written by tools/art/make_battlefields.py; do not edit.

## kind -> [{"id": texture id under assets/gen/battle, "size": [w, h], "foot": [x, y] in 0..1, "fires": [[x, y], ...]}]
const OBSTACLES := {
	"rubble": [
		{"id": "obstacle_rubble_1", "size": [168, 238], "foot": [0.494, 0.996], "fires": [[0.298, 0.429], [0.506, 0.118]]},
		{"id": "obstacle_rubble_2", "size": [241, 233], "foot": [0.488, 0.996], "fires": []},
	],
	"crater": [
		{"id": "obstacle_crater_1", "size": [241, 230], "foot": [0.454, 0.996], "fires": [[0.622, 0.522]]},
		{"id": "obstacle_crater_2", "size": [241, 234], "foot": [0.49, 0.996], "fires": [[0.145, 0.111]]},
	],
	"wreck": [
		{"id": "obstacle_wreck_1", "size": [241, 216], "foot": [0.515, 0.995], "fires": []},
		{"id": "obstacle_wreck_2", "size": [241, 234], "foot": [0.496, 0.996], "fires": [[0.174, 0.09]]},
	],
	"ruin": [
		{"id": "obstacle_ruin_1", "size": [143, 241], "foot": [0.497, 0.992], "fires": []},
		{"id": "obstacle_ruin_2", "size": [187, 241], "foot": [0.489, 0.996], "fires": [[0.246, 0.228], [0.412, 0.668], [0.642, 0.639]]},
	],
	"bones": [
		{"id": "obstacle_bones_1", "size": [241, 234], "foot": [0.49, 0.996], "fires": [[0.133, 0.128]]},
	],
	"wall_sororitas": [
		{"id": "obstacle_wall_sororitas_1", "size": [208, 286], "foot": [0.481, 0.997], "fires": [[0.764, 0.472]]},
	],
	"wall_space_marines": [
		{"id": "obstacle_wall_space_marines_1", "size": [250, 271], "foot": [0.482, 0.996], "fires": [[0.636, 0.701], [0.82, 0.52], [0.932, 0.756]]},
	],
	"wall_orks": [
		{"id": "obstacle_wall_orks_1", "size": [177, 300], "foot": [0.477, 0.997], "fires": [[0.627, 0.383], [0.175, 0.5]]},
	],
	"wall_chaos": [
		{"id": "obstacle_wall_chaos_1", "size": [174, 300], "foot": [0.477, 0.997], "fires": [[0.833, 0.727], [0.397, 0.78], [0.121, 0.427]]},
	],
}

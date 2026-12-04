## Each forged piece's 9-slice in layout pixels, as [left, top, right, bottom]: margin
## (the corners that stay as forged), expand (how far the picture reaches outside its
## box) and content (the padding inside). UIKit.piece() reads it.
## Written by tools/ui/make_ui.py from assets/ui/slices.json; do not edit.

const SLICES := {
	"bar_bottom": {"margin": [32, 30, 32, 20], "expand": [0, 8, 0, 0], "content": [14, 6, 14, 6]},
	"bar_fill": {"margin": [8, 6, 8, 6], "expand": [0, 0, 0, 0], "content": [0, 0, 0, 0]},
	"bar_top": {"margin": [32, 20, 32, 30], "expand": [0, 0, 0, 8], "content": [14, 6, 14, 6]},
	"bar_track": {"margin": [8, 6, 8, 6], "expand": [0, 0, 0, 0], "content": [4, 3, 4, 3]},
	"button_disabled": {"margin": [24, 16, 24, 16], "expand": [3, 3, 3, 3], "content": [14, 7, 14, 7]},
	"button_hover": {"margin": [24, 16, 24, 16], "expand": [3, 3, 3, 3], "content": [14, 7, 14, 7]},
	"button_normal": {"margin": [24, 16, 24, 16], "expand": [3, 3, 3, 3], "content": [14, 7, 14, 7]},
	"button_pressed": {"margin": [24, 16, 24, 16], "expand": [3, 3, 3, 3], "content": [14, 8, 14, 6]},
	"frame_card": {"margin": [14, 14, 14, 14], "expand": [1, 1, 1, 1], "content": [10, 8, 10, 8]},
	"frame_map": {"margin": [36, 36, 36, 36], "expand": [0, 0, 0, 0], "content": [11, 11, 11, 11]},
	"frame_panel": {"margin": [32, 32, 32, 32], "expand": [4, 4, 4, 4], "content": [18, 16, 18, 16]},
	"frame_portrait": {"margin": [14, 14, 14, 14], "expand": [0, 0, 0, 0], "content": [6, 6, 6, 6]},
	"frame_unit": {"margin": [7, 7, 7, 7], "expand": [0, 0, 0, 0], "content": [4, 4, 4, 4]},
	"frame_well": {"margin": [10, 10, 10, 10], "expand": [0, 0, 0, 0], "content": [8, 4, 8, 4]},
	"frame_window": {"margin": [56, 56, 56, 56], "expand": [6, 6, 6, 6], "content": [34, 30, 34, 30]},
	"menu_disabled": {"margin": [80, 18, 32, 18], "expand": [3, 3, 3, 3], "content": [48, 6, 24, 6]},
	"menu_hover": {"margin": [80, 18, 32, 18], "expand": [3, 3, 3, 3], "content": [48, 6, 24, 6]},
	"menu_normal": {"margin": [80, 18, 32, 18], "expand": [3, 3, 3, 3], "content": [48, 6, 24, 6]},
	"menu_pressed": {"margin": [80, 18, 32, 18], "expand": [3, 3, 3, 3], "content": [48, 6, 24, 6]},
	"parchment": {"margin": [48, 48, 48, 48], "expand": [0, 0, 0, 0], "content": [40, 34, 40, 34]},
	"primary_disabled": {"margin": [22, 18, 22, 18], "expand": [3, 3, 3, 3], "content": [30, 9, 30, 9]},
	"primary_hover": {"margin": [22, 18, 22, 18], "expand": [3, 3, 3, 3], "content": [30, 9, 30, 9]},
	"primary_normal": {"margin": [22, 18, 22, 18], "expand": [3, 3, 3, 3], "content": [30, 9, 30, 9]},
	"primary_pressed": {"margin": [22, 18, 22, 18], "expand": [3, 3, 3, 3], "content": [30, 9, 30, 9]},
	"scroll_grabber_hover": {"margin": [6, 14, 6, 14], "expand": [0, 0, 0, 0], "content": [2, 2, 2, 2]},
	"scroll_grabber_normal": {"margin": [6, 14, 6, 14], "expand": [0, 0, 0, 0], "content": [2, 2, 2, 2]},
	"scroll_track": {"margin": [6, 12, 6, 12], "expand": [0, 0, 0, 0], "content": [2, 2, 2, 2]},
	"title_plaque": {"margin": [24, 20, 24, 20], "expand": [4, 4, 4, 4], "content": [40, 8, 40, 8]},
}

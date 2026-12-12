class_name WarRecordWindow
extends PanelContainer
## The war record (decision 0032): shown when a game ends. A line in the winner's voice,
## then a column for each side (its battles, losses, lairs, monster lords, relics,
## strongholds and heroes) and a chart of every side's army worth, day by day. The
## numbers are WarRecord's.

signal closed

const CHART := Vector2(1040, 190)
## With three or four sides the columns hold two rows more each: the chart, the counts and the
## heroes' cards are smaller, so the window and its title plaque fit a 1600x900 screen.
const CHART_MANY := Vector2(1040, 170)
const HERO_CARD := Vector2(68, 85)
const HERO_CARD_MANY := Vector2(54, 68)

var gs: GameState
var winner := -1


func setup(state: GameState, winner_seat: int) -> void:
	gs = state
	winner = winner_seat
	theme = UIKit.theme()
	UIKit.dress_window(self, "The war record")
	var many: bool = gs.data["players"].size() > 2
	var v := UIKit.vbox(6 if many else 10)
	add_child(v)
	var p := gs.player(winner)
	var lines: Array = CodexWindow.lore().get("victory", {}).get(String(p["faction"]), [])
	var voice := String(lines[absi(hash([gs.data.get("seed", 0), gs.data["day"]])) % lines.size()]) if not lines.is_empty() else ""
	var head := UIKit.rich("[center][font_size=22][i]%s[/i][/font_size]\n[color=#9a917f]%s[/color][/center]" % [voice, won_line(gs, winner)])
	head.custom_minimum_size = Vector2(CHART.x, 0)
	v.add_child(head)
	var cols := UIKit.hbox(14)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cols)
	for i in gs.data["players"].size():
		cols.add_child(_side(i))
	v.add_child(UIKit.heading("Army worth, day by day"))
	var chart := WorthChart.new()
	chart.custom_minimum_size = CHART_MANY if many else CHART
	chart.series = WarRecord.series(gs)
	chart.colors = gs.data["players"].map(func(pl): return UIKit.faction_text(String(pl["faction"])))
	chart.names = gs.data["players"].map(func(pl): return String(pl["name"]))
	v.add_child(UIKit.well(chart, [10, 8, 10, 8]))
	var foot := UIKit.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	var done := UIKit.make_primary(UIKit.button("Main menu", func(): closed.emit()))
	foot.add_child(done)
	done.call_deferred("grab_focus")
	v.add_child(foot)


## Who won, where and when. Allies who won together (decision 0029) are all named.
static func won_line(state: GameState, winner_seat: int) -> String:
	var winners: Array = state.data.get("winners", [])
	if not winners.has(winner_seat):
		winners = [winner_seat]
	if winners.size() > 1:
		var names: Array = winners.map(func(i): return "%s (%s)" % [state.player(int(i))["name"], GameData.factions[state.player(int(i))["faction"]]["name"]])
		return "%s won together on %s on day %d." % [GameState._and_list(names), state.data["map_name"], int(state.data["day"])]
	var p := state.player(winner_seat)
	return "%s, leading the %s, won on %s on day %d." % [p["name"], GameData.factions[p["faction"]]["name"], state.data["map_name"], int(state.data["day"])]


func _side(i: int) -> Control:
	var many: bool = gs.data["players"].size() > 2
	var p := gs.player(i)
	var rep := WarRecord.report(gs, i)
	var card := UIKit.card([16, 10, 16, 10] if many else [16, 12, 16, 12])
	card.custom_minimum_size = Vector2(maxf(320.0, (CHART.x - 14 * (gs.data["players"].size() - 1)) / gs.data["players"].size()), 0)
	var v := UIKit.vbox(4 if many else 6)
	card.add_child(v)
	var head := UIKit.hbox(10)
	head.add_child(Art.rect(Art.emblem(String(p["faction"])), Vector2(44, 44)))
	var who := UIKit.vbox(0)
	who.add_child(UIKit.label(String(p["name"]), 19, UIKit.faction_text(String(p["faction"]))))
	var won: bool = i == winner or gs.data.get("winners", []).has(i)
	who.add_child(UIKit.label("Victorious" if won else "Defeated", 15, UIKit.GOOD if won else UIKit.BAD))
	head.add_child(who)
	v.add_child(head)
	# Two pairs of columns side by side when there are two sides, one pair for three or four.
	var grid := GridContainer.new()
	grid.columns = 4 if gs.data["players"].size() <= 2 else 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 0 if many else 2)
	var counts: Dictionary = rep["counts"]
	var rows: Array = []
	for key in WarRecord.COUNTS:
		rows.append([String(WarRecord.COUNTS[key]), int(counts.get(key, 0))])
	rows.append(["Strongholds at the end", int(rep["strongholds"])])
	for r in rows:
		grid.add_child(UIKit.label(String(r[0]), 14 if many else 15, UIKit.DIM))
		var n := UIKit.label(str(int(r[1])), 14 if many else 15)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.custom_minimum_size = Vector2(36, 0)
		grid.add_child(n)
	v.add_child(grid)
	var heroes := HFlowContainer.new()
	heroes.add_theme_constant_override("h_separation", 6)
	heroes.add_theme_constant_override("v_separation", 6)
	for h in rep["heroes"].slice(0, 4):
		var hd = gs.hero_by_id(int(h["id"]))
		var pic := Art.hero_of(hd) if hd != null else Art.hero(String(h["class_id"]))
		var tip := "%s, level %d%s%s" % [h["name"], h["level"], (", " + String(h["title"])) if String(h["title"]) != "" else "", "" if h["alive"] else " (fallen)"]
		var c := UIKit.portrait_card(pic, "L%d" % int(h["level"]), tip, HERO_CARD_MANY if many else HERO_CARD, true)
		if not h["alive"]:
			c.modulate = Color(0.55, 0.45, 0.45)
		heroes.add_child(c)
	v.add_child(heroes)
	if not rep["heroes"].is_empty():
		var best: Dictionary = rep["heroes"][0]
		var line := "%s, level %d" % [best["name"], best["level"]]
		if String(best["title"]) != "":
			line += ", hailed as %s" % best["title"]
		var l := UIKit.label(line, 14, UIKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	return card


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


## Lines of each side's worth by day, in the side's colour, with the day under the axis.
class WorthChart:
	extends Control
	var series: Dictionary = {}
	var colors: Array = []
	var names: Array = []

	func _draw() -> void:
		var days: Array = series.get("days", [])
		var sides: Array = series.get("sides", [])
		var font := UIKit.body_font()
		var pad := Vector2(56, 22)
		# The key has a band of its own above the plot, so no line runs through a name.
		var key_h := 22.0
		var area := Rect2(Vector2(pad.x, 8 + key_h), size - Vector2(pad.x + 14, pad.y + 14 + key_h))
		draw_line(area.position + Vector2(0, area.size.y), area.end, Color(UIKit.GOLD, 0.5), 1.0)
		draw_line(area.position, area.position + Vector2(0, area.size.y), Color(UIKit.GOLD, 0.5), 1.0)
		if days.size() < 1:
			draw_string(font, area.position + Vector2(10, 30), "No days were counted in this game.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIKit.DIM)
			return
		var top := 1
		for s in sides:
			for v in s:
				top = maxi(top, int(v))
		var first := int(days[0])
		var last := maxi(first + 1, int(days[-1]))
		var at := func(day: int, v: int) -> Vector2:
			return Vector2(area.position.x + area.size.x * float(day - first) / float(last - first),
				area.position.y + area.size.y * (1.0 - float(v) / float(top)))
		for k in 3:
			var val := int(round(top * (k + 1) / 3.0))
			var y: float = at.call(first, val).y
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(1, 1, 1, 0.06), 1.0)
			draw_string(font, Vector2(4, y + 5), _short(val), HORIZONTAL_ALIGNMENT_LEFT, pad.x - 8, 13, UIKit.DIM)
		var step := maxi(1, int(ceil((last - first) / 10.0)))
		for d in range(first, last + 1, step):
			var x: float = at.call(d, 0).x
			draw_string(font, Vector2(x - 10, area.end.y + 18), "%d" % d, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIKit.DIM)
		for i in sides.size():
			var col: Color = colors[i] if i < colors.size() else UIKit.PARCHMENT
			var pts := PackedVector2Array()
			for j in days.size():
				pts.append(at.call(int(days[j]), int(sides[i][j])))
			if pts.size() == 1:
				draw_circle(pts[0], 4, col)
			else:
				draw_polyline(pts, Color(0, 0, 0, 0.6), 5.0, true)
				draw_polyline(pts, col, 2.5, true)
		# The key, top right: a stroke of each side's colour and its name.
		var kx := area.end.x - 8
		for i in range(names.size() - 1, -1, -1):
			var col: Color = colors[i] if i < colors.size() else UIKit.PARCHMENT
			var w := font.get_string_size(String(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			kx -= w
			draw_string(font, Vector2(kx, area.position.y - 8), String(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			kx -= 26
			draw_line(Vector2(kx, area.position.y - 13), Vector2(kx + 18, area.position.y - 13), col, 3.0)
			kx -= 18

	func _short(v: int) -> String:
		return "%.1fk" % (v / 1000.0) if v >= 1000 else str(v)

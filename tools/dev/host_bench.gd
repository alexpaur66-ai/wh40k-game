extends SceneTree
## Review tool: how long the battlefield takes to draw a host of figures (idea S1, decision 0035).
## Draws `n` battle figures every frame in three ways and prints, for each, the time the script
## spends building the frame, the draw calls the renderer makes and the frames per second:
##   full  - every figure as FigureRig draws a host's leader (outline four times + bent figure)
##   host  - n / HOST_MAX real hosts as the battlefield draws them (leader in full, ranks as quads)
##   quad  - the figure as one sheared rectangle, nothing else
## Run it with a real renderer (the draw calls are only counted there):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     -s res://tools/dev/host_bench.gd -- n=600 frames=120
## In the cloud the renderer is software (llvmpipe), so its frames per second say little; the
## script time and the draw calls carry over to a real PC.

const IDS := ["battle_sisters", "gretchin", "boyz", "intercessors", "cultists", "chaos_marines",
	"seraphim", "nobz", "tactical_marines", "plaguebearers", "termagants", "necron_warriors"]

var args := {"n": "600", "frames": "120"}


class Canvas:
	extends Control
	var mode := "full"
	var n := 600
	var rigs: Array = []
	var hosts: Array = []
	var toks: Array = []
	var spent_us := 0
	var t := 0.0

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		var cols := 30
		for i in n:
			var rig: FigureRig = rigs[(i / 50) % rigs.size()]
			var tok = toks[i % toks.size()]
			var at := Vector2(80.0 + float(i % cols) * 48.0, 120.0 + float(i / cols) * 36.0)
			match mode:
				"full":
					rig.draw(self, tok, at, 60.0, 70.0, 25.0, t, 1.0, Color(0, 0, 0, 0.5))
				"host":
					if i % FigureRig.HOST_MAX == 0:
						var hr: FigureRig = hosts[(i / FigureRig.HOST_MAX) % hosts.size()]
						var hat := Vector2(150.0 + float((i / FigureRig.HOST_MAX) % 5) * 280.0, 260.0 + float(i / FigureRig.HOST_MAX / 5) * 220.0)
						hr.draw(self, tok, hat, 150.0, 170.0, 50.0, t, 1.0, Color(0, 0, 0, 0.5))
				"quad":
					var tex: Texture2D = rig.poses["idle"]
					var ts := tex.get_size()
					var h := 60.0
					var w := h * ts.x / ts.y
					var bend := 0.02 * sin(t * 0.83 + float(i))
					var xf := Transform2D(Vector2(1, 0), Vector2(bend * 1.0, 1.0 + 0.014 * sin(t * 1.7 + float(i))), at)
					draw_set_transform_matrix(xf)
					draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		spent_us += Time.get_ticks_usec() - t0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()


class FakeTok:
	extends RefCounted
	var pos := Vector2.ZERO
	var offset := Vector2.ZERO
	var lift := 0.0
	var pose := "idle"
	var alive := true
	var count := 500
	var start := 500
	var alpha := 1.0
	var face := 1.0
	var big := false
	var lean := 0.0
	var burn := 0.0
	var flash := 0.0
	var flash_col := Color.WHITE


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	GameData.ensure_loaded()
	var c := Canvas.new()
	c.n = int(args["n"])
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(c)
	for id: String in IDS:
		var fig := Art.figure(id)
		if fig.is_empty():
			continue
		c.rigs.append(FigureRig.from_sheet(fig, 1, Art.figure_masks(id)))
		c.hosts.append(FigureRig.host(fig, Art.figure_masks(id), FigureRig.HOST_MAX))
		var tk := FakeTok.new()
		tk.count = 500
		tk.start = 500
		c.toks.append(tk)
	var frames := int(args["frames"])
	print("%d figures, %d frames each, %s" % [c.n, frames, RenderingServer.get_video_adapter_name()])
	for mode in ["full", "host", "quad"]:
		c.mode = mode
		for i in 10:
			await process_frame
		c.spent_us = 0
		var calls := 0
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await process_frame
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / frames
		print("%-6s script %6.2f ms a frame   draw calls %6d   frame %6.1f ms (%5.1f fps)" % [
			mode, float(c.spent_us) / 1000.0 / frames, calls / frames, wall, 1000.0 / wall])
	quit(0)

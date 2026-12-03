class_name Hex
## Hex grid math for a pointy-top, "odd-r" offset layout.
## Map cells are addressed as Vector2i(col, row). Odd rows are shifted half a hex right.

const SQRT3 := 1.7320508075688772

const _EVEN_ROW_DIRS := [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
const _ODD_ROW_DIRS := [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1)]


static func to_cube(c: Vector2i) -> Vector3i:
	var q := c.x - (c.y - (c.y & 1)) / 2
	var r := c.y
	return Vector3i(q, r, -q - r)


static func from_cube(cube: Vector3i) -> Vector2i:
	var col := cube.x + (cube.y - (cube.y & 1)) / 2
	return Vector2i(col, cube.y)


static func distance(a: Vector2i, b: Vector2i) -> int:
	var ca := to_cube(a)
	var cb := to_cube(b)
	return (absi(ca.x - cb.x) + absi(ca.y - cb.y) + absi(ca.z - cb.z)) / 2


static func neighbors(c: Vector2i) -> Array:
	var dirs: Array = _ODD_ROW_DIRS if (c.y & 1) == 1 else _EVEN_ROW_DIRS
	var out := []
	for d in dirs:
		out.append(c + d)
	return out


static func to_pixel(c: Vector2i, size: float) -> Vector2:
	return Vector2(size * SQRT3 * (c.x + 0.5 * (c.y & 1)), size * 1.5 * c.y)


static func from_pixel(p: Vector2, size: float) -> Vector2i:
	var q := (SQRT3 / 3.0 * p.x - 1.0 / 3.0 * p.y) / size
	var r := (2.0 / 3.0 * p.y) / size
	return from_cube(_cube_round(q, r, -q - r))


static func corners(center: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * size)
	return pts


static func _cube_round(fq: float, fr: float, fs: float) -> Vector3i:
	var q := roundi(fq)
	var r := roundi(fr)
	var s := roundi(fs)
	var dq := absf(q - fq)
	var dr := absf(r - fr)
	var ds := absf(s - fs)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	else:
		s = -q - r
	return Vector3i(q, r, s)

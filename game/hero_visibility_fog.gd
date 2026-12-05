extends RefCounted


const TILE: = 4.0
const CASTS: = 128
const REACH: = 12.5
const CORE: = 4.1
const EDGE: = 9.6
const U: = 0.021
const SHADER = preload("res://hero_visibility_fog.gdshader")
var grid: Dictionary = {}
var first: = PackedVector2Array()
var second: = PackedVector2Array()
var query_stamps: = PackedInt32Array()
var tick: = 0
var dirs: = PackedVector2Array()
var depths: = PackedFloat32Array()
var row: Image
var strip: ImageTexture
var sheet: ColorRect
var mat: ShaderMaterial
var center: = Vector2(INF, INF)
var anchor: = Vector2(INF, INF)
var age: = 0.0
var last_clock: = -1.0
var prev_gate_hash: = 0
var last_camera: = Vector3.INF
var last_dir: = Vector3.INF
var last_size: = Vector2.ZERO
var view_corner: = Vector2.ZERO
var view_x: = Vector2.ZERO
var view_y: = Vector2.ZERO
var casts_done: = 0
var build_time_us: = 0
var last_scan_walls: = 0

func setup(parent: Node, cells: Array) -> void :
	for cell in cells:
		var outline: Array = cell[0]
		var solid: Array = cell[1]
		for i in range(solid.size()):
			if not solid[i]: continue
			var j: = 2 * i
			var k: = (j + 2) % outline.size()
			var a: = Vector2(float(outline[j]), float(outline[j + 1])) * U
			var b: = Vector2(float(outline[k]), float(outline[k + 1])) * U
			if a.distance_squared_to(b) < 1e-05: continue
			var idx: = first.size()
			first.append(a);second.append(b)
			var lo: = Vector2i((a.min(b) / TILE).floor())
			var hi: = Vector2i((a.max(b) / TILE).floor())
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					var key: = Vector2i(x, y)
					if not grid.has(key): grid[key] = []
					grid[key].append(idx)
	query_stamps.resize(first.size())
	for i in range(CASTS):
		dirs.append(Vector2.from_angle(float(i) * TAU / CASTS))
	depths.resize(CASTS)
	row = Image.create_empty(CASTS, 1, false, Image.FORMAT_R8)
	row.fill(Color.WHITE)
	strip = ImageTexture.create_from_image(row)
	mat = ShaderMaterial.new();mat.shader = SHADER
	mat.set_shader_parameter("wall_map", strip)
	var layer: = CanvasLayer.new();layer.layer = 0
	parent.add_child(layer)
	sheet = ColorRect.new();sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sheet);sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.material = mat;sheet.hide()

func cast_wall(a: Vector2, b: Vector2, p: Vector2) -> void :
	var v: = a - p
	var w: = b - p
	if v.dot(w) > 0.0:
		var r: = b - a
		var closest: = v + r * clampf( - v.dot(r) / r.length_squared(), 0.0, 1.0)
		if closest.length_squared() > REACH * REACH: return
	var theta: = v.angle()
	var spread: = angle_difference(theta, w.angle())
	var s: float = CASTS / TAU
	var start: = ceili((theta + minf(spread, 0.0)) * s)
	var finish: = floori((theta + maxf(spread, 0.0)) * s)
	var delta: = b - a
	var numer: = v.cross(delta)
	for i in range(start, finish + 1):
		var id: = posmod(i, CASTS)
		var denom: = dirs[id].cross(delta)
		if absf(denom) < 1e-05: continue
		var t: = numer / denom
		if t > 0.018 and t < depths[id]: depths[id] = t

func update_map(p: Vector2, closed: Array) -> void :
	var began: = Time.get_ticks_usec()
	tick += 1;casts_done += 1;last_scan_walls = 0
	depths.fill(REACH)
	var lo: = Vector2i(((p - Vector2.ONE * REACH) / TILE).floor())
	var hi: = Vector2i(((p + Vector2.ONE * REACH) / TILE).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var key: = Vector2i(x, y)
			if not grid.has(key): continue
			for i: int in grid[key]:
				if query_stamps[i] == tick: continue
				query_stamps[i] = tick
				last_scan_walls += 1
				cast_wall(first[i], second[i], p)
	for g in closed:
		if g.size() < 3: continue
		var mid: = Vector2(float(g[0]), float(g[1])) * U
		var vec: = Vector2.RIGHT if int(g[2]) == 0 else Vector2.DOWN
		var half: = 2.4 if int(g[0]) == 750 and int(g[1]) == 519 else (3.62 if int(g[0]) == 750 and int(g[1]) == 862 else 1.65)
		if p.distance_squared_to(mid) < (REACH + half) * (REACH + half):
			cast_wall(mid - vec * half, mid + vec * half, p)
	var bytes: = PackedByteArray();bytes.resize(CASTS)
	for i in range(CASTS):
		bytes[i] = clampi(roundi(depths[i] * 255.0 / REACH), 0, 255)
	row.set_data(CASTS, 1, false, Image.FORMAT_R8, bytes)
	strip.update(row)
	anchor = p;age = 0.0
	mat.set_shader_parameter("wall_origin", anchor)
	build_time_us = Time.get_ticks_usec() - began

func project_floor(cam: Camera3D, p: Vector2) -> Vector2:
	var a: = cam.project_ray_origin(p)
	var dir: = cam.project_ray_normal(p)
	var hit: = a + dir * ((0.14 - a.y) / dir.y)
	return Vector2(hit.x, hit.z)

func present(f: Dictionary, cam: Camera3D) -> void :
	var enabled: int = f.get("state", 1)
	var show_fog: bool = enabled not in [0, 6] and not f.get("vis", []).is_empty()
	sheet.visible = show_fog
	if not show_fog:
		anchor = Vector2(INF, INF)
		return
	var h: Array = f.hero
	center = Vector2(float(h[0]), float(h[1])) * U
	var stamp: float = f.get("time", 0.0)
	age += clampf(stamp - last_clock, 0.0, 0.2)
	last_clock = stamp
	var gates: Array = f.get("closed", [])
	var gate_hash: = hash(gates)
	var change: = center.distance_squared_to(anchor)
	if change > (0.42 * 0.42) or (age >= 0.065 and change > (0.115 * 0.115)) or gate_hash != prev_gate_hash:
		prev_gate_hash = gate_hash
		update_map(center, gates)
	mat.set_shader_parameter("hero", center)
	var size: = cam.get_viewport().get_visible_rect().size
	if size != last_size or cam.position != last_camera or cam.rotation != last_dir:
		last_size = size;last_camera = cam.position;last_dir = cam.rotation
		view_corner = project_floor(cam, Vector2.ZERO)
		view_x = project_floor(cam, Vector2(size.x, 0.0)) - view_corner
		view_y = project_floor(cam, Vector2(0.0, size.y)) - view_corner
		mat.set_shader_parameter("origin", view_corner)
		mat.set_shader_parameter("basis_x", view_x)
		mat.set_shader_parameter("basis_y", view_y)

func marker_readable(screen: Vector2) -> bool:
	if not sheet.visible or last_size.x <= 0.0 or last_size.y <= 0.0: return true
	var pos: = view_corner + view_x * (screen.x / last_size.x) + view_y * (screen.y / last_size.y)
	var delta: = pos - anchor
	var sampled: = delta.length()
	var distant: = smoothstep(CORE, EDGE, pos.distance_to(center))
	var k: = posmod(roundi(delta.angle() * CASTS / TAU), CASTS)
	var surplus: = sampled - depths[k]
	var shade: = smoothstep( - 0.09, 1.14, surplus) * smoothstep(0.57, 2.1, pos.distance_to(center))
	return 1.0 - (1.0 - distant * 0.91) * (1.0 - shade * 0.94) < 0.81

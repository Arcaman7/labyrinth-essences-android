extends Node3D
const U = 0.021
const LightBudget = preload("res://scene_light_budget.gd")
var light_budget = LightBudget.new()
const HeroVisibility = preload("res://hero_visibility_fog.gd")
var hero_visibility: = HeroVisibility.new()
const CampaignGround = preload("res://campaign_ground.gd")
var landscape = CampaignGround.new()
const Relief026 = preload("res://campaign_relief_026.gd")
const Story026 = preload("res://campaign_story_026.gd")
const Ambience026 = preload("res://local_ambience_026.gd")
const SceneryBank026 = preload("res://scenery_instance_bank_026.gd")
var relief026: = Relief026.new()
var story026: = Story026.new()
var ambience026: = Ambience026.new()
const HUE = [
	"8e9486", "9f9981", "918676", "737b79", "9f8773", "778669", "8e7583", "808380", "776b88", "879c9c", 
	"87939e", "708e8d", "ab927f", "87819b", "ae9478", "68959d", "779397", "a28472", "91a8a4", "788667", 
	"8b8691", "9d886b", "80697c", "747e9a", "808b9d", "9c7461", "8cacc3", "77979b"]
var cells: Array
var columns: Array
var rooms: = {}
var stones: = {}
var partial: = {}
var room_levels: = {}
var dimmed: = {}
var under_material: ShaderMaterial
var kelp_mat: ShaderMaterial
var reed_mesh: Mesh
var torch_mesh: Mesh
var glow_mat: StandardMaterial3D
var mineral_mesh: Mesh
var gates: = {}
var last_gate_rows: Array = []
var camera_key: = Vector3(-10000000000.0, -10000000000.0, -10000000000.0)
var camera_updates: = 0
var gate_updates: = 0
var cam: Camera3D
var player_light: OmniLight3D
var water: MeshInstance3D
var mats: = {}
var sky: = Color("10222c")
var props: = {}
var solid: Mesh
var rock: Mesh
var grotto_rocks: Array[Mesh] = []
var grotto_stone: StandardMaterial3D
var grotto_dry: StandardMaterial3D
var grotto_iron: StandardMaterial3D
var grotto_bronze: StandardMaterial3D
var floor_mat: = {}
var wall_mat: = {}
var flame_mat: ShaderMaterial
var gate_iron: StandardMaterial3D
var gate_gold: StandardMaterial3D
var warm: StandardMaterial3D
var sample_time: float = 0.0
var eager: bool = false
const ROOM_LIMIT = 20
var room_cold_builds: int = 0
var room_instantiations: int = 0
var recent_rooms: Dictionary = {}
var stream_counter: int = 0
var pending_retire: Array[Node3D] = []
var last_biome: int = -1
var take_room_read: Callable

func room_path(id: int) -> String:
	return "res://assets/baked_rooms/room_%03d.scn" % id

func prepare_room(id: int, allow_fallback: bool = false, preloaded: PackedScene = null) -> bool:
	if rooms.has(id): return true
	var path: = room_path(id)
	var sc: = preloaded
	if sc == null and allow_fallback and take_room_read.is_valid(): sc = take_room_read.call(id)
	if sc == null and ResourceLoader.exists(path): sc = load(path)
	var room: Node3D
	if sc != null:
		room = sc.instantiate()
		room.visible = false
		add_child(room)
		room_instantiations += 1
	else:
		if not allow_fallback: return false
		room = room_make(id)
		room.hide()
		room_cold_builds += 1
	rooms[id] = room
	var shapes: Array = []
	var lights: Array = []
	for child in room.get_children():
		if child is OmniLight3D: lights.append(child)
		elif child is GeometryInstance3D:
			var original: Material = child.material_override
			var dark: Material = null
			shapes.append([child, original, dark, bool(child.has_meta("grotto_floor") or child.has_meta("campaign_floor"))])
	room.set_meta("fog_shapes", shapes)
	room.set_meta("fog_lights", lights)
	room.set_meta("light_scan_children", room.get_child_count())
	room.set_meta("scene_practicals", lights.filter( func(node: Node3D) -> bool: return node.has_meta("campaign_practical")))
	recent_rooms[id] = stream_counter
	return true

func practicals(room: Node3D) -> Array:
	var n: = room.get_child_count()
	if room.get_meta("light_scan_children") != n:
		room.set_meta("light_scan_children", n)
		room.set_meta("scene_practicals", room.get_children().filter( func(node: Node) -> bool: return node.has_meta("campaign_practical")))
	return room.get_meta("scene_practicals")

func apply_room_tier(id: int, tier: int) -> void :
	var prior: int = room_levels.get(id, -1)
	if prior == tier: return
	room_levels[id] = tier
	if prior >= 0 and (tier >= 3) == (prior >= 3): return
	var room: Node3D = rooms[id]
	for light_node in room.get_meta("fog_lights"):
		light_node.visible = tier < 3




func setup(lay: Dictionary) -> void :
	cells = lay.cells
	columns = lay.columns
	hero_visibility.setup(self, cells)
	var e: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101e28")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4c6cf")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 2.45
	env.fog_enabled = true
	env.fog_light_color = Color("2a454f")
	env.fog_density = 0.005
	env.fog_sky_affect = 0.0
	e.environment = env
	add_child(e)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43, -32, 0)
	sun.light_energy = 0.56
	sun.light_color = Color("a6c2d4")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 31.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.55
	add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 85.0
	add_child(cam)
	cam.current = true
	solid = bevel_box()
	rock = rough_rock()
	grotto_iron = material("metal", Color("414a46"), 1.1, 0.38)
	grotto_bronze = material("metal", Color("6c5a45"), 1.35, 0.31)
	gate_iron = material("metal", Color("626e70"), 1.4, 0.45)
	gate_gold = color_mat(Color("826644"), 0.41, 0.5)
	warm = color_mat(Color("e5b884"), 0.3, 0.05, Color("fb934b"), 0.75)
	player_light = light(self, Vector3.ZERO, Color("ffd19d"), 0.59, 3.8)
	var w: = PlaneMesh.new()
	w.size = Vector2(57, 41)
	water = MeshInstance3D.new()
	water.mesh = w
	under_material = ShaderMaterial.new()
	under_material.shader = preload("res://water.gdshader")
	under_material.set_shader_parameter("depth_grain", load("res://assets/stone/rift-albedo.png"))
	water.material_override = under_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

func color_mat(c: Color, roughness: float = 0.8, metal: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metal
	if energy > 0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func material(pattern: String, tint: Color, tiling: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m: = color_mat(tint, 0.85, metallic)
	m.albedo_texture = load("res://assets/stone/%s-albedo.png" % pattern)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/stone/%s-normal.png" % pattern)
	m.normal_scale = 1.0
	m.roughness_texture = load("res://assets/stone/%s-rough.png" % pattern)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * tiling
	m.uv1_triplanar_sharpness = 3.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	return m

func theme(k: int, wall: bool) -> StandardMaterial3D:
	var dict: = wall_mat if wall else floor_mat
	if dict.has(k):
		return dict[k]
	var sw: = Color(HUE[k % HUE.size()])
	var motif: = "flagstone"
	if (wall and k % 5 != 3) or k in [3, 5, 11, 14, 19, 21, 24, 25]:
		motif = "rift"
	if k in [10, 23, 26]:
		motif = "frost"
	if k in [7, 15, 20]:
		motif = "metal"
	if wall:
		sw = sw.darkened(0.22)
	var m: = material(motif, sw, 0.2 if not wall else 0.43, 0.08 if motif != "metal" else 0.4)
	dict[k] = m
	return m

func add_mesh(where: Node3D, model: Mesh, surface: Material, p: Vector3, factor: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var g: = MeshInstance3D.new()
	g.mesh = model
	g.material_override = surface
	g.position = p
	g.rotation = rot
	g.scale = factor
	if not shadow:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	where.add_child(g)
	return g

func light(where: Node3D, p: Vector3, c: Color, strength: float, reach: float) -> OmniLight3D:
	var l: = OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = strength
	l.omni_range = reach
	l.omni_attenuation = 0.95
	where.add_child(l)
	return l

func bevel_box() -> ArrayMesh:

	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for row in range(4):
		var h: float = [-0.5, -0.41, 0.41, 0.5][row]
		var r: = 0.42 if row in [0, 3] else 0.5
		var b: = 0.055
		rings.append(PackedVector3Array([Vector3( - r + b, h, - r), Vector3(r - b, h, - r), Vector3(r, h, - r + b), Vector3(r, h, r - b), Vector3(r - b, h, r), Vector3( - r + b, h, r), Vector3( - r, h, r - b), Vector3( - r, h, - r + b)]))
	for j in range(3):
		for i in range(8):
			var k: = (i + 1) % 8
			tri(st, rings[j][k], rings[j][i], rings[j + 1][i])
			tri(st, rings[j + 1][k], rings[j][k], rings[j + 1][i])
	for i in range(1, 7):
		tri(st, rings[3][0], rings[3][i], rings[3][i + 1])
		tri(st, rings[0][0], rings[0][i + 1], rings[0][i])
	st.generate_normals()
	return st.commit()

func rough_rock() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rr: = RandomNumberGenerator.new()
	rr.seed = 372721
	var a: Array[Vector3] = []
	var b: Array[Vector3] = []
	for i in range(7):
		var ang: = i * TAU / 7
		var r: = rr.randf_range(0.39, 0.56)
		a.append(Vector3(cos(ang) * r, -0.48 + rr.randf_range(-0.02, 0.08), sin(ang) * r))
		b.append(Vector3(cos(ang) * r * 0.74 + 0.07, rr.randf_range(0.28, 0.53), sin(ang) * r * 0.73))
	var peak: = Vector3(0.01, 0.56, -0.08)
	for i in range(7):
		var j: int = (i + 1) % 7
		tri(st, a[j], a[i], b[i]);tri(st, b[j], a[j], b[i]);tri(st, b[i], b[j], peak)
	st.generate_normals()
	return st.commit()

func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void :
	st.set_smooth_group(-1)
	st.add_vertex(a);st.add_vertex(b);st.add_vertex(c)

func grotto_rock(seed: int) -> Mesh:

	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rr: = RandomNumberGenerator.new()
	rr.seed = seed
	var floors: Array[PackedVector3Array] = []
	var profile: = PackedFloat32Array()
	for i in range(8):
		profile.append(rr.randf_range(0.41, 0.57))
	for j in range(4):
		var band: = PackedVector3Array()
		for i in range(8):
			var a: float = TAU * (float(i) / 8.0 + 0.035 * sin(float(i) * 2.9))
			var r: float = profile[i] * [0.9, 1.0, 0.94, 0.76][j]
			band.append(Vector3(cos(a) * r + 0.055 * float(j), [ - 0.51, - 0.28, 0.25, 0.49][j] + rr.randf_range( - 0.069, 0.069), sin(a) * r - 0.022 * float(j)))
		floors.append(band)
	for j in range(3):
		for i in range(8):
			var k: int = (i + 1) % 8
			tri(st, floors[j][k], floors[j][i], floors[j + 1][i])
			tri(st, floors[j + 1][k], floors[j][k], floors[j + 1][i])
	for i in range(1, 7):
		tri(st, floors[3][0], floors[3][i], floors[3][i + 1])
		tri(st, floors[0][0], floors[0][i + 1], floors[0][i])
	st.generate_normals()
	return st.commit()

func torch_flame() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(7):
		var a: = float(i) * TAU / 7.0
		var b: = float(i + 1) * TAU / 7.0
		var p: = Vector3(cos(a), 0, sin(a)) * 0.52
		var q: = Vector3(cos(b), 0, sin(b)) * 0.52
		for item in [[p, Vector2(0.1, 0.77)], [q, Vector2(0.9, 0.77)], [Vector3( - 0.14, 0.65, 0.1), Vector2(0.5, 0.02)], [q, Vector2(0.9, 0.77)], [p, Vector2(0.1, 0.77)], [Vector3(0, - 0.46, 0), Vector2(0.5, 1.0)]]:
			st.set_uv(item[1])
			st.add_vertex(item[0])
	st.generate_normals()
	return st.commit()

func reeds() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(3):
		var a: = float(k) * TAU / 3.0
		var side: = Vector3(cos(a), 0, sin(a)) * 0.12
		var lean: = Vector3( - sin(a), 0, cos(a))
		var l: = Vector3.ZERO
		var r: = Vector3.ZERO
		for j in range(1, 5):
			var t: = float(j) / 4.0
			var m: = lean * t * t * 0.39 + Vector3.UP * t * (0.83 + float(k) * 0.07)
			var width: = sin(t * PI) * 0.91
			var nl: = m - side * width
			var nr: = m + side * width
			for item in [[l, Vector2(0.0, t - 0.25)], [r, Vector2(1.0, t - 0.25)], [nl, Vector2(0.0, t)], [r, Vector2(1.0, t - 0.25)], [nr, Vector2(1.0, t)], [nl, Vector2(0.0, t)]]:
				st.set_uv(item[1])
				st.add_vertex(item[0])
			l = nl
			r = nr
	st.generate_normals()
	return st.commit()

func apply_wear_atlas(mat: ShaderMaterial, id: int) -> void :
	mat.set_shader_parameter("wear_survey", preload("res://assets/stone/campaign-wear-026.png"))

	mat.set_shader_parameter("wear_tile_origin", Vector2(float(id % 16) * 32.0 + 0.5, float(floori(float(id) / 16.0)) * 32.0 + 0.5) / Vector2(512.0, 256.0))

func grotto_floor_material(id: int, points: PackedVector2Array) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = preload("res://grotto_floor.gdshader")
	mat.set_shader_parameter("slate", preload("res://assets/hd_terrain/grotto-slate.png"))
	mat.set_shader_parameter("slopes", preload("res://assets/hd_terrain/grotto-slopes.png"))
	mat.set_shader_parameter("wet_survey", load("res://assets/stone/grotto-wet-%03d.png" % id))
	apply_wear_atlas(mat, id)
	var low: Vector2 = points[0]
	var high: Vector2 = low
	for p in points:
		low = Vector2(minf(low.x, p.x), minf(low.y, p.y))
		high = Vector2(maxf(high.x, p.x), maxf(high.y, p.y))
	mat.set_shader_parameter("min_point", low)
	mat.set_shader_parameter("inverse_extent", Vector2(1.0 / maxf(high.x - low.x, 0.001), 1.0 / maxf(high.y - low.y, 0.001)))
	return mat

func floor_mesh(points: PackedVector2Array) -> Mesh:
	var ids: = Geometry2D.triangulate_polygon(points)
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for id in ids:
		var p: = points[id]
		st.set_normal(Vector3.UP)
		st.set_uv(p)
		st.add_vertex(Vector3(p.x, 0, p.y))
	return st.commit() if ids.size() > 0 else null

func mult(parent: Node3D, m: Mesh, ts: Array, mat: Material, atmosphere: bool = false) -> void :
	if ts.is_empty(): return
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = ts.size()
	var placements: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(ts.size()):
		placements.append(ts[i][0])
		colors.append(ts[i][1])
	var instance: = MultiMeshInstance3D.new()
	instance.multimesh = mm
	SceneryBank026.store(instance, placements, colors)
	instance.material_override = mat
	if atmosphere:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func block(ts: Array, p: Vector3, sz: Vector3, r: Vector3, tint: Color = Color.WHITE) -> void :
	ts.append([Transform3D(Basis.from_euler(r).scaled_local(sz), p), tint])

func prepare_fallback_art() -> void :


	if not grotto_rocks.is_empty(): return
	for seed in [641, 592, 783]:
		grotto_rocks.append(grotto_rock(seed))
	grotto_stone = material("grotto-wall", Color("838575"), 0.57)
	grotto_stone.albedo_texture = load("res://assets/hd_terrain/wall-ashlar-color.png")
	grotto_stone.normal_texture = load("res://assets/hd_terrain/wall-ashlar-normal.png")
	grotto_stone.roughness_texture = null
	grotto_stone.normal_scale = 0.72
	grotto_dry = material("grotto-wall", Color("918f7e"), 0.43)
	grotto_dry.albedo_texture = grotto_stone.albedo_texture
	grotto_dry.normal_texture = grotto_stone.normal_texture
	grotto_dry.roughness_texture = null
	grotto_dry.normal_scale = 0.57
	flame_mat = ShaderMaterial.new()
	flame_mat.shader = preload("res://dungeon_atmosphere.gdshader")
	torch_mesh = torch_flame()
	reed_mesh = reeds()
	kelp_mat = ShaderMaterial.new()
	kelp_mat.shader = flame_mat.shader
	kelp_mat.set_shader_parameter("effect", 1)
	glow_mat = color_mat(Color("6a7c73"), 0.69, 0.06, Color("368d84"), 0.18)
	mineral_mesh = rough_rock()

func room_make(id: int) -> Node3D:
	prepare_fallback_art()
	var entry: Array = cells[id]
	var shape: Array = entry[0]
	var edges: Array = entry[1]
	var region: int = int(entry[2])
	var style: int = landscape.room_style(region, int(entry[6]), float(entry[4]))
	var hallway: bool = entry[3]
	var room: = Node3D.new()
	room.name = "Room_%03d" % id
	add_child(room)
	var center: = Vector2(entry[4], entry[5]) * U
	room.position = Vector3(center.x, 0, center.y)
	var points: = PackedVector2Array()
	for q in range(0, shape.size(), 2):
		points.append(Vector2(shape[q], shape[q + 1]) * U - center)
	var floor_model: = floor_mesh(points)
	if floor_model:
		if region == 0:
			var slate: = add_mesh(room, floor_model, grotto_floor_material(id, points), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, false)
			slate.set_meta("grotto_floor", true)
		else:
			var skin: ShaderMaterial = landscape.floor_mat(style)
			apply_wear_atlas(skin, id)
			var lo: Vector2 = points[0]
			var hi: Vector2 = lo
			for p in points:
				lo = lo.min(p);hi = hi.max(p)
			skin.set_shader_parameter("min_point", lo)
			skin.set_shader_parameter("inverse_extent", Vector2(1.0 / maxf(hi.x - lo.x, 0.01), 1.0 / maxf(hi.y - lo.y, 0.01)))
			var floor_instance: = add_mesh(room, floor_model, skin, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, false)
			floor_instance.set_meta("campaign_floor", true)
			room.set_meta("campaign_region", region)
			room.set_meta("campaign_style", style)
	var rr: = RandomNumberGenerator.new()
	rr.seed = id * 1371 + 41
	var masonry: = []; var rubble: = []; var ledge: = []; var sparks: = []; var wood: = []; var outer: = []; var flora: = []; var minerals: = []
	var strata: Array[Array] = [[], [], []]
	var trims: Array[Array] = [[], [], []]
	var natural: = RandomNumberGenerator.new()
	natural.seed = id * 479 + 991
	var carved: bool = style not in CampaignGround.NATURAL
	var regional_sets: Array[Array] = [[], [], [], [], []]
	var art_count: int = 0
	for j in range(points.size()):
		if not edges[j]: continue
		var a: = points[j]
		var b: = points[(j + 1) % points.size()]

		var v: = (b - a).normalized()
		var outward: = Vector2(v.y, - v.x)
		var rear: bool = outward.y < -0.25
		var near: bool = outward.y > 0.36
		var yaw: float = - atan2(v.y, v.x)
		var dist: = a.distance_to(b)
		var count: int = maxi(1, ceili(dist / 0.9))
		var tall: float = 2.15 if rear else (0.3 if near else 1.04)
		if hallway: tall *= 0.68
		if region == 0: tall *= 0.81
		else: tall = landscape.side_height(style, rear, near, hallway)
		if region != 0 and rear and not hallway and dist > 1.14 and art_count < 3:
			var spot: = a.lerp(b, clampf(0.2 + float(j % 3) * 0.23, 0.2, 0.74)) - outward * 0.18
			landscape.material_geometry(self, regional_sets, style, j, Vector3(spot.x, 0.0, spot.y), yaw, natural)
			art_count += 1
			if dist > 4.8 and art_count < 3:
				spot = a.lerp(b, 0.81) - outward * 0.2
				landscape.material_geometry(self, regional_sets, style, j + 1, Vector3(spot.x, 0.0, spot.y), yaw, natural)
				art_count += 1
		for i in range(count):
			var along: = float(i + 0.5) / count
			var pos: = a.lerp(b, along) + outward * 0.16
			var th: float = rr.randf_range(0.3, 0.54)
			if region == 0:
				var hh: float = tall * rr.randf_range(0.59, 1.1)
				var tint: = rr.randf_range(0.66, 0.93)
				var stone_targets: = strata[(i + j * 2 + id) % 3]
				block(stone_targets, Vector3(pos.x, hh * 0.28 - 0.16, pos.y), Vector3(dist / count * 1.66, hh * 1.23, th * rr.randf_range(2.0, 3.0)), Vector3(rr.randf_range( - 0.23, 0.23), yaw + rr.randf_range( - 0.45, 0.45), rr.randf_range( - 0.27, 0.27)), Color(tint * 0.98, tint, tint * 0.95))
				if rear and natural.randf() < 0.68:
					var fracture: = pos + outward * natural.randf_range( - 0.2, 0.12)
					block(stone_targets, Vector3(fracture.x, hh * 0.55 - 0.08, fracture.y), Vector3(dist / count * natural.randf_range(0.82, 1.7), natural.randf_range(0.27, 0.46), th * 1.75), Vector3(0.06, yaw + 0.19, - 0.12), Color(tint * 0.89, tint * 0.91, tint * 0.89))
			elif not carved:
				var hh: float = tall * rr.randf_range(0.6, 1.14)
				var tint: = rr.randf_range(0.72, 1.04)
				var group: = strata[(i + j * 2 + id) % 3]
				block(group, Vector3(pos.x, hh * 0.31 - 0.16, pos.y), Vector3(dist / count * 1.73, hh * 1.19, th * rr.randf_range(1.7, 2.7)), Vector3(rr.randf_range( - 0.24, 0.24), yaw + rr.randf_range( - 0.37, 0.37), rr.randf_range( - 0.2, 0.2)), Color(tint, tint, tint))
				if rear and (i + j) % 3 == 0:
					block(group, Vector3(pos.x, hh * 0.52 - 0.07, pos.y), Vector3(dist / count * 1.18, 0.21, th * 1.73), Vector3(0.08, yaw + 0.2, - 0.13), Color(tint * 0.89, tint * 0.94, tint * 0.91))
			else:
				var tiers: int = 3 if rear else (1 if near else 2)
				for k in range(tiers):
					var ht: float = tall / tiers
					var factor: = rr.randf_range(0.66, 1.28)
					block(masonry, Vector3(pos.x + v.x * (k % 2) * 0.1, ht * (k + 0.5) - 0.14, pos.y + v.y * (k % 2) * 0.1), Vector3(dist / count * 0.995, ht * 0.94, th), Vector3(natural.randf_range( - 0.035, 0.035), yaw + natural.randf_range( - 0.055, 0.055), natural.randf_range( - 0.04, 0.04)), Color(factor, factor, factor, 1))
				if rear and natural.randf() < 0.44:
					block(rubble, Vector3(pos.x, tall - 0.16, pos.y), Vector3(dist / count * natural.randf_range(0.6, 1.05), natural.randf_range(0.17, 0.37), th * 1.15), Vector3(0.04, yaw + natural.randf_range( - 0.14, 0.14), 0.07), Color(0.83, 0.88, 0.86))
				if rear or near:
					block(ledge, Vector3(pos.x, tall - 0.12, pos.y), Vector3(dist / count * 1.06, 0.15, th * 1.28), Vector3(0, yaw, 0), Color.WHITE)
			if i % 2 == 0 and not hallway:
				var ext: = pos + outward * rr.randf_range(0.73, 1.39)
				var high: float = rr.randf_range(0.5, 1.15) * (1.7 if rear else 0.6)
				var tint: = rr.randf_range(0.4, 0.69)
				var destination: Array = strata[(i + j + 1) % 3] if region == 0 or not carved else outer
				block(destination, Vector3(ext.x, high * 0.18 - 0.36, ext.y), Vector3(rr.randf_range(1.1, 2.0), high * (0.76 if region == 0 else 1.0), rr.randf_range(0.77, 1.45)), Vector3(0.13, yaw + rr.randf_range( - 0.64, 0.64), - 0.13), Color(tint, tint, tint))
				if region in [0, 2, 4, 8, 14, 16, 19, 22] and rr.randf() < 0.64:
					for k in range(3):
						var twig: = ext.lerp(pos, 0.65) + v * rr.randf_range( - 0.34, 0.34)
						block(flora, Vector3(twig.x, - 0.17, twig.y), Vector3(0.37, rr.randf_range(0.25, 0.68), 0.39), Vector3(rr.randf_range( - 0.43, 0.43), yaw, rr.randf_range( - 0.36, 0.36)), Color("465340").lerp(Color("87906c"), natural.randf() * 0.54))
				if region in [0, 6, 10, 12, 22, 25, 26] and rr.randf() < 0.19:
					var veins: = pos - outward * 0.35
					for k in range(4):
						var v0: = veins + v * rr.randf_range( - 0.22, 0.22) + outward * rr.randf_range( - 0.2, 0.23)
						block(minerals, Vector3(v0.x, 0.09, v0.y), Vector3(0.13, rr.randf_range(0.21, 0.41), 0.13), Vector3(rr.randf_range( - 0.35, 0.35), yaw, rr.randf_range( - 0.35, 0.35)))
			if i == 0 and rear and not hallway and j % 5 == 1:
				var step: = pos - outward * 0.16
				var p: = Vector3(step.x, 1.16, step.y)
				if region == 0:

					for brace in range(3):
						var ang: = float(brace) * TAU / 3.0 + yaw
						block(wood, p + Vector3(cos(ang) * 0.13, - 0.57, sin(ang) * 0.13), Vector3(0.058, 1.05, 0.062), Vector3(0.14, ang, 0.11))
					block(wood, p + Vector3.UP * 0.15, Vector3(0.35, 0.15, 0.34), Vector3(0, yaw, 0))
					block(wood, p + Vector3.UP * 0.23, Vector3(0.23, 0.081, 0.22), Vector3(0, yaw + 0.33, 0))
				else:
					block(wood, p, Vector3(0.14, 0.37, 0.14), Vector3(0, 0, 0.13))
				block(sparks, p + Vector3.UP * 0.32, Vector3(0.09, 0.27, 0.12), Vector3(0.16, 0.29, 0.12))
				if room.get_child_count() < 4:
					var lamp: = light(room, p + Vector3.UP * 0.4, Color("ffc08b") if region % 5 != 4 else Color("81cbdc"), 2.05, 4.7)
					lamp.set_meta("wavering", natural.randf() * TAU)
					if region != 0: lamp.set_meta("campaign_practical", true)
				for m in range(15): natural.randf()
			if rr.randf() < 0.45 and dist > 0.23:
				var flat: = pos - outward * rr.randf_range(0.2, 0.65)
				block(rubble, Vector3(flat.x, 0.045, flat.y), Vector3(rr.randf_range(0.18, 0.38), rr.randf_range(0.07, 0.17), rr.randf_range(0.2, 0.36)), Vector3(0, rr.randf() * TAU, 0))
		if region == 0 and dist > 0.38 and not hallway:

			var chips: int = mini(7, maxi(1, floori(dist * 0.72)))
			for piece in range(chips):
				var s: float = (float(piece) + natural.randf_range(0.15, 0.83)) / float(chips)
				var p: = a.lerp(b, s) - outward * natural.randf_range(0.22, 0.6)
				var sz: = natural.randf_range(0.089, 0.29)
				if Geometry2D.is_point_in_polygon(p, points):
					block(rubble, Vector3(p.x, 0.006, p.y), Vector3(sz, natural.randf_range(0.027, 0.081), sz * natural.randf_range(0.47, 0.97)), Vector3(0.0, yaw + natural.randf_range(-1.0, 1.0), 0), Color(0.82, 0.86, 0.83).lerp(Color(0.54, 0.55, 0.49), natural.randf()))
		if near and dist > 0.08:
			var p: = a.lerp(b, 0.5)
			block(ledge, Vector3(p.x, - 0.32, p.y), Vector3(dist, 0.56, 0.45), Vector3(0, yaw, 0))

	for c in columns:
		var p: = Vector2(c[0], c[1]) * U - center
		if not Geometry2D.is_point_in_polygon(p, points): continue
		if region == 0:

			for k in range(3):
				var r: float = float(k) * 0.025
				block(trims[(id + k) % 3], Vector3(p.x - r, 0.31 + k * 0.45, p.y + r), Vector3(0.63 - r, 0.71, 0.64 - r), Vector3(0.04, 0.31 + (k % 2) * 0.21, - 0.05 + float(k) * 0.06), Color(0.81, 0.83, 0.8))
			block(trims[(id + 1) % 3], Vector3(p.x, 1.43, p.y), Vector3(0.76, 0.19, 0.75), Vector3( - 0.055, 0.44, 0.07), Color(0.75, 0.77, 0.71))
			block(trims[id % 3], Vector3(p.x, 0.07, p.y), Vector3(0.86, 0.24, 0.86), Vector3(0, 0.27, 0), Color(0.76, 0.79, 0.74))
			continue
		for k in range(5):
			block(masonry, Vector3(p.x, 0.17 + k * 0.34, p.y), Vector3(0.6 - k * 0.034, 0.34, 0.6 - k * 0.034), Vector3(0, (k % 2) * 0.08, 0))
		block(ledge, Vector3(p.x, 1.79, p.y), Vector3(0.73, 0.19, 0.73), Vector3.ZERO)
		block(ledge, Vector3(p.x, 0.065, p.y), Vector3(0.82, 0.13, 0.82), Vector3.ZERO)
	if not hallway and region % 3 == 0:
		for k in range(8):
			var a: = rr.randf() * TAU
			var p: = Vector2(cos(a), sin(a)) * rr.randf_range(0.9, 4.2)
			if not Geometry2D.is_point_in_polygon(p, points): continue
			block(rubble, Vector3(p.x, 0.05, p.y), Vector3(0.22, 0.1, 0.27), Vector3(0, a, 0))
	var wall_skin: StandardMaterial3D = grotto_stone if region == 0 else landscape.stone_mat(self, style)
	var trim_skin: StandardMaterial3D = grotto_dry if region == 0 else landscape.stone_mat(self, style, true)
	if region == 0 or not carved:
		for i in range(3):
			mult(room, grotto_rocks[i], strata[i], wall_skin)
			mult(room, grotto_rocks[i], trims[i], trim_skin)
	if art_count > 0:
		var env_models: Array[Mesh] = [solid, grotto_rocks[id % 3], landscape.shaft, landscape.arc, landscape.adornment]
		for group in range(regional_sets.size()):
			mult(room, env_models[group], regional_sets[group], trim_skin, true)
		room.set_meta("campaign_sets", art_count)
	mult(room, solid, masonry, wall_skin);mult(room, rock, rubble, wall_skin)
	mult(room, solid, ledge, trim_skin);mult(room, solid, wood, grotto_iron if region == 0 else gate_iron);mult(room, torch_mesh, sparks, flame_mat, true)
	mult(room, rock, outer, wall_skin);mult(room, reed_mesh, flora, kelp_mat, true);mult(room, mineral_mesh, minerals, grotto_dry if region == 0 else glow_mat)
	relief026.dress(self, room, points, edges, style, id, hallway, wall_skin, trim_skin)
	story026.dress(self, room, points, edges, style, id, hallway)
	ambience026.dress(room, points, edges, style, id, hallway)
	room.set_meta("living_environment_026", style)
	return room

func false_vec() -> Vector3: return Vector3.ONE

func grotto_gate(p: Vector2) -> bool:
	for entry in cells:
		if int(entry[2]) != 0: continue
		var shape: Array = entry[0]
		var polygon: = PackedVector2Array()
		for j in range(0, shape.size(), 2):
			polygon.append(Vector2(shape[j], shape[j + 1]))
		if Geometry2D.is_point_in_polygon(p, polygon): return true
		for j in range(polygon.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, polygon[j], polygon[(j + 1) % polygon.size()])) < 4.0: return true
	return false

func gate_make(grotto: bool = false) -> Node3D:
	var n: = Node3D.new()
	add_child(n)
	var blocks: = []; var trim: = []
	for i in range(7):
		var bar: = float(i - 3) * 0.43
		block(blocks, Vector3(bar, 1.12, 0), Vector3(0.105, 2.2, 0.15), Vector3(0, 0, (i % 3 - 1) * 0.025))
		block(trim, Vector3(bar, 2.19, 0), Vector3(0.14, 0.26, 0.16), Vector3(0, 0, 0.12))
	for j in [0.35, 1.29, 1.82]:
		block(blocks, Vector3(0, j, 0.07), Vector3(2.94, 0.13, 0.13), Vector3.ZERO)
	block(trim, Vector3(0, 1.19, 0.18), Vector3(0.43, 0.48, 0.13), Vector3(0, 0, 0.31))
	mult(n, solid, blocks, grotto_iron if grotto else gate_iron);mult(n, solid, trim, grotto_bronze if grotto else gate_gold)
	return n

func ledge_mark(where: Node3D, p: Vector3) -> void :
	var slabs: Material = theme(0, true)
	add_mesh(where, solid, slabs, p + Vector3.UP * 0.071, Vector3(0.8, 0.15, 0.78))
	add_mesh(where, rock, slabs, p + Vector3.UP * 0.287, Vector3(0.65, 0.39, 0.61))
	add_mesh(where, solid, grotto_bronze, p + Vector3.UP * 0.477, Vector3(0.42, 0.075, 0.39))
	var relic: StandardMaterial3D = color_mat(Color("bd9b6b"), 0.57, 0.14, Color("c39758"), 0.56)
	add_mesh(where, rock, relic, p + Vector3.UP * 0.646, Vector3(0.18, 0.26, 0.18), Vector3(0.13, 0, 0.13), false)
	light(where, p + Vector3.UP * 0.79, Color("e7b177"), 0.84, 3.8)

func dark_variant(raw: StandardMaterial3D) -> StandardMaterial3D:
	var key: Variant = raw.resource_path if not raw.resource_path.is_empty() else raw.get_instance_id()
	if not dimmed.has(key):
		var shade: = raw.duplicate() as StandardMaterial3D
		shade.albedo_color = raw.albedo_color.darkened(0.53).lerp(Color("162c35"), 0.32)
		shade.emission_energy_multiplier = 0.0
		dimmed[key] = shade
	return dimmed[key]

func present(f: Dictionary, height_px: float) -> void :
	stream_counter += 1
	sample_time = float(f.get("time", 0.0))
	var pose: Array = f.hero
	var t: Vector3 = Vector3(f.cam[0] * U, 0, f.cam[1] * U)
	var dist: = 20.0
	var normal: = Vector3(0, sqrt(1.0 - 0.78 * 0.78) * -1, - 0.78)
	var view_size: = height_px * U / maxf(0.5, float(f.cam[2]))
	var next_camera_key: = Vector3(t.x, t.z, view_size)
	t.z += view_size * 0.01 / 0.78
	if next_camera_key != camera_key:
		camera_key = next_camera_key
		cam.size = view_size
		cam.position = t - normal * dist
		cam.look_at(t)
		camera_updates += 1
	player_light.position = Vector3(pose[0] * U, 1.6, pose[1] * U + 0.3)
	water.position = Vector3(t.x, -0.59, t.z)
	under_material.set_shader_parameter("walker", player_light.position)
	var keep: = {}
	var visible_rooms: Dictionary = {}
	for pair in f.vis:
		var id: int = pair[0]
		if id < 0 or id >= cells.size(): continue
		var entry: Array = cells[id]
		var pos: = Vector3(entry[4] * U, 0, entry[5] * U)
		if pos.distance_to(t) > 22: continue
		if not prepare_room(id, true): continue
		var instance: Node3D = rooms[id]
		var tier: int = pair[1]
		apply_room_tier(id, tier)
		if not instance.visible: instance.show()
		recent_rooms[id] = stream_counter
		keep[id] = true
		visible_rooms[id] = tier
	light_budget.update(self, visible_rooms, Vector3(pose[0] * U, 1.3, pose[1] * U), sample_time)
	var oldest: = -1
	var old_age: = 0
	for id in rooms:
		if not keep.has(id):
			if rooms[id].visible: rooms[id].hide()
			var age: int = stream_counter - int(recent_rooms.get(id, 0))
			var remote: bool = t.distance_squared_to(rooms[id].position) > 37.0 * 37.0
			if (remote or rooms.size() > ROOM_LIMIT or (rooms.size() >= ROOM_LIMIT and age > 120)) and (oldest < 0 or age > old_age):
				oldest = id;old_age = age
	if oldest >= 0:
		pending_retire.append(rooms[oldest])
		rooms.erase(oldest);room_levels.erase(oldest);recent_rooms.erase(oldest)
	if not f.vis.is_empty():
		var a: int = f.vis[0][0]
		if a >= 0 and a < cells.size():
			var biome: int = cells[a][2]
			var style: int = landscape.room_style(biome, int(cells[a][6]), float(cells[a][4]))
			if style != last_biome:
				last_biome = style
				under_material.set_shader_parameter("quiet", 0.0 if Ambience026.is_liquid(style) else 1.0)
				under_material.set_shader_parameter("water_tint", Ambience026.under_tint(style))
				under_material.set_shader_parameter("ecology", Ambience026.family(style))

	for point in [[750, 737, 1], [263, 662, 2], [1238, 662, 3]]:
		var loc: = Vector3(point[0] * U, 0, point[1] * U)
		var k: float = loc.x
		if not props.has(k):
			var node: = Node3D.new()
			add_child(node);node.position = loc
			ledge_mark(node, Vector3.ZERO)
			props[k] = node
		props[k].visible = loc.distance_to(t) < 8.7 and visible_rooms.has(int(point[2])) and int(visible_rooms[int(point[2])]) < 3
	present_gates(f.closed)
	hero_visibility.present(f, cam)

func present_gates(rows: Array) -> void :
	if rows == last_gate_rows: return
	last_gate_rows = rows.duplicate(true)
	gate_updates += 1
	var closed_now: Dictionary = {}
	for g in rows:
		var k: Vector2 = Vector2(g[0], g[1])
		if not gates.has(k):
			gates[k] = gate_make(grotto_gate(k))
			gates[k].position = Vector3(k.x * U, 0, k.y * U)
			gates[k].rotation.y = float(g[2]) * PI / 2
		closed_now[k] = true
		if not gates[k].visible: gates[k].show()
	for key in gates:
		if not closed_now.has(key) and gates[key].visible: gates[key].hide()

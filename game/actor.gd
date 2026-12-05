extends Node3D
const Body = preload("res://figure_motion.gd")
const Bestiary = preload("res://bestiary_motion.gd")
const FoeVisual = preload("res://foe_visual.gd")
const DirectedSteel = preload("res://directed_steel.gd")
const DirectedGear = preload("res://directed_gear.gd")
const HeroGear = preload("res://hero_equipment.gd")
const DYE = ["4e7586", "a48542", "5b828a", "945750", "795a80", "4d7470", "7b865d", "775781"]
const FOE = ["355855", "746958", "4f8286", "876955", "5f735b", "806257", "556b76", "677562", "78648e", "667b83", "a27956", "77577a", "806048", "486e73", "617f82", "977e60"]
const WEAP = ["b5ced0", "b7cfd5", "cadfe1", "91aeb4", "b19468", "9b7a56", "b08d76"]
var actor_kind: int
var visual_zone: int = -1
var boss: bool
var is_hero: bool
var dead_time: float = -1.0
var state_weapon: int = -1
var state_armor: int = -1
var palette: Color
var dungeon: Node3D
var figure: Node3D
var bestiary: Node3D
var motion_events: Dictionary = {}
var initial: bool = true
var lantern_hinge: Node3D
var lantern_lag: Vector2 = Vector2.ZERO
var lantern_last_yaw: float = 0.0
var angular_speed: float = 0.0
var foot_contacts: Array[MeshInstance3D] = []
var kind_mode: int = 0
var hand: Node3D
var held_mesh: Node3D
var bow_lacing: Node3D
var ball: SphereMesh
var cone: CylinderMesh
var unit_cube: Mesh
var metal: StandardMaterial3D
var leather: StandardMaterial3D
var dark: StandardMaterial3D
var glint: StandardMaterial3D

func setup(lab: Node3D, kind: int, hero: bool, big: bool, zone: int = -1) -> void :
	dungeon = lab
	actor_kind = kind;is_hero = hero;boss = big;visual_zone = zone
	palette = Color(DYE[kind % DYE.size()] if hero else FOE[kind % FOE.size()])
	if kind == 2 and not hero: palette = Color("4e7378")
	if boss and kind == 63: palette = Color("668ba7")
	if not hero and boss and kind in [62, 67]: palette = Color("8c4a31")
	if not hero and not big and kind in [41, 45, 46, 48, 54]:
		bestiary = Bestiary.new();add_child(bestiary);bestiary.build(dungeon, kind, palette)
		kind_mode = 1
		return
	leather = dungeon.color_mat(Color("493628"), 0.85, 0.02)
	metal = dungeon.material("metal", Color("a7a69c") if hero else palette.lerp(Color("919386"), 0.48), 1.25, 0.61)
	dark = dungeon.color_mat(Color("282d35") if hero else Color("243333"), 0.79, 0.12)
	glint = dungeon.color_mat(palette.lightened(0.47), 0.3, 0.12, palette.lightened(0.25), 0.25 if hero else 0.36)
	ball = SphereMesh.new();ball.radial_segments = 12;ball.rings = 6
	cone = CylinderMesh.new();cone.top_radius = 0.35;cone.bottom_radius = 0.5;cone.height = 1.0;cone.radial_segments = 10;cone.rings = 1
	unit_cube = lab.solid
	var profile: String = model_profile(kind, hero, big, zone)
	figure = Body.new()
	figure.name = "TailoredFigure"
	add_child(figure)
	figure.setup(profile, palette, big, lab, not hero)
	if not hero: figure.configure_foe(kind, big, visual_zone)
	hand = figure.hand_right
	if not hero and not big and profile == "warden": figure.armor(2)
	if hero and kind == 0:
		weathered_lamp()
	if hero:
		figure.set_hero_motion(kind)
		make_foot_contacts()
	if hero and kind == 4: lantern()
	if not hero: FoeVisual.dress(self)
	set_weapon(weapon_for(kind) if not hero else 0)

static func model_profile(kind: int, hero: bool, big: bool, zone: int = -1) -> String:
	if not hero and not big and kind in [41, 45, 46, 48, 54]: return ""
	var profile: String = "wayfarer"
	if hero: profile = "lamplighter" if kind == 0 else "hero-%d" % kind
	if not hero:
		profile = "revenant" if kind % 3 == 0 else "husk"
		if kind in [44, 50, 53, 55] or big: profile = "warden"
		if kind in [56, 59, 61]: profile = "scout"
		if kind == 63: profile = "siliart"
		if kind == 57: profile = "dullahan"
		if kind in [42, 43]: profile = "foe-bone"
		if kind in [40, 47]: profile = "foe-goblin"
		if kind == 50: profile = "foe-bull"
		if kind in [10, 56, 64]: profile = "foe-thorn"
		if kind in [52, 53, 55, 62, 67]: profile = "foe-coal"
		if (kind == 3 and zone == 24) or (kind == 13 and zone == 25): profile = "warden"
	return profile

func weapon_tip(local: Vector3) -> Vector3:


	if not is_instance_valid(held_mesh): return global_position
	if is_instance_valid(figure):
		var rig: Skeleton3D = figure.skeleton
		var grasp: Transform3D = rig.get_bone_global_pose(figure.bones["hand_r"])
		return rig.global_transform * grasp * held_mesh.transform * local
	return held_mesh.to_global(local)

func weapon_for(k: int) -> int:
	return FoeVisual.weapon(k)

func fit(p: Node3D, m: Mesh, c: Material, v: Vector3, s: Vector3, r: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return dungeon.add_mesh(p, m, c, v, s, r)

func pivot(p: Node3D, v: Vector3) -> Node3D:
	var q: = Node3D.new();q.position = v;p.add_child(q);return q

func lantern() -> void :
	var l: = pivot(figure.hand_left, Vector3( - 0.011, - 0.051, - 0.026))
	HeroGear.bell_lantern(l, dungeon)


func weathered_lamp() -> void :
	var l: = pivot(figure.hand_left, Vector3( - 0.011, - 0.051, - 0.026))
	lantern_hinge = pivot(l, Vector3(0, - 0.013, 0))
	var brass: StandardMaterial3D = dungeon.material("metal", Color("967852"), 0.89, 0.63)
	brass.roughness = 0.55
	var soot: StandardMaterial3D = dungeon.material("metal", Color("5a4936"), 0.93, 0.34)
	soot.roughness = 0.74
	var hot: StandardMaterial3D = dungeon.color_mat(Color("d28f44"), 0.25, 0.04, Color("ffb263"), 1.25)
	var cap: = CylinderMesh.new()
	cap.radial_segments = 10;cap.top_radius = 0.91;cap.bottom_radius = 1.0;cap.height = 1.0
	for y in [ - 0.166, - 0.044]:
		fit(lantern_hinge, cap, soot, Vector3(0, y, 0), Vector3(0.062, 0.019, 0.058))
		fit(lantern_hinge, cap, brass, Vector3(0, y + 0.008, 0), Vector3(0.058, 0.013, 0.055))
	fit(lantern_hinge, ball, brass, Vector3(0, - 0.026, 0), Vector3(0.102, 0.063, 0.098))
	var lens: = CylinderMesh.new()
	lens.height = 0.115
	lens.top_radius = 0.04
	lens.bottom_radius = 0.048
	lens.radial_segments = 12
	var glass: StandardMaterial3D = dungeon.color_mat(Color(0.83, 0.56, 0.27, 0.39), 0.34, 0.0, Color("d89445"), 0.26)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	fit(lantern_hinge, lens, glass, Vector3(0, - 0.109, 0), Vector3.ONE, Vector3.ZERO)
	var flame: = fit(lantern_hinge, ball, hot, Vector3(0.001, - 0.105, 0), Vector3(0.036, 0.087, 0.033))
	flame.name = "Wick"
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var loop: = TorusMesh.new()
	loop.inner_radius = 0.021;loop.outer_radius = 0.031;loop.rings = 14;loop.ring_segments = 7
	fit(lantern_hinge, loop, brass, Vector3(0, 0, 0), Vector3.ONE, Vector3(PI / 2, 0, 0.2))
	for j in range(6):
		var th: float = j * TAU / 6
		var p: = Vector3(cos(th) * 0.054, - 0.105, sin(th) * 0.051)
		fit(lantern_hinge, unit_cube, brass, p, Vector3(0.009, 0.121, 0.009), Vector3(0.05 * sin(th), 0, - 0.05 * cos(th)))

func set_weapon(k: int) -> void :
	if k == state_weapon: return
	state_weapon = k
	bow_lacing = null
	if is_instance_valid(held_mesh):
		held_mesh.visible = false
		if is_hero: held_mesh.get_parent().remove_child(held_mesh)
		held_mesh.queue_free()
	if kind_mode != 0: return
	held_mesh = pivot(hand, Vector3.ZERO)
	if not is_hero:
		FoeVisual.put_arm(held_mesh, self, k)
		held_mesh.rotation.x = - 0.96
		return
	if is_hero and k >= 0 and k < 7:
		HeroGear.fit(k, held_mesh, dungeon)
		if k == 4: bow_lacing = held_mesh.get_node("LivingString")
		held_mesh.rotation.x = - 0.96
		return
	var blade: StandardMaterial3D = dungeon.color_mat(Color(WEAP[k % 7]), 0.35, 0.72)
	fit(held_mesh, cone, leather, Vector3(0, - 0.02, 0), Vector3(0.065, 0.19, 0.065))
	match k:
		0, 1, 2:
			var length: float = [0.7, 0.47, 0.92][k]
			fit(held_mesh, unit_cube, metal, Vector3(0, 0.063, - 0.012), Vector3(0.18, 0.048, 0.077), Vector3(0, 0, 0.12))
			fit(held_mesh, unit_cube, blade, Vector3(0, 0.12 + length * 0.32, 0), Vector3(0.061, length * 0.7, 0.026), Vector3(0, 0, 0))
			fit(held_mesh, cone, blade, Vector3(0, 0.125 + length * 0.7, 0), Vector3(0.065, length * 0.24, 0.031))
			fit(held_mesh, unit_cube, glint, Vector3(0, 0.147 + length * 0.32, - 0.022), Vector3(0.009, length * 0.58, 0.006))
			if k == 1:
				fit(held_mesh, unit_cube, blade, Vector3(0.074, 0.36, 0), Vector3(0.09, 0.18, 0.028), Vector3(0, 0, - 0.33))
		3:
			fit(held_mesh, cone, leather, Vector3(0, 0.22, 0), Vector3(0.063, 0.6, 0.061))
			fit(held_mesh, unit_cube, metal, Vector3(0.0, 0.56, 0), Vector3(0.35, 0.25, 0.23))
			fit(held_mesh, unit_cube, blade, Vector3(0.0, 0.57, 0), Vector3(0.37, 0.05, 0.22))
		4:
			for i in range(-4, 5):
				var t: float = float(i) / 4.0
				fit(held_mesh, unit_cube, blade, Vector3(0, t * 0.43, - 0.29 * t * t), Vector3(0.044, 0.12, 0.064), Vector3(t * 0.74, 0, 0))
			fit(held_mesh, unit_cube, dark, Vector3(0, 0, - 0.27), Vector3(0.014, 0.91, 0.016))
		5, 6:
			fit(held_mesh, cone, metal, Vector3(0, 0.174, 0), Vector3(0.049, 0.34, 0.049))
			fit(held_mesh, ball, blade, Vector3(0, 0.38, - 0.045), Vector3(0.17, 0.18, 0.16))
			fit(held_mesh, ball, glint, Vector3(0, 0.43, - 0.052), Vector3(0.09, 0.085, 0.09))
	held_mesh.rotation.x = - 0.96



func set_armor(k: int) -> void :
	if state_armor == k: return
	state_armor = k
	if is_instance_valid(figure): figure.armor(k)

func make_foot_contacts() -> void :
	var plane: = PlaneMesh.new()
	plane.size = Vector2(0.33, 0.51)
	for i in range(2):
		var shadow: = MeshInstance3D.new()
		shadow.mesh = plane
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: = ShaderMaterial.new()
		m.shader = preload("res://lamplighter_contact.gdshader")
		m.render_priority = -2
		shadow.material_override = m
		add_child(shadow)
		foot_contacts.append(shadow)

func pose_contacts(dead: float) -> void :
	if not is_instance_valid(figure) or foot_contacts.size() != 2: return
	var rig: Skeleton3D = figure.skeleton
	rig.force_update_all_bone_transforms()
	for i in range(2):
		var slot: int = rig.find_bone("foot_l" if i == 0 else "foot_r")
		var pos: = rig.to_global(rig.get_bone_global_pose(slot).origin)
		var below: = Basis(Vector3.UP, rotation.y) * Vector3(0, 0, - 0.055 * scale.y)
		var contact: float = (1.0 - smoothstep(0.087 * scale.y, 0.24 * scale.y, pos.y)) * (1.0 - figure.HeroRoll.weight(float(motion_events.get("dash", 1000.0))))
		var mem: ShaderMaterial = foot_contacts[i].material_override
		foot_contacts[i].global_position = Vector3(pos.x + below.x, 0.008, pos.z + below.z)
		mem.set_shader_parameter("pressure", 0.39 * contact * (1.0 - dead))

func pose(direction: float, gait: float, walking: float, hit: float, wind: float, cast: float, dead: float, now: float, delta: float) -> void :
	var target: float = - direction - PI / 2.0
	if initial:
		rotation.y = target;lantern_last_yaw = target;initial = false
	if is_hero:
		var dt: = clampf(delta, 0.001, 0.083)
		var err: = angle_difference(rotation.y, target)
		var age: float = motion_events.get("attack", 1000.0)
		var nimble: = 1.15 if actor_kind in [3, 5, 6] else (0.9 if actor_kind in [1, 4] else 1.0)
		var turning_limit: float = (11.2 if age >= 0.0 and age < 0.19 else 7.6) * nimble
		var tempo: = 20.0 if walking > 0.2 else 16.0
		var acceleration: = 79.0 if age >= 0 and age < 0.2 else 55.0
		var impact: float = motion_events.get("contact", 0.13)
		if (DirectedSteel.supported(state_weapon) or DirectedGear.supported(state_weapon)) and motion_events.has("attack_face") and age >= 0.0 and age < impact + 0.075:


			var turns_left: = maxf(0.038, impact - age + 0.023)
			turning_limit = maxf(turning_limit, minf(33.0, absf(err) / turns_left * 1.44 + 3.0))
			tempo = 32.0
			acceleration = 218.0
		elif bool(motion_events.get("cast_aiming", false)):
			turning_limit = 18.0 * nimble
			tempo = 25.0
			acceleration = 134.0
		var want: = clampf(err * tempo, - turning_limit, turning_limit)
		angular_speed = move_toward(angular_speed, want, dt * acceleration)
		var go: = angular_speed * dt
		if go * err > 0 and absf(go) >= absf(err):
			rotation.y = target;angular_speed = 0.0
		else:
			rotation.y += go
	else:
		rotation.y = lerp_angle(rotation.y, target, 1.0 - exp( - delta * (15.8 if boss else 22.0)))
	motion_events["dead"] = dead
	motion_events["wind"] = wind
	if not is_hero: motion_events["enemy_hit"] = hit
	if is_instance_valid(bestiary):
		bestiary.motion(gait, walking, hit, wind, cast, dead, now, delta, motion_events)
		return
	if is_instance_valid(figure):
		if cast > 0.0 and not motion_events.has("cast"): motion_events["cast"] = (1.0 - cast) * 0.52
		figure.play(global_position, rotation.y, walking, gait, now, delta, maxi(0, state_weapon), motion_events)
	if is_instance_valid(bow_lacing):
		var bow_age: float = motion_events.get("attack", 1000.0)
		var bow_contact: float = motion_events.get("contact", 0.13)
		var grasp: = 0.0
		var draw_local: = Vector3.ZERO
		if bow_age >= 0.0 and bow_age <= bow_contact + 0.15 and motion_events.has("attack_face") and figure.HeroRoll.weight(float(motion_events.get("dash", 1000.0))) < 0.02:
			var p: = DirectedGear.phase_for(bow_age, bow_contact, 4)
			grasp = DirectedGear.catch_weight(p) * (1.0 - smoothstep(bow_contact + 0.012, bow_contact + 0.065, bow_age))
			if grasp > 0.002:
				var skin: Skeleton3D = figure.skeleton
				var bow_pose: = skin.get_bone_global_pose(figure.bones["hand_r"]) * held_mesh.transform
				draw_local = bow_pose.affine_inverse() * skin.get_bone_global_pose(figure.bones["hand_l"]).origin
		bow_lacing.pose(bow_age, bow_contact, draw_local, grasp)
	if is_instance_valid(lantern_hinge):
		var d: = angle_difference(lantern_last_yaw, rotation.y)
		lantern_last_yaw = rotation.y


		var age: float = motion_events.get("attack", 1000.0)
		var beat: float = maxf(0.045, motion_events.get("contact", 0.13))
		var dash_age: float = motion_events.get("dash", 1000.0)
		var drag: = 0.0
		if age >= 0.0 and age < beat + 0.37:
			if age < beat:
				drag = - 0.16 * smoothstep(0.0, beat, age)
			else:
				var settle: float = (age - beat) / 0.37
				drag = ( - 0.16 * cos(settle * TAU) + 0.1 * sin(settle * PI)) * (1.0 - settle) * (1.0 - settle)
		if dash_age >= 0.0 and dash_age < 0.36:
			var q: float = dash_age / 0.36
			drag += - 0.29 * sin(q * TAU) * (1.0 - q)
		var goal: = Vector2((0.22 * sin(gait * 7.7) * walking + drag) * (1.0 - dead * 0.7), clampf(d / maxf(0.01, delta) * 0.043, - 0.36, 0.36))
		lantern_lag = lantern_lag.lerp(goal, 1.0 - exp( - maxf(delta, 0.001) * 10.0))
		var wrist: Basis = lantern_hinge.get_parent().global_transform.basis.orthonormalized()
		var world_hanging: = Basis.from_euler(Vector3(lantern_lag.x, rotation.y, lantern_lag.y))
		lantern_hinge.quaternion = (wrist.inverse() * world_hanging).get_rotation_quaternion()
		var wick: MeshInstance3D = lantern_hinge.get_node("Wick")
		wick.scale.y = 0.076 + 0.009 * sin(now * 7.1) + 0.004 * sin(now * 16.8)
		wick.rotation.z = 0.074 * sin(now * 4.4 + 0.9) + lantern_lag.y * 0.34
	if not foot_contacts.is_empty(): pose_contacts(dead)

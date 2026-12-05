extends Node3D
const DirectedSteel = preload("res://directed_steel.gd")
const DirectedGear = preload("res://directed_gear.gd")
var aimed_melee = DirectedSteel.new()
const Joins = preload("res://motion_joins.gd")
const TurnFeet = preload("res://turn_footwork.gd")
const Footwork = preload("res://lamplighter_footwork.gd")
const HeroTextiles = preload("res://hero_textiles.gd")
const HeroCloak = preload("res://hero_cloak.gd")
const FoeMotion = preload("res://foe_motion.gd")
const HeroMotion = preload("res://hero_motion.gd")
const HeroDynamics = preload("res://hero_body_dynamics.gd")
const HeroGround = preload("res://hero_ground_gait.gd")
const HeroRoll = preload("res://hero_dodge_roll.gd")

const LIMBS = [["thigh_l", "shin_l", "foot_l"], ["thigh_r", "shin_r", "foot_r"]]
var model: Node3D
var skeleton: Skeleton3D
var plate: MeshInstance3D
var glass_cloak: MeshInstance3D
var bones: Dictionary = {}
var rest: Dictionary = {}
var hand_right: BoneAttachment3D
var hand_left: BoneAttachment3D
var back_slot: BoneAttachment3D
var head_slot: BoneAttachment3D
var blend: Dictionary = {}
var pace: = 0.0
var weight: = 0.0
var direction_local: = Vector3(0, 0, -1)
var hero_travel: = Vector3.ZERO
var velocity: = Vector3.ZERO
var last_global: = Vector3.ZERO
var last_t: float = -1000
var coat_lag: = 0.0
var cloth_lag: = Vector2.ZERO
var last_yaw: = 0.0
var big_figure: = false
var plates: Dictionary = {}
var wardrobe: int = -1
var skin_mat: Dictionary = {}
var update_count: = 0
var planted_feet: RefCounted
var pivots = TurnFeet.new()
var gait_join = Joins.new()
var cloth_velocity: = Vector2.ZERO
var weight_transfer: = 0.0
var idle_align: = 0.0
var foe_motion: RefCounted
var hero_anim: int = -1
var hero_dynamics: RefCounted
var hero_entry: = 0.0
var previous_fall: = 0.0

func set_hero_motion(kind: int) -> void :
	hero_anim = kind
	hero_dynamics = HeroDynamics.new()
	if planted_feet == null: planted_feet = Footwork.new()

func setup(profile: String, palette: Color, heavy: bool, lab: Node3D, foe_dress: bool = false) -> void :
	big_figure = heavy
	if profile == "lamplighter": planted_feet = Footwork.new()
	var asset: PackedScene = load("res://assets/figures/" + profile + ".glb")
	model = asset.instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in range(skeleton.get_bone_count()):
		var n: = skeleton.get_bone_name(i)
		bones[n] = i
		rest[n] = skeleton.get_bone_rest(i)
	plate = skeleton.get_node("Plate")
	var body: MeshInstance3D = skeleton.get_node("Body")
	if profile.begins_with("hero-") or profile == "lamplighter":
		glass_cloak = HeroCloak.mount(skeleton, body)

	for geo in [body, plate]:
		for i in range(geo.mesh.get_surface_count()):
			var original: Material = geo.mesh.surface_get_material(i)


			if foe_dress and original.resource_name in ["Weathered plate", "Tailored fabric", "Skin and leather", "Ice patina"]: continue
			var mat: StandardMaterial3D = original.duplicate()
			mat.vertex_color_use_as_albedo = true
			if profile.begins_with("hero-") or profile == "lamplighter":
				var dress: Material = HeroTextiles.surface(profile.trim_prefix("hero-").to_int() if profile != "lamplighter" else 0, mat)
				geo.set_surface_override_material(i, dress)
				if geo == plate: plates[i] = mat
				continue
			if mat.resource_name == "Tailored fabric":
				mat.albedo_color = Color.WHITE.lerp(palette.lightened(0.47), 0.37) if profile != "lamplighter" else Color("dce5d2")
				mat.roughness = 0.96
				mat.metallic_specular = 0.23 if profile != "lamplighter" else 0.21
				mat.roughness_texture = load("res://assets/figures/linen-rough.png")
				mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				mat.normal_enabled = true
				mat.normal_texture = load("res://assets/figures/linen-normal.png")
				mat.normal_scale = 0.34
				mat.uv1_scale = Vector3(2.2, 2.2, 1.0)
			elif mat.resource_name == "Weathered plate":
				mat.roughness = 0.54
				mat.metallic = 0.55
				mat.albedo_color = Color("dfd9cd") if profile == "warden" else Color.WHITE.lerp(palette.lightened(0.52), 0.28)
				mat.normal_enabled = true
				mat.normal_texture = load("res://assets/stone/metal-normal.png")
				mat.normal_scale = 0.42
			if profile.ends_with("-clay"):
				mat.albedo_color = Color("dfdedb")
				mat.normal_enabled = false
				mat.roughness_texture = null
				mat.roughness = 0.91
				mat.metallic = 0.0
			geo.set_surface_override_material(i, mat)
			if geo == plate: plates[i] = mat
	hand_right = attachment("hand_r")
	hand_left = attachment("hand_l")
	back_slot = attachment("chest")
	head_slot = attachment("head")
	if heavy: armor(2)
	else: armor(0)

func attachment(n: String) -> BoneAttachment3D:
	var a: = BoneAttachment3D.new()
	a.bone_idx = int(bones[n])
	a.name = "Attachment_" + n
	skeleton.add_child(a)
	return a

func armor(a: int) -> void :
	if wardrobe == a or not is_instance_valid(plate): return
	wardrobe = a
	plate.visible = a > 0 and (a != 1 or not is_instance_valid(glass_cloak))
	if is_instance_valid(glass_cloak): glass_cloak.visible = a == 1
	for i in plates:
		var mat: StandardMaterial3D = plates[i]
		mat.albedo_color = Color("cfdfdb") if a == 1 else Color("beae94")
		mat.metallic = 0.35 if a == 1 else 0.66
		mat.roughness = 0.53 if a == 1 else 0.58

func local_rotation(n: String, v: Vector3, alpha: float = 1.0) -> void :
	var target: = Basis.from_euler(v).get_rotation_quaternion()
	if alpha < 0.999 and blend.has(n):
		target = (blend[n] as Quaternion).slerp(target, alpha)
	blend[n] = target
	skeleton.set_bone_pose_rotation(bones[n], target)

func spine_offset(v: Vector3) -> void :
	var base: Transform3D = rest["pelvis"]
	skeleton.set_bone_pose_position(bones["pelvis"], base.origin + v)

func limb(ids: Array, target: Vector3, q_foot: Quaternion, pelvis: Transform3D) -> void :
	var p0: Vector3 = pelvis * rest[ids[0]].origin
	var original_a: Vector3 = rest[ids[1]].origin
	var original_b: Vector3 = rest[ids[2]].origin
	var wish: = target - p0
	var straight: = wish.normalized()
	var a: = original_a.length()
	var b: = original_b.length()
	var d: = clampf(wish.length(), 0.052, a + b - 0.005)
	var forward: = Vector3(0.06 if str(ids[0]).ends_with("_r") else -0.06, 0.0, -1.0)
	var bend_normal: Vector3 = (forward - forward.dot(straight) * straight).normalized()
	var along: float = (a * a + d * d - b * b) / (2 * d)
	var height: = sqrt(maxf(0.0, a * a - along * along))
	var knee: = p0 + straight * along + bend_normal * height
	var thigh_axis: Vector3 = (knee - p0).normalized()
	var shin_axis: Vector3 = (p0 + straight * d - knee).normalized()
	var ro0: = Quaternion(original_a.normalized(), thigh_axis)
	var ro1: = Quaternion(original_b.normalized(), shin_axis)
	var root_q: = pelvis.basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bones[ids[0]], root_q.inverse() * ro0)
	skeleton.set_bone_pose_rotation(bones[ids[1]], ro0.inverse() * ro1)
	skeleton.set_bone_pose_rotation(bones[ids[2]], ro1.inverse() * q_foot)

func smooth01(q: float) -> float:
	var a: = clampf(q, 0.0, 1.0)
	return a * a * (3.0 - 2.0 * a)

func strike_curve(age: float, impact: float, family: int) -> Vector4:
	var before: = maxf(0.045, impact)
	if age < 0.0 or age > 1.0: return Vector4.ZERO
	var end: float = [0.43, 0.33, 0.51, 0.6, 0.53, 0.55, 0.37][clampi(family, 0, 6)]
	end += before
	if age < before:
		var q: = age / before
		var wind: = sin(minf(q / 0.65, 1.0) * PI * 0.5) * (1.0 - smooth01((q - 0.7) / 0.31))
		var follow: = smooth01((q - 0.63) / 0.37)
		return Vector4(wind, follow, 0.0, 1.0)
	var settle: = 1.0 - smooth01((age - before) / (end - before))
	return Vector4(0.0, settle, sin(clampf((age - before) / 0.16, 0, 1) * PI) * settle, settle)

func configure_foe(kind: int, heavy: bool, zone: int = -1) -> void :
	foe_motion = FoeMotion.new()
	foe_motion.setup(kind, heavy, zone)
	planted_feet = Footwork.new()

func play(world_p: Vector3, yaw: float, hint: float, step_phase: float, now: float, delta: float, weapon: int, events: Dictionary) -> void :
	var dt: = clampf(delta, 0.001, 0.083)
	var dt_world: float = now - last_t
	var scale_m: float = maxf(0.1, global_transform.basis.y.length())
	var ds: = world_p - last_global
	var actual_step: = 0.0
	var raw_speed: = 0.0
	var traits_gait: Array = HeroMotion.gait(hero_anim) if hero_anim >= 0 else []
	var stance_duty: float = foe_motion.duty if foe_motion != null else 0.62
	if hero_anim >= 0:


		stance_duty = lerpf(float(traits_gait[0]), maxf(0.535, float(traits_gait[0]) - 0.042), 
			smooth01((velocity.length() - 1.05) / 1.57))
	if last_t < -100 or ds.length() > 1.4 or dt_world < - 0.02:
		last_global = world_p;last_t = now;last_yaw = yaw
		ds = Vector3.ZERO
		dt_world = 0.0
		velocity = Vector3.ZERO
		weight = 0.0
		pivots.reset()
		gait_join.reset()
		cloth_velocity = Vector2.ZERO
		if hero_dynamics != null:
			hero_dynamics.reset()
			hero_travel = Vector3.ZERO
			hero_entry = 0.0
			previous_fall = 0.0
			blend.clear()
	if dt_world > 0.0001:
		var measured: = ds / (dt_world * scale_m)
		raw_speed = measured.length()
		velocity = velocity.lerp(measured.limit_length(7.5), 1.0 - exp( - dt_world * 20.0))
		last_global = world_p;last_t = now
		var stride_cycle: float = HeroMotion.record(hero_anim)[0] if hero_anim >= 0 else (clampf(2.0 * float(foe_motion.stride) / maxf(0.42, float(foe_motion.duty)), 0.57, 1.16) if foe_motion != null else 0.84)
		actual_step = minf(ds.length() / scale_m, 0.28) / stride_cycle
	if planted_feet != null: planted_feet.update(world_p, yaw, velocity, dt, now)
	var actual: = velocity.length()
	var local: = Basis(Vector3.UP, - yaw) * velocity
	var travel_blend: = 1.0
	var gait_extent: = 1.0
	if hero_anim >= 0:


		hero_travel = hero_travel.lerp(local / maxf(0.63, actual), 1.0 - exp( - dt * 17.0))
		travel_blend = clampf(hero_travel.length(), 0.0, 1.0)
		if hero_travel.length_squared() > 0.0036:
			direction_local = hero_travel.normalized()
		gait_extent = HeroGround.stride_factor(direction_local)
		actual_step /= gait_extent
		if actual > 0.24:
			stance_duty = clampf(stance_duty + 0.037 * maxf(0.0, direction_local.z) + 0.018 * absf(direction_local.x), 0.54, 0.7)
	var dash_clock: float = events.get("dash", 1000.0)
	var allowed: = float(events.get("dead", 0.0)) < 0.04 and dash_clock > 0.24
	var stride_scale: = 1.0 - HeroRoll.weight(dash_clock) * 0.95 if hero_anim >= 0 else 1.0
	pace = gait_join.cadence(pace, actual_step * stride_scale, raw_speed, hint, weight, stance_duty, big_figure, dt, allowed)
	var live_gait: = clampf(maxf(actual / 2.5, hint * 0.5), 0, 1)
	if hero_dynamics != null: live_gait *= maxf(0.15, stride_scale)
	weight = lerpf(weight, live_gait, 1 - exp( - dt * 11.0))
	if hero_anim < 0:
		if local.length_squared() > 0.025:
			var d: = local.normalized();direction_local = direction_local.lerp(d, 1.0 - exp( - dt * 16.0)).normalized()
		if weight < 0.07: direction_local = direction_local.lerp(Vector3(0, 0, -1), dt * 4.0)
	var foot_cycle: float = pace
	var double_step: = cos(foot_cycle * TAU * 2.0)
	var wave: = sin(foot_cycle * TAU)
	var breathe: = sin(now * 2.6 + step_phase * 0.015) if planted_feet == null else float(planted_feet.breathing)
	var dash_age: float = 1000.0 if hero_anim >= 0 else dash_clock
	var cast_age: float = events.get("cast", 1000.0)
	var hurt_age: float = events.get("hurt", 1000.0)
	var fall: float = events.get("dead", 0.0)
	var appear: = 0.0
	if hero_anim >= 0:
		if previous_fall > 0.12 and fall < 0.04: hero_entry = 0.0
		previous_fall = fall
		hero_entry = minf(hero_entry + dt, 1.0)
		appear = smooth01(hero_entry / 0.084) * (1.0 - smooth01((hero_entry - 0.11) / 0.17)) * (1.0 - weight) * float(traits_gait[4])
	var dash: = smooth01(dash_age / 0.038) * (1.0 - smooth01((dash_age - 0.077) / 0.28)) if dash_age >= 0 else 0.0
	var land_dash: = smooth01((dash_age - 0.12) / 0.12) * (1.0 - smooth01((dash_age - 0.25) / 0.15))
	if dash_age < 0.0 or dash_age > 0.43: land_dash = 0.0
	var lean_dash: = direction_local
	if (dash + land_dash) > 0.01 and events.has("dash_face"):
		var angle: float = events["dash_face"]
		lean_dash = Basis(Vector3.UP, - yaw) * Vector3(cos(angle), 0, sin(angle))
	var cast: = sin(clampf(cast_age / 0.58, 0.0, 1.0) * PI)
	var native_skill: int = events.get("skill", -1)


	if hero_anim >= 0 and native_skill >= 0 and native_skill < 8: cast *= 0.24
	var hurt: = smooth01(hurt_age / 0.062) * (1.0 - smooth01((hurt_age - 0.062) / 0.23))
	var attack: float = events.get("attack", 1000.0)
	var contact: float = events.get("contact", 0.13)
	var s: = strike_curve(attack, contact, weapon)
	var wind: float = events.get("wind", 0.0)
	if wind > 0.0:
		s = Vector4(wind, 0.0, 0.0, wind)
	var strike: float = events.get("enemy_hit", 0.0)
	if strike > 0 and wind <= 0.001:
		s = Vector4(0.0, strike, strike * 0.35, strike)
	if foe_motion != null:
		foe_motion.sample(events, dt, now, weight)
		s = Vector4.ZERO
		hurt = 0.0
		cast = 0.0
	var attack_arm: float = s.x * - 0.81 + s.y * 1.52
	var attack_torso: float = s.x * - 0.43 + s.y * 0.72
	var aim_arm: = 0.0
	var stab: = 0.0
	var left_help: = 0.0
	match weapon:
		1: attack_arm = s.x * - 0.6 + s.y * 1.75;attack_torso *= 1.23
		2: attack_arm = s.x * - 0.34 + s.y * 1.3;stab = s.y * 1.27;left_help = s.x * 0.25 + s.y * 0.34
		3: attack_arm = s.x * 1.91 + s.y * 0.94;attack_torso *= 0.42;left_help = s.x * 1.65 + s.y * 0.54
		4: attack_arm = s.x * 1.41 + s.y * 1.02;aim_arm = s.x * 1.12 + s.y * 0.57;left_help = s.x * 1.13 + s.y * 1.18
		5: attack_arm = s.x * - 0.86 + s.y * 1.74;attack_torso *= 1.22
		6: attack_arm = s.x * 1.46 + s.y * 0.84;attack_torso *= 0.58
	var attack_step: = direction_local
	if hero_anim >= 0 and events.has("attack_face") and attack >= 0.0 and attack <= 1.0:
		var az: float = events["attack_face"]
		attack_step = Basis(Vector3.UP, - yaw) * Vector3(cos(az), 0, sin(az))
	var pelvis_tilt: = 0.065 * wave * weight + 0.08 * hurt
	var stride_pitch: = (0.082 * weight * ( - direction_local.z) if hero_anim < 0 else 0.0) - 0.38 * lean_dash.z * dash + 0.105 * land_dash
	stride_pitch -= gait_join.landing_weight * 0.043
	var center_shift: = lean_dash * (0.14 * dash - 0.034 * land_dash) + attack_step * (0.062 * s.y - 0.028 * s.x)
	var rise: float = - 0.047 - 0.038 * s.x + 0.022 * s.y - 0.093 * dash - 0.035 * land_dash - 0.032 * hurt - 0.024 * cast + (0.013 * breathe) + (double_step * 0.02 * weight)
	var gesture: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var body_load: Vector3 = Vector3.ZERO
	var turn_lean: float = 0.0
	var coast: = gait_join.recoil(attack, contact, s.y, weapon, dt) if hero_anim >= 0 else 0.0
	attack_torso += coast * 0.28
	var arm_layers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var hip_detail: = Vector3.ZERO
	var base_attack_pitch: = Vector3(0.08 * s.x, - 0.12 * s.x + 0.23 * s.y, 0.13 * s.y - 0.15 * s.x)
	var hero_attack_lean: = Vector3.ZERO
	var gait_lean: = Vector3.ZERO
	var open_hip: = 0.0
	var support_side: = 0.0
	var hero_attack_center: = 0.0
	var flow_roll: = 0.0
	var spine_detail: = Vector3.ZERO
	var neck_detail: = Vector3.ZERO
	if planted_feet != null:
		if hero_anim == 0 and weapon in [0, 1, 2]: gesture = planted_feet.sword_detail(attack, maxf(contact, 0.05), weapon)
		body_load = planted_feet.local_body
		turn_lean = clampf(float(planted_feet.angular_velocity) * 0.034, - 0.16, 0.16) * (1.0 - dash * 0.42)
		rise -= 0.016 * absf(turn_lean)
		center_shift += Vector3( - body_load.x * 0.004, 0, - body_load.z * 0.003)
		pelvis_tilt += turn_lean * 0.52 - lean_dash.x * 0.16 * dash
		attack_torso *= 0.76
	var hero_pose: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var collapse: = Vector4.ZERO
	var stun: = Vector3.ZERO
	if hero_anim >= 0:
		hero_pose = HeroMotion.motion(hero_anim, weapon, s, cast_age, native_skill, int(events.get("form", 0)))
		arm_layers = HeroMotion.joint_finish(hero_anim, weapon, s, weight, direction_local, hurt, dash)
		var heavy_weapon: float = 1.0 if weapon in [2, 3, 5] else 0.63
		arm_layers[0] += Vector3(0.32, 0.33, - 0.26) * coast * heavy_weapon
		arm_layers[1] += Vector3(0.13, - 0.14, 0.08) * coast
		arm_layers[2] += Vector3( - 0.17, 0.23, - 0.16) * coast * heavy_weapon
		var traits: Array = HeroMotion.record(hero_anim)

		var quiet: float = (1.0 - weight) * (1.0 - clampf(maxf(s.w, maxf(cast, dash)), 0.0, 1.0)) * (1.0 - fall)
		var guard: float = float(traits_gait[3]) * quiet
		var sprint: = smooth01((actual - 1.11) / 1.48) * weight
		var lateral: = direction_local.x * weight
		var backing: = maxf(direction_local.z, 0.0) * weight
		var torsion: = sin((foot_cycle + 0.08) * TAU)


		var locomotion_weight: = weight * travel_blend * (1.0 - clampf(dash + fall, 0.0, 1.0)) * (1.0 - 0.82 * s.y)
		gait_lean = HeroGround.torso(direction_local, locomotion_weight)


		var left_support: = HeroGround.contact_weight(fposmod(foot_cycle, 1.0), stance_duty)
		var right_support: = HeroGround.contact_weight(fposmod(foot_cycle + 0.5, 1.0), stance_duty)
		support_side = (right_support - left_support) * locomotion_weight
		open_hip = - 0.234 * direction_local.x * locomotion_weight
		flow_roll = (0.035 * lateral + 0.016 * torsion * sprint) * (1.0 - s.y * 0.85) * travel_blend
		pelvis_tilt += flow_roll * 0.44
		hero_pose[0] += Vector3( - 0.013 * backing, - 0.041 * torsion * lateral + 0.74 * - open_hip, - flow_roll * 0.64)
		hip_detail.y += open_hip
		center_shift.x += 0.028 * support_side
		center_shift += direction_local * (0.021 * locomotion_weight if direction_local.z < 0.25 else - 0.016 * locomotion_weight)
		rise -= 0.036 * backing + 0.022 * absf(lateral)
		hero_pose[0] += Vector3( - guard * 0.22, guard * 0.64, guard * 0.35)
		hero_pose[1] += Vector3(guard * 0.7, guard * 0.38, - guard * 0.43)
		hero_pose[2] += Vector3( - guard * 0.52, - guard * 0.38, guard * 0.61)
		hero_pose[3] += Vector3(0.022 * sin(now * 1.41 + hero_anim * 0.62) * quiet - guard * 0.5, - guard * 0.64, 0.012 * breathe * quiet)
		var protect: = 1.0 - clampf(maxf(s.y, cast * 0.84), 0.0, 1.0) * 0.8
		stun = HeroMotion.impact_pose(hero_anim, hurt_age) * protect * (1.0 - fall)
		var side: float = float(traits_gait[5])
		var carry: = HeroMotion.after_pose(weapon, attack, contact)
		base_attack_pitch = Vector3.ZERO
		collapse = HeroMotion.collapse(hero_anim, fall)
		center_shift += Vector3(side * (0.039 * stun.x - 0.017 * stun.y), 0, 0.068 * stun.x - 0.031 * stun.y)
		hip_detail += Vector3(0.1 * stun.y, - side * 0.085 * stun.x, 0.081 * stun.x * side)
		hero_pose[0] += Vector3( - 0.25 * stun.x + 0.16 * stun.y - 0.15 * appear, side * 0.14 * stun.x + carry.x * 0.57, 0.13 * stun.x * side - carry.x * 0.36)
		hero_pose[1] += Vector3( - 0.19 * stun.z + 0.11 * collapse.x, 0.11 * stun.z, 0.22 * stun.z)
		hero_pose[2] += Vector3( - 0.32 * stun.z + 0.44 * collapse.x + 0.24 * collapse.y, 0.29 * stun.z, - 0.24 * collapse.x)
		hero_pose[3] += Vector3( - 0.13 * stun.z + 0.22 * collapse.x + 0.26 * collapse.y, - side * 0.11 * stun.y, 0.14 * stun.z * side)
		hip_detail += Vector3( - 0.12 * collapse.x, side * 0.2 * collapse.x, side * 0.075 * collapse.x)
		hero_pose[0] += Vector3(0.23 * collapse.x - 0.12 * collapse.y, - side * 0.27 * collapse.x, - side * 0.15 * collapse.y)
		rise -= 0.15 * collapse.x + 0.052 * appear + 0.021 * stun.y
		center_shift.x += side * (0.053 * collapse.x + 0.047 * collapse.y)
		center_shift.z += 0.13 * collapse.x + 0.079 * collapse.y
		pelvis_tilt += side * (0.14 * collapse.x + 0.056 * stun.x)
		stride_pitch += 0.13 * collapse.x + 0.064 * appear
		arm_layers[1] += Vector3(0.22 * collapse.x + 0.13 * stun.y, - 0.11 * stun.z, 0.15 * collapse.x)
		attack_torso *= float(traits[1])
		pelvis_tilt += float(traits[4]) * weight
		stride_pitch += clampf(float(traits[2]), - 0.07, 0.07) * weight * 0.22 * travel_blend
		rise -= float(traits[3]) * s.x * 0.15
		if hero_dynamics != null:
			var pressure: = HeroDynamics.strike(attack, contact, weapon)
			var yaw_speed: float = angle_difference(last_yaw, yaw) / dt
			hero_dynamics.update(hero_anim, wardrobe, local, body_load, pressure, foot_cycle, dash_age, yaw_speed, weight, dt)
			var skid: Vector3 = hero_dynamics.dash_weight
			var hem_reach: float = minf(1.0, weight * 0.3 + pressure.y * 0.61)




			var commitment: float = [1.0, 0.9, 1.1, 1.2, 0.69, 0.97, 0.76][clampi(weapon, 0, 6)]
			var lean: = commitment * (0.24 * s.y + 0.036 * pressure.y + 0.025 * pressure.z - 0.03 * pressure.x)
			hero_attack_lean = Vector3(attack_step.z, 0.0, - attack_step.x) * lean
			hero_attack_center = s.y
			center_shift += attack_step * ( - 0.018 * pressure.x + 0.012 * pressure.y + 0.009 * pressure.z)
			center_shift += Vector3(hero_dynamics.drive.x * 0.4, 0.0, - hero_dynamics.drive.y * 0.18)
			center_shift += lean_dash * ( - 0.021 * skid.x + 0.038 * skid.y - 0.018 * skid.z)
			rise += - 0.025 * pressure.x + 0.016 * pressure.y - 0.009 * pressure.z - 0.025 * skid.x + 0.014 * skid.y - 0.022 * skid.z
			var inside: float = clampf(attack_step.x, -1.0, 1.0)
			hip_detail += Vector3(0.0, 0.044 * inside * pressure.x - 0.051 * inside * pressure.y, 
				- 0.053 * pressure.x + 0.031 * pressure.z + hero_dynamics.drive.x * 0.39)
			spine_detail = Vector3(hero_dynamics.shoulder.y * 0.25 - 0.057 * skid.y * lean_dash.z, 
				- 0.078 * pressure.x + 0.05 * hem_reach + 0.092 * pressure.z, 
				hero_dynamics.shoulder.x * 0.77 - 0.049 * absf(inside) * pressure.y + 0.078 * lean_dash.x * skid.y)
			neck_detail = Vector3( - spine_detail.x * 0.39, - spine_detail.y * 0.34, - spine_detail.z * 0.45)

	var support: = sin((foot_cycle + 0.11) * TAU)
	var grounded: = weight * (1.0 - 0.54 * dash) * (1.0 - 0.39 * s.y)
	weight_transfer = lerpf(weight_transfer, support * grounded, 1.0 - exp( - dt * 13.5))
	idle_align = lerpf(idle_align, clampf(turn_lean * 3.1, - 0.38, 0.38), 1.0 - exp( - dt * 15.0))
	center_shift.x += 0.028 * weight_transfer
	center_shift.z += clampf( - body_load.z * 0.0037, - 0.044, 0.044) * (1.0 - s.y * 0.57)
	pelvis_tilt += 0.044 * weight_transfer
	stride_pitch += clampf( - body_load.z * 0.006, - 0.049, 0.049)
	rise += 0.015 * pow(absf(wave), 2.0) * grounded - 0.019 * absf(weight_transfer)
	var stance_fall: = smooth01(fall)
	position = Vector3(0, 0, 0)
	rotation.x = - 0.41 * stance_fall;rotation.z = 1.47 * stance_fall
	position.y = stance_fall * 0.15
	if hero_anim >= 0:
		rotation.x = - 0.26 * collapse.x - 0.36 * collapse.y
		rotation.z = collapse.w * (0.14 * collapse.x + 1.43 * collapse.y)
		position.y = 0.11 * collapse.y + 0.052 * collapse.z
	if foe_motion != null:
		center_shift += foe_motion.offset
		rotation.x = foe_motion.dead_pitch;rotation.z = foe_motion.dead_roll
		position.y = foe_motion.root_y
	if hero_anim >= 0:


		stride_pitch *= 1.0 - 0.84 * hero_attack_center
		pelvis_tilt *= 1.0 - 0.84 * hero_attack_center
	spine_offset(Vector3( - 0.037 * wave * weight, rise, 0) + center_shift)
	var a: = 1.0 - exp( - dt * 32.0)


	var contact_gate: = 1.0 - smooth01(absf(attack - contact) / 0.057)
	var arms: = lerpf(a, 0.91, contact_gate * 0.86) if hero_anim >= 0 else a
	var occupation: = clampf(maxf(s.x, maxf(s.y, cast * 0.84)), 0.0, 1.0)
	var stride_r: = weight * (1.0 - 0.76 * occupation)
	var stride_l: = weight * (1.0 - 0.55 * occupation)
	local_rotation("pelvis", Vector3(stride_pitch, 0.096 * wave * weight + attack_torso * 0.37, pelvis_tilt) + hip_detail + hero_attack_lean * 0.26 + gait_lean * 0.43, a)
	local_rotation("waist", Vector3( - 0.025 * breathe + 0.12 * hurt + base_attack_pitch.x, - 0.094 * wave * weight + attack_torso * 0.22, - pelvis_tilt * 0.68) + gesture[0] + hero_attack_lean * 0.55 + gait_lean * 0.34, a)
	local_rotation("chest", Vector3(0.02 * breathe + base_attack_pitch.y - 0.17 * hurt, - 0.142 * wave * weight + attack_torso * 0.78 + 0.11 * cast, 0.05 * direction_local.x * weight * (1.0 - hero_attack_center * 0.75) - 0.13 * s.x - turn_lean * 0.27) + hero_pose[0] + spine_detail + hero_attack_lean * 0.42 + gait_lean * 0.27, a)
	local_rotation("head", Vector3(0.055 * dash + base_attack_pitch.z + 0.05 * breathe - 0.2 * hurt, - 0.32 * attack_torso + 0.07 * wave * weight - turn_lean * 0.42 - idle_align * 0.24, 0.06 * hurt) + gesture[3] + hero_pose[3] + neck_detail - hero_attack_lean * 0.23 - gait_lean * 0.45, a)
	local_rotation("neck", Vector3(0.01 * s.x + 0.09 * dash, - 0.1 * attack_torso, 0), a)
	local_rotation("clav_l", Vector3(0, 0.088 * weight - 0.14 * cast, 0.034 * cast + 0.055 * s.y), a)
	local_rotation("clav_r", Vector3( - 0.11 * s.x, 0.08 * attack_torso, - 0.05 * s.y) + arm_layers[3] * 0.55, arms)

	local_rotation("upper_r", Vector3( - wave * 0.45 * stride_r + attack_arm + 0.08 + 0.14 * dash, - s.x * 0.74 + s.y * 0.71 - aim_arm * 0.38, - 0.04 - s.x * 0.24 - s.y * 0.22) + gesture[1] + hero_pose[1], arms)
	local_rotation("fore_r", Vector3(0.16 + absf(wave) * 0.13 * stride_r + 0.71 * s.x + 0.25 * s.y - 0.39 * stab, 0.1 * s.y + 0.47 * aim_arm, 0.13 + 0.17 * s.x - 0.22 * s.y) + arm_layers[0], arms)
	local_rotation("hand_r", Vector3( - 0.24 * s.x + 0.32 * s.y, - 0.35 * s.x + 0.45 * s.y + 0.28 * aim_arm, - 0.24 * stab) + gesture[2] + hero_pose[4], arms)
	local_rotation("upper_l", Vector3(wave * 0.45 * stride_l + 0.16 + 0.96 * cast + left_help - 0.22 * hurt, s.x * 0.37 - 0.23 * cast, - 0.07 - 0.25 * cast + 0.2 * s.y) + hero_pose[2] + arm_layers[3] * 0.44, arms)
	local_rotation("fore_l", Vector3(0.24 + 0.62 * cast + 0.17 * absf(wave) * stride_l + 0.43 * left_help, - 0.3 * cast, 0.08 - 0.23 * cast) + arm_layers[1], arms)
	local_rotation("hand_l", Vector3(0.26 * cast - 0.18 * left_help, 0.28 * cast, - 0.21 * cast) + arm_layers[2], arms)
	var yaw_delta: = angle_difference(last_yaw, yaw)
	last_yaw = yaw
	if hero_dynamics != null:
		var collar: Vector2 = hero_dynamics.mantle
		var folds: Vector2 = hero_dynamics.middle
		var hem: Vector2 = hero_dynamics.tail
		var tail_speed: Vector2 = hero_dynamics.tail_v
		var fold_hit: float = 0.071 * stun.z * (1.0 - collapse.y)
		var fold_down: float = collapse.x * 0.23 + collapse.y * 0.31 + collapse.z * 0.09
		var drape_side: float = collapse.y * collapse.w
		var coat_walk: = wave * weight * (1.0 - collapse.y)
		local_rotation("cloak_a", Vector3( - collar.x * 0.54 + fold_hit * 0.45 - fold_down * 0.39, - collar.y * 0.68, 0.014 * breathe + collar.y * 0.36 + drape_side * 0.11), a)
		local_rotation("cloak_b", Vector3( - folds.x * 0.76 - 0.012 * breathe + fold_hit * 0.73 + fold_down * 0.17, - folds.y * 0.51 - drape_side * 0.19, - 0.031 * coat_walk), a)
		local_rotation("cloak_c", Vector3( - hem.x * 0.76 - clampf(tail_speed.x * 0.021, - 0.054, 0.054) + fold_hit + fold_down * 0.36, - hem.y * 0.32 - drape_side * 0.24, 0.061 * coat_walk + hem.y * 0.36 - drape_side * 0.19), a)


		var support_bias: float = hero_dynamics.dash_weight.y * 0.12
		var left_bias: float = support_bias if hero_dynamics.dash_trail == 0 else - support_bias * 0.6
		local_rotation("coat_l_a", Vector3( - coat_walk * 0.24 - collar.x * 0.32 + left_bias, collar.y * 0.31, - 0.049 * weight), a)
		local_rotation("coat_r_a", Vector3(coat_walk * 0.24 - collar.x * 0.32 - left_bias, collar.y * 0.31, 0.049 * weight), a)
		var pulse: float = sin((foot_cycle - 0.061) * TAU) * weight * 0.17
		local_rotation("coat_l_b", Vector3( - pulse - hem.x * 0.24, hem.y * 0.21, - folds.y * 0.29), a)
		local_rotation("coat_r_b", Vector3(pulse - hem.x * 0.24, hem.y * 0.23, - folds.y * 0.29), a)
	else:
		coat_lag = lerpf(coat_lag, clampf(yaw_delta / maxf(dt, 0.01) * 0.026, - 0.34, 0.34), dt * minf(8.0, 1.0 / dt))
		var polish: = Joins.damped(cloth_lag, cloth_velocity, Vector2(0.27 * weight + 0.36 * dash + 0.3 * s.y + 0.09 * coast, 
			- 0.12 * direction_local.x * weight + coat_lag - clampf(body_load.x * 0.011, - 0.11, 0.11)), 10.4 if big_figure else 12.7, dt)
		cloth_lag = Vector2(polish.x, polish.y);cloth_velocity = Vector2(polish.z, polish.w)
		local_rotation("cloak_a", Vector3( - cloth_lag.x * 0.56, - cloth_lag.y * 0.7, 0.02 * breathe + coat_lag * 0.39), a)
		local_rotation("cloak_b", Vector3( - cloth_lag.x * 0.54 + 0.04 * sin(now * 5.2), - cloth_lag.y * 0.45, - 0.04 * wave * weight), a)
		local_rotation("cloak_c", Vector3( - cloth_lag.x * 0.48 + 0.035 * sin(now * 5.2 - 0.84), coat_lag * 0.4, 0.075 * wave * weight + coat_lag * 0.58), a)
		local_rotation("coat_l_a", Vector3( - wave * 0.29 * weight - 0.13 * dash, coat_lag * 0.12, - 0.055 * weight), a)
		local_rotation("coat_r_a", Vector3(wave * 0.29 * weight - 0.13 * dash, coat_lag * 0.12, 0.055 * weight), a)
		local_rotation("coat_l_b", Vector3( - wave * 0.15 * weight, 0, - coat_lag * 0.16), a)
		local_rotation("coat_r_b", Vector3(wave * 0.15 * weight, 0, - coat_lag * 0.16), a)
	if foe_motion != null: foe_motion.apply(self, 1.0, dt)
	if hero_anim >= 0 and events.has("attack_face") and stance_fall < 0.03 and HeroRoll.weight(dash_clock) < 0.02:
		if DirectedGear.supported(weapon): DirectedGear.apply(self, weapon, attack, contact, float(events["attack_face"]))
		else: aimed_melee.apply(self, weapon, attack, contact, float(events["attack_face"]))
	var roots_pose: = skeleton.get_bone_global_pose(bones["pelvis"])
	var aims: Array[Vector3] = []
	var rolls: Array[Quaternion] = []
	var steps_busy: = dash + land_dash * 0.44 + s.y * 0.72 + s.x * 0.49 + cast * 0.39 + stance_fall
	for i in range(2):
		var signum: float = -1.0 if i == 0 else 1.0
		var cy: float = fposmod(foot_cycle + 0.5 * i, 1.0)
		var planted: float = stance_duty
		var length: float = foe_motion.stride if foe_motion != null else ((float(HeroMotion.record(hero_anim)[0]) * planted * 0.5 * gait_extent) if hero_anim >= 0 else 0.255)
		var height: float = foe_motion.lift_height if foe_motion != null else 0.147
		if hero_anim >= 0: height = float(traits_gait[1]) * (1.0 + 0.11 * maxf(0.0, actual - 1.55) / maxf(1.0, actual) - 0.15 * absf(direction_local.x) - 0.24 * maxf(direction_local.z, 0.0))

		var fore: float
		var lift: float
		var roll: float
		if cy < planted:
			var q: float = cy / planted
			fore = lerpf(length, - length, q)
			lift = 0.0
			roll = - 0.145 * (1.0 - smooth01(q / 0.29)) + 0.218 * smooth01((q - 0.7) / 0.3)
		else:
			var q: float = (cy - planted) / (1 - planted)
			fore = lerpf( - length, length, smooth01(q))
			lift = sin(q * PI) * height * (1.0 + 0.12 * sin(q * PI + 1.0) + 0.2 * absf(turn_lean))
			roll = 0.218 - 0.363 * smooth01(q)
		var width: float = float(traits_gait[2]) if hero_anim >= 0 else 0.129
		if hero_anim >= 0:
			roll = HeroGround.shoe_roll(cy, planted, maxf(0.0, direction_local.z), absf(direction_local.x))
			width += 0.031 * absf(direction_local.x) * travel_blend + 0.014 * maxf(direction_local.z, 0.0) * travel_blend
		var foot: = Vector3(signum * (width + 0.056 * s.x + 0.022 * dash), 0.096 + lift * maxf(weight * travel_blend, gait_join.landing_weight), 0.012)
		var attack_stance: float = 0.105 * s.y * signum
		if hero_anim >= 0:


			var reach: float = 0.052 if weapon in [4, 6] else 0.072
			var cross_speed: = absf(attack_step.cross(direction_local).y)
			var separation: = maxf(0.0, - attack_step.dot(direction_local))
			var imposed: = weight * travel_blend * maxf(separation, cross_speed * 0.75)
			attack_stance = (reach if signum > 0.0 else - 0.086) * s.y * (1.0 - 0.61 * imposed)
		var load_stride: = 1.0 - 0.56 * weight * travel_blend if hero_anim >= 0 else 1.0
		foot += direction_local * weight * fore * travel_blend + attack_step * ( - 0.085 * s.x * signum * load_stride + attack_stance)
		foot += lean_dash * (0.078 * signum * dash - 0.06 * signum * land_dash)
		foot.y += 0.051 * dash * (0.5 + 0.5 * wave * signum)
		if hero_dynamics != null:
			var reach: Vector4 = hero_dynamics.dash_foot(i, lean_dash)
			foot += Vector3(reach.x, reach.y, reach.z)
			roll += reach.w / maxf(0.25, weight)
			if hero_dynamics.dash_trail == i:
				var skid: Vector3 = hero_dynamics.dash_weight
				var toe_pressure: = clampf(skid.x + skid.y * 1.12 + skid.z * 0.84, 0.0, 1.0)
				foot.y = lerpf(foot.y, minf(foot.y, 0.101 + skid.y * 0.012), toe_pressure)
			foot.y = maxf(0.091, foot.y)
			var catching: bool = signum == collapse.w
			if catching:
				foot.x += signum * (0.09 * collapse.x + 0.075 * collapse.y)
				foot.z -= 0.054 * collapse.x
			else:
				foot.z += 0.21 * collapse.x + 0.27 * collapse.y
				foot.x -= signum * 0.046 * collapse.y
				foot.y += 0.045 * collapse.x
			var back_step: float = stun.y * (0.032 if signum == collapse.w else 0.012)
			foot.z += back_step
		var combat: = steps_busy
		if foe_motion != null:
			foot.x += foe_motion.foot_width * signum
			foot.z += foe_motion.foot_delta * signum
			combat += foe_motion.phase_release * 0.66 + foe_motion.phase_prep * 0.33
			steps_busy = maxf(steps_busy, combat)
		if planted_feet != null:
			foot = planted_feet.foot(i, foot, cy, planted, world_p, yaw, scale_m, weight, clampf(combat, 0.0, 1.0), dt)
		aims.append(foot)
		if hero_anim >= 0: rolls.append(Quaternion(Vector3.UP, - signum * 0.053 + open_hip * 0.72) * Quaternion(Vector3.RIGHT, roll * weight))
		else: rolls.append(Quaternion(Vector3.RIGHT, roll * weight) * Quaternion(Vector3.UP, - signum * 0.053))
	if planted_feet != null:
		aims = pivots.solve(aims, world_p, yaw, scale_m, maxf(maxf(actual, hint * 0.79), 0.32 if gait_join.remaining_time > 0.0 else 0.0), steps_busy, dt)
	for i in range(2): limb(LIMBS[i], aims[i], rolls[i], roots_pose)
	if hero_anim >= 0 and stance_fall < 0.03:
		HeroRoll.apply(skeleton, bones, yaw, float(events.get("dash_face", - yaw - PI * 0.5)), dash_clock, weapon)
	update_count += 1

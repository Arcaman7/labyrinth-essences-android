extends RefCounted


const DURATION: = 0.355
const FLOOR_SAMPLES = [
	["foot_l", Vector3(0, - 0.077, - 0.105), 0.017], ["foot_l", Vector3(0, - 0.068, 0.06), 0.019], 
	["foot_r", Vector3(0, - 0.077, - 0.105), 0.017], ["foot_r", Vector3(0, - 0.068, 0.06), 0.019], 
	["shin_l", Vector3(0, - 0.049, - 0.015), 0.07], ["shin_r", Vector3(0, - 0.049, - 0.015), 0.07], 
	["chest", Vector3( - 0.194, 0.232, 0.111), 0.108], ["chest", Vector3(0.194, 0.232, 0.111), 0.108], 
	["waist", Vector3(0, 0.045, 0.086), 0.109], ["pelvis", Vector3( - 0.112, 0.022, 0.051), 0.134], 
	["pelvis", Vector3(0.112, 0.022, 0.051), 0.134], ["head", Vector3(0, 0.07, 0), 0.133], 
	["fore_l", Vector3(0, - 0.128, 0), 0.048], ["fore_r", Vector3(0, - 0.142, 0), 0.048], 
	["hand_l", Vector3(0, - 0.045, 0), 0.047], ["hand_r", Vector3(0, - 0.045, 0), 0.047], 
]
static func weight(age: float) -> float:
	return smoothstep(0.0, 0.045, age) * (1.0 - smoothstep(0.275, DURATION, age))

static func turn(age: float) -> float:
	return - TAU * smoothstep(0.027, 0.266, age)

static func joint(rig: Skeleton3D, b: Dictionary, key: String, euler: Vector3, mix: float) -> void :
	var id: int = b[key]
	var target: = Basis.from_euler(euler).get_rotation_quaternion()
	rig.set_bone_pose_rotation(id, rig.get_bone_pose_rotation(id).slerp(target, mix))

static func floor_clearance(rig: Skeleton3D, b: Dictionary) -> float:
	var lowest: = INF
	for pt in FLOOR_SAMPLES:
		var pose: = rig.get_bone_global_pose(b[pt[0]])
		var bottom: float = (pose * pt[1]).y - float(pt[2])
		lowest = minf(lowest, bottom)
	return lowest

static func apply(rig: Skeleton3D, b: Dictionary, yaw: float, heading: float, age: float, weapon: int) -> void :
	var mix: = weight(age)
	if mix <= 0.001: return


	var curl: = smoothstep(0.005, 0.076, age) * (1.0 - smoothstep(0.194, 0.291, age))
	var catch: = smoothstep(0.154, 0.252, age) * (1.0 - smoothstep(0.26, 0.335, age))
	var plant: = smoothstep(0.01, 0.06, age) * (1.0 - smoothstep(0.073, 0.124, age))
	var cross: = smoothstep(0.042, 0.1, age) * (1.0 - smoothstep(0.157, 0.215, age))
	var roll_yaw: = angle_difference(yaw, wrapf( - heading - PI * 0.5, - PI, PI)) * mix
	var hip: int = b["pelvis"]
	var pose: = rig.get_bone_pose_rotation(hip)
	var pitch: = turn(age)
	if age > 0.265: pitch += TAU
	var tilt: = Quaternion(Vector3.UP, roll_yaw) * Quaternion(Vector3.FORWARD, - 0.39 * cross) * Quaternion(Vector3.RIGHT, pitch)
	rig.set_bone_pose_rotation(hip, tilt * pose.slerp(Quaternion.IDENTITY, mix))
	joint(rig, b, "waist", Vector3( - 0.43 * curl, - 0.12 * cross, - 0.1 * cross), mix)
	joint(rig, b, "chest", Vector3( - 0.36 * curl, 0.18 * cross, - 0.22 * cross), mix)
	joint(rig, b, "neck", Vector3( - 0.43 * curl, 0.42 * curl, 0.35 * cross), mix)
	joint(rig, b, "head", Vector3( - 0.37 * curl, 0.24 * curl, 0.19 * cross), mix)
	joint(rig, b, "thigh_l", Vector3(0.28 + 1.58 * curl + 0.74 * catch, 0.0, - 0.12 * curl), mix)
	joint(rig, b, "thigh_r", Vector3(0.2 + 1.4 * curl + 0.19 * catch, 0.0, 0.19 * curl), mix)
	joint(rig, b, "shin_l", Vector3( - 0.5 - 1.42 * curl - 0.49 * catch, 0.0, 0.08 * curl), mix)
	joint(rig, b, "shin_r", Vector3( - 0.41 - 1.58 * curl - 0.18 * catch, 0.0, - 0.05 * curl), mix)
	joint(rig, b, "foot_l", Vector3(0.2 + 0.42 * curl - 0.29 * catch, 0.0, 0.0), mix)
	joint(rig, b, "foot_r", Vector3(0.24 + 0.54 * curl - 0.34 * catch, 0.0, 0.0), mix)
	joint(rig, b, "upper_l", Vector3(0.43 + 0.6 * curl + 0.85 * plant + 0.43 * catch, - 0.14, - 0.27 + 0.12 * curl), mix)
	joint(rig, b, "fore_l", Vector3(0.56 + 0.75 * curl - 0.63 * plant, 0.39 * curl, 0.0), mix)
	joint(rig, b, "hand_l", Vector3( - 0.5 * plant - 0.3 * curl, 0.0, 0.0), mix)

	var long_weapon: = weapon in [2, 3, 4]
	joint(rig, b, "upper_r", Vector3(0.18 + 0.64 * curl, 0.22 * curl, 0.26 + 0.36 * curl), mix)
	joint(rig, b, "fore_r", Vector3(0.54 + 1.04 * curl, - 0.27 * curl, 0.3 * curl), mix)
	joint(rig, b, "hand_r", Vector3( - 0.31 * curl, - 0.55 * curl if long_weapon else - 0.2 * curl, 0.77 * curl if long_weapon else 0.34 * curl), mix)
	joint(rig, b, "coat_l_a", Vector3(0.14 * plant - 0.6 * curl, 0.0, 0.1 * curl), mix)
	joint(rig, b, "coat_r_a", Vector3(0.18 * plant - 0.7 * curl, 0.0, - 0.15 * curl), mix)
	joint(rig, b, "coat_l_b", Vector3( - 0.37 * curl, 0.0, 0.1 * curl), mix)
	joint(rig, b, "coat_r_b", Vector3( - 0.4 * curl, 0.0, - 0.12 * curl), mix)
	joint(rig, b, "cloak_a", Vector3( - 0.42 * curl, 0.13 * cross, - 0.09 * cross), mix)
	joint(rig, b, "cloak_b", Vector3( - 0.48 * curl, 0.0, - 0.12 * cross), mix)
	joint(rig, b, "cloak_c", Vector3( - 0.38 * curl, 0.0, 0.09 * cross), mix)
	var origin: = rig.get_bone_pose_position(hip)
	var trail: = 0.113 * plant - 0.084 * catch
	origin.x += sin(roll_yaw) * trail * mix
	origin.z += cos(roll_yaw) * trail * mix
	rig.set_bone_pose_position(hip, origin)


	var floor_y: = floor_clearance(rig, b)
	origin.y += (0.013 - floor_y) * smoothstep(0.08, 0.94, mix)
	rig.set_bone_pose_position(hip, origin)

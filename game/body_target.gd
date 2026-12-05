extends RefCounted
## Screen-space projection of the live 3D combat body. Equipment, capes, shadows,
## labels and effects are intentionally not hurt volumes. Native combat remains
## authoritative for range, walls, cooldowns and whether a contact did damage.
const U:=.021
const FORESHORTEN:=.78
const HUMAN=[
	["pelvis","chest",.265,.015],
	["chest","neck",.236,.05],
	["head","head",.157,.104],
	["upper_l","fore_l",.081,.0],["fore_l","hand_l",.071,.0],
	["upper_r","fore_r",.081,.0],["fore_r","hand_r",.071,.0],
	["thigh_l","shin_l",.110,.0],["shin_l","foot_l",.087,.0],
	["thigh_r","shin_r",.110,.0],["shin_r","foot_r",.087,.0]
]
static func bone(actor:Node3D,key:String) -> Vector3:
	var rig:Skeleton3D=actor.figure.skeleton
	var idx:int=rig.find_bone(key)
	return rig.to_global(rig.get_bone_global_pose(idx).origin) if idx>=0 else actor.global_position+Vector3.UP*.88

static func center(actor:Node3D) -> Vector3:
	if is_instance_valid(actor.figure):
		return bone(actor,"chest").lerp(bone(actor,"pelvis"),.29)
	if is_instance_valid(actor.bestiary):
		return actor.bestiary.body.to_global(Vector3(0,.48,0)).lerp(actor.bestiary.head.global_position,.25)
	return actor.global_position+Vector3.UP*.77

static func volumes(actor:Node3D) -> Array:
	var result:Array=[]
	var width:=maxf(actor.scale.x, actor.scale.z)
	if is_instance_valid(actor.figure):
		var rig:Skeleton3D=actor.figure.skeleton
		var bones:Dictionary={}
		for info in HUMAN:
			if actor.actor_kind==57 and not actor.is_hero and info[0]=="head":continue # headless boss
			var a:String=info[0];var b:String=info[1]
			if rig.find_bone(a)<0 or rig.find_bone(b)<0:continue
			if not bones.has(a):bones[a]=bone(actor,a)
			if not bones.has(b):bones[b]=bone(actor,b)
			var n:Vector3=bones[a];var m:Vector3=bones[b]
			if a=="head":n+=Vector3.UP*.009*actor.scale.y;m+=Vector3.UP*float(info[3])*actor.scale.y
			result.append([n,m,float(info[2])*width])
	elif is_instance_valid(actor.bestiary):
		var beast:Node3D=actor.bestiary
		var k:int=actor.actor_kind
		match k:
			41,54:
				result.append([beast.body.to_global(Vector3(0,.48,-.41)),beast.body.to_global(Vector3(0,.49,.43)),.292*width])
				result.append([beast.head.global_position,beast.head.to_global(Vector3(0,-.045,-.26)),.165*width])
			45:
				result.append([beast.body.to_global(Vector3(0,.24,.17)),beast.head.global_position,.229*width])
				for wing in beast.wings:
					var root:Node3D=wing.shoulder
					var joint:Node3D=wing.wrist
					var tip:Node3D=wing.tip
					result.append([root.global_position,joint.global_position,.145*width])
					result.append([joint.global_position,tip.global_position,.105*width])
			46:
				result.append([beast.body.to_global(Vector3(0,.32,0)),beast.head.global_position,.275*width])
			48:
				result.append([beast.body.to_global(Vector3(0,.265,-.25)),beast.body.to_global(Vector3(0,.265,.29)),.33*width])
				result.append([beast.head.global_position,beast.head.to_global(Vector3(0,.10,-.27)),.29*width])
		for leg in beast.paws:
			var paw:Node3D=leg.paw
			result.append([paw.global_position,paw.global_position+Vector3.UP*.22*actor.scale.y,.111*width])
	return result

static func ray_capsule(start:Vector2,d:Vector2,a:Vector2,b:Vector2,r:float) -> float:
	# Solve entry into inset strip or either round cap; tests never extend behind the hero.
	var best:=INF
	for tip in [a,b]:
		var delta:Vector2=tip-start
		var along:=d.dot(delta)
		var dist:=absf(d.cross(delta))
		if dist<=r and along>=0.0:
			best=minf(best,maxf(0.0,along-sqrt(maxf(0.0,r*r-dist*dist))))
	var axis:=b-a
	var span:=axis.length()
	if span<.001:return best
	var tangent:=axis/span
	var normal:=tangent.orthogonal()
	var nd:=normal.dot(d)
	if absf(nd)>.00001:
		for edge in [-r,r]:
			var enter:float=(float(edge)+normal.dot(a-start))/nd
			if enter>=0.0:
				var p:=tangent.dot(start+d*enter-a)
				if p>=0.0 and p<=span:best=minf(best,enter)
	return best

static func muzzle(hero:Node3D) -> Vector3:
	if hero.state_weapon==6:return hero.weapon_tip(Vector3(0,.387,-.090))
	# Chest is stable before the bow goes into the draw. A moving hand would make
	# the aim direction feel wobbly while merely holding the input selector.
	return center(hero)

static func source(hero:Node3D) -> Vector3:
	# Use the animated body height, but not its lateral sway, for stable aiming on a run.
	return Vector3(hero.global_position.x,center(hero).y,hero.global_position.z)

static func pick(cam:Camera3D,hero:Node3D,actors:Dictionary,rows:Array,direction:Vector2,reach:float) -> Dictionary:
	if direction.length_squared()<.001:return {}
	var d:=direction.normalized()
	var start:=cam.unproject_position(source(hero))
	var px:=cam.unproject_position(source(hero)+cam.global_transform.basis.x).distance_to(start)
	var best:=INF
	var chosen:Dictionary={}
	for row in rows:
		var id:int=row[0]
		var actor:Node3D=actors.get(id)
		if row[6]<=0.0 or not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.dead_time>=0.0:continue
		var ground:=Vector3(float(row[2])*U,0,float(row[3])*U)
		var delta:=Vector2(ground.x-hero.global_position.x,ground.z-hero.global_position.z)
		if delta.length()>reach+float(row[4])*U:continue
		var hint:=cam.unproject_position(center(actor))
		# Coarse reject outside a conservative projected bound before touching any bones.
		if absf(d.cross(hint-start))>px*(1.+actor.scale.length()*.55):continue
		var entry:=INF
		for shape in volumes(actor):
			var a:=cam.unproject_position(shape[0]);var b:=cam.unproject_position(shape[1])
			# A nearby tall foe can have its head above the hero in the image
			# even when its feet are "south" in the simulation. Never discard
			# that body part by comparing the floor bearing to the screen ray.
			if d.dot((a+b)*.5-start)<=maxf(1.0,px*.045):continue
			entry=minf(entry,ray_capsule(start,d,a,b,float(shape[2])*px))
		if entry>=best:continue
		best=entry
		chosen={"id":id,"pos":ground,"height":center(actor).y,"entry":entry}
	return chosen

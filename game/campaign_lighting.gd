extends Node3D
## Local ambience for the campaign past Grotto. Visual fog is independent of
## the Java core's discovery; hidden tiers receive neither practical nor fill.
const U:=.021
const CONTACT:=124.0 # core units, measured to a real inter-biome opening
# Ambient / directional / air / fixture / bounce | ambient / direct / haze / direction | local pool / reach.
# Grotto remains an independent grade; row zero is its ungraded threshold only.
const LOOKS:=[
	["b4c6cf","a6c2d4","2a454f","ffc08b","b4c6cf",.34,.56,.005,-32.,.95,4.7],
	["9ca3a2","c2c1aa","283635","f0b467","8bb2bb",.30,.45,.008,-37.,1.02,4.5], # olive monastery
	["9faba6","9fbbb1","233f3a","dfbb7e","87bfb0",.33,.44,.011,-10.,.91,4.9], # brass sluice
	["a0ab99","b1bca0","323e32","dfb270","87b4a0",.32,.46,.010,-57.,1.03,4.7], # peat marsh
	["a99f89","d3c09d","43382c","f2bc78","9db2b6",.33,.49,.007,-24.,1.13,4.3], # honey-slate quarry
	["a89c95","d2bca4","42352c","e9aa62","8da2b8",.28,.44,.007,16.,1.13,4.5], # umber garden
	["9ba4b6","afb6ca","2d333b","e7bc87","97b5cf",.32,.42,.008,-55.,1.06,5.1], # smoked belfry
	["99a8af","baccda","293741","72c8df","f1bb83",.33,.43,.007,-12.,1.05,4.6], # black glass
	["969db2","9eb0d5","293649","b0a7e4","96c2d4",.30,.49,.012,21.,.95,5.1], # soot and iron tide relay
	["9f99a0","cac0cf","363241","edbb76","a6b0d1",.28,.42,.005,-43.,1.11,4.2], # vault
	["a4a9b5","c0c5d5","293645","f2bc8b","87b3d3",.32,.49,.010,-48.,1.03,4.3], # ferry
	["9ca6c0","b2bfe6","27344c","d6c6fb","9fbede",.33,.47,.007,-17.,.98,5.0], # observatory
	["b1a99e","e1d3b9","453c34","ffd596","b5b7cd",.30,.50,.006,-46.,1.03,4.4], # salt crown
	["a09bb3","b2b6d2","33374a","f5b27a","9fcbe0",.31,.45,.008,18.,1.10,4.7], # black-green spillway
	["9eaba6","b3c9b9","2b403b","a7d8bd","8eb8ca",.33,.47,.010,-41.,.99,4.5], # runnel
	["9db4b9","accdd6","274650","dfa97e","87c9d4",.31,.45,.011,-23.,1.08,4.9], # waterworks
	["a0aaa4","b9c9b5","2e413b","d9b477","90bcbf",.33,.41,.010,-18.,1.01,4.2], # city docks
	["aba196","d2bd9e","443a30","f1a974","9cb6b5",.31,.44,.009,-60.,1.13,4.3], # silt market
	["9daaaa","a8c6c6","2a3e45","92d3ce","a4c8db",.32,.47,.010,-5.,1.02,5.4], # collector
	["939f90","c0ceb2","29392f","efc380","92bc98",.33,.46,.010,-42.,.89,4.6], # briar forest
	["a3a6a8","bbc5d5","303644","e0d1ad","9fb5cf",.30,.43,.007,9.,1.01,4.4], # crypt
	["a79e95","c9c4b8","423633","f2985a","aabfd1",.31,.47,.006,-58.,1.24,4.9], # iron hill
	["a499a8","c3adda","3f334b","d1b3ee","8fc5ba",.33,.46,.011,-23.,1.02,4.8], # witch forest
	["a7b0c1","d1daef","34435b","e9c68d","a1c6e7",.35,.49,.006,19.,1.00,4.7], # sky tower
	["a2abc1","bac8e3","303e55","92afd9","bdabd9",.31,.49,.008,-45.,1.08,5.2], # reflection labyrinth
	["ad9b94","e0c3aa","48332e","ff9d59","90acc2",.31,.43,.010,9.,1.26,5.1], # ash furnace
	["a8b8c5","c3dae9","2b4157","a2dfef","c3badb",.33,.49,.009,-53.,.96,5.5], # ice and Siliart
]
const ELEVATION=[-43.,-49.,-38.,-46.,-56.,-42.,-50.,-37.,-44.,-55.,-40.,-51.,-46.,-40.,-47.,-38.,-40.,-51.,-42.,-46.,-38.,-54.,-40.,-56.,-41.,-49.,-46.]
const EXPOSURE=[1.,.98,1.02,1.02,1.02,1.04,1.04,1.04,.99,1.05,1.02,1.01,1.01,1.04,1.03,1.02,1.03,1.01,1.01,1.04,1.04,1.02,1.01,.99,1.03,1.02,1.0]
var world: Node3D
var grotto: Node3D
var env: Environment
var key: DirectionalLight3D
var region_profiles: Array[Dictionary]=[]
var room_data: Array[Dictionary]=[]
var local: Array[OmniLight3D]=[]
var lit_region:=-1
var last_profile:=-1
var last_neighbor:=-1
var last_blend:=-1.0

func setup(d:Node3D, old:Node3D, layout:Dictionary) -> void:
	world=d
	grotto=old
	for child in world.get_children():
		if child is WorldEnvironment:env=child.environment
		elif child is DirectionalLight3D:key=child
	assert(env!=null and key!=null)
	for row in LOOKS:
		var air:=Color(row[2])
		region_profiles.append({
			"ambient":Color(row[0]),"key":Color(row[1]),"air":air,
			"back":Color("101e28") if region_profiles.is_empty() else air.darkened(.58),
			"fixture":Color(row[3]),"bounce":Color(row[4]),
			"amb":float(row[5]),"direct":float(row[6]),"haze":float(row[7]),
			"yaw":float(row[8]),"pool":float(row[9]),"reach":float(row[10])
		})
	for id in range(layout.cells.size()):
		var c:Array=layout.cells[id]
		var polygon:=PackedVector2Array()
		for q in range(0,c[0].size(),2):polygon.append(Vector2(c[0][q],c[0][q+1]))
		var portals:Array[Dictionary]=[]
		for link in c[7]:
			var neighbor:int=layout.cells[int(link[0])][2]
			if neighbor==int(c[2]):continue
			var axis:int=link[1]
			var seam:float=link[2]
			var lo:float=link[3]
			var hi:float=link[4]
			var start:=Vector2(seam,lo) if axis<=2 else Vector2(lo,seam)
			var stop:=Vector2(seam,hi) if axis<=2 else Vector2(hi,seam)
			portals.append({"region":neighbor,"neighbor_id":int(link[0]),"a":start,"b":stop})
		room_data.append({"region":int(c[2]),"polygon":polygon,"portals":portals})
	for label in ["CharacterBounce","LocalReflectedPool"]:
		var l:=OmniLight3D.new()
		l.name=label
		l.light_specular=.22
		l.omni_attenuation=1.48
		l.shadow_enabled=false
		l.hide()
		add_child(l)
		local.append(l)

func region_cell(f:Dictionary,p:Vector2) -> int:
	var first:=-1
	for pair in f.vis:
		var id:int=pair[0]
		var tier:int=pair[1]
		if id<0 or id>=room_data.size() or tier>=3:continue
		if first<0:first=id
		if Geometry2D.is_point_in_polygon(p,room_data[id].polygon):return id
	return first

func open_transition(cell:int,p:Vector2,visible:Array,doors:Array=[]) -> Vector2:
	var n:=-1
	var dist:=CONTACT*CONTACT
	for gate in room_data[cell].portals:
		# A hidden room may be adjacent but is never introduced as a hint.
		var revealed:bool=false
		for i in visible:
			var id:int=i[0]
			if id==gate.neighbor_id and i[1]<3:
				revealed=true
				break
		if not revealed:continue
		var sealed:=false
		for door in doors:
			var dp:=Vector2(door[0],door[1])
			if dp.distance_squared_to(Geometry2D.get_closest_point_to_segment(dp,gate.a,gate.b))<3.0*3.0:
				sealed=true
				break
		if sealed:continue
		var candidate:=p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,gate.a,gate.b))
		if candidate<dist:
			dist=candidate
			n=gate.region
	if n<0:return Vector2(-1,0.)
	return Vector2(n,(1.-smoothstep(0.,CONTACT,sqrt(dist)))*(1. if n==0 else .50))

func write_grade(i:int,j:int,t:float) -> void:
	# Round the gradient to 101 steps so a static camera does not rewrite globals.
	t=snappedf(t,.01)
	if last_profile==i and last_neighbor==j and is_equal_approx(t,last_blend):return
	last_profile=i;last_neighbor=j;last_blend=t
	var a:Dictionary=region_profiles[i]
	var b:Dictionary=region_profiles[j] if j>=0 else a
	env.ambient_light_color=(a.ambient as Color).lerp(b.ambient,t)
	env.ambient_light_energy=lerpf(a.amb,b.amb,t)*.95
	env.tonemap_exposure=lerpf(EXPOSURE[i],EXPOSURE[j] if j>=0 else EXPOSURE[i],t)
	env.fog_light_color=(a.air as Color).lerp(b.air,t)
	env.fog_density=lerpf(a.haze,b.haze,t)
	env.background_color=(a.back as Color).lerp(b.back,t)
	key.light_color=(a.key as Color).lerp(b.key,t)
	key.light_energy=lerpf(a.direct,b.direct,t)*1.12
	key.rotation_degrees=Vector3(lerpf(ELEVATION[i],ELEVATION[j] if j>=0 else ELEVATION[i],t),lerpf(a.yaw,b.yaw,t),0.)

func present(f:Dictionary, actor:Node3D=null) -> void:
	var pose:Array=f.hero
	var p:=Vector2(pose[0],pose[1])
	var cell:=region_cell(f,p)
	var r:int=room_data[cell].region if cell>=0 else 0
	lit_region=r
	if r==0 or grotto.grade>.001:
		for l in local:l.hide()
		# Restore campaign rotation. Original 0.1.4 colors remain owned by Grotto.
		if last_profile>=0:
			if grotto.grade<=.001:write_grade(0,-1,0.)
			key.rotation_degrees=Vector3(-43.,region_profiles[0].yaw,0.)
			last_profile=-1
		return
	var seam:=open_transition(cell,p,f.vis,f.get("closed",[]))
	write_grade(r,int(seam.x),seam.y)
	var row:Dictionary=region_profiles[r]
	var threshold:=1.0-seam.y if int(seam.x)==0 else 1.0
	var clock:float=f.time
	var torch:OmniLight3D=world.player_light
	if is_instance_valid(actor) and actor.visible and is_instance_valid(actor.lantern_hinge):
		torch.position=actor.lantern_hinge.global_position-Vector3.UP*.15
		torch.light_energy+=.09*threshold
	world.under_material.set_shader_parameter("walker",torch.position)
	var bounce:=local[0]
	bounce.position=Vector3(p.x*U+.62,2.1,p.y*U-1.42)
	bounce.omni_range=3.6
	bounce.light_color=row.bounce
	bounce.light_energy=(.255+.045*float(row.direct))*threshold
	bounce.show()
	var reflected:=local[1]
	var nearest:=280.0*280.0
	var mount:=Vector3.ZERO
	var reflection_region:=-1
	for pair in f.vis:
		var id:int=pair[0]
		if pair[1]>=3 or id<0 or id>=room_data.size() or not world.rooms.has(id):continue
		var rr:int=room_data[id].region
		if rr==0:continue
		var style:Dictionary=region_profiles[rr]
		for child in world.rooms[id].get_meta("fog_lights"):
			if child is OmniLight3D and child.visible and child.has_meta("wavering"):
				var flame:=child as OmniLight3D
				flame.light_color=style.fixture
				flame.omni_range=style.reach
				flame.omni_attenuation=1.36
				# Dungeon resets its traveling flame energy every frame.
				flame.light_energy*=.71*float(style.pool)
		for child in world.practicals(world.rooms[id]):
			if not child.visible:continue
			var c:Vector3=child.global_position
			var q:float=p.distance_squared_to(Vector2(c.x,c.z)/U)
			if q>=nearest:continue
			nearest=q
			mount=c
			reflection_region=rr
	if reflection_region<0:
		reflected.hide()
		return
	var fixture:Dictionary=region_profiles[reflection_region]
	reflected.position=mount
	reflected.light_color=fixture.fixture
	reflected.omni_range=fixture.reach
	reflected.light_energy=threshold*float(fixture.pool)*(.54+.055*sin(clock*5.2))
	reflected.show()

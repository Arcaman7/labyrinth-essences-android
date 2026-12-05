extends Node3D
## Grotto-only grade; own only energy/color on the baseline environment and three
## reusable, shadowless point lights. Dungeon keeps control of room streaming.
const U:=.021
const WARM:=Color("ff9851")
const LANTERN:=Color("ffc17c")
const COOL:=Color("719fbd")
# Wall-side positions / practical focus, in core coordinates. Secret entrances
# are deliberately not given guidance until their cells are actually visible.
const FOCI:={
	0:Vector2(807,913), 1:Vector2(778,647), 2:Vector2(441,686),
	3:Vector2(1068,673), 4:Vector2(947,323), 5:Vector2(827,562),
	6:Vector2(529,684), 7:Vector2(986,674), 50:Vector2(246,883),
	51:Vector2(252,966), 52:Vector2(393,1084),
}
var dungeon: Node3D
var environment: Environment
var key: DirectionalLight3D
var baseline: Dictionary
var polygons: Dictionary={}
var accents: Array[OmniLight3D]=[]
var rim: OmniLight3D
var grade:=0.0
var warmed:Dictionary={}

func setup(world:Node3D, layout:Dictionary) -> void:
	dungeon=world
	for c in world.get_children():
		if c is WorldEnvironment:environment=c.environment
		elif c is DirectionalLight3D:key=c
	assert(environment!=null and key!=null)
	baseline={
		"ambient":environment.ambient_light_color, "ambient_energy":environment.ambient_light_energy,
		"fog":environment.fog_light_color, "density":environment.fog_density,
		"exposure":environment.tonemap_exposure, "background":environment.background_color, "key":key.light_color, "key_energy":key.light_energy,
	}
	for i in range(layout.cells.size()):
		var cell:Array=layout.cells[i]
		if int(cell[2])!=0:continue
		var point_list:=PackedVector2Array()
		for q in range(0,cell[0].size(),2):
			point_list.append(Vector2(cell[0][q],cell[0][q+1]))
		polygons[i]=point_list
	for i in range(2):
		accents.append(make_light("BrazierPool%d" % i,WARM,4.2))
	rim=make_light("BouncedCaveRim",COOL,3.8)

func make_light(label:String, c:Color, reach:float) -> OmniLight3D:
	var l:=OmniLight3D.new()
	l.name=label
	l.light_color=c
	l.omni_range=reach
	l.omni_attenuation=1.42
	l.light_specular=.28
	l.shadow_enabled=false
	l.hide()
	add_child(l)
	return l

func cave_weight(id:int,p:Vector2) -> float:
	if not polygons.has(id):return 0.0
	# Fade on the Grotto side of its sole inter-biome seam (1010,262..376);
	# the next biome starts at its original lighting, not one cave-dark frame.
	if id==4 and p.y>=252 and p.y<=386 and p.x>917.0:
		return 1.0-smoothstep(923.0,1009.0,p.x)
	return 1.0

func present(f:Dictionary, actor:Node3D=null) -> void:
	var pose:Array=f.hero
	var p:=Vector2(pose[0],pose[1])
	var cell_id:=-1
	var closest:=-1
	for pair in f.vis:
		var id:int=pair[0]
		if pair[1]>=3:continue
		if closest<0:closest=id
		if polygons.has(id) and Geometry2D.is_point_in_polygon(p,polygons[id]):
			cell_id=id
			break
	if cell_id<0:cell_id=closest
	var amount:=cave_weight(cell_id,p)
	var active:=amount>.001
	if amount!=grade:
		grade=amount
		environment.ambient_light_color=(baseline.ambient as Color).lerp(Color("909dab"),amount)
		environment.ambient_light_energy=lerpf(baseline.ambient_energy,.29,amount)
		environment.tonemap_exposure=lerpf(float(baseline.exposure),1.035,amount)
		environment.fog_light_color=(baseline.fog as Color).lerp(Color("233648"),amount)
		environment.fog_density=lerpf(baseline.density,.0075,amount)
		environment.background_color=(baseline.background as Color).lerp(Color("0b141b"),amount)
		key.light_color=(baseline.key as Color).lerp(Color("afc0ce"),amount)
		key.light_energy=lerpf(baseline.key_energy,.454,amount)
	rim.visible=active
	if not active:
		for lamp in accents:lamp.hide()
		for id in warmed:
			var prior:OmniLight3D=warmed[id].get_ref()
			if not is_instance_valid(prior):continue
			prior.light_color=Color("ffc08b")
			prior.omni_range=4.7
			prior.omni_attenuation=.95
		warmed.clear()
		return
	var time:float=f.time
	var torch:OmniLight3D=dungeon.player_light
	var hero_mount:=Vector3(p.x*U,1.3,p.y*U)
	if is_instance_valid(actor) and actor.visible and is_instance_valid(actor.lantern_hinge):
		torch.position=actor.lantern_hinge.global_position-Vector3.UP*.12
		torch.light_energy=lerpf(torch.light_energy,.94+.051*sin(time*6.4)+.020*sin(time*11.9+.7),amount)
		torch.omni_range=lerpf(torch.omni_range,3.78,amount)
	else:
		torch.light_energy=lerpf(torch.light_energy,.65,amount)
	torch.light_color=torch.light_color.lerp(LANTERN,amount)
	dungeon.under_material.set_shader_parameter("walker",torch.position)
	rim.position=hero_mount+Vector3(.4,.60,-1.85)
	rim.light_energy=.38*amount

	var nth:=0
	for pair in f.vis:
		var id:int=pair[0]
		var tier:int=pair[1]
		if not polygons.has(id) or tier>=3 or not dungeon.rooms.has(id):continue
		# Existing flames stay where the actual visible flame meshes were placed.
		# Tight attenuation separates amber islands instead of washing the floor.
		for child in dungeon.rooms[id].get_meta("fog_lights"):
			if child is OmniLight3D and child.visible and child.has_meta("wavering"):
				var flame:=child as OmniLight3D
				flame.light_color=Color("ffc08b").lerp(WARM,amount)
				flame.omni_range=lerpf(4.7,3.85,amount)
				flame.omni_attenuation=lerpf(.95,1.26,amount)
				flame.light_energy*=lerpf(1.,.79,amount)
				if not warmed.has(flame.get_instance_id()):warmed[flame.get_instance_id()]=weakref(flame)
		if nth>=accents.size() or not FOCI.has(id):continue
		var focus:Vector2=FOCI[id]
		if p.distance_squared_to(focus)>420.0*420.0:continue
		var l:=accents[nth]
		l.position=Vector3(focus.x*U,1.84,focus.y*U)
		l.light_energy=(.47+.041*sin(time*4.8+float(id)*1.3))*amount*(1.0 if tier==1 else .61)
		l.visible=true
		nth+=1
	for i in range(nth,accents.size()):accents[i].hide()

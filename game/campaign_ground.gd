extends RefCounted

# Per-region art book: name, floor, deposits, wall, practical/trim, floor pattern, scale, shape language.
const PALETTE = [
	["Грот", "777967","646450","717569","827050",0,1.0,0],
	["Монастырь и Шлюзы","666b5c","555948","737868","887650",0,1.15,0],
	["Сердце топи","656b52","495344","686d55","7c764f",1,1.05,1],
	["Карьер","726354","5b554d","73604c","876645",5,.92,2],
	["Сад","6e6c52","4e5847","697055","797454",3,1.08,1],
	["Колокольня","626358","514c46","706b60","806849",0,.89,0],
	["Стекольни","526562","4a6565","586765","689784",6,.84,3],
	["Станция","5d605a","484941","606061","826951",2,.93,4],
	["Горло моря","516362","415558","53625c","738c80",1,1.08,5],
	["Хранилище","66574b","594d44","706153","9b8060",0,.76,0],
	["Переправа","586a66","405b5b","566864","6e958b",1,1.18,5],
	["Обсерватория","656571","484c62","626579","888da0",6,.85,6],
	["Соляная корона","727565","555c50","777d69","9c9371",4,.99,3],
	["Водосброс","586354","444e47","5a675b","718070",2,.83,4],
	["Развилка течений","5a6460","475958","5e6966","7a8a74",1,1.39,5],
	["Водовод","5d685e","475b55","6f7968","8c986e",2,1.08,4],
	["Причалы под илом","58685b","3e5754","536a5f","7c8b73",1,.94,5],
	["Утонувший рынок","6b5c4d","545249","74634c","987857",0,.83,7],
	["Сборная палата","585f6b","485566","616d75","788e96",6,.91,6],
	["Гоблинский лес","59644b","4b5943","647152","7b7951",3,.93,1],
	["Земля мёртвых","5e6069","494b52","646775","7d7a80",5,.83,8],
	["Железнокаменный холм","635950","594b47","6e6154","936c51",5,1.08,2],
	["Лес ведьмы","615973","4c435f","66607a","9a85a0",3,.74,9],
	["Небесная башня","696e70","4c5a61","69777e","a79472",6,.64,10],
	["Лабиринт Ларказа","555769","454961","5b5e78","7c7898",6,1.09,9],
	["Пепельный хребет","61524d","524540","695854","a3765d",5,.89,11],
	["Морозный каньон","637780","4c626c","72858c","8caab1",4,.82,12],
	["Шлюзы монастыря","57615b","485b55","667366","867555",2,1.04,4],
	["Цветочный колодец","5b695d","617863","647863","978b73",1,1.18,13],
	["Храм ста цветов","686676","596768","747682","978e9c",6,.78,14],
	["Лес двойников","59566b","43545a","656478","8a9297",3,.87,15],
	["Скрытое огненное поле","664f46","484547","705649","a38255",5,1.31,16]
]
const NATURAL=[2,3,4,8,10,14,16,19,21,22,25,26,28,30,31]
const WATER=[2,8,10,12,13,14,15,16]
const CARVED=[0,5,6,7,10]
const HD_ROOT="res://assets/hd_terrain/"
const HD_FLOORS=["quarried-ashlar","river-silt","corroded-iron","root-loam",
	"fractured-crystal","laminated-shale","carved-mosaic"]

var cache := {}
var shaft:=CylinderMesh.new()
var arc:=TorusMesh.new()
var adornment:=SphereMesh.new()

func _init() -> void:
	shaft.height=1.;shaft.top_radius=.37;shaft.bottom_radius=.50
	shaft.radial_segments=7;shaft.rings=1
	arc.inner_radius=.40;arc.outer_radius=.49;arc.rings=16;arc.ring_segments=5
	adornment.radius=.5;adornment.height=1.;adornment.radial_segments=6;adornment.rings=3

func profile(id:int) -> Array:
	return PALETTE[clampi(id,0,PALETTE.size()-1)]

func room_style(region:int, secret:int, center_x:float) -> int:
	match secret:
		33:return 28
		39:return 29
		45:return 30
		48:return 31
	if region==1 and center_x>1720.:return 27
	return region

func floor_mat(id:int) -> ShaderMaterial:
	var p:=profile(id)
	var m:=ShaderMaterial.new()
	m.shader=preload("res://campaign_ground.gdshader")
	m.set_shader_parameter("surface_data",load(HD_ROOT+"floor-"+HD_FLOORS[int(p[5])]+".png"))
	# Location-specific material affinities, even when two rooms share stone geometry.
	m.set_shader_parameter("detail_tint",Color(p[4]))
	var damp_bias:float=.77 if id in WATER or id==28 else .42
	if id==12:damp_bias=.28 # Salt is chalkier than ice.
	if id==26:damp_bias=.88
	var relief:float=.82 if id in NATURAL else .58
	var deposit:float=.74 if id in [6,12,17,22,23,26,29,31] else .50
	m.set_shader_parameter("traits",Vector3(deposit,damp_bias,relief))
	m.set_shader_parameter("ground",Color(p[1]))
	m.set_shader_parameter("deposits",Color(p[2]))
	m.set_shader_parameter("motif",p[5])
	m.set_shader_parameter("mark_scale",p[6])
	# Salt, fossilized deposits and clear glacial fracture do not share identical gloss.
	var chemistry:=.0
	if id==12:chemistry=.76
	elif id==26:chemistry=-.63
	elif id in [6,11,18,23,24,29]:chemistry=float(id%5)*.11-.18
	elif id in [3,20,21,25,31]:chemistry=float(id%4)*.14-.21
	m.set_shader_parameter("material_chemistry",chemistry)
	m.set_shader_parameter("seed",float(id)*1.47+.43)
	return m

func stone_mat(d, id:int, rim:bool=false) -> StandardMaterial3D:
	var key:=id*2+int(rim)
	if cache.has(key):return cache[key]
	var p:=profile(id)
	var k:int=p[7]
	var pattern: String = "grotto-wall"
	if k==4 or k==10 or k==16:pattern="metal"
	elif k==3 or k==12:pattern="frost"
	elif k==9 or k==11 or k==15:pattern="rift"
	var family: String = "ashlar"
	match pattern:
		"metal": family="iron"
		"frost": family="glacier"
		"rift": family="shale"
	if int(p[5])==3:family="root"
	if int(p[5])==6 and pattern=="grotto-wall":family="mosaic"
	if int(p[5])==5:family="shale"
	var tone:=Color(p[4] if rim else p[3])
	var m:StandardMaterial3D=d.material(pattern,tone,.71 if rim else .43,.26 if pattern=="metal" else .04)
	# Large relief stays quiet in game-camera specular; the edge material gets finer breakup.
	m.albedo_texture=load(HD_ROOT+"wall-"+family+"-color.png")
	m.normal_texture=load(HD_ROOT+"wall-"+family+"-normal.png")
	# The older unrelated tiled roughness fought the new slab seams. The authored
	# relief/albedo pair plus a region constant use one fewer triplanar texture.
	m.roughness_texture=null
	m.normal_scale=.63 if rim else (.84 if id in NATURAL else .74)
	m.roughness=.80 if pattern=="metal" else (.87 if pattern=="frost" else .93)
	m.metallic_specular=.38 if pattern=="metal" else .28
	m.uv1_scale=Vector3.ONE*(.49 if rim else (.31+float(id%4)*.030))
	cache[key]=m
	return m

func side_height(id:int, rear:bool, near:bool, hall:bool) -> float:
	var k:int=profile(id)[7]
	var high: float = [1.73,1.28,1.68,1.41,1.64,.96,1.62,1.41,1.56,1.37,1.72,1.44,1.40,1.27,1.64,1.49,1.53][k]
	return (high if rear else (.26 if near else .78)) * (.68 if hall else 1.)

func material_geometry(d, sets:Array, id:int, j:int, p:Vector3, yaw:float, rr:RandomNumberGenerator) -> void:
	var kind:int=profile(id)[7]
	var cube:Array=sets[0];var irregular:Array=sets[1];var post:Array=sets[2];var curved:Array=sets[3];var gem:Array=sets[4]
	var tilt:=Vector3(0,yaw,0)
	var base:=Color(1.,1.,.96)
	var sgn:float=1. if j%2==0 else -1.
	if kind>=13:
		if kind==13: # Limestone well head with roots and muted seed pods.
			d.block(curved,p+Vector3.UP*.15,Vector3(.88,.32,.86),tilt,base)
			d.block(curved,p+Vector3.UP*.29,Vector3(.87,.40,.86),tilt,base)
			for k in range(3):
				var t:=float(k)*TAU/3.+yaw
				d.block(post,p+Vector3(cos(t)*.43,.27,sin(t)*.43),Vector3(.087,.57,.084),Vector3(.12,t,.19),base)
				d.block(gem,p+Vector3(cos(t)*.47,.60,sin(t)*.43),Vector3(.19,.10,.19),tilt,Color("c8b7a3"))
		elif kind==14: # Four petal rosette preserved as carved pale stone.
			d.block(irregular,p+Vector3.UP*.16,Vector3(.81,.36,.78),tilt,base)
			d.block(cube,p+Vector3.UP*.54,Vector3(.57,.59,.12),tilt,base)
			for k in range(4):
				var t:=float(k)*PI*.5+.7
				d.block(gem,p+Vector3(cos(t)*.17,.60+sin(t)*.19,.073),Vector3(.26,.17,.082),Vector3(0,yaw,t),base)
		elif kind==15: # Paired tree effigies, with a split gap between the silhouettes.
			for k in [-1,1]:
				d.block(post,p+Vector3(float(k)*.29,.49,.01),Vector3(.26,1.14,.28),Vector3(.12,yaw,.24*float(k)),base)
				d.block(irregular,p+Vector3(float(k)*.40,1.09,.03),Vector3(.26,.35,.30),Vector3(.13,yaw,.15),base)
				d.block(post,p+Vector3(float(k)*.39,.72,-.09),Vector3(.09,.44,.10),Vector3(.12,yaw,-.66*float(k)),base)
		else: # Ash covering old iron, with warm copper only inside the exposed trough.
			d.block(curved,p+Vector3.UP*.11,Vector3(.96,.43,.72),tilt,Color("af866d"))
			d.block(cube,p+Vector3.UP*.05,Vector3(.62,.10,.52),tilt,Color("716454"))
			for k in [-1,1]:
				d.block(irregular,p+Vector3(float(k)*.48,.23,.09),Vector3(.44,.64,.65),Vector3(.36,yaw,.48*float(k)),base)
		return
	match kind:
		0: # Fluted shrine & collapsed arches; stained bell braces are hollow.
			d.block(cube,p+Vector3.UP*.13,Vector3(.88,.31,.52),tilt,base)
			for i in [-1,1]:
				d.block(post,p+Vector3(float(i)*.27,.68,.01),Vector3(.26,1.1,.24),tilt,base)
			d.block(curved,p+Vector3.UP*1.14,Vector3(.76,.64,.78),Vector3(PI*.5,yaw,0.),base)
		1: # Root masses and snapped trunks. Leave wall mouths open.
			d.block(post,p+Vector3(0.,.62,.17),Vector3(.63,1.56,.60),Vector3(.14,yaw,.12*sgn),base)
			for k in range(3):
				var t:=yaw+float(k)*TAU/3.
				d.block(post,p+Vector3(cos(t)*.32,.14,sin(t)*.32),Vector3(.23,.70,.23),Vector3(0,t,1.04),base)
			d.block(irregular,p+Vector3(-.25,.04,0.),Vector3(.77,.21,.76),tilt,base)
		2: # Angled quarry cuts and fallen iron struts.
			for k in range(3):
				d.block(irregular,p+Vector3(float(k-1)*.27,.29+float(k)*.12,.10),Vector3(.58,.68,.77),Vector3(.28,yaw+float(k)*.32,-.46),base)
			d.block(cube,p+Vector3(.08,.51,.14),Vector3(1.09,.10,.13),Vector3(0,yaw,.38*sgn),base)
		3: # A cluster of milky pieces for both salt and glass, never transparent noise.
			for k in range(4):
				var a:=float(k)*TAU/4.+yaw
				d.block(gem,p+Vector3(cos(a)*.24,.19+float(k%3)*.10,sin(a)*.26),Vector3(.14,.43+float(k%3)*.22,.16),Vector3(.44,a,.17),base)
			d.block(irregular,p+Vector3.UP*.06,Vector3(.80,.32,.71),tilt,base)
		4: # Corroded culvert assembly: axle, two bands, round mouth.
			d.block(cube,p+Vector3.UP*.21,Vector3(.86,.43,.47),tilt,base)
			d.block(post,p+Vector3.UP*.55,Vector3(.46,.93,.46),Vector3(PI*.49,yaw,.0),base)
			d.block(curved,p+Vector3(0.,.60,.39),Vector3(.51,.52,.52),Vector3(PI*.5,yaw,0.),base)
			d.block(curved,p+Vector3(0.,.59,.18),Vector3(.46,.5,.5),Vector3(PI*.5,yaw,0.),base)
		5: # Posts, mounded fish weirs and fragments of transversal planks.
			for k in range(2):
				d.block(post,p+Vector3((float(k)-.5)*.51,.31,.12),Vector3(.23,.75+.33*float(k),.20),Vector3(.06,yaw,.19*sgn),base)
			for n in range(3):
				d.block(cube,p+Vector3(float(n-1)*.22,.055,-.09),Vector3(.14,.106,.76),Vector3(0,yaw+rr.randf_range(-.21,.23),0),base)
		6: # Survey rings and recessed star-table, not mid-path blocking props.
			d.block(post,p+Vector3.UP*.25,Vector3(.39,.55,.42),tilt,base)
			d.block(curved,p+Vector3.UP*.64,Vector3(.65,.39,.65),Vector3(.77,yaw,.20),base)
			d.block(curved,p+Vector3.UP*.64,Vector3(.53,.43,.53),Vector3(1.03,yaw+1.48,-.16),base)
		7: # Collapsed display fronts at the old market.
			d.block(cube,p+Vector3.UP*.25,Vector3(.91,.21,.45),tilt,base)
			for k in range(2):
				d.block(post,p+Vector3((float(k)-.5)*.68,.37,.11),Vector3(.104,.86,.12),tilt,base)
			d.block(cube,p+Vector3.UP*.69,Vector3(1.,.093,.59),Vector3(.22,yaw,.07*sgn),base)
		8: # Mourners' stones in pairs; broken heads cut at different heights.
			for k in range(2):
				d.block(irregular,p+Vector3((float(k)-.5)*.37,.29+float(k)*.17,.09),Vector3(.35,.76+float(k)*.21,.24),Vector3(.11,yaw,-.13*sgn),base)
			d.block(cube,p+Vector3.UP*.09,Vector3(.75,.16,.51),tilt,base)
		9: # Sockets hold angled smoky mirror shards.
			d.block(post,p+Vector3.UP*.20,Vector3(.35,.45,.31),tilt,base)
			for k in range(3):
				d.block(irregular,p+Vector3((float(k)-1.)*.22,.47+float(k)*.11,.04),Vector3(.29,.83,.088),Vector3(.18,yaw+float(k)*.28,(float(k)-1.)*.27),base)
		10: # Clock plates and short hanging pendulum; sits against rear stone.
			for k in [-1,1]:
				d.block(post,p+Vector3(float(k)*.33,.50,0.),Vector3(.15,1.2,.15),tilt,base)
			d.block(curved,p+Vector3.UP*.96,Vector3(.83,.78,.83),Vector3(PI*.50,yaw,0.),base)
			d.block(cube,p+Vector3.UP*.82,Vector3(.05,.46,.05),Vector3(0,yaw,.17*sgn),base)
			d.block(gem,p+Vector3(.05,.61,0.),Vector3(.18,.22,.11),tilt,base)
		11: # Charred vents with buried dull ember faces.
			for k in range(3):
				d.block(irregular,p+Vector3((float(k)-1.)*.25,.23+.08*float(k),.1),Vector3(.44,.49,.59),Vector3(.25,yaw+float(k)*.34,.4*sgn),base.darkened(.21))
			d.block(curved,p+Vector3.UP*.08,Vector3(.60,.17,.43),tilt,Color("94766b"))
		_: # Layered shelves and modest frost stakes; no jagged spikes into the path.
			for k in range(3):
				d.block(irregular,p+Vector3((float(k)-1.)*.27,.15+float(k)*.12,.1),Vector3(.58,.52,.71),Vector3(.1,yaw+float(k)*.27,-.11*sgn),base)
				d.block(gem,p+Vector3((float(k)-1.)*.21,.41+float(k)*.11,.1),Vector3(.16,.40+.09*float(k),.15),Vector3(.32,yaw,.18*sgn),base)

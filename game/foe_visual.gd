extends RefCounted
## Model-facing art only. Native rig poses, gameplay silhouettes and collision stay independent.
## profile row: kit, tunic dye, accent, exposed relief, plate coverage, width
const Cast=preload("res://cast_surface_027.gd")
const LOOK={
	0:["silt","637066","708780","flesh",0,.89],
	1:["rift","62747c","8ba8a3","flesh",0,1.03],
	2:["drowned","4a646c","a6b0a0","char",2,1.13],
	3:["ram","64534d","a69a80","char",1,.99],
	4:["shield","5f5447","ae9265","flesh",2,1.02],
	5:["marsh","68714d","a3a672","bark",0,.94],
	6:["sluice","4a5a55","b29d76","char",2,1.12],
	7:["caller","786554","cfaf72","flesh",0,.94],
	8:["cleaver","5d5150","ad8a69","char",1,1.06],
	9:["cutwater","3f6064","7aabb1","flesh",0,.91],
	10:["roots","4d583f","869563","bark",0,1.04],
	11:["bell","514655","b9a372","bone",2,1.12],
	12:["prism","48586c","8ac1c4","char",1,.93],
	13:["relay","4c6066","80baaf","flesh",0,.94],
	14:["tide","3c6b6d","8fbbb1","flesh",2,1.16],
	15:["vault","62574e","b4b1a3","char",2,1.14],
	16:["hook","4a5f61","8aadb5","flesh",0,.98],
	17:["lens","5e5f67","9cadcf","char",1,.92],
	18:["salt","686055","d3c7a6","bone",2,1.08],
	19:["ranger","5f635d","b8ac84","flesh",0,.89],
	20:["bolt","534b67","a48ccb","flesh",0,.88],
	21:["rune","514c46","c9a579","flesh",0,.94],
	22:["bulwark","435356","85a6a7","char",2,1.12],
	30:["waterworks","48605c","8ba8a0","char",2,1.16],
	31:["burrow","525545","938a62","bark",0,1.09],
	32:["scavenge","4b493c","c2a875","flesh",0,.89],
	33:["shell","4e5e5b","95aca6","char",2,1.14],
	34:["collector","425f60","91c1be","char",2,1.17],
	40:["goblin","566042","a5a978","flesh",0,.89],
	41:["blade_wolf","64717d","c1d9d4","pelt",0,1.0],
	42:["ghoul","55504b","c5af98","flesh",0,.92],
	43:["boneguard","6e6458","cbbda2","bone",1,1.02],
	44:["iron_guard","403f42","a58e78","char",2,1.12],
	45:["iron_hawk","68797f","d4b276","feather",0,1.0],
	46:["dryad","5d5842","97a56a","bark",0,1.0],
	47:["fae","43594e","99c5a9","flesh",0,.84],
	48:["mimic","6d5744","cbad79","bark",0,1.0],
	49:["argos","4b5964","b5c3a2","flesh",1,.96],
	50:["minotaur","5f4942","b9a585","bone",1,1.22],
	51:["double","565763","aaa7c8","char",0,.91],
	52:["ash","64534a","d0926b","char",0,1.00],
	53:["ifrit","6c4a3e","e59360","char",1,1.08],
	54:["hell_hound","594447","f49d6e","pelt",0,1.0],
	55:["hell_guard","533e39","c17d54","char",2,1.15],
	56:["thorns","4c583e","b3b786","bark",1,1.17],
	57:["dullahan","323d4a","a3b6ad","char",2,1.09],
	58:["iron_knight","404044","bea17c","char",2,1.11],
	59:["mirror_witch","55546d","c2bacf","flesh",0,.97],
	60:["clock","594f44","cfab6e","char",2,.99],
	61:["larcaz","494c68","aea5cf","char",2,1.09],
	62:["furnace","6e473a","e59162","char",2,1.18],
	63:["siliart","405c74","a5d1df","bone",2,1.12],
	64:["cambormer","576047","b4a265","bark",1,1.16],
	65:["flowers","4e5c54","d9be9a","bone",2,1.08],
	66:["usurper","554857","be99b0","char",2,1.12],
	67:["berthas","53433f","d58a61","char",2,1.14],
	103:["silent_crypt","584954","b2a1ab","bone",2,1.10],
	113:["counterflow","3a595f","8ababa","char",2,1.13],
	115:["lens_keeper","455967","a5bcc7","char",2,1.14],
}
const GUARDS=[2,4,6,14,15,22,43,44,55,58,65]
const AGGRO_CASTER=[7,12,13,17,20,21,31,34,47,49,53,56,59,61,64]
static var built_mesh:Dictionary={}
static var looks:Dictionary={}
static var ornament_materials:Dictionary={}
static var torus:TorusMesh
static var globe:SphereMesh
static var stone:ArrayMesh

static func organic(mat:StandardMaterial3D,key:String,tint:Color,tiling:float=1.0,mesh_uv:bool=false) -> StandardMaterial3D:
	mat.albedo_color=tint
	Cast.bind(mat,key,tiling,.35 if key in ["flesh","pelt","feather"] else .53)
	mat.metallic_specular=.19 if key in ["bark","char","pelt"] else .28
	mat.roughness=.95
	mat.uv1_world_triplanar=false
	mat.uv1_triplanar=not mesh_uv
	return mat

static func forged(lab:Node3D,tint:Color,is_edge:bool=false) -> StandardMaterial3D:
	var m:StandardMaterial3D=lab.material("metal",tint,1.8,.51 if is_edge else .39).duplicate()
	var family:=forge_family(tint,is_edge)
	Cast.bind(m,family,1.8,.39 if is_edge else .46)
	m.uv1_world_triplanar=false
	m.roughness=.80 if is_edge else .91
	m.metallic_specular=.39
	return m

static func weapon(k:int) -> int:
	if k in [19,40]:return 4
	if k in AGGRO_CASTER:return 5
	if k in [3,6,11,15,18,30,50,57,62,64,67]:return 3
	if k in [2,14,16,22,44,55,58,65]:return 2
	return 1 if k in [0,5,10,32,42,52] else 0

static func profile_id(k:int,zone:int) -> int:
	if (k==3 and zone==24) or (k==13 and zone==25) or (k==15 and zone==19):return k+100
	return k

static func forge_family(tint:Color,is_edge:bool=false) -> String:
	return "bronze" if tint.r>tint.b+.075 else ("silver" if is_edge else "iron")

static func cloth_family(k:int,key:String) -> String:
	return "twill" if k in AGGRO_CASTER else ("sailcloth" if key in ["char","pelt"] else "linen")

static func inset_family(key:String) -> String:
	return "bone" if key in ["flesh","bone","bark"] else "char"

static func material_families(kind:int,big:bool,zone:int) -> Array[String]:
	if not big:
		match kind:
			41:return ["pelt","flesh","bone"]
			54:return ["pelt","flesh","char","bone"]
			45:return ["feather","char","bone"]
			46:return ["bark","feather"]
			48:return ["bark","bone","char"]
	var id:=profile_id(kind,zone)
	var row:Array=LOOK.get(id,LOOK[0])
	var dye:=Color(row[1])
	var accent:=Color(row[2])
	var key:String=row[3]
	var families:Array[String]=[key]
	for family in [cloth_family(id,key),"ice",inset_family(key),
			forge_family(dye.lerp(Color("bdc1ae"),.46)),forge_family(dye.lerp(accent,.42)),forge_family(accent,true)]:
		if family not in families:families.append(family)
	return families

static func dress(a:Node3D) -> void:
	var k:=profile_id(a.actor_kind,a.visual_zone)
	var look:Array=LOOK.get(k,LOOK[0])
	var lab:Node3D=a.dungeon
	var f:Node3D=a.figure
	var dye:=Color(look[1])
	var accent:=Color(look[2])
	var key:String=look[3]
	var armored:int=2 if a.boss else int(look[4])
	if k in [56,59,64]:armored=int(look[4])
	f.scale.x=float(look[5])
	f.armor(armored)
	if looks.has(k):
		apply_skin(f,looks[k])
	else:
		var steel:=forged(lab,dye.lerp(Color("bdc1ae"),.46))
		steel.vertex_color_use_as_albedo=true
		var cloth:=StandardMaterial3D.new()
		cloth.vertex_color_use_as_albedo=true
		cloth.albedo_color=dye.lerp(Color("f0eddd"),.47)
		var fabric:=cloth_family(k,key)
		Cast.bind(cloth,fabric,2.4,.43)
		cloth.roughness=.99
		cloth.uv1_scale=Vector3(2.9,1.9,1.0)
		cloth.metallic_specular=.23
		var skin:=StandardMaterial3D.new()
		skin.vertex_color_use_as_albedo=true
		organic(skin,key,Color("d4c9b0") if key in ["bone","flesh"] else dye.lerp(Color("f0e5d4"),.42),2.3,true)
		var ice:StandardMaterial3D=lab.material("frost",accent,2.0,.22).duplicate()
		Cast.bind(ice,"ice",2.0,.37)
		ice.uv1_world_triplanar=false
		ice.roughness=.77
		ice.emission_enabled=true
		ice.emission=accent
		ice.emission_energy_multiplier=.085
		var bank:Dictionary={"Weathered plate":steel,"Tailored fabric":cloth,"Skin and leather":skin,"Ice patina":ice}
		for m in bank.values():
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
		looks[k]=bank
		apply_skin(f,bank)
	var kit:=new()
	kit.make(a,look[0],dye,accent,key)
	a.metal=kit.trim
	a.leather=kit.base
	a.glint=kit.detail

static func apply_skin(f:Node3D,bank:Dictionary) -> void:
	for geo in [f.skeleton.get_node("Body"),f.plate]:
		for i in range(geo.mesh.get_surface_count()):
			var mat:Material=geo.mesh.surface_get_material(i)
			if bank.has(mat.resource_name):
				geo.set_surface_override_material(i,bank[mat.resource_name])

var base:StandardMaterial3D
var trim:StandardMaterial3D
var detail:StandardMaterial3D
var inset:StandardMaterial3D
var hot:StandardMaterial3D
var lists:Dictionary={}
var slots:Dictionary={}
var meshes:Dictionary={}
var art_id:String

func make(actor:Node3D,kit:String,dye:Color,accent:Color,key:String) -> void:
	var f:Node3D=actor.figure
	var lab:Node3D=actor.dungeon
	art_id=kit+("_elite" if actor.boss else "")
	# Art geometry is baked and unchanged; the material bank is reused across spawns.
	if not ornament_materials.has(art_id):
		base=organic(StandardMaterial3D.new(),key,dye.darkened(.24),1.62)
		trim=forged(lab,dye.lerp(accent,.42))
		detail=forged(lab,accent,true)
		inset=organic(StandardMaterial3D.new(),inset_family(key),accent.darkened(.12),2.22)
		hot=lab.color_mat(accent.darkened(.16),.49,.18,accent,.19)
		ornament_materials[art_id]=[base,trim,detail,inset,hot]
	var cached:Array=ornament_materials[art_id]
	base=cached[0]
	trim=cached[1]
	detail=cached[2]
	inset=cached[3]
	hot=cached[4]
	slots={"head":f.head_slot,"chest":f.back_slot,"left":f.hand_left,"right":f.hand_right}
	var mats:Array[Material]=[base,trim,detail,inset,hot]
	for m in mats:m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if torus==null:
		torus=TorusMesh.new();torus.inner_radius=.86;torus.outer_radius=1.0;torus.rings=22;torus.ring_segments=7
		globe=SphereMesh.new();globe.radial_segments=12;globe.rings=7
	if stone==null:stone=point(7,0.13,.14)
	if not built_mesh.has(art_id):
		var path:="res://assets/baked_foes/"+art_id+".res"
		if ResourceLoader.exists(path):
			var prebaked:Resource=load(path)
			var pack:Variant=prebaked.get_meta("geometry") if prebaked!=null and prebaked.has_meta("geometry") else null
			if pack is Dictionary:built_mesh[art_id]=pack
	if not built_mesh.has(art_id):
		ornament(profile_id(actor.actor_kind,actor.visual_zone),actor.boss,lab.solid)
		for slot in lists:
			var by_surface:Dictionary=lists[slot]
			var merged:=ArrayMesh.new()
			var ids:=PackedInt32Array()
			for i in by_surface:
				var surf:SurfaceTool=by_surface[i]
				surf.commit(merged)
				ids.append(int(i))
			meshes[slot]=[merged,ids]
		built_mesh[art_id]=meshes
	else:
		meshes=built_mesh[art_id]
	for slot in meshes:
		var obj:=MeshInstance3D.new()
		obj.name="FoeArt_"+kit+"_"+str(slot)
		var pack:Array=meshes[slot]
		obj.mesh=pack[0]
		for s in range(pack[1].size()):
			obj.set_surface_override_material(s,mats[pack[1][s]])
		slots[slot].add_child(obj)

func part(slot:String,m:Mesh,tier:int,at:Vector3,size:Vector3,angle:Vector3=Vector3.ZERO) -> void:
	if not lists.has(slot):lists[slot]={}
	if not lists[slot].has(tier):
		var s:=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(base)
		lists[slot][tier]=s
	var surf:SurfaceTool=lists[slot][tier]
	var scale_by:=Basis.from_scale(size)
	surf.append_from(m,0,Transform3D(Basis.from_euler(angle)*scale_by,at))

static func point(n:int,rise:float,lean:float) -> ArrayMesh:
	# Two bevels and a long asymmetric tip: unlike a low-poly cone, it catches side light on the spine.
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var a:=TAU*float(i)/n
		var b:=TAU*float(i+1)/n
		var l:=Vector3(cos(a),0.0,sin(a));var r:=Vector3(cos(b),0.0,sin(b))
		var off:=Vector3(lean,rise,0.0)
		var m:=l*.82+off;var q:=r*.82+off
		var tip:=Vector3(lean*3.2,1.0,.09)
		for tri in [[l,m,q],[l,q,r],[m,tip,q],[Vector3.ZERO,l,r]]:
			for j in range(3):
				s.set_uv(Vector2(float(i+(1 if j==2 else 0))/n,clampf(tri[j].y+.012*(j+1),0.0,1.0)))
				s.add_vertex(tri[j])
	s.generate_normals()
	return s.commit()

func thorn(slot:String,a:Vector3,b:Vector3,w:float,tier:int=3,squash:float=.77) -> void:
	var up:Vector3=(b-a).normalized()
	var cross:Vector3=up.cross(Vector3.BACK if absf(up.z)<.90 else Vector3.RIGHT).normalized()
	var forward:Vector3=cross.cross(up).normalized()
	var base_axes:=Basis(cross,up,forward)
	part(slot,stone,tier,a,Vector3(w,a.distance_to(b),w*squash),base_axes.get_euler())

func crown(style:int,count:int,arc:float,foot:float,bend:float,tier:int=3) -> void:
	for i in range(count):
		var t:=float(i)/maxf(1.0,count-1.0)
		var a:=lerpf(-arc*.5,arc*.5,t)
		var l:=.079+.107*(1.0-absf(t*2.0-1.0))+.042*sin(i*7.9+style)
		var p:=Vector3(sin(a)*.091,.167,cos(a)*.098)
		thorn("head",p,p+Vector3(sin(a)*bend,l*foot,cos(a)*bend),.017+absf(sin(i*3.4))*.010,tier)

func ridge_armor(side:int,depth:float,n:int,kind:int) -> void:
	var s:=float(side)
	for i in range(n):
		var t:=float(i)/maxf(1.0,n-1)
		var root:=Vector3(s*(.139+.038*t),.226-.083*t,-.019+.026*t)
		var span:=Vector3(s*(.075+.054*t)*depth,.042-.069*t,.044+.043*t)
		thorn("chest",root,root+span,.047-.012*t,kind,.91)
		thorn("chest",root+Vector3(0,.009,-.028),root+span+Vector3(0,.002,-.010),.011,2,.56)

func buckler(size:float,form:int,box:Mesh) -> void:
	var slot:="left"
	var disk:=Vector3(-.007,.034,-.112)
	var outline:=Vector3(.255*size,.315*size,.063)
	if form==0:
		part(slot,globe,1,disk,outline*1.12)
		part(slot,globe,0,disk+Vector3(0,0,-.025),outline*.91)
		part(slot,torus,2,disk+Vector3(0,0,-.061),Vector3(.125*size,.015,.153*size),Vector3(PI/2,0,0))
	elif form==1:
		part(slot,box,1,disk,outline,Vector3(0,0,.1))
		for s in [-1,1]:
			thorn(slot,disk+Vector3(.065*s,.112*size,-.045),disk+Vector3(.05*s,-.136*size,-.058),.017,2,.50)
	else:
		for i in range(5):
			var a:=TAU*i/5+.32
			var y:=sin(a)*.166*size
			thorn(slot,disk,Vector3(cos(a)*.143*size,y+.030,-.161),.059*size,1,.42)
			thorn(slot,disk+Vector3(0,0,-.039),Vector3(cos(a)*.119*size,y*.80+.030,-.171),.041*size,2,.44)
	part(slot,globe,2,disk+Vector3(0,0,-.078),Vector3(.073,.073,.043)*size)
	for i in range(5):
		var a:=TAU*i/5
		part(slot,globe,2,disk+Vector3(cos(a)*outline.x*.41,sin(a)*outline.y*.43,-.056),Vector3.ONE*.014)

func halo(r:float,top:float,profile:int,count:int) -> void:
	for i in range(count):
		var a:=TAU*i/maxf(1.0,count)
		if (profile==2 and i%3==0) or (profile==3 and i%4==0):continue
		var center:=Vector3(0,top,.18)
		var u:=Vector3(cos(a),sin(a),0)
		var tang:=Vector3(-u.y,u.x,0)
		var p:=center+u*r
		var q:=p+tang*.064
		if profile==0:
			thorn("chest",p,p+u*.068,.025,1,.61)
			thorn("chest",p,p+tang*.089,.015,2,.56)
		else:
			thorn("chest",p-u*.018,q+tang*.055,.022 if profile!=3 else .039,3 if profile==2 else 1,.79)
			thorn("chest",p,p+u*(.038+.014*(i%3)),.011,2,.67)
	if profile<2:
		part("chest",torus,1,Vector3(0,top,.18),Vector3(r,.018,r),Vector3(PI/2,0,0))
		part("chest",torus,2,Vector3(0,top,.201),Vector3(r*.90,.014,r*.90),Vector3(PI/2,0,.20 if profile==1 else 0))

func splinters(n:int,back:float,scatter:float,tier:int) -> void:
	for i in range(n):
		var t:=float(i)/maxf(1.0,n-1.0)
		for j in [-1,1]:
			var s:=float(j)
			var p:=Vector3(s*(.096+t*.073),.042+.106*t,.134)
			thorn("chest",p,p+Vector3(s*scatter*(.7+.3*sin(i*4.11)),.13+.095*sin(t*PI),back-.04*t),.025+.015*t,tier,.56)

func ribs(n:int,span:float,sternum:float) -> void:
	for i in range(n):
		var y:=.151-float(i)*.041
		for j in [-1,1]:
			var s:=float(j)
			var p:=Vector3(s*.024,y,-sternum)
			var q:=Vector3(s*span*.62,y+.031,-sternum+.021)
			thorn("chest",p,q,.015,3,.52)
			thorn("chest",q,Vector3(s*span,y+.013,-sternum+.065),.016,3,.45)

func collar(n:int,trim_width:float,tilt:float) -> void:
	for i in range(n):
		var a:=TAU*i/n
		var p:=Vector3(cos(a)*.088,.202+sin(a)*tilt,sin(a)*.088-.014)
		var q:=Vector3(cos(a)*trim_width,.215+sin(a)*tilt,sin(a)*trim_width-.014)
		thorn("chest",p,q,.026,1,.77)
		thorn("chest",q,q+Vector3(0,.029,0),.014,2,.67)

func amulet(n:int,span:float,tier:int=4) -> void:
	for i in range(n):
		var t:=float(i-(n-1)*.5)
		var p:=Vector3(t*span,.046-absf(t)*.021,-.161-.006*absf(t))
		thorn("chest",p,p+Vector3(.014,.079,-.001),.025,2,.57)
		thorn("chest",p+Vector3(0,.011,-.013),p+Vector3(.010,.060,-.013),.016,tier,.73)

func reliquary(size:float,box:Mesh) -> void:
	# Hung from a clavicle seam; visible while the weapon itself is winding up.
	var p:=Vector3(.1,.088,-.131)
	part("chest",globe,0,p,Vector3(.102,.133,.085)*size)
	for i in [-1,0,1]:
		var q:=p+Vector3(float(i)*.031,0.0,-.045)
		thorn("chest",q+Vector3(0,-.05,0),q+Vector3(0,.076,0),.016,2,.51)
	part("chest",box,2,p+Vector3(0,-.066,-.016),Vector3(.092,.020,.071)*size)

func mantle(list_size:int,shade:int,side:float,down:float) -> void:
	for i in range(list_size):
		var t:=float(i)/maxf(1.0,list_size-1.0)
		var a:=Vector3(side*(.079+t*.126),.231-t*.031,.097+t*.043)
		var b:=Vector3(side*(.117+t*.169),.197-t*down,.15+t*.081)
		thorn("chest",a,b,.027+.017*sin(PI*t),shade,.32)

func eyes(size:float,one:bool=false) -> void:
	if one:
		part("head",globe,1,Vector3(0,.104,-.098),Vector3(.093,.074,.071)*size)
		part("head",globe,4,Vector3(0,.107,-.139),Vector3(.051,.031,.029)*size)
	else:
		for s in [-1,1]:
			var x:=float(s)*.041
			part("head",globe,0,Vector3(x,.087,-.093),Vector3(.042,.021,.027)*size)
			part("head",globe,4,Vector3(x,.087,-.109),Vector3(.031,.008,.017)*size)

func ornament(k:int,big:bool,box:Mesh) -> void:
	match k:
		0: mantle(5,0,-1,.21);ribs(3,.096,.142)
		1: splinters(3,.08,.048,1);amulet(1,.05);eyes(.71)
		2: buckler(1.73,0,box);collar(9,.139,.014);ridge_armor(-1,1.26,4,1);crown(2,7,2.9,1.29,.033,1)
		3: ridge_armor(1,1.4 if big else 1.16,4,1);ribs(3,.117,.157)
		4: buckler(1.17,1,box);collar(7,.108,.026)
		5: splinters(4,.13,.057,0);mantle(5,3,-1,.25)
		6: buckler(1.6,1,box);halo(.26,.163,1,12);ridge_armor(1,1.23,4,1)
		7: reliquary(1.0,box);collar(7,.117,.04);crown(3,5,2.3,.52,.021,2)
		8: ridge_armor(-1,1.23,4,1);mantle(4,0,1,.20);part("chest",torus,2,Vector3(.01,-.07,-.152),Vector3(.074,.017,.041),Vector3(PI/2,0,.48))
		9: ridge_armor(1,.92,3,2);splinters(3,.12,.050,2);eyes(.51)
		10: splinters(5,.16,.098,0);crown(1,6,2.9,1.13,.038,0)
		11: halo(.317,.252,2,12);crown(6,5,1.8,1.35,.034,1);reliquary(1.51,box);ribs(4,.117,.163)
		12: splinters(4,.093,.092,2);amulet(3,.052)
		13: amulet(3,.055);ridge_armor(1,1.12,3,1)
		14: buckler(1.32,2,box);collar(12,.151,.018);splinters(5,.18,.089,2)
		15: buckler(1.31,1,box);ridge_armor(1,1.54,5,1);crown(3,6,2.3,.82,.039,2)
		16: ridge_armor(-1,.94,3,1);reliquary(.91,box);mantle(4,0,-1,.28)
		17: halo(.243,.15,3,8);eyes(1.19,true);amulet(1,.091)
		18: crown(2,11,3.8,1.07,.052,3);ribs(5,.122,.178);collar(10,.153,.023)
		19: mantle(6,0,1,.31);quiver(box)
		20: amulet(2,.062);collar(7,.102,.017);eyes(.64)
		21: amulet(3,.048,2);reliquary(.93,box);mantle(3,0,-1,.31)
		22: buckler(1.39,1,box);ridge_armor(1,1.14,4,1)
		30: halo(.330,.212,0,14);collar(10,.145,.024);ridge_armor(-1,1.43,5,1);amulet(1,.064)
		31: splinters(4,.15,.097,0);ribs(2,.096,.153)
		32: mantle(4,0,1,.37);reliquary(.80,box);amulet(2,.065,2)
		33: for s in [-1,1]:ridge_armor(s,1.46,6,1)
		34: halo(.315,.199,1,14);collar(11,.139,.026);amulet(3,.061);splinters(4,.11,.08,2)
		40: quiver(box);pointed_ears(.101,.064);mantle(3,0,1,.22)
		42: ribs(5,.117,.143);eyes(.69);mantle(3,0,-1,.28)
		43: buckler(1.23,2,box);ribs(5,.107,.166);eyes(.62)
		44: buckler(1.04,1,box);ridge_armor(1,1.41,4,1);crown(7,4,2.1,.56,.026,1)
		47: pointed_ears(.086,.048);mantle(7,3,1,.22);mantle(7,3,-1,.22);amulet(2,.045)
		49: eyes(1.41,true);halo(.211,.158,2,7);ribs(4,.108,.155)
		50: horns(.212,.153);ribs(4,.13,.175);ridge_armor(1,1.33,4,3)
		51: eyes(.85);splinters(3,.103,.071,2);halo(.242,.126,3,6)
		52: ribs(3,.103,.147);amulet(2,.054);eyes(.79)
		53: horns(.161,.189);amulet(3,.055);splinters(4,.112,.08,3)
		55: buckler(1.34,2,box);horns(.172,.171);ridge_armor(1,1.36,5,1)
		56: horns(.265,.197);crown(9,9,3.60,1.47,.112,0);splinters(6,.22,.141,0);ribs(5,.14,.165)
		57: collar(11,.152,.014);head_relic();halo(.28,.155,2,9);ridge_armor(-1,1.07,5,1)
		58: buckler(1.77,1,box);crown(1,6,1.8,1.07,.034,1);ridge_armor(1,1.62,6,1)
		59: halo(.357,.254,3,10);crown(8,7,3.3,.99,.085,2);splinters(5,.16,.122,2)
		60: halo(.363,.239,0,17);reliquary(1.48,box);crown(2,6,2.2,.67,.042,2)
		61: halo(.341,.173,1,16);halo(.285,.173,3,11);amulet(3,.059);eyes(1.20,true)
		62: horns(.222,.198);ridge_armor(-1,1.38,4,3);ridge_armor(1,1.38,4,3);furnace(.132,1.0)
		63: crown(6,9,3.5,1.33,.102,2);splinters(6,.15,.113,2);collar(10,.153,.013);furnace(.082,.83)
		64: crown(5,7,3.1,.89,.074,0);splinters(7,.172,.143,0);ribs(4,.132,.157);mantle(6,3,-1,.28)
		65: buckler(1.75,2,box);crown(3,8,2.9,1.03,.026,2);collar(12,.141,.032);rosette(.12)
		66: halo(.31,.211,3,11);shards_face();ridge_armor(-1,1.22,5,1);amulet(2,.061)
		67: furnace(.105,1.2);crown(6,8,3.62,.94,.096,3);splinters(6,.166,.095,3);rosette(.10)

		103: halo(.287,.239,2,12);ribs(5,.136,.172);crown(6,7,3.8,.85,.063,3);reliquary(1.37,box)
		113: buckler(1.33,2,box);splinters(5,.163,.100,2);collar(13,.143,.031);amulet(3,.061)
		115: halo(.344,.201,1,13);eyes(1.30,true);collar(10,.149,.024);splinters(4,.175,.094,2)

func quiver(box:Mesh) -> void:
	part("chest",globe,0,Vector3(-.115,-.024,.147),Vector3(.102,.335,.106),Vector3(0,0,-.36))
	part("chest",box,1,Vector3(-.081,.087,.149),Vector3(.110,.039,.096),Vector3(0,0,-.36))
	for i in range(5):
		var p:=Vector3(-.104+.019*i,.095+.010*i,.155+(.017*(i%2)))
		thorn("chest",p,p+Vector3(.071,.274+.022*sin(i*5.7),.010),.009,3,.58)
		thorn("chest",p+Vector3(.064,.238,.008),p+Vector3(.084,.292,.012),.019,2,.31)

func pointed_ears(span:float,rise:float) -> void:
	for s in [-1,1]:
		var j:=float(s)
		thorn("head",Vector3(j*.071,.103,-.022),Vector3(j*(.071+span),.112+rise,.041),.029,3,.42)

func horns(span:float,rise:float) -> void:
	for s in [-1,1]:
		var j:=float(s)
		var a:=Vector3(j*.070,.142,-.006)
		var b:=Vector3(j*(.106+span*.43),.151+rise*.35,-.044)
		var c:=Vector3(j*(.124+span*.82),.164+rise*.79,-.025)
		thorn("head",a,b,.043,3,.92)
		thorn("head",b,c,.028,3,.84)
		thorn("head",c,c+Vector3(j*.032,rise*.52,.042),.019,3,.67)

func head_relic() -> void:
	part("left",globe,1,Vector3(.0,-.08,-.115),Vector3(.151,.181,.137))
	part("left",globe,0,Vector3(.0,-.079,-.162),Vector3(.137,.105,.086))
	part("left",globe,4,Vector3(.0,-.077,-.212),Vector3(.104,.030,.018))
	for i in [-1,1]:
		thorn("left",Vector3(.06*i,-.039,-.188),Vector3(.068*i,.031,-.142),.018,2,.62)

func furnace(r:float,spine:float) -> void:
	part("chest",globe,4,Vector3(0,.064,-.151),Vector3(r*1.65,r*1.9,.09))
	for i in range(7):
		var a:=TAU*i/7
		var v:=Vector3(cos(a),sin(a),0)
		var p:=Vector3(0,.064,-.160)+v*r
		thorn("chest",p,p+v*(.067*spine),.027,3,.66)

func rosette(r:float) -> void:
	for i in range(7):
		var a:=TAU*i/7
		var v:=Vector3(cos(a),sin(a),0)
		var p:=Vector3(.003,.051,-.169)+v*r*.21
		thorn("chest",p,p+v*r*.68,.023,2,.33)
	part("chest",globe,4,Vector3(.003,.052,-.179),Vector3(.058,.058,.027))

func shards_face() -> void:
	for i in range(5):
		var a:=TAU*i/5
		var v:=Vector3(cos(a),sin(a),0)
		var p:=Vector3(0,.105,-.134)+v*.072
		thorn("head",p+Vector3(0,0,.03),p+v*.028,.026,2,.51)

static var arm_meshes:Dictionary={}

static func curve_arm(section:Array,radii:Array,n:int=8,pinch:float=1.0) -> ArrayMesh:
	# Variable-thickness sweep throughout the whole shape: continuous etched spine,
	# cutting bevel, cast limbs or handle, depending on section.
	var p:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for i in range(section.size()):
		var t:Vector3=section[mini(section.size()-1,i+1)]-section[maxi(0,i-1)]
		var axis:Vector3=t.normalized()
		var basis_l:=axis.cross(Vector3.BACK if absf(axis.z)<.91 else Vector3.LEFT).normalized()
		var basis_d:=basis_l.cross(axis).normalized()
		for j in range(n):
			var a:=TAU*float(j)/n
			p.append(section[i]+basis_l*radii[i].x*cos(a)+basis_d*radii[i].y*sin(a)*pinch)
			uv.append(Vector2(float(j)/n,float(i)/float(section.size()-1)))
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(p.size()):
		s.set_uv(uv[i])
		s.set_smooth_group(0)
		s.add_vertex(p[i])
	for i in range(section.size()-1):
		for j in range(n):
			var k:=i*n+j
			var t:=i*n+(j+1)%n
			for c in [k,t,k+n,t,t+n,k+n]:s.add_index(c)
	for j in range(1,n-1):
		for c in [0,j+1,j,p.size()-n,p.size()-n+j,p.size()-n+j+1]:s.add_index(c)
	s.generate_normals()
	return s.commit()

static func put_arm(parent:Node3D,a:Node3D,k:int) -> void:
	var type:=k%7
	var s:=new()
	s.trim=a.metal
	s.base=a.leather
	s.detail=a.glint
	var c:=Color(LOOK.get(profile_id(a.actor_kind,a.visual_zone),LOOK[0])[2])
	s.hot=a.dungeon.color_mat(c,.49,.25,c,.13)
	var box:Mesh=a.dungeon.solid
	var maps:Array[Material]=[s.base,s.trim,s.detail,s.detail,s.hot]
	for m in maps:m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if not arm_meshes.has(type):
		var path:="res://assets/baked_foes/arm_%02d.res"%type
		if ResourceLoader.exists(path):
			var prebaked:Resource=load(path)
			var pack:Variant=prebaked.get_meta("geometry") if prebaked!=null and prebaked.has_meta("geometry") else null
			if pack is Array:arm_meshes[type]=pack
	if not arm_meshes.has(type):
		s.ornament_arm(type,box)
		var merged:=ArrayMesh.new()
		var ids:=PackedInt32Array()
		for i in s.lists["arm"]:
			var surf:SurfaceTool=s.lists["arm"][i]
			surf.commit(merged)
			ids.append(int(i))
		arm_meshes[type]=[merged,ids]
	var baked:Array=arm_meshes[type]
	var n:=MeshInstance3D.new()
	n.name="WeatheredArm"
	n.mesh=baked[0]
	for k0 in range(baked[1].size()):
		n.set_surface_override_material(k0,maps[baked[1][k0]])
	parent.add_child(n)

func ornament_arm(k:int,box:Mesh) -> void:
	var grip:=curve_arm(
		[Vector3(0,-.153,0),Vector3(0,-.134,0),Vector3(0,-.118,0),Vector3(0,.068,0),Vector3(0,.088,0)],
		[Vector2(.016,.016),Vector2(.029,.026),Vector2(.026,.023),Vector2(.025,.022),Vector2(.017,.016)],10)
	part("arm",grip,0,Vector3.ZERO,Vector3.ONE)
	for i in range(6):
		var y:float=-.117+float(i)*.032
		part("arm",torus,1,Vector3(0,y,-.002),Vector3(.028,.004,.026),Vector3(.08+i*.018,0,.08))
	match k:
		0,1,2:
			var length:float=[.81,.49,1.07][k]
			var slope:float=[.088,.111,.023][k]
			var x:float=[.039,.044,.036][k]
			if k==2:
				var shaft:=curve_arm([Vector3(0,-.51,0),Vector3(0,-.45,0),Vector3(0,.63,0),Vector3(0,.70,0)],[Vector2(.018,.017),Vector2(.024,.024),Vector2(.022,.023),Vector2(.012,.012)],8)
				part("arm",shaft,0,Vector3.ZERO,Vector3.ONE)
			var start:float=.62 if k==2 else .100
			var blade:=curve_arm([Vector3(0,start,0),Vector3(.004,start+.056,0),Vector3(slope*.19,start+.09+(length-start)*.20,0),Vector3(slope*.63,start+(length-start)*.70,0),Vector3(slope,length,0)],
				[Vector2(x*.85,.010),Vector2(x*.84,.016),Vector2(x,.018),Vector2(x*.69,.015),Vector2(.001,.001)],4)
			part("arm",blade,2,Vector3.ZERO,Vector3.ONE)
			var dark_center:=curve_arm([Vector3(0,start+.071,-.011),Vector3(slope*.19,start+.09+(length-start)*.20,-.017),Vector3(slope*.51,start+(length-start)*.58,-.012)],
				[Vector2(.010,.003),Vector2(.012,.003),Vector2(.001,.001)],4)
			part("arm",dark_center,1,Vector3.ZERO,Vector3.ONE)
			if k!=2:
				for side in [-1,1]:
					var d:=float(side)
					thorn("arm",Vector3(0,.092,0),Vector3(d*.116,.070+d*.022,.002),.020,2,.81)
					part("arm",globe,1,Vector3(d*.091,.074+d*.02,0),Vector3(.034,.036,.027))
		3:
			var shaft:=curve_arm([Vector3(0,-.34,0),Vector3(0,-.28,0),Vector3(0,.55,0),Vector3(0,.60,0)],[Vector2(.020,.021),Vector2(.027,.025),Vector2(.034,.033),Vector2(.038,.037)],9)
			part("arm",shaft,0,Vector3.ZERO,Vector3.ONE)
			part("arm",box,1,Vector3(-.018,.53,0),Vector3(.43,.235,.194),Vector3(0,-.092,.17))
			for j in [-1,1]:
				part("arm",box,2,Vector3(j*.193,.53+j*.028,0),Vector3(.068,.250,.211),Vector3(0,-.092,.17))
				part("arm",torus,1,Vector3(0,.415+j*.014,0),Vector3(.034,.007,.034))
			part("arm",globe,2,Vector3(-.016,.53,-.115),Vector3(.11,.11,.027))
		4:
			for j in [-1,1]:
				var side:=float(j)
				var limb:=curve_arm([Vector3(0,0,0),Vector3(0,side*.18,-.038),Vector3(0,side*.30,-.138),Vector3(0,side*.40,-.22),Vector3(0,side*.48,-.205),Vector3(0,side*.529,-.158)],[Vector2(.021,.027),Vector2(.017,.024),Vector2(.014,.019),Vector2(.013,.015),Vector2(.010,.013),Vector2(.006,.009)],8)
				part("arm",limb,0,Vector3.ZERO,Vector3.ONE)
				for i in range(3):
					var y:=side*(.316+.026*i)
					part("arm",torus,2,Vector3(0,y,-.148-.026*i),Vector3(.017,.004,.021),Vector3(-side*.65,0,0))
			var string:=curve_arm([Vector3(0,-.527,-.158),Vector3(0,0,-.182),Vector3(0,.527,-.158)], [Vector2.ONE*.0044,Vector2.ONE*.0044,Vector2.ONE*.0044],7)
			part("arm",string,2,Vector3.ZERO,Vector3.ONE)
		5,6:
			var staff:=curve_arm([Vector3(0,-.37,.011),Vector3(-.017,-.25,0),Vector3(.018,.13,.005),Vector3(-.018,.39,.010),Vector3(.03,.52,-.003)],
				[Vector2(.009,.010),Vector2(.025,.021),Vector2(.027,.023),Vector2(.036,.033),Vector2(.021,.021)],10)
			part("arm",staff,0,Vector3.ZERO,Vector3.ONE)
			for i in range(5):
				var t:=TAU*i/5
				var p:=Vector3(.019+cos(t)*.072,.45,sin(t)*.053)
				thorn("arm",Vector3(-.014,.36,.0),p,.015,2,.56)
				thorn("arm",p,p+Vector3(-cos(t)*.053,.114,-sin(t)*.029),.013,1,.59)
			thorn("arm",Vector3(.018,.423,-.009),Vector3(.036,.580,-.012),.049,4,.78)

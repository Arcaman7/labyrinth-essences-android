extends RefCounted
## High-detail hero gear, local to the same right-hand grip and at original reach.
const Detail=preload("res://lamplighter_steel.gd")
const BowLacing=preload("res://bow_lacing.gd")
const NAMES=["RiverSaber","StitchKnife","ShoulderedPike","RivetedMaul","HornLongbow","ChainedCenser","LeatherSling"]
static var refs:Dictionary={}
static var builds:Dictionary={}

static func material_set() -> void:
	if not refs.is_empty():return
	for p in [["steel","c7d0cf",.47,.66,.33],["blackened","697d79",.61,.64,.31],["brass","a68859",.58,.65,.38],["old_bronze","785f47",.70,.57,.40]]:
		var m:=Detail.metal(Color(p[1]),p[2],p[3],p[4])
		m.roughness_texture=preload("res://assets/stone/metal-rough.png")
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.vertex_color_use_as_albedo=false
		refs[p[0]]=m
	for p in [["wrap","574438",.88],["wood","6d5743",.82],["sinew","ad997a",.78],["oil","312822",.87],["horn","604236",.73]]:
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color(p[1])
		m.roughness=p[2]
		m.albedo_texture=preload("res://assets/figures/leather-albedo.png")
		m.normal_texture=preload("res://assets/figures/leather-normal.png")
		m.normal_enabled=true
		m.normal_scale=.28
		m.roughness_texture=preload("res://assets/figures/leather-rough.png")
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.uv1_scale=Vector3(1.7,2.1,1.0)
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		refs[p[0]]=m
	var ember:=StandardMaterial3D.new()
	ember.albedo_color=Color("64504e")
	ember.roughness=.83
	ember.emission_enabled=true
	ember.emission=Color("b9673d")
	ember.emission_energy_multiplier=.45
	refs["coal"]=ember

static func stroke(buf:Dictionary, mat:String, pts:Array[Vector3], radii:Array[Vector2], n:int, faceted:bool=false) -> void:
	var st:SurfaceTool
	if not buf.has(mat):
		st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);buf[mat]=st
	else:
		st=buf[mat]
	var v:Array[Vector3]=[]
	var uv:Array[Vector2]=[]
	for i in range(pts.size()):
		var t:Vector3=(pts[mini(i+1,pts.size()-1)]-pts[maxi(i-1,0)]).normalized()
		var frame:Vector3=Vector3.FORWARD if absf(t.z)<.88 else Vector3.RIGHT
		var b:Vector3=t.cross(frame).normalized()
		var a:Vector3=b.cross(t).normalized()
		for j in range(n+1):
			var q:float=TAU*float(j)/float(n)
			v.append(pts[i]+a*cos(q)*radii[i].x+b*sin(q)*radii[i].y)
			uv.append(Vector2(float(j)/float(n),float(i)/float(pts.size()-1)))
	st.set_smooth_group(-1 if faceted else 0)
	for i in range(pts.size()-1):
		for j in range(n):
			var k:=i*(n+1)+j
			for ii in [k,k+1,k+n+1,k+1,k+n+2,k+n+1]:
				st.set_uv(uv[ii]);st.add_vertex(v[ii])
	st.set_smooth_group(-1)
	for end in [0,pts.size()-1]:
		var k:int=end*(n+1)
		for j in range(n):
			var t:Array=[v[k+j],pts[end],v[k+j+1]] if end==0 else [v[k+j],v[k+j+1],pts[end]]
			for i in range(3):
				st.set_uv(Vector2(.5,.5) if i==1 else uv[k+j]);st.add_vertex(t[i])

static func loft(buf:Dictionary, mat:String, vals:Array, n:int=12, center:Vector2=Vector2.ZERO, faceted:bool=false) -> void:
	var path:Array[Vector3]=[]
	var radii:Array[Vector2]=[]
	for a in vals:
		path.append(Vector3(center.x+(a[3] if a.size()>3 else 0.0),a[0],center.y))
		radii.append(Vector2(a[1],a[2]))
	stroke(buf,mat,path,radii,n,faceted)

static func wire(buf:Dictionary, mat:String, path:Array[Vector3], r:float, n:int=7) -> void:
	var radii:Array[Vector2]=[]
	for _p in path:radii.append(Vector2(r,r))
	stroke(buf,mat,path,radii,n)

static func ring(buf:Dictionary, mat:String, y:float, rad:float, width:float, z:float=0.0, x:float=0.0, upright:bool=false) -> void:
	var path:Array[Vector3]=[]
	for i in range(16):
		var th:float=TAU*float(i)/15.0
		path.append(Vector3(x+cos(th)*rad,y+(sin(th)*rad if upright else 0.0),z+(0.0 if upright else sin(th)*rad)))
	wire(buf,mat,path,width,6)

static func forge(id:int) -> void:
	if builds.has(id):return
	var b:Dictionary={}
	# Oval leather wraps and restrained exposed rivet heads.
	loft(b,"wrap",[[-.101,.027,.029],[-.086,.03,.032],[.038,.033,.031],[.066,.028,.027]])
	for i in range(7):
		ring(b,"oil",-.094+.023*i,.029+.0005*i,.0026)
	match id:
		0:
			# Fuller, filed bevel and long curved cutting edge use the same validated blade geometry.
			Detail.build()
			builds[id]={}
			return
		1:
			loft(b,"steel",[[.061,.026,.014],[.115,.037,.014,.006],[.17,.041,.013,.012],
				[.247,.037,.011,.021],[.325,.028,.008,.040],[.39,.017,.005,.056],[.433,.0007,.001,.067]],8,Vector2.ZERO,true)
			stroke(b,"brass",[Vector3(-.085,.06,0),Vector3(-.048,.073,0),Vector3(.028,.072,0),Vector3(.07,.091,0)],[
				Vector2(.012,.012),Vector2(.016,.017),Vector2(.017,.015),Vector2(.010,.012)],10)
			for s in [-1,1]:
				wire(b,"blackened",[Vector3(.005,.105,.011*s),Vector3(.019,.163,.012*s),Vector3(.043,.289,.007*s)],.0037,5)
			loft(b,"brass",[[-.125,.017,.013],[-.112,.028,.024],[-.102,.021,.020]],10)
		2:
			loft(b,"wood",[[-.31,.015,.017],[-.26,.023,.020],[.49,.024,.021],[.63,.028,.021]],12)
			loft(b,"blackened",[[.51,.025,.023],[.56,.032,.026],[.641,.028,.024],[.667,.037,.021]],10)
			loft(b,"steel",[[.648,.031,.018],[.68,.041,.019],[.724,.063,.017],[.802,.052,.014],[.888,.032,.01],[.989,.0008,.001]],8,Vector2.ZERO,true)
			for yy in [-.29,.21,.53,.598,.64]:
				ring(b,"brass",yy,.023,.0039)
			loft(b,"blackened",[[-.335,.008,.008],[-.323,.02,.018],[-.29,.019,.018]],9)
		3:
			loft(b,"wood",[[-.16,.025,.018],[-.122,.027,.022],[.47,.036,.027],[.565,.041,.03]],12)
			var head:Array[Vector3]=[Vector3(-.18,.556,0),Vector3(-.157,.556,0),Vector3(-.124,.556,0),Vector3(-.072,.556,0),
					Vector3(.084,.556,0),Vector3(.13,.556,0),Vector3(.184,.556,0)]
			stroke(b,"blackened",head,[Vector2(.094,.10),Vector2(.108,.113),Vector2(.097,.107),Vector2(.084,.095),Vector2(.084,.093),Vector2(.108,.112),Vector2(.091,.09)],8,true)
			for s in [-1.,1.]:
				var x:float=.155*s
				stroke(b,"steel",[Vector3(x-.019,.556,0),Vector3(x,.556,0),Vector3(x+.019,.556,0)],[Vector2(.104,.11),Vector2(.114,.12),Vector2(.10,.104)],8,true)
				ring(b,"brass",.554,.045,.009,-.092,.078*s,true)
			loft(b,"brass",[[.448,.044,.034],[.467,.040,.032],[.49,.044,.033]],11)
		4:
			var path:Array[Vector3]=[]
			var rv:Array[Vector2]=[]
			for j in range(-14,15):
				var t:float=float(j)/14.0
				var k:=absf(t)
				path.append(Vector3(0,t*.484,-.257*k*k+.026*pow(k,9)))
				rv.append(Vector2(.031-.021*pow(k,1.8),.032-.025*k))
			stroke(b,"wood",path,rv,11)
			var overlay:Array[Vector3]=[]
			for p in path:overlay.append(p+Vector3(.001,0,-.017))
			wire(b,"horn",overlay,.013,8)
			for s in [-1.,1.]:
				wire(b,"brass",[Vector3(0,.399*s,-.171),Vector3(0,.450*s,-.21),Vector3(0,.485*s,-.239)],.009,8)
				for k in range(3):
					var y:float=(.068+.015*k)*s
					ring(b,"sinew",y,.029,.0038,-.012)
		5:
			# Coal sits within a perforated forged cage, hung off a braided handle.
			wire(b,"old_bronze",[Vector3(0,.035,0),Vector3(0,.175,-.017),Vector3(0,.261,-.05)],.018,9)
			for k in range(5):ring(b,"brass",.116+k*.029,.021,.0035,-.009-k*.006)
			loft(b,"coal",[[.302,.023,.025],[.321,.052,.057],[.371,.053,.058],[.403,.03,.029]],13,Vector2(0,-.044))
			loft(b,"old_bronze",[[.257,.018,.018],[.271,.044,.039],[.286,.059,.056],[.305,.050,.049]],14,Vector2(0,-.044))
			loft(b,"brass",[[.416,.067,.067],[.435,.058,.056],[.451,.031,.036],[.482,.014,.015]],14,Vector2(0,-.044))
			for j in range(7):
				var a:float=TAU*float(j)/7.0
				wire(b,"old_bronze",[Vector3(cos(a)*.043,.292,sin(a)*.043-.044),Vector3(cos(a+.21)*.068,.339,sin(a+.21)*.068-.044),Vector3(cos(a-.09)*.065,.391,sin(a-.09)*.065-.044),Vector3(cos(a)*.055,.419,sin(a)*.055-.044)],.0058,7)
			ring(b,"brass",.299,.054,.0055,-.044)
			ring(b,"brass",.408,.065,.0055,-.044)
			ring(b,"old_bronze",.492,.019,.004,-.043,0,true)
		6:
			# Clearly distinguish sling's separated leather cradle and braided cords from the censer.
			wire(b,"wrap",[Vector3(-.019,.051,-.002),Vector3(-.08,.146,-.023),Vector3(-.09,.254,-.051),Vector3(-.053,.323,-.086),Vector3(-.031,.382,-.092)],.0064)
			wire(b,"sinew",[Vector3(.020,.056,-.004),Vector3(.082,.154,-.016),Vector3(.091,.25,-.052),Vector3(.05,.313,-.087),Vector3(.030,.383,-.093)],.0064)
			var pouch:Array[Vector3]=[Vector3(-.04,.343,-.091),Vector3(-.033,.356,-.087),Vector3(-.018,.375,-.088),
				Vector3(.019,.375,-.087),Vector3(.032,.356,-.086),Vector3(.043,.341,-.09)]
			stroke(b,"oil",pouch,[Vector2(.006,.008),Vector2(.018,.014),Vector2(.041,.023),Vector2(.042,.023),Vector2(.018,.014),Vector2(.005,.008)],12)
			loft(b,"blackened",[[.366,.013,.018],[.377,.028,.030],[.403,.029,.031],[.42,.015,.017]],10,Vector2(0,-.09),true)
			for i in range(5):
				ring(b,"wrap",.07+i*.010,.008,.0028,-.008,.026+i*.003)
	var mesh:=ArrayMesh.new()
	for mat in b:
		var st:SurfaceTool=b[mat]
		st.generate_normals()
		st.generate_tangents()
		st.set_material(refs[mat])
		st.commit(mesh)
	builds[id]=mesh

static func fit(k:int, slot:Node3D, lab:Node3D) -> void:
	assert(k>=0 and k<NAMES.size())
	material_set()
	forge(k)
	slot.name=NAMES[k]
	if k==0:
		Detail.fit(slot,lab)
	else:
		var n:=MeshInstance3D.new()
		n.mesh=builds[k]
		n.name="Forged_"+NAMES[k]
		slot.add_child(n)
		if k==4:
			var laces:=BowLacing.new()
			laces.name="LivingString"
			slot.add_child(laces)
			laces.install(refs["sinew"])

static func bell_lantern(slot:Node3D, lab:Node3D) -> void:
	material_set()
	var crown:=CylinderMesh.new()
	crown.height=1.0;crown.top_radius=.35;crown.bottom_radius=.50;crown.radial_segments=12
	var bulb:=SphereMesh.new()
	bulb.radial_segments=12;bulb.rings=7
	var link:=TorusMesh.new()
	link.inner_radius=.021;link.outer_radius=.030;link.rings=12;link.ring_segments=7
	lab.add_mesh(slot,link,refs["old_bronze"],Vector3(0,-.013,0),Vector3.ONE,Vector3(PI/2.,0,0))
	lab.add_mesh(slot,crown,refs["blackened"],Vector3(0,-.061,0),Vector3(.099,.024,.099))
	lab.add_mesh(slot,crown,refs["brass"],Vector3(0,-.162,0),Vector3(.117,.022,.117))
	lab.add_mesh(slot,crown,refs["old_bronze"],Vector3(0,-.173,0),Vector3(.112,.014,.112))
	lab.add_mesh(slot,bulb,refs["coal"],Vector3(0,-.113,0),Vector3(.061,.098,.061))
	var cage:Dictionary={}
	for i in range(6):
		var th:float=TAU*float(i)/6.0
		wire(cage,"old_bronze",[Vector3(cos(th)*.037,-.067,sin(th)*.037),Vector3(cos(th+.14)*.052,-.108,sin(th+.14)*.052),Vector3(cos(th)*.055,-.155,sin(th)*.055)],.0046)
	var st:SurfaceTool=cage["old_bronze"]
	st.generate_normals()
	st.generate_tangents()
	lab.add_mesh(slot,st.commit(),refs["old_bronze"],Vector3.ZERO)

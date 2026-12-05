extends Node3D
const FoeMotion=preload("res://foe_motion.gd")
## Standalone local silhouettes and articulated poses; reads combat envelopes but never advances them.
const WOLF:=41
const HAWK:=45
const DRYAD:=46
const MIMIC:=48
const HOUND:=54
var turn_bank:=0.0
var linear_load:=Vector3.ZERO
var last_velocity:=Vector3.ZERO
var last_origin:=Vector3.ZERO
var last_facing:=0.0
var tracks_valid:=false
var kind:int
var choreo:RefCounted
var recovery:float=0.0
var stagger:float=0.0
var cast_hue:float=0.0
var carrying:=0.0
var heel_load:=0.0
var wing_drive:=2.88
var jaw_residue:=0.0
var bounce_store:=0.0
var spine_damping:=Vector2.ZERO
var hoof_dt:float=.0167
var track:Transform3D=Transform3D.IDENTITY
var lab:Node3D
var body:Node3D
var head:Node3D
var jaw:Node3D
var ears:Array[Node3D]=[]
var tails:Array[Node3D]=[]
var paws:Array[Dictionary]=[]
var wings:Array[Dictionary]=[]
var tendrils:Array[Dictionary]=[]
var eyes:Array[MeshInstance3D]=[]
var sphere:SphereMesh
var rod:CylinderMesh
var spike:CylinderMesh
var box:BoxMesh
var action:float=0
var active_wind:float=0
var moving:float=0
var fallen:float=0
var wing_clock:float=0
var tail_clock:float=0
var eye_tone:Color

static func supports(id:int) -> bool:
	return id in [WOLF,HAWK,DRYAD,MIMIC,HOUND]

func build(owner_lab:Node3D,id:int,palette:Color) -> void:
	lab=owner_lab
	kind=id
	choreo=FoeMotion.new();choreo.setup(id,false)
	sphere=SphereMesh.new();sphere.radial_segments=16;sphere.rings=9
	rod=CylinderMesh.new();rod.top_radius=.41;rod.bottom_radius=.50;rod.radial_segments=10;rod.rings=1
	spike=CylinderMesh.new();spike.top_radius=.012;spike.bottom_radius=.5;spike.radial_segments=7;spike.rings=1
	box=BoxMesh.new()
	body=joint(self,Vector3.ZERO)
	match kind:
		WOLF,HOUND:build_wolf(palette)
		HAWK:build_hawk()
		DRYAD:build_dryad()
		MIMIC:build_mimic()

func joint(parent:Node3D,where:Vector3) -> Node3D:
	var n:=Node3D.new()
	n.position=where
	parent.add_child(n)
	return n

func fit(parent:Node3D,model:Mesh,mat:Material,where:Vector3,size:Vector3,angle:Vector3=Vector3.ZERO) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=model;n.material_override=mat;n.position=where;n.scale=size;n.rotation=angle
	parent.add_child(n)
	return n

func color(c:Color,rough:float=.80,metal:float=.0,light:float=.0) -> StandardMaterial3D:
	var n:=StandardMaterial3D.new()
	n.albedo_color=c;n.roughness=rough;n.metallic=metal
	if light>0:
		n.emission_enabled=true;n.emission=c;n.emission_energy_multiplier=light
	return n

func hide_material(pattern:String,tint:Color,tiling:float=1.1,two_sided:bool=false) -> StandardMaterial3D:
	var m:StandardMaterial3D=preload("res://foe_visual.gd").organic(StandardMaterial3D.new(),pattern,tint,tiling)
	if two_sided:m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func tex(pattern:String,tint:Color,rough:float,metal:float=.0) -> StandardMaterial3D:
	var n:StandardMaterial3D = lab.material(pattern,tint,1.10,metal).duplicate()
	n.roughness=rough
	return n

# Smooth anatomical profiles. Rings are ordered from front to back with optional asymmetric ribs.
# Entries are (longitudinal z, center y, half-width, half-height).
func loft(profiles:Array[Vector4],n:int=16) -> ArrayMesh:
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for i in range(profiles.size()):
		var p:Vector4=profiles[i]
		for k in range(n+1):
			var a:=TAU*float(k%n)/float(n)
			vertices.push_back(Vector3(cos(a)*p.z,p.y+sin(a)*p.w,p.x))
			uv.push_back(Vector2(float(k)/float(n),float(i)/float(profiles.size()-1)))
	for i in range(profiles.size()-1):
		for k in range(n):
			var a:=i*(n+1)+k
			idx.append_array(PackedInt32Array([a,a+1,a+n+1,a+1,a+n+2,a+n+1]))
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(vertices.size()):
		surface.set_uv(uv[i]);surface.set_smooth_group(0);surface.add_vertex(vertices[i])
	for a in idx:surface.add_index(a)
	surface.generate_normals()
	return surface.commit()

func link(n:Node3D,a:Vector3,b:Vector3,width:float,depth:float=1.0) -> void:
	var axis_y:Vector3=(b-a).normalized()
	var back:=Vector3.FORWARD if absf(axis_y.dot(Vector3.FORWARD))<.96 else Vector3.RIGHT
	var axis_x:=axis_y.cross(back).normalized()
	var axis_z:=axis_x.cross(axis_y).normalized()
	n.transform=Transform3D(Basis(axis_x*width,axis_y*maxf(.001,a.distance_to(b)),axis_z*width*depth),(a+b)*.5)

func rigid_link(parent:Node3D,model:Mesh,mat:Material,a:Vector3,b:Vector3,width:float,depth:float=1.0) -> MeshInstance3D:
	var n:MeshInstance3D=fit(parent,model,mat,Vector3.ZERO,Vector3.ONE)
	link(n,a,b,width,depth)
	return n

func eye(parent:Node3D,p:Vector3,c:Color,size:float=.046) -> void:
	var noir:=color(Color("171917"),.58)
	fit(parent,sphere,noir,p,Vector3(size*1.54,size*.88,size*1.08))
	var iris:=fit(parent,sphere,color(c,.38,.04,.65),p+Vector3(0,0,-.013),Vector3(size,size*.47,size*.63))
	eyes.append(iris)

func build_wolf(palette:Color) -> void:
	var hound:=kind==HOUND
	var coat:=hide_material("pelt",Color("695052") if hound else palette.lerp(Color("75838c"),.57),2.01)
	var dark:=hide_material("flesh",Color("372a28") if hound else Color("37424b"),2.8)
	var guard:=hide_material("char" if hound else "bone",Color("a66d56") if hound else Color("9ba5a9"),3.12)
	var chest:=hide_material("pelt",Color("ac765b") if hound else Color("b0b6b3"),2.01)
	var teeth:=hide_material("bone",Color("d3c7ac"),3.22)
	eye_tone=Color("f7ad72") if hound else Color("c2d8d1")
	fit(body,loft([Vector4(-.69,.55,.009,.010),Vector4(-.50,.64,.18,.17),Vector4(-.33,.64,.28,.24),Vector4(-.12,.60,.24,.21),Vector4(.17,.57,.17,.17),Vector4(.39,.57,.22,.21),Vector4(.58,.58,.13,.14),Vector4(.66,.62,.006,.006)]),coat,Vector3.ZERO,Vector3.ONE)
	fit(body,loft([Vector4(-.65,.53,.012,.02),Vector4(-.45,.49,.141,.15),Vector4(-.24,.45,.133,.119),Vector4(-.09,.45,.009,.008)],12),chest,Vector3.ZERO,Vector3.ONE)
	head=joint(body,Vector3(.0,.68,-.54))
	fit(head,loft([Vector4(-.47,-.07,.041,.045),Vector4(-.40,-.02,.087,.07),Vector4(-.27,-.004,.143,.095),Vector4(-.15,.064,.175,.151),Vector4(.03,.07,.155,.137),Vector4(.15,.024,.021,.032)]),coat,Vector3.ZERO,Vector3.ONE)
	fit(head,sphere,dark,Vector3(0,-.03,-.451),Vector3(.106,.092,.09))
	jaw=joint(head,Vector3(0,-.072,-.075))
	fit(jaw,loft([Vector4(-.382,-.030,.015,.017),Vector4(-.28,-.027,.073,.035),Vector4(-.14,-.034,.095,.044),Vector4(.02,-.029,.075,.059),Vector4(.12,-.02,.008,.01)],12),dark,Vector3.ZERO,Vector3.ONE)
	for sign_ in [-1,1]:
		var sign_x:=float(sign_)
		var ear:=joint(head,Vector3(sign_x*.118,.151,-.025))
		ears.append(ear)
		rigid_link(ear,spike,coat,Vector3.ZERO,Vector3(sign_x*.056,.216 if not hound else .20,.074),.124,.71)
		rigid_link(ear,spike,dark,Vector3(sign_x*.01,.031,-.018),Vector3(sign_x*.058,.186,.060),.072,.45)
		eye(head,Vector3(sign_x*.145,.072,-.206),eye_tone)
		rigid_link(head,spike,teeth,Vector3(sign_x*.069,-.066,-.33),Vector3(sign_x*.073,-.112,-.335),.028,.77)
		for j in range(3):
			var t:=float(j)/2.0
			rigid_link(body,spike,guard,Vector3(sign_x*(.165+.029*t),.71-.085*t,-.41+.082*t),Vector3(sign_x*(.256+.035*t),.60-.079*t,-.12+.099*t),.13-.018*t,.63)
		# Swept, layered cheek guard on the wolf; exposed ossified ribs on the hound.
		for k in range(2 if hound else 3):
			var q:=float(k)
			rigid_link(head,spike,guard,Vector3(sign_x*(.119+.009*q),.033+.042*q,-.105),Vector3(sign_x*(.195+.014*q),.090+.055*q,.049+.022*q),.068-.011*q,.38)
		if hound:
			for k in range(4):
				var z:float=-.11+float(k)*.113
				rigid_link(body,rod,guard,Vector3(sign_x*.172,.694,z),Vector3(sign_x*.201,.507,z+.077),.031,.54)
	for z in [-.34,.40]:
		var hind:bool=z>0
		for i in [-1,1]:
			var sign_x:=float(i)
			var hip:=Vector3(sign_x*(.201 if hind else .222),.57 if hind else .62,z)
			var upper:=fit(self,rod,coat,hip,Vector3.ONE)
			var low:=fit(self,rod,dark if hound else coat,hip,Vector3.ONE)
			var sinew:=fit(self,sphere,guard,hip,Vector3.ONE)
			var paw:=joint(self,Vector3(hip.x,.06,z))
			fit(paw,sphere,dark,Vector3(0,.01,-.043),Vector3(.146,.121,.229))
			for j in range(3):
				var u:float=(float(j)-1)*.040
				rigid_link(paw,spike,teeth,Vector3(u,.04,-.127),Vector3(u,.009,-.170+.040*absf(u)),.020,.76)
			paws.append({"hip":hip,"upper":upper,"low":low,"sinew":sinew,"paw":paw,"hind":hind,"side":sign_x,"phase":(0.0 if (hind and i==-1) or (not hind and i==1) else .5)})
	var base:=joint(body,Vector3(0,.615,.54))
	var count:=4 if hound else 3
	for i in range(count):
		var length:float=.23-.022*float(i)
		var d:=.162-.030*float(i)
		rigid_link(base,rod if i<count-1 else spike,coat,Vector3.ZERO,Vector3(0,-.027,length),d,.88)
		tails.append(base)
		base=joint(base,Vector3(0,-.027,length))
	if hound:
		for i in range(5):
			var z:= -.37+float(i)*.138
			rigid_link(body,spike,guard,Vector3(0,.77,z),Vector3(0,.93-.016*i,z+.10),.103,.61)
			rigid_link(body,spike,chest,Vector3(0,.81,z+.022),Vector3(0,.87,z+.078),.050,.53)

# One curved feather silhouette is shared across the near and far articulated airfoils.
func feather_mesh() -> ArrayMesh:
	var sm:=SurfaceTool.new()
	sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3]=[Vector3(0,.012,0),Vector3(-.084,-.006,.17),Vector3(-.096,-.029,.35),Vector3(-.038,-.05,.60),Vector3(.042,-.067,.77),Vector3(.117,-.049,.52),Vector3(.100,-.021,.22),Vector3(.043,0,.03)]
	for i in range(1,pts.size()-1):
		for j in [0,i,i+1]:
			sm.add_vertex(pts[j])
	sm.generate_normals()
	return sm.commit()

func build_hawk() -> void:
	var mantle:=hide_material("feather",Color("85908c"),2.1,true)
	var shadow:=hide_material("char",Color("3e5057"),2.8)
	var pale:=hide_material("feather",Color("b8baa3"),1.8,true)
	var quill:=hide_material("feather",Color("657e88"),2.6,true)
	quill.cull_mode=BaseMaterial3D.CULL_DISABLED
	mantle.cull_mode=BaseMaterial3D.CULL_DISABLED
	eye_tone=Color("f3bb76")
	fit(body,loft([Vector4(-.45,.38,.01,.01),Vector4(-.27,.39,.137,.16),Vector4(-.08,.38,.211,.177),Vector4(.21,.40,.153,.143),Vector4(.44,.45,.072,.077),Vector4(.57,.45,.002,.003)]),mantle,Vector3.ZERO,Vector3.ONE)
	fit(body,loft([Vector4(-.40,.33,.011,.012),Vector4(-.27,.312,.13,.10),Vector4(.01,.324,.19,.12),Vector4(.25,.36,.01,.02)],12),pale,Vector3.ZERO,Vector3.ONE)
	head=joint(body,Vector3(0,.48,-.35))
	fit(head,loft([Vector4(-.29,.032,.006,.008),Vector4(-.19,.084,.085,.078),Vector4(-.05,.106,.133,.119),Vector4(.10,.047,.110,.096),Vector4(.17,.02,.004,.006)],12),mantle,Vector3.ZERO,Vector3.ONE)
	var horn:=hide_material("bone",Color("b59262"),2.4)
	rigid_link(head,spike,horn,Vector3(0,.054,-.157),Vector3(0,.025,-.323),.129,.74)
	rigid_link(head,spike,horn,Vector3(0,.037,-.261),Vector3(0,-.035,-.329),.077,.68)
	var feather:=feather_mesh()
	for i in [-1,1]:
		var k:=float(i)
		eye(head,Vector3(k*.107,.117,-.152),eye_tone,.043)
		var shoulder:=joint(body,Vector3(k*.153,.422,-.10))
		var wrist:=joint(shoulder,Vector3(k*.52,-.004,.121))
		var wingtip:=joint(wrist,Vector3(k*.42,-.017,.11))
		for p in range(7):
			var q:=float(p)/6.0
			fit(shoulder,feather,mantle,Vector3(k*(.07+q*.48),-.009,q*.08),Vector3(.97,.42,.67-.12*q),Vector3(0,k*(.36+q*.28),k*.08))
		for p in range(7):
			var q:=float(p)/6.0
			fit(wrist if p<4 else wingtip,feather,quill if p%2==0 else mantle,Vector3(k*(q*.63 if p<4 else (q-.58)*.54),-.026,q*.074),Vector3(1.02,.54,.91-.12*q),Vector3(.04,k*(.73+.73*q),0))
		wings.append({"side":k,"shoulder":shoulder,"wrist":wrist,"tip":wingtip})
		for j in range(4):
			var q:=float(j)
			fit(wrist,feather,pale,Vector3(k*(.082+q*.087),.008,.014+q*.022),Vector3(.68,.75,.47-.027*q),Vector3(.015,k*(.61+q*.16),-.04*k))
		var claw:=joint(body,Vector3(k*.092,.255,.045))
		ears.append(claw)
		rigid_link(claw,rod,shadow,Vector3.ZERO,Vector3(k*.017,-.12,.09),.068)
		for j in [-1,0,1]:
			var kx:=float(j)*.032
			rigid_link(claw,spike,horn,Vector3(kx,-.12,.08),Vector3(kx*1.5,-.135,-.026),.019)
	var tail:=joint(body,Vector3(0,.40,.39));tails.append(tail)
	for i in range(-2,3):
		var q:=float(i)
		fit(tail,feather,mantle,Vector3(q*.035,0,.02),Vector3(.70,.40,.68-absf(q)*.065),Vector3(0,q*.18,0))

func build_dryad() -> void:
	var bark:=hide_material("bark",Color("7c6c51"),2.3)
	var bole:=hide_material("bark",Color("8b7d5c"),2.0)
	var leaf:=hide_material("feather",Color("809463"),2.4)
	var moss:=hide_material("bark",Color("acb281"),1.65)
	eye_tone=Color("dfd5a0")
	fit(body,loft([Vector4(-.50,.70,.005,.006),Vector4(-.37,.68,.138,.25),Vector4(-.15,.66,.23,.39),Vector4(.10,.60,.27,.39),Vector4(.34,.52,.15,.25),Vector4(.45,.44,.006,.007)]),bark,Vector3.ZERO,Vector3.ONE)
	head=joint(body,Vector3(.007,.93,-.365))
	fit(head,loft([Vector4(-.20,-.041,.014,.017),Vector4(-.14,-.01,.111,.16),Vector4(0,.039,.159,.197),Vector4(.16,.027,.10,.146),Vector4(.22,.015,.006,.007)],12),bole,Vector3.ZERO,Vector3.ONE)
	for i in [-1,1]:
		var sign_x:=float(i)
		eye(head,Vector3(sign_x*.083,.037,-.135),eye_tone,.052)
		for j in range(3):
			var q:=float(j)
			var n:=joint(head,Vector3(sign_x*(.11-.012*q),.129+.03*q,.026+q*.079))
			ears.append(n)
			rigid_link(n,rod,bark,Vector3.ZERO,Vector3(sign_x*(.12+.043*q),.24-.03*q,.06+.057*q),.077-.010*q,.77)
			rigid_link(n,spike,leaf,Vector3(sign_x*.136,.13,.06),Vector3(sign_x*(.34+.035*q),.239,.18+.06*q),.089,.36)
			rigid_link(n,spike,moss,Vector3(sign_x*.106,.145,.041),Vector3(sign_x*(.22+.031*q),.366,.14+.042*q),.093,.47)
		for j in range(3):
			var q:=float(j)
			rigid_link(body,rod,moss,Vector3(sign_x*(.19+.016*q),.79-.089*q,-.23+.082*q),Vector3(sign_x*(.23+.014*q),.53-.058*q,-.099+.083*q),.037,.51)
	for i in range(6):
		var a:=TAU*float(i)/6.0
		var o:=Vector3(cos(a)*.19,.34,sin(a)*.22)
		var upper:=fit(self,rod,bark,o,Vector3.ONE)
		var tip:=fit(self,spike,bole,o,Vector3.ONE)
		var needle:=fit(self,spike,leaf,o,Vector3.ONE)
		tendrils.append({"phase":float(i%2)*.5,"dir":Vector3(cos(a),0,sin(a)),"hip":o,"upper":upper,"tip":tip,"needle":needle})

func build_mimic() -> void:
	var wood:=hide_material("bark",Color("866751"),2.18)
	var iron:=tex("metal",Color("8b8b76"),.57,.41)
	var tooth:=hide_material("bone",Color("c3baa3"),3.1)
	var slate:=hide_material("char",Color("68656d"),1.9)
	var gap:=color(Color("261e2b"),.98)
	eye_tone=Color("e9be8d")
	# Low travel stance. The real hinged lid and latch are distinct from the carved dryad.
	fit(body,box,wood,Vector3(0,.39,.02),Vector3(.63,.333,.77))
	fit(body,box,slate,Vector3(0,.267,.02),Vector3(.66,.121,.81))
	fit(body,box,gap,Vector3(0,.556,-.01),Vector3(.612,.039,.734))
	head=joint(body,Vector3(0,.551,.38))
	fit(head,loft([Vector4(-.77,.029,.278,.047),Vector4(-.68,.072,.325,.133),Vector4(-.43,.091,.337,.157),Vector4(-.09,.064,.320,.133),Vector4(.025,.027,.286,.041)],16),wood,Vector3.ZERO,Vector3.ONE)
	for i in [-1,1]:
		var sd:=float(i)
		fit(head,box,iron,Vector3(sd*.21,.184,-.38),Vector3(.043,.047,.75))
		fit(body,box,iron,Vector3(sd*.257,.396,-.37),Vector3(.056,.335,.043))
		fit(body,box,iron,Vector3(sd*.305,.392,.009),Vector3(.036,.105,.69))
		eye(head,Vector3(sd*.152,.017,-.764),eye_tone,.054)
		for j in range(4):
			var q:=float(j)
			fit(body,sphere,iron,Vector3(sd*.26,.299+.057*q,-.398),Vector3.ONE*.031)
			fit(head,sphere,iron,Vector3(sd*.212,.205-.004*q,-.63+.17*q),Vector3.ONE*.028)
	for i in range(7):
		var q:=float(i-3)
		rigid_link(head,spike,tooth,Vector3(q*.073,.013,-.774),Vector3(q*.075,-.059-(i%3)*.008,-.79),.044,.74)
		rigid_link(body,spike,tooth,Vector3(q*.073,.535,-.377),Vector3(q*.072,.602-(i%2)*.010,-.389),.040,.66)
	fit(head,box,iron,Vector3(0,.072,-.783),Vector3(.091,.118,.049))
	fit(head,sphere,gap,Vector3(0,.064,-.808),Vector3(.038,.020,.013))
	for i in range(-1,2):
		for j in [-1,1]:
			var o:=Vector3(float(j)*.25,.36,float(i)*.235)
			var n:=fit(self,rod,slate,o,Vector3.ONE)
			var l:=fit(self,rod,iron,o,Vector3.ONE)
			var tip:=fit(self,spike,tooth,o,Vector3.ONE)
			tendrils.append({"phase":0.0 if (i+j)%2==0 else .5,"dir":Vector3(float(j),0,float(i)*.48),"hip":o,"upper":n,"tip":l,"needle":tip})

func motion(gait:float,walking:float,hit:float,wind:float,cast:float,dead:float,now:float,delta:float,events:Dictionary={}) -> void:
	var dt:=clampf(delta,0,.08)
	var actor:=get_parent() as Node3D
	track=actor.global_transform
	hoof_dt=dt
	var yaw:=actor.rotation.y
	var traveled:=track.origin-last_origin
	var carry_goal:float=events.get("foe_carry",0.0)
	var cut:=2.36 if carry_goal>.10 or carrying>.10 else 1.4
	if not tracks_valid or traveled.length_squared()>cut*cut:
		last_origin=track.origin;last_facing=yaw;last_velocity=Vector3.ZERO
		turn_bank=0.0;linear_load=Vector3.ZERO
		carrying=0.0;heel_load=0.0;spine_damping=Vector2.ZERO
		traveled=Vector3.ZERO;tracks_valid=true
	var local_step:=Basis(Vector3.UP,-yaw)*traveled/maxf(dt,.001)
	var limited:=local_step.limit_length(9.0)
	var measured_yaw:=angle_difference(last_facing,yaw)/maxf(dt,.001)
	var brake:=(limited-last_velocity).limit_length(2.0)
	turn_bank=lerpf(turn_bank,clampf(measured_yaw,-6.8,6.8),1.0-exp(-dt*8.6))
	linear_load=linear_load.lerp(brake,1.0-exp(-dt*10.0))
	last_origin=track.origin;last_facing=yaw;last_velocity=limited
	choreo.update_beast(track.origin,track.basis.y.length(),walking,dt,cut)
	choreo.sample(events,dt,now,walking)
	moving=choreo.gait_weight
	active_wind=choreo.phase_prep if not events.is_empty() else wind
	action=choreo.phase_release if not events.is_empty() else hit
	recovery=choreo.phase_follow
	stagger=choreo.hesitate
	carrying=lerpf(carrying,carry_goal,1.0-exp(-dt*(18.0 if carry_goal>carrying else 8.5)))
	heel_load=lerpf(heel_load,maxf(.53*choreo.read_load,carrying*.77),1.0-exp(-dt*12.7))
	var x_goal:=-.105*heel_load+.063*recovery
	var y_goal:=.067*action-.08*recovery
	spine_damping=spine_damping.lerp(Vector2(x_goal,y_goal),1.0-exp(-dt*10.1))
	# Keep exact contact; these localized after-effects only drive jaw/lid recoil.
	var after:float=0.0 if choreo.attack_age<0.0 or choreo.attack_age>.24 else choreo.attack_age/.24
	jaw_residue=sin(after*TAU)*(1.0-after)*after*.38
	bounce_store=lerpf(bounce_store,clampf(moving+carry_goal*.33,0,1),1.0-exp(-dt*6.9))
	cast_hue=choreo.phase_prep if choreo.current in [FoeMotion.GATHER,FoeMotion.PULL] else cast
	fallen=lerpf(fallen,clampf(dead,0,1),1.0-exp(-dt*9.0))
	var frequency:=2.67+1.34*bounce_store-.77*active_wind+.58*recovery
	wing_drive=lerpf(wing_drive,frequency,1.0-exp(-dt*8.6))
	wing_clock=fposmod(wing_clock+dt*wing_drive,2.0)
	tail_clock=fposmod(tail_clock+dt*(4.1+moving*1.9),TAU)
	var idle:=sin(now*2.15+.63*float(kind))+.16*sin(now*3.61+.6*float(kind))
	var phase:float=choreo.pace+clampf(walking-moving,0,1)*.025*sin(gait)
	moving*=1.0-choreo.finish.falling*.92
	match kind:
		WOLF,HOUND:walk_wolf(phase,idle,now)
		HAWK:flap_hawk(now,phase,idle)
		DRYAD,MIMIC:walk_root(phase,idle,cast_hue,now)
	# Body deforms before the fall so the limbs do not remain in a live alert
	# silhouette. Hound knees fold and bird beats go through a tucked glide.
	var weight:float=choreo.finish.collapse
	var startle:float=choreo.finish.startle
	var clear:float=(1.0-active_wind)*(1.0-action)
	var tuck:float=choreo.finish.death_tuck
	head.rotation.x+=.28*weight-.18*startle*clear
	head.rotation.z+=.24*weight
	if kind==HAWK:
		for wing in wings:
			var side:float=wing.side
			wing.shoulder.rotation.z=lerpf(wing.shoulder.rotation.z,side*.84,weight)
			wing.wrist.rotation.z=lerpf(wing.wrist.rotation.z,-side*.69,weight)
			wing.tip.rotation.z=lerpf(wing.tip.rotation.z,side*.28,weight)
	if kind in [WOLF,HOUND]:
		jaw.rotation.x+=.17*startle*clear+.23*tuck-.16*weight
		for i in range(tails.size()):
			var l:float=float(i+1)/float(tails.size())
			tails[i].rotation.y*=1.0-weight*.77
			tails[i].rotation.x+=l*.40*weight
	elif kind==MIMIC:
		head.rotation.x+=.38*tuck-.25*weight
	rotation.z=fallen*(1.39 if kind!=MIMIC else .91)
	rotation.x=-fallen*.12
	position.y=-fallen*(.10 if kind!=HAWK else .36)
	var key:float=.36+.70*active_wind+.39*action
	for n in eyes:
		var mat:StandardMaterial3D=n.material_override
		mat.emission_energy_multiplier=key*(1.0-fallen*.79)

func support_pose() -> void:
	# Solve the body weight before the legs/tendrils so the joints stay attached.
	var weight:float=choreo.finish.collapse
	var startle:float=choreo.finish.startle
	var entry:float=choreo.finish.activation
	var clear:float=(1.0-active_wind)*(1.0-action)
	var tuck:float=choreo.finish.death_tuck
	var compress:float=(.14 if kind in [WOLF,HOUND] else .10)*tuck+.15*weight
	body.position.y-=compress+entry*.07*clear+choreo.finish.brace*.047*clear
	body.rotation.x+=.10*tuck+.30*weight
	body.rotation.z+=.13*startle*clear-.19*weight
	if kind==HAWK:body.position.y-=.14*weight

# Stance starts at the toe-forward contact and moves backwards with the body's travel.
# Only the swing phase lifts a foot. Closed-form leg solve keeps both grounded and airborne poses planted.
func step_track(t:float,reach:float,height:float,duty:float=.60) -> Vector2:
	var s:=fposmod(t,1.0)
	if s<duty:return Vector2(lerpf(-reach,reach,s/duty),.0)
	var u:float=(s-duty)/(1.0-duty)
	var z:float=lerpf(reach,-reach,u*u*(3.0-2.0*u))
	return Vector2(z,height*pow(maxf(0,sin(u*PI)),1.28))

func walk_wolf(phase:float,idle:float,now:float) -> void:
	var hound:=kind==HOUND
	var lean:=active_wind*(.07 if hound else .29)-action*(.25 if hound else .37)+recovery*.11+clampf(-linear_load.z*.047,-.075,.075)+spine_damping.x*(.72 if hound else 1.07)
	var bank:=turn_bank*.022*(.42+.58*moving)*(1.0-.65*action)
	var sway:=sin(phase*TAU)*.041*moving+bank*.31
	var bulk:float=.063*stagger if hound else .049*stagger
	body.position=Vector3(sway+bulk,.029*absf(sin(phase*TAU))*moving+.012*idle-.132*active_wind+(.117 if hound else .121)*action-.050*recovery+spine_damping.y*.30,active_wind*(.11 if hound else .172)-action*(.19 if hound else .245)+bulk-.079*carrying)
	body.rotation=Vector3(lean, .048*sin(phase*TAU)*moving+.18*stagger+bank*.78,.064*sin(phase*TAU)*moving-.12*stagger-bank*.96)
	support_pose()
	head.rotation=Vector3(-(.36 if hound else .21)*active_wind+.35*action-.11*recovery+.048*idle,-sway*1.94+.28*stagger-bank*.63,.04*idle+.17*stagger+bank*.27)
	head.position.z=-.54+.074*active_wind-.091*action-.062*carrying
	jaw.rotation.x=.055+(.52 if hound else .21)*active_wind+.59*action-.44*recovery+.044*idle+jaw_residue*(1.16 if hound else .67)
	for i in range(ears.size()):
		ears[i].rotation.x=-.26*active_wind+.24*action+.077*sin(now*5.7+i*1.8)
	for i in range(tails.size()):
		tails[i].rotation=Vector3(.12+.26*active_wind-.24*action-.08*sin(now*4.3-i*.54),
			sin(tail_clock-i*.68)*(.15+.18*moving)+active_wind*.09-bank*(1.1+.36*i),.11*sin(now*4.4-i*.38))
	for i in range(paws.size()):
		var l:Dictionary=paws[i]
		var hip:Vector3=l.hip
		var origin:Vector3=body.transform*hip
		var hind:bool=l.hind
		var cycle_at:=phase+float(l.phase)+(.082 if hound and hind else 0.0)
		# Compress shoulders first in the landing of the heavier hound;
		# a wolf releases the leading front toes sooner on a turn.
		var load_stride:=clampf(1.0-.17*heel_load+(0.10 if hind else -.06)*carrying,.76,1.12)
		var duty_cycle:=.65 if hound else .57
		var cycle:Vector2=step_track(cycle_at,(.221 if hind else .254)*moving*load_stride,(.132 if hound else .174)*maxf(moving,float(choreo.creature_steps.landing_weight)),duty_cycle)
		var foot:=Vector3(hip.x+float(l.side)*(.021+.084*active_wind),.065+cycle.y+(.088 if hind else .041)*action*(1.0-recovery),hip.z+cycle.x+.074*active_wind-(.185 if not hind else .069)*action)
		foot=choreo.plant(i,foot,cycle_at,duty_cycle,track,hoof_dt,maxf(active_wind,action))
		var toward:Vector3=foot-origin
		var a_len:=.312 if hind else .343
		var b_len:=.302 if hind else .298
		var total:=clampf(toward.length(),.082,a_len+b_len-.009)
		var axis:Vector3=toward.normalized()
		foot=origin+axis*total
		var bend:=Vector3(0,0,-1 if hind else 1)
		bend=(bend-axis*bend.dot(axis)).normalized()
		var adjacent:float=(a_len*a_len+total*total-b_len*b_len)/(2*total)
		var knee:=origin+axis*adjacent+bend*sqrt(maxf(.0,a_len*a_len-adjacent*adjacent))
		link(l.upper,origin,knee,.167 if hind else .148,.98)
		link(l.low,knee,foot,.095 if hind else .091,.94)
		var muscle:MeshInstance3D=l.sinew
		muscle.position=origin.lerp(knee,.29)
		muscle.scale=Vector3(.168,.245,.173) if hind else Vector3(.123,.214,.143)
		var foot_node:Node3D=l.paw
		foot_node.position=foot
		foot_node.rotation.x=-1.38*cycle.y+.18*action
		foot_node.rotation.y=-float(l.side)*.045+bank*.47

func flap_hawk(now:float,phase:float,idle:float) -> void:
	var clock:=wing_clock
	# Wing effort at downstroke is shorter than the glide between beats; full tuck is held
	# until the dive contact. Opposite wings lag briefly when the talons miss or are hit.
	var power:=fposmod(clock,1.0)
	var recover:=FoeMotion.soft(power/.36) if power<.36 else 1.0-FoeMotion.soft((power-.36)/.64)
	var wave:=lerpf(sin(clock*TAU),2.*recover-1.0,.48)
	var bank:=turn_bank*.039*(1.0-action*.65)
	var rise:=sin(clock*TAU-.86)*(.97-.52*active_wind-.28*action)
	var dive:=action
	var curl:=active_wind
	var recovery_spread:=recovery+maxf(.0,jaw_residue)
	body.position=Vector3((.025+.075*moving)*sin(phase*TAU)+.10*stagger,.37+.079*rise+.22*curl-.30*dive+.10*recovery_spread,.17*curl-.34*dive+.11*recovery)
	body.rotation=Vector3(-.10+.53*curl-.76*dive+.26*recovery_spread+.052*wave,.071*idle,.098*sin(clock*PI)*moving+.33*stagger+bank)
	support_pose()
	head.rotation=Vector3(-.17*curl+.32*dive+.061*idle,.13*sin(clock*PI+.17)*(1.0-curl)-bank*.55,.026*wave-bank*.79)
	for t in wings:
		var k:float=t.side
		var sh:Node3D=t.shoulder
		var wr:Node3D=t.wrist
		var tip:Node3D=t.tip
		sh.rotation=Vector3(.078*rise+.22*dive,k*(.045+.48*dive-.25*curl),k*((.19+.45*(1.0-dive))*wave+.48*curl-.35*dive+.38*recovery_spread)+.23*stagger+bank*.79)
		wr.rotation=Vector3(.085*rise,k*(.21+.53*dive),k*(sin(clock*TAU-.67)*(.21-.12*dive)-.25*curl)-bank*.43)
		tip.rotation=Vector3(.07*rise,k*(.07+.23*dive),k*(sin(clock*TAU-1.10)*.22+.18*dive)+bank*.28)
	for foot in ears:
		foot.rotation.x=.21+.63*curl-1.06*dive
	if not tails.is_empty():
		tails[0].rotation=Vector3(.15*rise+.39*dive,.094*idle,.13*rise)

func walk_root(phase:float,idle:float,cast:float,now:float) -> void:
	var mimic:=kind==MIMIC
	var bank:=turn_bank*.024*(1.0-action*.62)
	body.position=Vector3(.029*sin(phase*TAU)*moving+.048*stagger,.014*idle+.025*absf(sin(phase*TAU))*moving-(.110 if mimic else -.093)*active_wind+.080*action-.04*recovery+spine_damping.y*.39,.080*active_wind-(.198 if mimic else .11)*action)
	body.rotation=Vector3(.24*active_wind-.24*action+.13*recovery,.088*sin(phase*TAU)*moving+.11*cast,.061*sin(phase*TAU)*moving+.19*stagger-bank*.77)
	support_pose()
	if mimic:
		# Opens before the lunge, snaps at simulation contact, and the lid rattles once.
		head.rotation=Vector3(.049*idle+1.24*active_wind+.15*action+.31*recovery+jaw_residue*.83,0,.04*idle+.19*stagger)
	else:
		head.rotation=Vector3(.084*idle-.19*active_wind+.15*action,.098*sin(now*1.73)+.20*cast, .092*idle+bank*.33)
		for i in range(ears.size()):
			var branch:=ears[i]
			branch.rotation=Vector3(.066*sin(now*4.13+i*.7)-.16*active_wind+.23*action,.074*sin(now*3.1+i*.36),.12*sin(now*2.21+i*.49)+.13*cast)
	for i in range(tendrils.size()):
		var l:Dictionary=tendrils[i]
		var dir:Vector3=l.dir
		var origin:Vector3=body.transform*l.hip
		var cycle_at:=phase+float(l.phase)+(.060*float(i/2) if not mimic else 0.0)
		var cycle:=step_track(cycle_at,(.133 if mimic else .167)*moving,(.106 if mimic else .139)*maxf(moving,float(choreo.creature_steps.landing_weight)),.67)
		var foot:Vector3=l.hip
		foot.y=.036+cycle.y+(.055 if mimic else .103)*cast*float(i%2)
		foot+=dir*(.191+.126*active_wind)+Vector3(0,0,cycle.x-.105*action)
		foot=choreo.plant(i,foot,cycle_at,.67,track,hoof_dt,maxf(active_wind,action))
		var joint_:Vector3=origin.lerp(foot,.54)+dir*(.080+.045*active_wind)+Vector3(bank*.19,0,-linear_load.z*.01)
		joint_.y+=.069+.048*active_wind
		link(l.upper,origin,joint_,.094 if mimic else .122,.84)
		link(l.tip,joint_,foot,.099 if mimic else .111,.76)
		link(l.needle,foot+Vector3(0,.031,0),foot+dir*(.161 if mimic else .216)+Vector3(0,-.013,-.054*action),.079 if mimic else .119,.48)

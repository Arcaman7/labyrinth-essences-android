extends RefCounted
static var blade_mesh: ArrayMesh
static var cross_mesh: ArrayMesh
static var grip_mesh: CylinderMesh
static var knob_mesh: SphereMesh
static var strap_mesh: TorusMesh
static var steel:StandardMaterial3D
static var bronze:StandardMaterial3D
static var strap:StandardMaterial3D

static func build():
	if blade_mesh!=null:return
	var profile:Array[Vector4]=[Vector4(.084,.025,.014,.0),Vector4(.129,.038,.012,.0),Vector4(.223,.037,.011,.003),Vector4(.399,.034,.010,.011),Vector4(.558,.026,.008,.021),Vector4(.637,.016,.005,.028),Vector4(.716,.0012,.0012,.032)]
	blade_mesh=section_shape(profile)
	var cross:Array[Vector4]=[Vector4(-.153,.016,.012,.003),Vector4(-.116,.022,.021,.001),Vector4(-.027,.023,.025,.0),Vector4(.028,.022,.025,.0),Vector4(.111,.022,.020,.002),Vector4(.154,.015,.013,.012)]
	cross_mesh=section_shape(cross)
	grip_mesh=CylinderMesh.new()
	grip_mesh.height=.167
	grip_mesh.top_radius=.033
	grip_mesh.bottom_radius=.025
	grip_mesh.radial_segments=12
	knob_mesh=SphereMesh.new()
	knob_mesh.radial_segments=16
	knob_mesh.rings=8
	strap_mesh=TorusMesh.new()
	strap_mesh.inner_radius=.025
	strap_mesh.outer_radius=.031
	strap_mesh.ring_segments=12
	strap_mesh.rings=14
	steel=metal(Color("c8d3d5"),.42,.62,.44)
	bronze=metal(Color("988466"),.57,.64,.34)
	strap=StandardMaterial3D.new()
	strap.albedo_color=Color("504032");strap.roughness=.91
	strap.normal_enabled=true
	strap.normal_texture=load("res://assets/figures/leather-normal.png")
	strap.normal_scale=.25

static func metal(tint:Color, rough:float, m:float, relief:float) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.albedo_texture=load("res://assets/stone/metal-albedo.png")
	mat.roughness=rough
	mat.metallic=m
	mat.vertex_color_use_as_albedo=true
	mat.normal_enabled=true
	mat.normal_texture=load("res://assets/stone/metal-normal.png")
	mat.normal_scale=relief
	mat.uv1_scale=Vector3(2.0,3.8,1.0)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

static func section_shape(profiles:Array[Vector4]) -> ArrayMesh:
	var side:Array[Vector2]=[
		Vector2(-1,0),Vector2(-.76,.74),Vector2(-.40,1.0),Vector2(-.16,.65),Vector2(.16,.65),
		Vector2(.40,1.),Vector2(.76,.74),Vector2(1,0),Vector2(.76,-.74),Vector2(.40,-1.0),
		Vector2(.16,-.65),Vector2(-.16,-.65),Vector2(-.4,-1.0),Vector2(-.76,-.74)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n:=side.size()
	for i in range(profiles.size()-1):
		for j in range(n):
			var k: int=(j+1)%n
			for ii in [[i,j],[i+1,j],[i+1,k],[i,j],[i+1,k],[i,k]]:
				var q:Vector4=profiles[ii[0]]
				var u:Vector2=side[ii[1]]
				st.set_uv(Vector2(u.x*.5+.5,q.x*1.93))
				var value:=.65+.35*absf(u.x)
				st.set_color(Color(value,value*1.015,value*1.02))
				st.add_vertex(Vector3(u.x*q.y+q.w,q.x,u.y*q.z))
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func fit(existing:Node3D,lab:Node3D) -> void:
	build()
	lab.add_mesh(existing,blade_mesh,steel,Vector3.ZERO)
	lab.add_mesh(existing,cross_mesh,bronze,Vector3(0,.067,0),Vector3(.68,1.0,.95),Vector3(0,0,PI/2-.022))
	lab.add_mesh(existing,grip_mesh,strap,Vector3(0,-.021,0),Vector3(.92,1.0,.81))
	for i in range(7):
		lab.add_mesh(existing,strap_mesh,strap,Vector3(0,-.092+i*.019,0),Vector3(.93,.65,.79),Vector3(.11,0,0))
	lab.add_mesh(existing,knob_mesh,bronze,Vector3(0,-.117,0),Vector3(.077,.059,.063))

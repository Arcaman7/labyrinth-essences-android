extends RefCounted
const SurfaceDetail=preload("res://hero_textiles.gd")
static var cache: ArrayMesh
static var silk: StandardMaterial3D
static var selvedge: StandardMaterial3D

static func sample(q:float, r:float) -> Vector3:
	var wing:float=(r-.5)*2.0
	# Stiffened at the collar; deeper paired pleats develop toward the hem.
	var fold:float=cos((wing+.036*sin(q*4.0))*10.0+q*2.9)
	var edge:=absf(wing)
	var drape:=sin(q*PI)
	var ridge:=.77*fold+.21*cos(wing*19.0-q*2.2)
	var x:float=wing*(.17+.13*sin(q*2.15)-.010*pow(q,3))
	var y:float=1.425-q*.773-.052*edge+ridge*pow(q,4.0)*.047-.007*pow(edge,4.)*drape
	var z:float=.15+.114*sin(q*2.67)+.052*ridge*drape+.032*(1.0-wing*wing)+.010*pow(edge,6.)*drape
	return Vector3(x,y,z)

static func lay(m:ArrayMesh, trim:bool):
	var mat:StandardMaterial3D=selvedge if trim else silk
	var grid:=SurfaceTool.new()
	grid.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	grid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points:Array[Vector3]=[]
	var insets:Array[Vector2]=[]
	for i in range(25):
		for j in range(25):
			var q:float=float(i)/24.0
			var r:float=float(j)/24.0
			points.append(sample(q,r))
			insets.append(Vector2(r,q))
	for i in range(24):
		for j in range(24):
			var edge:bool=j==0 or j==23 or i==0 or i==23
			if edge!=trim:continue
			var k:=i*25+j
			for ii in [k,k+25,k+1,k+1,k+25,k+26]:
				var uv:Vector2=insets[ii]
				var q:=uv.y
				var a:=maxf(0.0,1.0-q*2.7)
				var b:=maxf(0.0,1.0-absf(q-.49)*2.2)
				var c:=maxf(0.0,(q-.43)*2.0)
				var sum:float=a+b+c
				grid.set_bones(PackedInt32Array([23,24,25,0]))
				grid.set_weights(PackedFloat32Array([a/sum,b/sum,c/sum,0]))
				var valley:=.5+.5*cos((uv.x-.5)*18.0+q*4.0)
				var warp:=.72+.19*valley+.075*sin(q*PI)
				var accumulated:=1.0-.12*pow(q,3.0)-.055*(1.-valley)
				var v:=warp*accumulated
				grid.set_color(Color(v,.96*v,v))
				grid.set_uv(uv)
				grid.add_vertex(points[ii])
	grid.index()
	grid.generate_normals()
	grid.generate_tangents()
	grid.set_material(mat)
	grid.commit(m)

static func build_cloud_silk() -> void:
	if cache!=null:return
	silk=StandardMaterial3D.new()
	silk.albedo_color=Color("679093")
	silk.normal_texture=SurfaceDetail.LinenNormal
	silk.albedo_texture=SurfaceDetail.CanvasAlbedo
	silk.normal_enabled=true
	silk.normal_scale=.40
	silk.roughness_texture=SurfaceDetail.LinenRough
	silk.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	silk.roughness=.89
	silk.metallic=.095
	silk.metallic_specular=.36
	silk.vertex_color_use_as_albedo=true
	silk.uv1_scale=Vector3(3.2,4.8,1.0)
	silk.cull_mode=BaseMaterial3D.CULL_DISABLED
	selvedge=silk.duplicate()
	selvedge.albedo_color=Color("96bab3")
	selvedge.normal_scale=.27
	selvedge.roughness=.65
	selvedge.metallic=.18
	cache=ArrayMesh.new()
	lay(cache,false)
	lay(cache,true)

static func mount(rig:Skeleton3D, source:MeshInstance3D) -> MeshInstance3D:
	build_cloud_silk()
	var cape:=MeshInstance3D.new()
	cape.name="GlassCloak"
	cape.mesh=cache
	cape.skin=source.skin
	cape.skeleton=NodePath("..")
	cape.transform=source.transform
	cape.visible=false
	rig.add_child(cape)
	return cape

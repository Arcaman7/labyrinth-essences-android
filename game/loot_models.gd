extends RefCounted
## Display models for the ten real campaign pickups, keeping inventory identity.
const Gear=preload("res://hero_equipment.gd")
const Cloak=preload("res://hero_cloak.gd")
const IDS=[1,2,3,4,5,6,17,18,36,37]

static func glint(mat:StandardMaterial3D,accent:Color,power:float) -> StandardMaterial3D:
	var display:=mat.duplicate() as StandardMaterial3D
	display.emission_enabled=true
	display.emission=accent
	display.emission_energy_multiplier=power
	return display

static func dish(lab:Node3D,p:Node3D,m:Mesh,c:Material,where:Vector3,sizing:Vector3,angle:=Vector3.ZERO) -> MeshInstance3D:
	return lab.add_mesh(p,m,c,where,sizing,angle)

static func facets() -> SphereMesh:
	var gem:=SphereMesh.new()
	gem.radial_segments=5;gem.rings=2
	return gem

static func mantle(p:Node3D) -> void:
	Cloak.build_cloud_silk()
	var unskinned:=ArrayMesh.new()
	for i in range(Cloak.cache.get_surface_count()):
		var ar:Array=Cloak.cache.surface_get_arrays(i)
		ar[Mesh.ARRAY_BONES]=null;ar[Mesh.ARRAY_WEIGHTS]=null
		unskinned.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		unskinned.surface_set_material(i,glint(Cloak.cache.surface_get_material(i),Color("609fa2"),.22))
	var folded:=MeshInstance3D.new();folded.mesh=unskinned;p.add_child(folded)
	var clasp:=SphereMesh.new();clasp.radial_segments=9;clasp.rings=3
	var bead:=MeshInstance3D.new();bead.mesh=clasp
	bead.scale=Vector3(.080,.064,.043);bead.position=Vector3(0,1.385,.201)
	bead.material_override=glint(Gear.refs["brass"],Color("f1c47b"),.32);p.add_child(bead)

static func plate(lab:Node3D,p:Node3D) -> void:
	var steel:=glint(lab.material("metal",Color("829496"),1.1,.64),Color("8ab2bc"),.22)
	var brass:=glint(Gear.refs["brass"],Color("e5bd7f"),.23)
	var leather:Material=Gear.refs["wrap"]
	var trim:=facets()
	var form:Dictionary={}
	Gear.loft(form,"body",[[-.265,.158,.078],[-.215,.214,.114],[-.09,.274,.148],[.058,.293,.156],[.164,.266,.131],[.233,.178,.098]],10)
	var body_tool:SurfaceTool=form.body
	body_tool.generate_normals();body_tool.generate_tangents()
	dish(lab,p,body_tool.commit(),steel,Vector3.ZERO,Vector3.ONE)
	dish(lab,p,lab.solid,leather,Vector3(0,-.153,.125),Vector3(.432,.060,.028))
	for side in [-1.,1.]:
		for i in range(3):
			dish(lab,p,trim,steel,Vector3(side*(.272+.022*i),.145-.073*i,.005),Vector3(.268-.021*i,.155,.245),Vector3(0,0,-side*.49))
		for y in [-.12,.12]:dish(lab,p,trim,brass,Vector3(side*.161,y,.138),Vector3(.032,.032,.036))
	dish(lab,p,trim,brass,Vector3(0,.026,.153),Vector3(.145,.195,.053))
	dish(lab,p,trim,steel,Vector3(0,.028,.175),Vector3(.058,.093,.051))

static func bell_tongue(lab:Node3D,p:Node3D) -> void:
	var bronze:=glint(Gear.refs["old_bronze"],Color("b67a61"),.32)
	var bevel:=glint(Gear.refs["brass"],Color("e8bf7b"),.27)
	var h:Dictionary={}
	Gear.loft(h,"tongue",[[-.286,.035,.035],[-.252,.102,.107],[-.175,.139,.129],[-.097,.098,.099],[-.047,.048,.051],[.207,.035,.039],[.268,.065,.060]],10)
	Gear.ring(h,"rune",.274,.073,.018,0.,0.,true)
	for y in [-.092,-.041,.118,.185]:
		Gear.ring(h,"rune",y,.052 if y>.0 else .070,.009)
	for key:String in h:
		var b:SurfaceTool=h[key];b.generate_normals();b.generate_tangents()
		dish(lab,p,b.commit(),bevel if key=="rune" else bronze,Vector3.ZERO,Vector3.ONE)
	var stone:=facets()
	var ember:StandardMaterial3D=lab.color_mat(Color("885584"),.38,.22,Color("d4a0ed"),.46)
	dish(lab,p,stone,ember,Vector3(0,-.16,.11),Vector3(.10,.125,.095))
	p.rotation.z=.32

static func vein(lab:Node3D,p:Node3D) -> void:
	var deep:=glint(lab.material("metal",Color("416e72"),1.16,.37),Color("4cbfc0"),.1)
	var sea:StandardMaterial3D=lab.color_mat(Color("449eac"),.32,.19,Color("6fe0e0"),.31)
	var line:StandardMaterial3D=lab.color_mat(Color("abd8c2"),.35,.17,Color("75dacb"),.55)
	var stone:=facets()
	dish(lab,p,stone,deep,Vector3(0,-.16,0),Vector3(.41,.44,.28),Vector3(.17,-.6,.2))
	for c:Array in [[.012,.077,.019,.24,.68,.22,.28],[-.148,-.057,.032,.144,.49,.136,-.62],[.127,-.017,.063,.151,.44,.125,-.31]]:
		dish(lab,p,stone,sea,Vector3(c[0],c[1],c[2]),Vector3(c[3],c[4],c[5]),Vector3(.06,.17,c[6]))
	var glow:Dictionary={}
	for i in range(3):
		var x:float=float(i-1)*.119
		Gear.wire(glow,"veins",[Vector3(x-.04,-.24,.088),Vector3(x-.026,-.13,.14),Vector3(x+.034,-.066,.146),Vector3(x+.014,.013,.09)],.009,5)
	var st:SurfaceTool=glow.veins;st.generate_normals();st.generate_tangents()
	dish(lab,p,st.commit(),line,Vector3.ZERO,Vector3.ONE)

static func build(lab:Node3D,root:Node3D,id:int) -> void:
	Gear.material_set()
	var body:=Node3D.new();root.add_child(body)
	if id<=6:
		var main:=Node3D.new();body.add_child(main)
		Gear.fit(id,main,lab)
		match id:
			1:
				var paired:=Node3D.new();body.add_child(paired);Gear.fit(id,paired,lab)
				main.position.x=-.113;main.rotation.z=.29
				paired.position.x=.115;paired.rotation.z=-.29;paired.rotation.y=PI
				body.scale=Vector3.ONE*1.16
			2:body.rotation.z=-.70;body.scale=Vector3.ONE*.74
			3:body.rotation.z=.34
			4:body.rotation.y=PI*.5;body.rotation.z=-.18
			5:body.rotation.z=-.22;body.scale=Vector3.ONE*1.18
			6:body.rotation.z=-.40;body.scale=Vector3.ONE*1.28
		# Display accents only. Textures, roughness and normal maps remain on the
		# original gear surfaces; the held equipment shares no modified materials.
		var by_mat:Dictionary={}
		for n:MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			if n.mesh==null:continue
			for i in range(n.mesh.get_surface_count()):
				var base:Material=n.get_active_material(i)
				if base is StandardMaterial3D:
					if not by_mat.has(base):
						by_mat[base]=glint(base,base.albedo_color.lightened(.38),.22 if not base.emission_enabled else .42)
					n.set_surface_override_material(i,by_mat[base])
	else:
		match id:
			17:mantle(body);body.rotation.x=-.12
			18:plate(lab,body)
			36:bell_tongue(lab,body)
			37:vein(lab,body)
	# Center each item from actual bounds before hovering. Even a long spear
	# keeps its tip off the floor when its pickup model rocks in place.
	var bounds:=AABB()
	var have:=false
	for mesh:MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null:continue
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b:AABB=root.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		bounds=bounds.merge(b) if have else b
		have=true
	body.position-=bounds.get_center()
	root.set_meta("loot_item",id)
	root.set_meta("loot_bounds",bounds.size)

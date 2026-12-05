extends Node3D
## Read-only copy of the native ground pickup state. No drops, collisions,
## collection, timers or save mutations originate in the Godot renderer.
const U:=.021
const SHADES:=[Color("f3bb6a"),Color("7be5df"),Color("c4a4ff")]
const FONT=preload("res://assets/NotoSans-Regular.ttf")
const LIMIT:=10
const Models=preload("res://loot_models.gd")
var slots:Array[Dictionary]=[]
var ring_mesh:TorusMesh
var cores:Array[StandardMaterial3D]=[]
var outline:StandardMaterial3D
var label:Label3D
var label_id:int=-1

func make_material(color:Color,bright:bool) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=.45
	m.metallic=.55 if not bright else .0
	m.emission_enabled=true
	m.emission=color
	m.emission_energy_multiplier=.26 if not bright else .8
	if bright:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func mesh_at(on:Node3D,mesh:Mesh,mat:Material,where:Vector3,sizing:Vector3) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position=where
	n.scale=sizing
	on.add_child(n)
	return n

func _ready() -> void:
	ring_mesh=TorusMesh.new()
	ring_mesh.inner_radius=.29
	ring_mesh.outer_radius=.337
	ring_mesh.rings=32
	ring_mesh.ring_segments=6
	outline=make_material(Color("111820"),true)
	for color:Color in SHADES:
		cores.append(make_material(color,true))
	label=Label3D.new()
	label.font=FONT
	label.font_size=40
	label.outline_size=14
	label.outline_modulate=Color("111820")
	label.pixel_size=.0057
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.shaded=false
	label.hide()
	add_child(label)

func make_marker(kind:int,key:int) -> Dictionary:
	var node:=Node3D.new();add_child(node)
	mesh_at(node,ring_mesh,outline,Vector3(0,.026,0),Vector3(1.13,1.15,1.13))
	var rim:=mesh_at(node,ring_mesh,cores[kind],Vector3(0,.044,0),Vector3.ONE)
	var token:=Node3D.new();node.add_child(token)
	Models.build(get_parent(),token,key)
	var measured:Vector3=token.get_meta("loot_bounds")
	node.hide()
	# Store pickup identity rather than replacing/rebuilding on every frame.
	return {"node":node,"rim":rim,"token":token,"kind":kind,"key":key,"id":-1,"height":maxf(.58,measured.y*.5+.29)}

func warm_next() -> bool:
	for key:int in Models.IDS:
		if slots.any(func(slot):return slot.key==key):continue
		var kind:=key>>4
		slots.append(make_marker(kind,key))
		return true
	return false

func present(f:Dictionary) -> void:
	var visible_rows:Array=f.get("ground_items",[]) if int(f.state)==1 else []
	var player:=Vector2(float(f.hero[0]),float(f.hero[1]))
	var nearest:=170.*170.
	var name_row:Array=[]
	var name_height:=1.17
	for slot in slots:slot.id=-1
	var clock:float=f.time
	for row:Array in visible_rows:
		var kind:int=row[1]
		if kind<0 or kind>=cores.size():continue
		var key:int=row[0]
		var m:Dictionary={}
		for slot in slots:
			if slot.id<0 and slot.key==key:
				m=slot;break
		if m.is_empty():
			if slots.size()>=LIMIT:continue
			m=make_marker(kind,key);slots.append(m)
		var node:Node3D=m.node
		m.id=int(row[0])
		node.position=Vector3(float(row[2])*U,0,float(row[3])*U)
		node.show()
		var phase:=clock*2.7+float(m.id)*.51
		var token:Node3D=m.token
		token.position.y=float(m.height)+.061*sin(phase)
		token.rotation.y=.22*sin(clock*1.93+float(m.id)*.44)
		var d:=player.distance_squared_to(Vector2(row[2],row[3]))
		if d<nearest:
			nearest=d;name_row=row
			var bounds:Vector3=token.get_meta("loot_bounds")
			name_height=maxf(1.09,float(m.height)+bounds.y*.5+.28)
	for slot in slots:
		if slot.id<0:slot.node.hide()
	if name_row.is_empty():
		label_id=-1
		label.hide()
	else:
		var key:int=name_row[0]
		if label_id!=key:
			label.text=String(name_row[4])
			label.modulate=SHADES[int(name_row[1])].lightened(.38)
			label_id=key
		label.position=Vector3(float(name_row[2])*U,name_height,float(name_row[3])*U)
		label.show()

extends RefCounted
const Bank=preload("res://scenery_instance_bank_026.gd")
## A small, place-authored ambient cue above one sealed edge. The floor,
## collision, paths and reveal state are still owned by Dungeon/World.
const LIQUID_FAMILIES=[0,1,2]
const FAMILIES:Array[int]=[0,0,1,3,4,3,6,3,2,3,2,8,7,0,2,0,1,1,6,4,3,3,6,8,6,5,7,0,1,8,6,5]
const TINTS:Array[String]=[
	"163638","1e3534","293c2d","38332c","2e372c","333635","252f34","32302d",
	"153437","3b3328","1a3839","242d42","4b493c","1e3434","18363b","203a37",
	"253f36","343b2d","282f38","283026","322f37","392f29","30283c","243646",
	"252d3b","372923","2b3c46","203737","274235","3c3540","302842","412b25"]
const MAX_INSTANCES:int=5
var tile:=QuadMesh.new()
var pigment:=ShaderMaterial.new()

func _init()->void:
	tile.size=Vector2(1.0,1.0)
	pigment.shader=preload("res://local_ambience_026.gdshader")

static func family(style:int)->int:
	return FAMILIES[clampi(style,0,FAMILIES.size()-1)]

static func is_liquid(style:int)->bool:
	return family(style) in LIQUID_FAMILIES

static func under_tint(style:int)->Color:
	return Color(TINTS[clampi(style,0,TINTS.size()-1)])

func dress(room:Node3D,points:PackedVector2Array,closed:Array,style:int,room_id:int,hallway:bool)->void:
	var area:=Geometry2D.is_polygon_clockwise(points)
	if points.size()<3 or closed.size()!=points.size():return
	var rr:=RandomNumberGenerator.new()
	rr.seed=62023+room_id*911
	var kind:=family(style)
	var wet:=kind in LIQUID_FAMILIES
	var options:Array[Vector4]=[]
	for i in range(points.size()):
		if not bool(closed[i]):continue
		var a:=points[i]
		var b:=points[(i+1)%points.size()]
		var vec:=b-a
		if vec.length_squared()<.0075:continue
		var tangent:=vec.normalized()
		var outward:=Vector2(tangent.y,-tangent.x)*( -1.0 if area else 1.0 )
		var weight:float=vec.length()*maxf(.53,1.0-outward.y*.35)*(1.0+rr.randf_range(-.12,.12))
		options.append(Vector4(weight,float(i),outward.x,outward.y))
	if options.is_empty():return
	options.sort_custom(func(a:Vector4,b:Vector4)->bool:return a.x>b.x)
	var placements:Array[Transform3D]=[]
	var seeds:Array[Color]=[]
	# One small pocket in a corridor; two deliberately separate sources in halls.
	var niches:=mini(options.size(),1 if hallway else 2)
	for i in range(niches):
		var site:Vector4=options[i]
		var edge:int=int(site.y)
		var left:=points[edge]
		var right:=points[(edge+1)%points.size()]
		var out:=Vector2(site.z,site.w)
		var shore:=left.lerp(right,.39 if i==0 else .60)+out*minf(.63,left.distance_to(right)*.36+.33)
		if Geometry2D.is_point_in_polygon(shore,points):continue
		var yaw:float=atan2(out.x,out.y)
		var seed:=rr.randf_range(.04,.96)
		if wet:
			var scale:=.76 if hallway else 1.12
			var mark:=(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI*.5)).scaled_local(Vector3(scale,scale,1.0))
			placements.append(Transform3D(mark,Vector3(shore.x,-.566,shore.y)))
			seeds.append(Color(0.0,seed,float(kind)/8.,rr.randf_range(.68,.87)))
			# Water and drip share a phase. A shore ripple starts as the visible
			# downward droplet completes. No drip needed in open sea rooms.
			if kind!=2 and (i==0 or room_id%3==0):
				var drip_basis:=Basis(Vector3.UP,.16+yaw*.18).scaled_local(Vector3(.11,.76,1))
				placements.append(Transform3D(drip_basis,Vector3(shore.x,-.17,shore.y)))
				seeds.append(Color(.25,seed,float(kind)/8.,rr.randf_range(.70,.84)))
		else:
			var height:float=rr.randf_range(.16,.42)
			var tile_basis:=Basis(Vector3.UP,yaw*0.32+.32).scaled_local(Vector3(.73,.55,1.0))
			placements.append(Transform3D(tile_basis,Vector3(shore.x,height,shore.y)))
			seeds.append(Color(.50,seed,float(kind)/8.,rr.randf_range(.55,.78)))
	if placements.is_empty():return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=tile
	mm.instance_count=placements.size()
	var fx:=MultiMeshInstance3D.new()
	fx.name="ShoreMotion"
	fx.multimesh=mm
	Bank.store(fx,placements,[],seeds)
	fx.material_override=pigment
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.set_meta("local_ambience_026",true)
	fx.set_meta("ambient_family",kind)
	room.add_child(fx)

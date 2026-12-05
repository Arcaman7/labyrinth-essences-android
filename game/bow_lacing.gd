extends Node3D
## Lightweight animated sinew. The game still releases its arrow at the native impact time.
const LOWER:=Vector3(0,-.485,-.235)
const UPPER:=Vector3(0,.485,-.235)
var fibers:Array[MeshInstance3D]=[]
var midpoint:=Vector3(0,0,-.245)
static var filament:CylinderMesh

func install(sinew:Material) -> void:
	if filament==null:
		filament=CylinderMesh.new()
		filament.height=1.0
		filament.top_radius=.0035;filament.bottom_radius=.0035
		filament.radial_segments=6;filament.rings=1
	for i in range(2):
		var fiber:=MeshInstance3D.new()
		fiber.mesh=filament
		fiber.material_override=sinew
		fiber.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fiber);fibers.append(fiber)
	pose(1000.,.20)

static func tension(age:float,impact:float) -> float:
	var until:=maxf(.045,impact)
	if age<0.0:return 0.0
	if age<until:
		var t:=clampf(age/(until*.88),0.0,1.0)
		return t*t*(3.-2.*t)
	var after:=age-until
	if after>.18:return 0.0
	return exp(-after*49.0)*cos(after*117.)

static func draw_point(age:float,impact:float) -> Vector3:
	var pull:=tension(age,impact)
	return Vector3(.012*pull,.011*pull,-.245-.235*pull)

func pose(age:float,impact:float,fingers:=Vector3.ZERO,grasp:=0.0) -> void:
	var draw:=draw_point(age,impact)
	if grasp>.002:
		# During the draw the string is pinned to the same physical hand that pulls it.
		# The hand releases before the spring tail; never rubber-band past the socket limits.
		var bounded:=Vector3(clampf(fingers.x,-.075,.075),clampf(fingers.y,-.072,.081),clampf(fingers.z,-.54,-.205))
		draw=draw.lerp(bounded,grasp)
	if draw.is_equal_approx(midpoint) and fibers[0].position!=Vector3.ZERO:return
	midpoint=draw
	string_half(fibers[0],LOWER,draw)
	string_half(fibers[1],draw,UPPER)

func string_half(m:MeshInstance3D,a:Vector3,b:Vector3) -> void:
	var d:=b-a
	var forward:=d.normalized()
	var x:Vector3=Vector3.RIGHT.slide(forward).normalized()
	var z:=x.cross(forward).normalized()
	m.transform=Transform3D(Basis(x,d,z),(a+b)*.5)

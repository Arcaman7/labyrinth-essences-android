extends RefCounted
## Low-cost layered presentation, independent of World collision and attack clocks.
## Dampers are a closed-form integral; no frame-sized simulation state or cloth mesh updates.
const Filter=preload("res://motion_joins.gd")
# [hip compliance, body inertia, upper garment stiffness, free fabric weight]
const PROFILES=[
	[.92,1.02,1.00,1.08],[.84,1.16,1.17,.92],[.88,1.10,1.11,.84],[1.16,.83,.94,1.04],
	[.81,1.24,1.22,1.16],[1.28,.76,.98,.79],[1.03,.86,1.07,.91],[1.14,.91,.89,1.11]
]
const STRIKE_MASS=[.92,.66,1.09,1.27,.63,1.12,.77]
const RECOVER=[.27,.19,.28,.36,.25,.33,.23]
var drive:=Vector2.ZERO
var drive_v:=Vector2.ZERO
var shoulder:=Vector2.ZERO
var shoulder_v:=Vector2.ZERO
var mantle:=Vector2.ZERO
var mantle_v:=Vector2.ZERO
var middle:=Vector2.ZERO
var middle_v:=Vector2.ZERO
var tail:=Vector2.ZERO
var tail_v:=Vector2.ZERO
var dash_trail:=-1
var dash_prev:float=10000.0
var dash_weight:=Vector3.ZERO
var mass:=1.0

static func soft(x:float) -> float:
	var p:=clampf(x,0.,1.)
	return p*p*(3.-2.*p)

static func strike(age:float,hit:float,k:int) -> Vector3:
	if age<0.0:return Vector3.ZERO
	var native:=maxf(.045,hit)
	var s:=age/native
	var arm:=clampi(k,0,6)
	var after:=maxf(0.,age-native)
	var mass_factor:float=STRIKE_MASS[arm]
	var follow_time:float=RECOVER[arm]
	# Backward compression ends before the blade line; the hip plants through
	# contact and the torso only settles after the tool has cleared that line.
	var coil:=soft(s/.39)*(1.-soft((s-.55)/.43))
	var brace:=soft((s-.59)/.35)*(1.-soft(after/(follow_time*.62)))
	var carry:=soft(after/.075)*(1.-soft((after-.095)/follow_time))
	return Vector3(coil,brace,carry)*mass_factor

static func dash_profile(age:float) -> Vector3:
	if age<0.0 or age>.46:return Vector3.ZERO
	var gathered:=soft(age/.025)*(1.0-soft((age-.045)/.056))
	var flight:=soft((age-.025)/.056)*(1.0-soft((age-.118)/.130))
	var returned:=soft((age-.11)/.099)*(1.0-soft((age-.236)/.162))
	return Vector3(gathered,flight,returned)

static func pedal_scale(age:float) -> float:
	if age<0.0 or age>.31:return 1.
	return 1.0-.91*(1.0-soft((age-.135)/.176))

func reset() -> void:
	drive=Vector2.ZERO;drive_v=Vector2.ZERO
	shoulder=Vector2.ZERO;shoulder_v=Vector2.ZERO
	mantle=Vector2.ZERO;mantle_v=Vector2.ZERO
	middle=Vector2.ZERO;middle_v=Vector2.ZERO
	tail=Vector2.ZERO;tail_v=Vector2.ZERO
	dash_trail=-1;dash_prev=1000.;dash_weight=Vector3.ZERO

func update(c:int,armor:int,local_v:Vector3,inertial:Vector3,kick:Vector3,phase:float,dash_age:float,
	yaw_speed:float,run_weight:float,dt:float) -> void:
	var p:Array=PROFILES[clampi(c,0,7)]
	mass=p[1]
	var compliance:float=p[0]
	var stiffness:float=p[2]
	var drape:float=p[3]
	dash_weight=dash_profile(dash_age)*compliance
	if dash_age>=0.0 and dash_age<=.10 and (dash_prev>.34 or dash_age<dash_prev-.018 or dash_trail<0):
		# Maintain the same push-off/landing limbs even when frame cadence jitters.
		dash_trail=0 if fposmod(phase,1.0)<.5 else 1
	elif dash_age>.43:dash_trail=-1
	dash_prev=dash_age
	var gait_vec:=Vector2(local_v.x,-local_v.z).limit_length(3.2)*.020*compliance
	var negative_accel:=Vector2(-inertial.x,inertial.z).limit_length(9.)*.0062
	var impulse:=gait_vec+negative_accel
	impulse*=1.0-clampf(dash_weight.y*.72,0.,.75)
	var slip:=Filter.damped(drive,drive_v,impulse,15.2/compliance,dt)
	drive=Vector2(slip.x,slip.y);drive_v=Vector2(slip.z,slip.w)
	var sw:=clampf(yaw_speed,-7.,7.)
	var counter:=Vector2(-drive.x*.62+sw*.0065,drive.y*.88)
	slip=Filter.damped(shoulder,shoulder_v,counter,11.9/mass,dt)
	shoulder=Vector2(slip.x,slip.y);shoulder_v=Vector2(slip.z,slip.w)
	# Collar, panel and free hem each have different inertia and settle in that
	# order. Layer goals instead of animating the same sinusoid on all joints.
	var aero:=Vector2(.115*run_weight+.21*dash_weight.y+.095*kick.y,
		-.081*run_weight*local_v.x+sw*.014+.033*kick.z)
	aero.x+=.027*run_weight*sin(TAU*phase-.2)
	var skin_weight:=drape*(1.14 if armor==1 else (.87 if armor==2 else 1.0))
	aero*=skin_weight
	slip=Filter.damped(mantle,mantle_v,aero,22.0*stiffness,dt)
	mantle=Vector2(slip.x,slip.y);mantle_v=Vector2(slip.z,slip.w)
	slip=Filter.damped(middle,middle_v,mantle*.89+aero*.16,15.6/skin_weight,dt)
	middle=Vector2(slip.x,slip.y);middle_v=Vector2(slip.z,slip.w)
	slip=Filter.damped(tail,tail_v,middle*1.16+aero*.12,11.9/skin_weight,dt)
	tail=Vector2(slip.x,slip.y);tail_v=Vector2(slip.z,slip.w)

func dash_foot(i:int,forward:Vector3) -> Vector4:
	if dash_trail<0:return Vector4.ZERO
	var v:=dash_weight
	var leading:=i!=dash_trail
	var length:float=(.028*v.x+.162*v.y+.087*v.z) if leading else (-.058*v.x-.136*v.y-.020*v.z)
	var height:float=(.058*v.y-.012*v.z) if leading else (-.019*v.x+.025*v.y+.017*v.z)
	var pitch:float=(-.21*v.y+.084*v.z) if leading else (.13*v.x+.20*v.y-.10*v.z)
	var drift:=forward*length
	return Vector4(drift.x,height,drift.z,pitch)

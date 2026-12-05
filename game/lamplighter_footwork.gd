## Presentation-only layer for the authored Lamplighter body. All contact times stay in World.
extends RefCounted

var anchor: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var anchored: Array[bool] = [false,false]
var prev_phase: Array[float] = [1.,1.]
var strength: Array[float] = [0.,0.]
var world_yaw:float=0.
var previous_vel:=Vector3.ZERO
var loaded:=Vector3.ZERO
var local_body:=Vector3.ZERO
var angular_velocity:float=0.0
var breathing:float=0.0
var last_root:=Vector3.ZERO
var valid:bool=false
var correction:float=0.0

func soft(t:float) -> float:
	var u:=clampf(t,0.0,1.0)
	return u*u*(3.0-2.0*u)

func update(root:Vector3,yaw:float,v:Vector3,dt:float,t:float) -> void:
	var step:=clampf(dt,.001,.079)
	if not valid or (root-last_root).length()>.77:
		valid=true
		anchored=[false,false]
		strength=[0.0,0.0]
		prev_phase=[1.0,1.0]
		world_yaw=yaw
		previous_vel=v
		loaded=Vector3.ZERO
		local_body=Vector3.ZERO
		angular_velocity=0.0
	var inertial:Vector3=(v-previous_vel).limit_length(.7)/step
	loaded=loaded.lerp(inertial.limit_length(12.0),1.0-exp(-step*5.0))
	angular_velocity=lerpf(angular_velocity,clampf(angle_difference(world_yaw,yaw)/step,-6.0,6.0),1.0-exp(-step*9.5))
	local_body=local_body.lerp(Basis(Vector3.UP,-yaw)*loaded,1.0-exp(-step*13.0))
	breathing=.73*sin(t*2.35)+.27*sin(t*4.38+.45)
	previous_vel=v
	world_yaw=yaw
	last_root=root
	correction=0.0

func foot(i:int,p:Vector3,phase:float,duty:float,root:Vector3,yaw:float,scale_m:float,gait_weight:float,combat:float,dt:float) -> Vector3:
	var basis:=Basis(Vector3.UP,yaw)
	var world_now:=root+basis*p*scale_m
	var stance:=phase<duty and gait_weight>.24 and combat<.72
	var contact:=soft(phase/.102)*soft((duty-phase)/.099)
	if stance:
		if not anchored[i] or phase<prev_phase[i]-.07:
			anchor[i]=world_now
			anchor[i].y=0
		anchored[i]=true
	else:
		anchored[i]=false
		var glide:=1.0-exp(-dt*30.0)
		strength[i]=lerpf(strength[i],0.0,glide)
		prev_phase[i]=phase
		return p
	var spread:=Vector3(anchor[i].x-world_now.x,0,anchor[i].z-world_now.z)
	var cap:float=.208*scale_m
	# Release gradually rather than overstretching a planted foot in a tight turn.
	if spread.length()>cap:
		var carry:=spread.limit_length(cap)
		anchor[i]=world_now+spread.lerp(carry,1.0-exp(-dt*21.0))
		spread=carry
	var accept:=1.0-soft((absf(angular_velocity)-2.4)/3.6)*.52
	var norm:float=contact*clampf(gait_weight*1.14,0,1)*(1.0-combat*.63)*accept
	strength[i]=lerpf(strength[i],norm,1.0-exp(-dt*30.0))
	prev_phase[i]=phase
	probe_step(spread.length()*strength[i])
	return p+basis.inverse()*spread/scale_m*strength[i]

func probe_step(n:float) -> void:
	correction=maxf(n,correction)

func sample(v:Array[Vector3],times:Array[float],phase:float) -> Vector3:
	for i in range(1,times.size()):
		if phase<=times[i]:
			return v[i-1].lerp(v[i],soft((phase-times[i-1])/maxf(.001,times[i]-times[i-1])))
	return v.back()

# Values are additive in the existing retargeted humanoid space: waist, right shoulder
# blade hand, and head. Their timing uses the original (possibly altered) attack impact.
func sword_detail(age:float,impact:float,weapon:int) -> Array[Vector3]:
	if age<0.0 or age>impact+.48:return [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	var phase:=minf(.999,age/impact*.43) if age<impact else .43+clampf((age-impact)/.43,0.0,1.0)*.57
	var times:Array[float]=[0.,.11,.29,.43,.58,.82,1.]
	var lo:=.68 if weapon==1 else 1.0
	var waist:=sample([Vector3.ZERO,Vector3(.06,-.12,-.06),Vector3(-.06,-.19,-.04),Vector3(.07,.17,.13),Vector3(.16,.27,.12),Vector3(.044,.075,.025),Vector3.ZERO],times,phase)
	var shoulder:=sample([Vector3.ZERO,Vector3(-.29,-.05,-.10),Vector3(-.47,-.25,-.19),Vector3(.08,.30,-.035),Vector3(.20,.34,.044),Vector3(.04,.11,.041),Vector3.ZERO],times,phase)
	var wrist:=sample([Vector3.ZERO,Vector3(-.13,-.24,-.11),Vector3(-.16,-.28,-.20),Vector3(.14,.37,.11),Vector3(.27,.40,.22),Vector3(.043,.10,.045),Vector3.ZERO],times,phase)
	var head:=sample([Vector3.ZERO,Vector3(.029,.05,.01),Vector3(.013,.10,-.04),Vector3(-.012,-.08,-.06),Vector3(-.024,-.15,-.02),Vector3(.024,-.05,-.01),Vector3.ZERO],times,phase)
	return [waist*lo,shoulder*lo,wrist*lo,head]


extends RefCounted
## Weapon-led animation. World still chooses the true attack heading and contact.
## These curves only decide how the rendered hand, elbow and edge arrive there.
const MOUNT:=Vector3(-.96,0,0)
const TIP=[Vector3(.032,.716,0),Vector3(.067,.433,0),Vector3(0,.989,0),Vector3(0,.56,0)]
const CURVE_PHASE=[0.,.26,.60,.78,1.,1.30,1.75,2.40]
# Right of target, height from pelvis, and reach toward target.
const GRIP=[
	[Vector3(.23,.29,.12),Vector3(.25,.36,.065),Vector3(.31,.50,-.13),Vector3(.275,.44,.07),Vector3(.015,.336,.405),Vector3(-.27,.20,.27),Vector3(-.24,.185,.21),Vector3(.24,.23,.095)],
	[Vector3(.225,.18,.13),Vector3(.29,.215,.08),Vector3(.33,.31,-.028),Vector3(.24,.29,.16),Vector3(.018,.285,.405),Vector3(-.15,.22,.316),Vector3(-.12,.195,.19),Vector3(.20,.17,.08)],
	[Vector3(.22,.205,.15),Vector3(.23,.23,.14),Vector3(.245,.275,-.13),Vector3(.175,.29,.05),Vector3(.015,.275,.435),Vector3(.038,.278,.405),Vector3(.14,.28,.27),Vector3(.22,.205,.15)],
	[Vector3(.24,.18,.14),Vector3(.31,.30,.10),Vector3(.275,.49,-.072),Vector3(.252,.49,.038),Vector3(.015,.32,.412),Vector3(-.21,.158,.318),Vector3(-.255,.14,.21),Vector3(.23,.19,.09)]
]
# Azimuth deviation, elevation, and roll of the cutting edge, relative to the intended bearing.
const EDGE=[
	[Vector3(32,18,11),Vector3(68,31,25),Vector3(105,54,34),Vector3(35,21,21),Vector3(0,0,8),Vector3(-63,-20,-22),Vector3(-86,-16,-26),Vector3(32,18,11)],
	[Vector3(41,12,-16),Vector3(70,20,-21),Vector3(108,27,7),Vector3(32,9,10),Vector3(0,-2,-6),Vector3(-64,-14,-19),Vector3(-65,-12,-12),Vector3(41,12,-16)],
	[Vector3(14,11,0),Vector3(17,12,3),Vector3(12,9,6),Vector3(7,4,0),Vector3(0,1,0),Vector3(0,1,0),Vector3(6,5,-2),Vector3(14,11,0)],
	[Vector3(31,20,7),Vector3(62,48,18),Vector3(88,76,21),Vector3(32,32,17),Vector3(0,-6,10),Vector3(-54,-34,-15),Vector3(-71,-20,-14),Vector3(31,20,7)]
]
var applied_frames:=0
var last_arm_error:=0.0

static func soft(x:float) -> float:
	var p:=clampf(x,0.,1.)
	return p*p*(3.-2.*p)

static func supported(k:int) -> bool:
	return k>=0 and k<=3

static func phase_for(age:float,impact:float,k:int) -> float:
	var t:=maxf(.045,impact)
	if age<=t:
		var q:=maxf(0.,age/t)
		if q<.73:return q
		# Short native windups get into the aim line sooner. Preserve a nonzero
		# tangent through contact, but avoid the blade still being on the side
		# at the last 60 Hz sample before a sub-tick release.
		var tail:float=(q-.73)/.27
		var strength:float=.50*(1.0-smoothstep(.073,.19,t))
		return .73+.27*(tail+strength*tail*tail*(1.0-tail))
	var recovery:float=[.312,.226,.261,.386][k]
	return 1.0+1.4*clampf((age-t)/recovery,0.,1.)

static func taper(a:float,b:float) -> float:
	if a*b<=0.0:return 0.0
	return signf(a)*minf(minf(absf(a),absf(b))*1.6,(absf(a)+absf(b))*.5)

static func tangent(seq:Array,i:int) -> Vector3:
	if i<1 or i>=seq.size()-1:return Vector3.ZERO
	var m:Vector3=(seq[i]-seq[i-1])/(float(CURVE_PHASE[i])-float(CURVE_PHASE[i-1]))
	var n:Vector3=(seq[i+1]-seq[i])/(float(CURVE_PHASE[i+1])-float(CURVE_PHASE[i]))
	return Vector3(taper(m.x,n.x),taper(m.y,n.y),taper(m.z,n.z))

static func sample(seq:Array,p:float) -> Vector3:
	# Bounded Hermite tangents. Keep velocity as the edge crosses the aim line;
	# unlike a separate ease-in on every pose, contact is not a miniature pause.
	for i in range(1,CURVE_PHASE.size()):
		if p<=CURVE_PHASE[i]:
			var span:float=CURVE_PHASE[i]-CURVE_PHASE[i-1]
			var t:=clampf((p-float(CURVE_PHASE[i-1]))/span,0.,1.)
			var t2:=t*t
			var t3:=t2*t
			var lo:Vector3=seq[i-1];var hi:Vector3=seq[i]
			return lo*(2.*t3-3.*t2+1.)+tangent(seq,i-1)*((t3-2.*t2+t)*span)				+hi*(-2.*t3+3.*t2)+tangent(seq,i)*((t3-t2)*span)
	return seq.back()

static func settle(p:float) -> float:
	return soft((p-1.09)/.30)*(1.0-soft((p-1.62)/.67))

static func transform_point(aim:Vector3,d:Vector3,side:Vector3,up:Vector3) -> Vector3:
	return aim*d.z+side*d.x+up*d.y

static func shortest(before:Vector3,after:Vector3) -> Quaternion:
	if before.length_squared()<.0001 or after.length_squared()<.0001:return Quaternion.IDENTITY
	return Quaternion(before.normalized(),after.normalized())

func apply(fig:Node3D,k:int,age:float,impact:float,native_heading:float) -> void:
	if not supported(k) or age<0.:return
	var phase:=phase_for(age,impact,k)
	if phase>=2.4:return
	var weight:=soft(phase/.32)*(1.0-soft((phase-1.54)/.86))
	if weight<.002:return
	var sk:Skeleton3D=fig.skeleton
	var upper:int=fig.bones["upper_r"]
	var fore:int=fig.bones["fore_r"]
	var palm:int=fig.bones["hand_r"]
	var clav:int=fig.bones["clav_r"]
	var root:int=fig.bones["pelvis"]
	var pose_upper:=sk.get_bone_global_pose(upper)
	var pose_fore:=sk.get_bone_global_pose(fore)
	var pose_clav:=sk.get_bone_global_pose(clav)
	var base:=sk.get_bone_global_pose(root).origin
	# Rotation-only frame so uneven visual scale cannot change game-facing direction.
	var inv:=sk.global_transform.basis.orthonormalized().inverse()
	var up:Vector3=inv*Vector3.UP
	var aim:Vector3=inv*Vector3(cos(native_heading),0.,sin(native_heading))
	var side:=aim.cross(up).normalized()
	var r:=sample(GRIP[k],phase)
	# Roll the edge out after contact; smaller axes wind down before heavy steel.
	var after:=settle(phase)
	r+=Vector3(-.034 if k==3 else .018,-.033 if k in [0,3] else -.017,-.040 if k==2 else .024)*after
	var desired:=base+transform_point(aim,r,side,up)
	var sa:Transform3D=fig.rest["fore_r"]
	var sb:Transform3D=fig.rest["hand_r"]
	var a:float=sa.origin.length()
	var b:float=sb.origin.length()
	var origin:=pose_upper.origin
	var target:=desired-origin
	if target.length_squared()<.00001:return
	var along:=target.normalized()
	var dist:=clampf(target.length(),.094,a+b-.012)
	var hand:=origin+along*dist
	var pole:=side*.89-up*.79-aim*.07
	var bend:=pole.slide(along).normalized()
	if bend.length_squared()<.01:bend=up.slide(along).normalized()
	var x:float=(a*a+dist*dist-b*b)/(2.*dist)
	var elbow:=origin+along*x+bend*sqrt(maxf(.0,a*a-x*x))
	var old_u:=pose_upper.basis.get_rotation_quaternion()
	var old_f:=pose_fore.basis.get_rotation_quaternion()
	var u_world:=shortest(old_u*sa.origin,elbow-origin)*old_u
	var f_world:=shortest(old_f*sb.origin,hand-elbow)*old_f
	var degrees:=sample(EDGE[k],phase)+Vector3(0.,2.8 if k==2 else -3.4,6.5 if k==3 else -5.0)*after
	var angles:=degrees*PI/180.
	var level:=aim*cos(angles.x)+side*sin(angles.x)
	var axis:=level*cos(angles.y)+up*sin(angles.y)
	var flank:=level.cross(up).normalized()
	var edge:=Basis(axis,angles.z)*flank
	var frame:=Basis(edge,axis,edge.cross(axis)).orthonormalized()
	# Account for the exact authored blade tip and the slot's local rotation.
	var correction:=Basis(shortest(Vector3.UP,TIP[k]))
	var hand_world:Quaternion=(frame*correction.inverse()*Basis.from_euler(MOUNT).inverse()).get_rotation_quaternion()
	var u_local:=pose_clav.basis.get_rotation_quaternion().inverse()*u_world
	var f_local:=u_world.inverse()*f_world
	var p_local:=f_world.inverse()*hand_world
	sk.set_bone_pose_rotation(upper,sk.get_bone_pose_rotation(upper).slerp(u_local,weight))
	sk.set_bone_pose_rotation(fore,sk.get_bone_pose_rotation(fore).slerp(f_local,weight))
	sk.set_bone_pose_rotation(palm,sk.get_bone_pose_rotation(palm).slerp(p_local,weight))
	last_arm_error=desired.distance_to(hand)
	applied_frames+=1

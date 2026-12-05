extends RefCounted
## Presentation-only trajectories for bow, censer and sling. Local mesh anchors are shared with the actor;
## phase 1 is the native contact/release, not a new game event.
const Steel=preload("res://directed_steel.gd")
const Bow=preload("res://bow_lacing.gd")
const PHASE=Steel.CURVE_PHASE
const GRIP=[
	[Vector3(.19,.25,.12),Vector3(.18,.29,.26),Vector3(.112,.385,.39),Vector3(.061,.381,.408),Vector3(.039,.378,.42),Vector3(.082,.347,.36),Vector3(.158,.277,.26),Vector3(.19,.23,.11)],
	[Vector3(.24,.24,.14),Vector3(.34,.32,.115),Vector3(.365,.455,-.166),Vector3(.265,.467,.057),Vector3(.008,.322,.408),Vector3(-.253,.203,.33),Vector3(-.30,.26,.17),Vector3(.22,.235,.12)],
	[Vector3(.23,.197,.11),Vector3(.28,.276,.076),Vector3(.355,.424,-.138),Vector3(.238,.435,.047),Vector3(.003,.302,.42),Vector3(-.201,.214,.337),Vector3(-.18,.182,.20),Vector3(.21,.185,.10)]
]
const WRIST=[
	[Vector3(26,9,-18),Vector3(16,6,-14),Vector3(9,3,-8),Vector3(3,1,-5),Vector3(0,0,-4),Vector3(-7,-4,-1),Vector3(-22,-7,14),Vector3(24,7,-15)],
	[Vector3(46,8,2),Vector3(96,38,25),Vector3(146,64,43),Vector3(56,33,24),Vector3(0,-5,2),Vector3(-61,-26,-11),Vector3(-89,-35,-17),Vector3(43,7,0)],
	[Vector3(55,19,17),Vector3(104,53,35),Vector3(153,42,-39),Vector3(55,22,10),Vector3(0,-1,6),Vector3(-57,-23,-17),Vector3(-78,-22,-10),Vector3(53,15,12)]
]
const TIPS=[Vector3.ZERO,Vector3(0,.412,-.044),Vector3(0,.387,-.090)]
static func supported(k:int) -> bool:
	return k>=4 and k<=6

static func soft(t:float) -> float:
	var u:=clampf(t,0.,1.)
	return u*u*(3.-2.*u)

static func phase_for(age:float,impact:float,k:int) -> float:
	var at:=maxf(.045,impact)
	if age<at:
		var q:=clampf(age/at,0.,1.)
		# Bow's draw slows near the exact release, whereas a designed follow-through
		# continues through contact for the censer and sling.
		return q
	var recover:float=[.285,.361,.271][k-4]
	return 1.+1.4*clampf((age-at)/recover,0.,1.)

static func arm(fig:Node3D,label:String,wish:Vector3,wrist:Quaternion,pole:Vector3,w:float) -> Transform3D:
	var sk:Skeleton3D=fig.skeleton
	var upper:int=fig.bones["upper_"+label]
	var fore:int=fig.bones["fore_"+label]
	var hand:int=fig.bones["hand_"+label]
	var clav:int=fig.bones["clav_"+label]
	var P:=sk.get_bone_global_pose(upper)
	var F:=sk.get_bone_global_pose(fore)
	var C:=sk.get_bone_global_pose(clav)
	var from:=P.origin
	var a:Vector3=(fig.rest["fore_"+label] as Transform3D).origin
	var b:Vector3=(fig.rest["hand_"+label] as Transform3D).origin
	var d:=wish-from
	if d.length_squared()<.00002:return sk.get_bone_global_pose(hand)
	var len_a:=a.length()
	var len_b:=b.length()
	var dist:=clampf(d.length(),.082,len_a+len_b-.008)
	var forward:=d.normalized()
	var hint:=pole.slide(forward).normalized()
	if hint.length_squared()<.01:hint=Vector3.DOWN.slide(forward).normalized()
	if hint.length_squared()<.01:hint=Vector3.RIGHT.slide(forward).normalized()
	var along:float=(len_a*len_a+dist*dist-len_b*len_b)/(2.*dist)
	var elbow:=from+forward*along+hint*sqrt(maxf(0.,len_a*len_a-along*along))
	var tip:=from+forward*dist
	var now_u:=P.basis.get_rotation_quaternion()
	var now_f:=F.basis.get_rotation_quaternion()
	var up_world:=Steel.shortest(now_u*a,elbow-from)*now_u
	var fore_world:=Steel.shortest(now_f*b,tip-elbow)*now_f
	var u:=C.basis.get_rotation_quaternion().inverse()*up_world
	var f:=up_world.inverse()*fore_world
	var palm:=fore_world.inverse()*wrist
	sk.set_bone_pose_rotation(upper,sk.get_bone_pose_rotation(upper).slerp(u,w))
	sk.set_bone_pose_rotation(fore,sk.get_bone_pose_rotation(fore).slerp(f,w))
	sk.set_bone_pose_rotation(hand,sk.get_bone_pose_rotation(hand).slerp(palm,w))
	return sk.get_bone_global_pose(hand)

static func apply(fig:Node3D,k:int,age:float,impact:float,target:float) -> void:
	if not supported(k) or age<0.:return
	var p:=phase_for(age,impact,k)
	if p>=2.4:return
	var w:=soft(p/.32)*(1.-soft((p-1.48)/.92))
	if w<.002:return
	var sk:Skeleton3D=fig.skeleton
	var base:Vector3=sk.get_bone_global_pose(fig.bones["pelvis"]).origin
	var inv:=sk.global_transform.basis.orthonormalized().inverse()
	var up:=inv*Vector3.UP
	var aim:=inv*Vector3(cos(target),0.,sin(target))
	var side:=aim.cross(up).normalized()
	var g:=Steel.sample(GRIP[k-4],p)
	# Limb weight arrives after release (bow absorbs kick, censer/sling keep
	# their momentum); no shift in the aim frame on the exact native beat.
	var after:=Steel.settle(p)
	var follow:Vector3=[Vector3(.013,-.012,-.044),Vector3(-.058,-.049,.030),Vector3(-.054,-.032,.018)][k-4]
	g+=follow*after
	var wish:=base+side*g.x+up*g.y+aim*g.z
	var recoil:Vector3=[Vector3(1,-2,3),Vector3(-6,-4,7),Vector3(-7,-3,-9)][k-4]
	var ang:Vector3=(Steel.sample(WRIST[k-4],p)+recoil*after)*PI/180.
	var level:=aim*cos(ang.x)+side*sin(ang.x)
	var axis:=level*cos(ang.y)+up*sin(ang.y)
	var frame:Basis
	if k==4:
		var lateral:=up.cross(axis).normalized()
		var vertical:=axis.cross(lateral).normalized()
		frame=Basis(lateral,vertical,axis)*Basis(Vector3.BACK,ang.z)
	else:
		var edge:=Basis(axis,ang.z)*level.cross(up).normalized()
		frame=Basis(edge,axis,edge.cross(axis)).orthonormalized()*Basis(Steel.shortest(Vector3.UP,TIPS[k-4])).inverse()
	var mount:=Basis.from_euler(Steel.MOUNT)
	var solve:=frame*mount.inverse()
	var hand:=arm(fig,"r",wish,solve.get_rotation_quaternion(),side*.78-up*.89,w)
	if k==4:
		var slot:=hand*Transform3D(mount,Vector3.ZERO)
		var pin:=slot*Bow.draw_point(age,impact)
		var grab:=catch_weight(p)*w
		if grab>.002:
			var current:=sk.get_bone_global_pose(fig.bones["hand_l"]).basis.get_rotation_quaternion()
			var press:=frame*Basis.from_euler(Vector3(-.10,-.97,.11))
			var fingers:=current.slerp(press.get_rotation_quaternion(),.68*grab)
			arm(fig,"l",pin,fingers,-side*.82-up*.67,grab)

static func catch_weight(p:float) -> float:
	return soft((p-.20)/.49)*(1.-soft((p-1.08)/.26))

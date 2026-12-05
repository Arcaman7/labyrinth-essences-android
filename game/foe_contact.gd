extends RefCounted
## Owned by a render actor, not World. Hitboxes, native facing, damage, and all clocks
## remain authoritative; turn/body/weapon solving and charge interpolation only affect render nodes.
const Choreo=preload("res://foe_motion.gd")
const Steel=preload("res://directed_steel.gd")
const WakeShader=preload("res://foe_motion_wake.gdshader")
const U:=.021
const TIP=[Vector3(.088,.81,0),Vector3(.111,.49,0),Vector3(.023,1.07,0),Vector3(-.018,.53,0),Vector3.ZERO,Vector3(.036,.58,-.012),Vector3(.036,.58,-.012)]
const ACTIVE_PHYSICAL=[Choreo.CUT,Choreo.THRUST,Choreo.MAUL,Choreo.CLAW,Choreo.CHARGE,Choreo.SWEEP,Choreo.SHIELD,Choreo.CROUCH]
const CAN_DISPLACE=[2,3,6,8,14,30,31,32,34,41,50,54]
const CONTACT_SHIELD=[4,15,22,43,55,58,65]
var native_origin:=Vector3.ZERO
var shown_origin:=Vector3.ZERO
var checked_at:=-1000.0
var checked_stamp:=-1000.0
var aimed_stamp:=-1000.0
var observed_impact_age:=0.0
var wind_face:=0.0
var wind_seen:=-1000.0
var wind_pattern:=-999
var hit_face:=0.0
var hit_stamp:=-1000.0
var release_span:=0.0
var release_from:=Vector3.ZERO
var released_to:=Vector3.ZERO
var path_bearing:=0.0
var path_age:=1000.0
var path_started:=-1000.0
var path_active:=false
var wake:MeshInstance3D
var wake_material:ShaderMaterial
var rendered_recently:=false
var first_posed_at:=-1000.0
var weapon_phase:=0.0
var last_style:=-1
var release_local:=Vector3.ZERO

static func for_actor(a:Node3D) -> RefCounted:
	if a.has_meta("foe_contact"):return a.get_meta("foe_contact")
	var c:=new()
	a.set_meta("foe_contact",c)
	return c

static func style(a:Node3D,pattern:int) -> int:
	if is_instance_valid(a.figure) and a.figure.foe_motion!=null:return a.figure.foe_motion.move_for(pattern)
	if is_instance_valid(a.bestiary):return a.bestiary.choreo.move_for(pattern)
	return Choreo.CUT

static func physical_style(a:Node3D,pattern:int) -> int:
	var k:int=a.actor_kind
	var zone:int=a.visual_zone
	var m:=style(a,pattern)
	if pattern==-999:return m
	if k>=56:
		# 6/7/8/9: sword, line dash, maul, shield. 22/23: rend and rapier.
		# 28 can copy a melee move, a projectile or a remote effect; borrowing
		# stays a release gesture unless actual native motion is resolved.
		match pattern:
			7,23:return Choreo.THRUST
			9:return Choreo.SHIELD
			22:return Choreo.CUT
			3,6,8:
				return m if m in ACTIVE_PHYSICAL else -1
			_:return -1
	if k in [10,12,17,19,20,21,40,45,46,49,53]:return -1
	if (k==3 and zone==24) or (k==13 and zone==25):
		return Choreo.SWEEP if pattern==2 else -1
	if k==18:return -1 if pattern in [4,6] else m
	if k==15 and zone in [17,19]:return -1 # stationary wards, focus and connection
	return m

static func heading(e:Array) -> float:
	var native_face:float=e[5]
	if e.size()<23:return native_face
	var k:int=e[1]
	var pattern:int=e[19]
	# Deep line strike/lunge has a real, clipped XZ endpoint. Other families put
	# ranges, boss modes or an old target into ax/ay; their actual heading is face.
	if float(e[8])>.003 and ((k in [41,50,54] and pattern==2) or (k in [44,55] and pattern==4)):
		var direction:=Vector2(float(e[16])-float(e[2]),float(e[17])-float(e[3]))
		if direction.length_squared()>16.0 and absf(angle_difference(native_face,direction.angle()))<.045:
			return direction.angle()
	return native_face

func update_root(a:Node3D,e:Array,t:float,_dt:float) -> void:
	var exact:=Vector3(float(e[2])*U,0.0,float(e[3])*U)
	var stamp:float=e[10]
	var age:=t-stamp
	var d:=exact-native_origin
	var elapsed:=t-checked_at
	var newest:=stamp>checked_stamp+.0002
	var valid_history:bool=rendered_recently and not a.initial and elapsed>0.0 and elapsed<=.090
	var k:int=e[1]
	var pattern:int=int(e[19]) if e.size()>=23 else -999
	if e[6]<=0.0 or not valid_history:
		path_active=false
		release_span=0.0
		if is_instance_valid(wake):wake.hide()
		checked_stamp=stamp
		aimed_stamp=-1000.0
		observed_impact_age=0.0
		wind_seen=-1000.0
		hit_stamp=-1000.0
	elif newest and age>=-.00001 and age<.069:
		checked_stamp=stamp
		# A batched snapshot may contain movement toward the hero again after
		# execution (including an instantaneous 180° native facing reversal).
		var recorded:=t-wind_seen<.130 and wind_pattern==pattern
		hit_face=wind_face if recorded else float(e[5])
		hit_stamp=stamp
		# Only a known locomotion impact, not a phase-teleport or an unseen rebind.
		var dir:=Vector3(cos(hit_face),0,sin(hit_face))
		var kind_style:=physical_style(a,pattern)
		var charges:bool=(k in CAN_DISPLACE and (kind_style==Choreo.CHARGE or k in [8,14,30,31,32,34])) or (k>=56 and (pattern in [7,23] or (k==66 and pattern==28)))
		var travel:=d.length()
		if charges and travel>.24 and travel<6.4 and d.dot(dir)>travel*.43:
			release_from=native_origin
			released_to=exact
			path_bearing=Vector2(d.x,d.z).angle()
			hit_face=path_bearing
			release_span=clampf(.065+travel*.020,.078,.164)
			path_started=t
			path_active=true
	if float(e[8])>.0 and float(e[6])>0.0:
		wind_face=heading(e)
		wind_seen=t
		wind_pattern=pattern
	path_age=maxf(0.0,t-path_started)
	native_origin=exact
	checked_at=t
	if path_active:
		# A fresh result starts on this rendered frame, not one frame later. Keep
		# the live native travel after landing (new position/next step) independent.
		var q:=clampf((path_age+.011)/release_span,0.0,1.0)
		var traveling:=1.0-pow(1.0-q,2.1)
		shown_origin=exact-(released_to-release_from)*(1.0-traveling)
		path_active=q<.999
	else:
		shown_origin=exact
	a.position=shown_origin

func mark_visible(a:Node3D,visible:bool) -> void:
	rendered_recently=visible
	if not visible:
		path_active=false
		release_span=0.0
		if is_instance_valid(wake):wake.hide()
		return
	if (not path_active and path_age>release_span+.030) or release_span<=0.0:
		if is_instance_valid(wake):wake.hide()
		return
	if not path_active and not is_instance_valid(wake):return
	var extent:=released_to-release_from
	if extent.length_squared()<.06:return
	if not is_instance_valid(wake):
		wake=MeshInstance3D.new()
		wake.name="ResolvedChargeCarry"
		var shape:=QuadMesh.new()
		shape.size=Vector2.ONE
		wake.mesh=shape
		wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake_material=ShaderMaterial.new()
		wake_material.shader=WakeShader
		wake_material.set_shader_parameter("tint",a.palette.lerp(Color("99a6aa"),.72))
		wake.material_override=wake_material
		a.add_child(wake)
	var tangent:=extent.normalized()
	var up:=Vector3.UP
	var scale_m:=maxf(.75,a.scale.y)
	var origin:Vector3=(release_from+released_to)*.5+Vector3.UP*(.53*scale_m if is_instance_valid(a.bestiary) else .83*scale_m)
	wake.global_transform=Transform3D(Basis(extent,up*clampf(scale_m*.38,.44,.74),tangent.cross(up)),origin)
	var life:=minf(path_age/(release_span+.028),1.0)
	wake_material.set_shader_parameter("strength",pow(1.0-life,1.12))
	wake.visible=life<.996

func pose(a:Node3D,e:Array,t:float,dt:float) -> void:
	var remaining:float=e[8]
	var impact_age:=t-float(e[10])
	var fallen:=clampf((t-a.dead_time)*4.0,0.0,1.0) if a.dead_time>=0.0 else 0.0
	if a.initial or first_posed_at<0.0 or t<first_posed_at:first_posed_at=t
	var hit:float=clampf(float(e[13]),0.0,.22)
	var native_face:=heading(e)
	var stamp:float=e[10]
	var on_contact:=remaining<=0.0 and absf(stamp-hit_stamp)<.0002 and impact_age<.27
	var direction:float=path_bearing if path_active else (hit_face if on_contact else native_face)
	if remaining<=0.0 and stamp>aimed_stamp+.0002 and impact_age>=-.00001:
		aimed_stamp=stamp
		observed_impact_age=clampf(impact_age,0.0,maxf(.0167,dt))
	var shown_impact_age:=maxf(0.0,impact_age-observed_impact_age)
	a.motion_events={"attack":1000.0,"hurt":.30-hit,"wind_remaining":remaining,
		"wind_duration":float(e[9]),"impact_age":impact_age,"foe_gait":float(e[11]),
		"foe_entry":1.0-Choreo.soft((t-first_posed_at)/.26),"foe_hurt":hit,"foe_phase":int(e[14]),
		"foe_carry":maxf(0.0,1.0-path_age/maxf(.04,release_span)) if path_active else 0.0}
	var pattern:int=int(e[19]) if e.size()>=23 else -999
	if e.size()>=23:
		a.motion_events.merge({"foe_pattern":pattern,"foe_turns":int(e[20]),"foe_stun":float(e[21]),"foe_guard":float(e[22])})
	var carry:=path_active and path_age<release_span
	var stride:=clampf(float(e[12])+(.53 if carry else .0),0.0,1.0)
	a.pose(direction,e[11],stride,clampf(1.0-impact_age/.30,0.0,1.0),clampf(remaining*2.4,0.0,1.0),0.0,fallen,t,dt)
	weapon_phase=0.0
	last_style=-1
	release_local=Vector3.ZERO
	if fallen>.02 or not is_instance_valid(a.figure):return
	var m:=physical_style(a,pattern)
	if m<0 and int(e[1])==66 and pattern==28 and carry:m=Choreo.THRUST
	if m not in ACTIVE_PHYSICAL:return
	last_style=m
	var w:int=a.state_weapon
	if m==Choreo.SHIELD and int(e[1]) not in CONTACT_SHIELD:
		# Guard/reaction pose only; a ward spell is not a bash.
		return
	if m!=Choreo.SHIELD and (w<0 or w>=TIP.size()):return
	var windup:float=maxf(.045,maxf(remaining,float(e[9])))
	var recovery:=.32
	match m:
		Choreo.CHARGE:recovery=.34
		Choreo.THRUST:recovery=.24
		Choreo.SWEEP,Choreo.MAUL:recovery=.43
		Choreo.SHIELD:recovery=.28
		Choreo.CLAW,Choreo.CROUCH:recovery=.25
	var cadence:float=a.figure.foe_motion.finish.tempo(m)
	recovery*=cadence
	if remaining>0.0:
		weapon_phase=1.0-clampf(remaining/windup,0.0,1.0)
	elif impact_age>=-.00001 and shown_impact_age<recovery:
		# A batched display may see contact up to three ticks after World. Give
		# that display frame the contact pose; recover smoothly on later frames.
		weapon_phase=1.0+1.4*shown_impact_age/recovery
	if weapon_phase<=.001 or weapon_phase>=2.4:return
	var load_time:=clampf(.60+(cadence-1.0)*.30,.53,.69)
	var weight:=Choreo.soft(weapon_phase/load_time)*(1.0-Choreo.soft((weapon_phase-1.52)/.88))
	if weight<.002:return
	var native_strength:=.54 if m==Choreo.CHARGE else 1.0
	# Charge pose trails into the completed motion; all other attacks cross their
	# native directional plane at contact, not at a fixed relative shoulder angle.
	var handedness:float=a.figure.foe_motion.handedness
	solve(a,w,m,direction,weapon_phase,weight,handedness,native_strength)

func solve(a:Node3D,k:int,style_id:int,bearing:float,phase:float,blend:float,hand_sign:float,reach_scale:float) -> void:
	var fig:Node3D=a.figure
	var sk:Skeleton3D=fig.skeleton
	var shield:=style_id==Choreo.SHIELD
	var free_hand:=k==4 and not shield
	var palm_strike:=shield or free_hand
	var side_key:="_l" if palm_strike else "_r"
	var upper:int=fig.bones["upper"+side_key]
	var fore:int=fig.bones["fore"+side_key]
	var palm:int=fig.bones["hand"+side_key]
	var clav:int=fig.bones["clav"+side_key]
	var pelvis:int=fig.bones["pelvis"]
	var pose_upper:=sk.get_bone_global_pose(upper)
	var pose_fore:=sk.get_bone_global_pose(fore)
	var pose_clav:=sk.get_bone_global_pose(clav)
	var base:=sk.get_bone_global_pose(pelvis).origin
	var inv:=sk.global_transform.basis.orthonormalized().inverse()
	var up:Vector3=inv*Vector3.UP
	var aim:Vector3=inv*Vector3(cos(bearing),0.0,sin(bearing))
	var side:=aim.cross(up).normalized()
	var curve:=clampi(k,0,3)
	match style_id:
		Choreo.THRUST:curve=2
		Choreo.MAUL:curve=3
		Choreo.CLAW,Choreo.CROUCH:curve=1
		Choreo.CUT,Choreo.SWEEP:curve=0 if k!=1 else 1
		Choreo.CHARGE,Choreo.SHIELD:curve=2
	var r:=Steel.sample(Steel.GRIP[curve],phase)
	var edge:=Steel.sample(Steel.EDGE[curve],phase)
	# Shields make a short forward thrust, not the long arm line of a spear.
	if palm_strike:
		r.x*= -.77
		r.y-=.03
		r.z*=.91
	elif style_id==Choreo.CHARGE:
		r.y-=.09
		r.z*=reach_scale+.20
		edge.y-=2.0
	elif style_id in [Choreo.CUT,Choreo.SWEEP]:
		# Alternate the swing direction only on authored sweep poses.
		edge.x*=hand_sign
		if hand_sign<0.0:r.x=lerpf(r.x,-r.x,.70)
	elif style_id in [Choreo.CLAW,Choreo.CROUCH]:
		r.y-=.036
	# Keep pelvis height as reference, but keep the strike plane attached to the
	# authoritative bearing through actor centre despite side weight transfer.
	var center:=sk.to_local(a.global_position)
	var plane:=center+up*(base-center).dot(up)
	var target_hand:=plane+Steel.transform_point(aim,r,side,up)
	var sa:Transform3D=fig.rest["fore"+side_key]
	var sb:Transform3D=fig.rest["hand"+side_key]
	var a_len:=sa.origin.length()
	var b_len:=sb.origin.length()
	var origin:=pose_upper.origin
	var wish:=target_hand-origin
	if wish.length_squared()<.00002:return
	var ray:=wish.normalized()
	var dist:=clampf(wish.length(),.094,a_len+b_len-.012)
	var hand:=origin+ray*dist
	var pole:=side*(-.86 if palm_strike else .89)-up*.79-aim*.075
	var bend:=pole.slide(ray).normalized()
	if bend.length_squared()<.002:bend=up.slide(ray).normalized()
	var projected:float=(a_len*a_len+dist*dist-b_len*b_len)/(2.0*dist)
	var elbow:=origin+ray*projected+bend*sqrt(maxf(0.0,a_len*a_len-projected*projected))
	var old_u:=pose_upper.basis.get_rotation_quaternion()
	var old_f:=pose_fore.basis.get_rotation_quaternion()
	var upper_q:=Steel.shortest(old_u*sa.origin,elbow-origin)*old_u
	var fore_q:=Steel.shortest(old_f*sb.origin,hand-elbow)*old_f
	var angles:=edge*PI/180.0
	var level:=aim*cos(angles.x)+side*sin(angles.x)
	var flank:=level.cross(up).normalized()
	# Solve the small sideways correction after the armlength clamp. At release,
	# the true authored edge reaches the same horizontal plane as World damage.
	var reach:float=(.159 if shield else .084) if palm_strike else TIP[k].length()
	var axis_up:=sin(angles.y)
	var compose:=cos(angles.y)
	var ideal_lateral:=clampf((plane-hand).dot(flank)/maxf(reach,.05),-.81,.81)
	var correct:=smoothstep(.72,.93,phase)*(1.0-smoothstep(1.42,1.96,phase))
	if palm_strike:correct*=.70
	var lateral:=ideal_lateral*correct
	var along:=sqrt(maxf(.001,compose*compose-lateral*lateral))
	var axis:=level*along+flank*lateral+up*axis_up
	axis=axis.normalized()
	var edge_rot:=Basis(axis,angles.z)*flank
	var frame:=Basis(edge_rot,axis,edge_rot.cross(axis)).orthonormalized()
	var palm_q:Quaternion
	if palm_strike:
		# Shield face and free-handed punches use -Z, not weapon local +Y.
		var guard_normal:=axis
		var guard_right:=guard_normal.cross(up).normalized()
		var guard_up:=guard_right.cross(guard_normal).normalized()
		palm_q=Basis(guard_right,guard_up,-guard_normal).orthonormalized().get_rotation_quaternion()
	else:
		var authored:=Basis(Steel.shortest(Vector3.UP,TIP[k]))
		palm_q=(frame*authored.inverse()*Basis.from_euler(Steel.MOUNT).inverse()).get_rotation_quaternion()
	sk.set_bone_pose_rotation(upper,sk.get_bone_pose_rotation(upper).slerp(pose_clav.basis.get_rotation_quaternion().inverse()*upper_q,blend))
	sk.set_bone_pose_rotation(fore,sk.get_bone_pose_rotation(fore).slerp(upper_q.inverse()*fore_q,blend))
	sk.set_bone_pose_rotation(palm,sk.get_bone_pose_rotation(palm).slerp(fore_q.inverse()*palm_q,blend))
	release_local=frame.y

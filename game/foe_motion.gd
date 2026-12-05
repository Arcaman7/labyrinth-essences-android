extends RefCounted
const Joins=preload("res://motion_joins.gd")
const Finish=preload("res://foe_motion_finish.gd")
var finish:=Finish.new()
var read_load:=0.0
var previous_armed:=false
var previous_hand:=1.0
var creature_steps=Joins.new()
var applied_joints:Array[Vector3]=[]
var fade_from:Array[Vector3]=[]
var previous_style:=-1
var handover:=0.0
var handover_length:=.085
var prepare_left:=0.0
## Purely cosmetic choreography behind the original simulation. All phases are driven by
## the wind timer / contact stamp published by World, never by a predicted hit.
enum { CUT, THRUST, MAUL, SHIELD, DRAW, CAST, CLAW, CHARGE, SWEEP, THROW, WEAVE, PULL, PUSH, GATHER, SHATTER, CROUCH }
# Complete roster (index = original enemy kind, including retained legacy IDs).
const ROLE=[
	CUT, CLAW, SWEEP, CHARGE, SHIELD, CLAW, MAUL, CAST, MAUL, CAST, CROUCH, WEAVE, CAST, CAST, SWEEP, SHIELD, PULL, CAST, SWEEP, DRAW, CAST, WEAVE, SHIELD, THRUST,
	SHIELD, CHARGE, CAST, THROW, WEAVE, THRUST, MAUL, CROUCH, CLAW, SHIELD, PULL, CHARGE, WEAVE, SWEEP, SHATTER, MAUL,
	DRAW, CHARGE, CLAW, SHIELD, THRUST, THROW, GATHER, CAST, CROUCH, THROW, CHARGE, CUT, CLAW, GATHER, CHARGE, SHIELD,
	GATHER, THROW, SHIELD, WEAVE, DRAW, PULL, SHATTER, THRUST, PULL, SHIELD, WEAVE, GATHER
]
# Matrix for the 32 canonical DeepBosses pattern values (same IDs as the bridge).
const DEEP=[
	DRAW, SWEEP, GATHER, CROUCH, THROW, WEAVE, CUT, THRUST,
	MAUL, SHIELD, CAST, WEAVE, GATHER, WEAVE, SWEEP, PULL,
	PUSH, SWEEP, THROW, SHATTER, PUSH, CAST, CUT, THRUST,
	PULL, SHIELD, GATHER, WEAVE, CUT, PULL, SHATTER, SWEEP
]
const MOB=[
	DRAW, CLAW, CHARGE, CAST, THRUST, CUT, WEAVE
]
# Anchor-space style curves: dot product of wind-up, release, overtravel/recoil.
# Each profile gives the balance shift, torso, the right arm, left arm, and glance.
const PREP=[
		Vector3(.03,-.05,.05), Vector3(-.06,.04,.12), Vector3(.00,-.10,.10), Vector3(-.08,-.08,.06),
		Vector3(.03,.02,.025), Vector3(-.01,.04,.06), Vector3(.015,-.09,.055), Vector3(.01,-.14,.095),
		Vector3(.06,-.075,.07), Vector3(.02,-.018,.06), Vector3(.028,.046,.026), Vector3(.02,-.075,.02),
		Vector3(.015,-.059,.076), Vector3(0,.075,.035), Vector3(0,-.12,.08), Vector3(.035,-.165,.04)
]
const BODY=[
	Vector3(-.11,-.62,-.13), Vector3(-.10,-.33,.16), Vector3(-.41,-.09,-.09), Vector3(-.21,.35,.19),
	Vector3(.02,-.57,.14), Vector3(-.27,-.28,-.11), Vector3(.25,-.28,.13), Vector3(.44,-.38,.13),
	Vector3(-.08,-.91,-.22), Vector3(-.43,-.50,-.22), Vector3(-.16,-.54,-.27), Vector3(.27,-.28,.18),
	Vector3(-.20,.12,.17), Vector3(-.37,.11,-.06), Vector3(-.59,-.13,.14), Vector3(.42,-.22,.16)
]
const ARMS=[
	Vector3(-.84,-.63,-.43), Vector3(-.11,-.43,-.13), Vector3(1.42,-.34,-.53), Vector3(-.24,.34,-.21),
	Vector3(1.01,-.54,-.31), Vector3(.81,-.65,-.48), Vector3(-.56,-.49,-.80), Vector3(-.58,-.32,-.17),
	Vector3(-.91,-.99,-.48), Vector3(1.36,-.62,-.19), Vector3(.83,-.92,-.27), Vector3(.47,-.28,-.84),
	Vector3(.51,-.14,-.38), Vector3(1.43,-.24,-.56), Vector3(1.66,-.16,-.39), Vector3(-.36,-.40,-.74)
]
const OFFHAND=[
	Vector3(.27,.34,-.28), Vector3(.48,.07,-.21), Vector3(1.47,.07,.45), Vector3(.95,-.57,.48),
	Vector3(1.43,-.93,.28), Vector3(1.17,.54,.36), Vector3(.49,.39,.39), Vector3(.73,-.37,.31),
	Vector3(.46,.19,.54), Vector3(.53,.48,.23), Vector3(.66,.62,.34), Vector3(.53,.36,.91),
	Vector3(.66,-.13,.32), Vector3(1.39,.19,.59), Vector3(1.52,-.18,.39), Vector3(-.31,-.34,.73)
]
const FOLLOW=[
	Vector3(.18,.62,.22), Vector3(.34,.21,-.13), Vector3(.56,.17,.13), Vector3(.27,-.31,-.26),
	Vector3(-.05,.31,-.06), Vector3(.19,.62,.18), Vector3(.37,.45,-.18), Vector3(.37,.29,-.25),
	Vector3(.26,.96,.26), Vector3(.27,.67,.23), Vector3(.20,.75,.30), Vector3(-.26,.43,-.22),
	Vector3(.36,-.11,-.13), Vector3(.19,.29,.12), Vector3(.69,.09,.26), Vector3(.44,.29,-.17)
]
const DRIVE=[
	Vector3(-.09,.026,-.058), Vector3(-.018,-.015,-.197), Vector3(-.032,-.11,-.099), Vector3(.045,-.061,-.12),
	Vector3(.067,.016,.028), Vector3(-.020,.045,-.056), Vector3(-.052,-.08,-.10), Vector3(-.034,.015,-.202),
	Vector3(-.11,-.047,-.082), Vector3(-.05,-.015,-.042), Vector3(-.031,.076,.008), Vector3(-.05,.035,.126),
	Vector3(.018,-.037,-.175), Vector3(-.017,.043,-.055), Vector3(.020,-.17,-.078), Vector3(-.065,-.075,-.15)
]
# Shoulder and wrist tracks at impact remain distinct even where wind-ups share a stance.
const RELEASE_ARM=[
	Vector3(1.31,.91,-.18), Vector3(.87,.37,-.07), Vector3(.63,.28,-.13), Vector3(.56,-.18,.16),
	Vector3(.67,.19,-.15), Vector3(1.19,.47,-.15), Vector3(1.26,.69,.15), Vector3(.82,.24,-.24),
	Vector3(1.10,1.32,-.08), Vector3(.97,.64,-.21), Vector3(.83,.81,-.40), Vector3(-.27,.36,-.48),
	Vector3(1.52,-.24,-.31), Vector3(1.35,.27,-.37), Vector3(.61,.61,-.12), Vector3(1.24,.58,-.37)
]
const RELEASE_LEFT=[
	Vector3(.46,-.21,.02), Vector3(.79,-.08,.37), Vector3(.65,.12,.18), Vector3(1.33,-.52,.82),
	Vector3(1.35,-.66,.47), Vector3(.83,.17,.47), Vector3(1.00,-.37,.26), Vector3(.92,-.13,.53),
	Vector3(.43,-.51,.29), Vector3(.41,.21,.65), Vector3(.94,-.63,.66), Vector3(-.14,-.36,1.02),
	Vector3(1.55,-.03,.39), Vector3(1.35,-.31,.64), Vector3(.80,-.32,.42), Vector3(.97,-.31,.31)
]
const KEY=["pelvis","waist","chest","neck","head","clav_r","clav_l","upper_r","fore_r","hand_r","upper_l","fore_l","hand_l","cloak_a","cloak_b","cloak_c"]
const DEAD_RECOVER=[.42,.45,.61,.52,.32,.49,.39,.46,.56,.45,.56,.52,.47,.51,.69,.38]
const STANCES={
	2:Vector3(.06,-.025,.12), 6:Vector3(.04,-.055,.16), 11:Vector3(-.10,.045,.02), 14:Vector3(.09,-.015,.15),
	15:Vector3(.02,-.045,.18), 18:Vector3(-.12,.018,.10), 30:Vector3(.11,-.042,.14), 34:Vector3(-.061,.035,.18),
	56:Vector3(-.13,.055,.15), 57:Vector3(.17,-.018,.10), 58:Vector3(.07,-.053,.21), 59:Vector3(-.15,.048,.045),
	60:Vector3(-.04,.024,.075), 61:Vector3(-.12,.080,.13), 62:Vector3(.13,-.056,.22), 63:Vector3(-.12,.045,.13),
	64:Vector3(.16,-.05,.23), 65:Vector3(.08,-.037,.18), 66:Vector3(-.07,.041,.045), 67:Vector3(.10,-.035,.16)
}
var kind:int
var zone:int
var heavy:bool
var archetype:int
var current:int
var balance:=Vector3.ZERO
var yaw:=0.0
var lift:=0.0
var phase_prep:=0.0
var phase_release:=0.0
var phase_follow:=0.0
var attack_age:=1000.0
var pressure:=0.0
var hesitate:=0.0
var pivot:=0.0
var dead_pitch:=0.0
var dead_roll:=0.0
var root_y:=0.0
var foot_width:=0.0
var foot_delta:=0.0
var duty:=.64
var lift_height:=.158
var stride:=.255
var offset:=Vector3.ZERO
var beat:=0.0
var gain:=1.0
var handedness:=1.0
var joints:=PackedVector3Array()
var has_world:=false
var previous_world:=Vector3.ZERO
var pace:=0.0
var gait_weight:=0.0
var beast_anchor:Array[Vector3]=[]
var beast_phase:Array[float]=[]
var beast_release:Array[float]=[]

func setup(id:int,boss:bool,visual_zone:int=-1) -> void:
	kind=id
	zone=visual_zone
	var crypt:=kind==3 and zone==24
	var vein:=kind==13 and zone==25
	var lens:=kind==15 and zone==19
	var vault:=kind==15 and zone==17
	heavy=boss or STANCES.has(id) or crypt or vein or lens or vault
	archetype=ROLE[posmod(kind,ROLE.size())]
	if crypt:archetype=SWEEP
	elif vein:archetype=GATHER
	elif lens:archetype=WEAVE
	elif vault:archetype=SHIELD
	current=archetype
	balance=STANCES.get(id,Vector3(.045*sin(kind*1.41),.018*cos(kind*.77),.022*sin(kind*1.63)))
	if crypt:balance=Vector3(.17,-.061,.21)
	elif vein:balance=Vector3(-.14,.043,.15)
	elif lens:balance=Vector3(-.08,.032,.09)
	elif vault:balance=Vector3(.14,-.066,.18)
	lift_height=.106 if heavy else .161
	if kind in [0,5,16,31,32,40,42,47,51,59,66]:lift_height=.178
	duty=.72 if heavy else (.58 if archetype in [CLAW,CHARGE,CROUCH] else .65)
	stride=.275 if heavy else (.295 if archetype in [CLAW,CHARGE,CROUCH] else .258)
	finish.configure(kind,zone,archetype,heavy)
	stride*=clampf(.96+finish.reach*.045,.94,1.08)
	duty=clampf(duty+(.033*(finish.mass-1.0)),.54,.75)
	lift_height*=clampf(1.0+(1.0-finish.mass)*.30,.86,1.15)
	joints.resize(KEY.size())

static func depth_pattern(id:int,pattern:int) -> int:
	# Bosses reuse several pattern IDs for conceptually different actions.
	# Explicit interpretations keep, for example, Mirror's spell unlike Clock's shot.
	match id:
		56:
			if pattern in [1,2,26]:return GATHER if pattern!=1 else SWEEP
		57:
			if pattern in [4,5]:return THROW if pattern==4 else WEAVE
		58,65:
			if pattern in [6,7,8,9,23]:return {6:CUT,7:THRUST,8:MAUL,9:SHIELD,23:THRUST}[pattern]
		59,66:
			if pattern in [8,10,11,13,27,28]:return {8:WEAVE,10:CAST,11:WEAVE,13:GATHER,27:WEAVE,28:CUT}[pattern]
		60:
			if pattern in [0,5,12,13,14]:return {0:DRAW,5:CAST,12:GATHER,13:WEAVE,14:SWEEP}[pattern]
		61:
			if pattern in [6,12,15,16,17]:return {6:SHATTER,12:GATHER,15:PULL,16:PUSH,17:SWEEP}[pattern]
		62,67:
			if pattern in [3,18,19,20,29,30,31]:return {3:CROUCH,18:THROW,19:SHATTER,20:PUSH,29:PULL,30:SHATTER,31:SWEEP}[pattern]
		63:
			if pattern in [7,21,22,23,24,25]:return {7:THROW,21:CAST,22:CUT,23:THRUST,24:PULL,25:SHIELD}[pattern]
		64:
			if pattern in [0,1,2,3,10]:return {0:THROW,1:SWEEP,2:THROW,3:CROUCH,10:CAST}[pattern]
	if pattern==-1:return GATHER
	return DEEP[clampi(pattern,0,DEEP.size()-1)]

func move_for(pattern:int) -> int:
	if pattern==-999:return archetype
	if kind>=56:return depth_pattern(kind,pattern)
	if kind>=40:
		if kind==45:return THROW if pattern!=3 else SHATTER
		if kind in [46,53]:return GATHER if pattern==3 else PULL
		if kind==48:return CROUCH
		if kind in [41,54]:return CHARGE
		if kind in [43,55] and pattern in [1,4]:return SHIELD
		if kind==50:return CHARGE if pattern==2 else MAUL
		return MOB[clampi(pattern,0,MOB.size()-1)]
	if kind in [2,18]:
		return [SWEEP,SWEEP,CHARGE,SHATTER,SWEEP,THRUST,CAST][clampi(pattern,0,6)]
	if kind==6:
		return [MAUL,CHARGE,CAST,SWEEP,CHARGE][clampi(pattern,0,4)]
	if kind==3 and zone==24 and pattern in [1,2,3]:
		return [SWEEP,SWEEP,PUSH,CHARGE][pattern]
	if kind==13 and zone==25 and pattern in [1,2,3]:
		return [GATHER,GATHER,PUSH,CAST][pattern]
	if kind==15 and zone in [17,19] and pattern>=10 and pattern<=16:
		if pattern==15:return WEAVE if zone==19 else SHIELD
		if pattern==16:return DRAW if zone==19 else THRUST
	if pattern>=10 and pattern<=16 and kind in [12,13,14,15,16,17,18]:
		return [WEAVE,THRUST,GATHER,PULL,SWEEP,SHIELD,DRAW][pattern-10]
	if kind==30:
		return [MAUL,SWEEP,MAUL,PUSH][clampi(pattern,0,3)]
	if kind==34:
		return [PULL,PUSH,SWEEP,GATHER][posmod(pattern,4)]
	if heavy and kind!=2:
		return archetype if pattern==0 else [THRUST,CAST,SWEEP,GATHER][posmod(pattern-1,4)]
	return archetype

static func soft(t:float) -> float:
	var p:=clampf(t,0.0,1.0)
	return p*p*(3.0-2.0*p)

func sample(events:Dictionary,dt:float,t:float,moving:float) -> void:
	var remain:float=events.get("wind_remaining",0.0)
	var total:float=events.get("wind_duration",0.0)
	prepare_left=remain
	var fallback:float=events.get("wind",0.0)
	attack_age=events.get("impact_age",1000.0)
	var legacy_strike:float=events.get("enemy_hit",0.0)
	if not events.has("impact_age") and legacy_strike>0.0:attack_age=(1.0-legacy_strike)*.30
	var pattern:int=events.get("foe_pattern",-999)
	current=move_for(pattern)
	var prep:=0.0
	var strike:=0.0
	var overshoot:=0.0
	var phase_index:int=events.get("foe_phase",0)
	var progress:=0.0
	read_load=0.0
	if remain>.00001 or (not events.has("wind_remaining") and fallback>.001):
		# Contact envelope has the same value and tangent on both sides of the
		# original timestamp. Only the weapon/paw follows native impact; the
		# early weight load predicts no range or hit position.
		var baseline:=maxf(remain,total) if total>.01 else maxf(remain,.72)
		progress=clampf(1.0-remain/baseline,0.0,1.0) if remain>.00001 else clampf(fallback,0.0,1.0)*.62
		var point:=finish.shot(current,progress)
		prep=point.x;strike=point.y;read_load=point.z
	elif attack_age>=0.0 and attack_age<1.10:
		var point:=finish.aftermath(current,attack_age,DEAD_RECOVER[current]+.03*float(phase_index))
		strike=point.x;overshoot=point.y
	var canonical:=pattern==-1 and kind>=56 and remain>.001
	finish.response(phase_index,canonical,read_load,moving,t,dt)
	var dead:=clampf(float(events.get("dead",0.0)),0,1)
	var stunned:float=events.get("foe_stun",0.0)
	var stagger:float=events.get("foe_hurt",0.0)
	var knock:=clampf(maxf(stunned*.86,stagger*3.1),0.0,1.0)
	var ward:float=events.get("foe_guard",0.0)
	hesitate=lerpf(hesitate,knock,1.0-exp(-dt*(19.0 if knock>=hesitate else 11.0)))
	var alive:float=1.0-soft(dead)*.93
	phase_prep=prep*alive
	phase_release=strike*alive
	phase_follow=overshoot*alive
	pressure=clampf(maxf(prep,strike),0,1)
	pivot=lerpf(pivot,0.0 if remain>0.0 else ward,1.0-exp(-dt*12.0))
	gain=(1.075 if heavy else .96)+finish.form*.093
	var turn:int=events.get("foe_turns",0)
	handedness=-1.0 if (current in [WEAVE,SWEEP,PULL] and (kind+turn)%2==0) else 1.0
	var seed:=float(kind)*1.381
	beat=sin(t*(1.62 if heavy else 2.46)+seed)*.72+.28*sin(t*4.44+seed*.91)
	yaw=(balance.x*.19+beat*.038*(1.0-pressure))*(1.0-moving*.45)
	finish.kinetics(t,dt,moving,float(events.get("foe_gait",0.0)),stagger,stunned,ward,dead,float(events.get("foe_entry",0.0)),strike,overshoot)
	var fall_profile:Vector2=Finish.FALL[finish.family]
	dead_pitch=finish.falling*fall_profile.y-.17*finish.death_tuck
	dead_roll=finish.falling*fall_profile.x*(1.0 if kind%2==0 else -1.0)
	root_y=finish.falling*.14-finish.death_tuck*.10
	var crouched:=archetype in [CROUCH,CHARGE,CLAW]
	var posture:=Vector3(balance.x*.16, balance.y, .035 if crouched else -.018)*alive
	var prep_offset:Vector3=PREP[current]
	var hit_offset:Vector3=DRIVE[current]
	var impact_bias:=Vector3(1,.93+finish.mass*.07,finish.reach)
	offset=posture+(prep_offset*phase_prep+hit_offset*phase_release+hit_offset*.25*phase_follow)*gain*impact_bias
	offset.x*=handedness
	offset+=finish.load_shift*alive
	offset.z+=.063*hesitate+.057*read_load*(finish.mass-.65)
	offset.y-=.027*hesitate+.037*read_load*finish.mass
	var k:Vector3=Finish.KINETICS[finish.family]
	var now_active:float=(1.0-pressure)*(1.0-dead)
	offset.y+=(-k.x*(finish.stomp*.53+finish.brace*.87)+finish.idle_tide*.012-finish.activation*.081)*now_active
	offset.z+=(finish.brace*.086+finish.activation*.076)*now_active
	offset.y-=finish.death_tuck*.074
	foot_width=.023 if heavy else (-.014 if archetype in [DRAW,WEAVE] else 0.0)
	foot_width+=finish.load_width+.035*phase_prep+.028*phase_release+.021*read_load
	foot_delta=.018*sin(seed)+(.032*phase_prep+.041*phase_release+.019*read_load)*handedness
	build_joint_targets(moving,alive,current)

func twist(v:Vector3) -> Vector3:
	return Vector3(v.x,v.y*handedness,v.z*handedness)

func build_joint_targets(moving:float,alive:float,m:int) -> void:
	var body_pre:Vector3=BODY[m]
	var body_hit:Vector3=FOLLOW[m]
	var pre:Vector3=ARMS[m]
	var rela:Vector3=RELEASE_ARM[m]
	var off:Vector3=OFFHAND[m]
	var relb:Vector3=RELEASE_LEFT[m]
	var charge:=phase_prep*gain
	var fire:=phase_release*gain
	var settle:=phase_follow*gain
	var visc:=beat*.025*alive
	var guard:=.24 if archetype==SHIELD else 0.0
	var ward:float=(guard+.29*soft(pivot/.7))*(1.0-pressure*.83)*alive
	var pose:=twist(body_pre*charge+body_hit*fire+body_hit*.24*settle)
	pose.y*=Finish.TORSION[m]
	pose+=finish.chest_lean+Vector3(.095*read_load*finish.mass,-.075*read_load*handedness,0)
	var aim:Vector3=Vector3(0,-pose.y*.41,-pose.z*.25)+finish.eye_lean
	var skeleton_tilt:=balance.x+.056*beat*(1.0-moving*.66)*(1.0-pressure)
	joints[0]=pose*.34+Vector3(skeleton_tilt*.26,.08*hesitate,hesitate*.06)
	joints[1]=pose*.28+Vector3(skeleton_tilt*.32+hesitate*.15,-.08*hesitate,visc)
	joints[2]=pose*.45+Vector3(skeleton_tilt*.42-hesitate*.31,visc,-.11*hesitate)
	joints[3]=aim*.34
	joints[4]=aim*.66+Vector3(-skeleton_tilt*.51-.15*hesitate, yaw+visc*.32, -visc*.38)
	joints[5]=twist(Vector3(pre.x*.19,pre.y*.17,pre.z*.22)*charge+rela*.09*fire)
	joints[6]=twist(Vector3(off.x*.18,off.y*.13,off.z*.16)*charge+relb*.08*fire)+Vector3(-.07*ward,0,.03*ward)
	# Shoulder coordinates remain unswapped for physically attached weapons; chest and wrist
	# axial rotations provide the reverse sweep, so left shields remain left-handed.
	joints[7]=Vector3(pre.x*charge+rela.x*fire, (pre.y*charge+rela.y*fire)*handedness, pre.z*charge+rela.z*fire)+Vector3(.21*settle+.18*hesitate,.14*ward, -.13*settle-.05*ward)
	joints[8]=Vector3(.59*charge+(.26 if m in [DRAW,THROW] else -.08)*fire+.15*settle, pre.y*.32*charge+rela.y*.31*fire, pre.z*.19*charge+rela.z*.22*fire)
	joints[9]=Vector3(-pre.x*.19*charge+rela.x*.24*fire+.14*settle, (pre.y*.27*charge+rela.y*.37*fire)*handedness,-rela.z*.54*fire)
	joints[10]=Vector3(off.x*charge+relb.x*fire+.82*ward,(off.y*charge+relb.y*fire)*handedness-.32*ward,off.z*charge+relb.z*fire+.18*ward)
	joints[11]=Vector3(.49*charge+.24*fire+.49*ward,off.y*.35*charge+relb.y*.31*fire,off.z*.22*charge+relb.z*.32*fire)
	joints[12]=Vector3(-off.x*.17*charge+relb.x*.16*fire-.20*ward,off.y*.23*charge+relb.y*.26*fire,relb.z*.32*fire+.10*ward)
	var open:Vector2=finish.open_form
	joints[5]+=Vector3(-.05*read_load,open.x*.26,-open.y*.61)
	joints[6]+=Vector3(.04*read_load,-open.x*.26,open.y*.61)
	joints[7]+=Vector3(open.y*.44,open.x*.31,-open.y*.62)
	joints[10]+=Vector3(open.y*.59,-open.x*.37,open.y*.53)
	joints[13]=Vector3(-.15*fire-.08*settle,.34*pose.y,-.11*pose.z)
	joints[14]=Vector3(-.20*settle,.28*pose.y+.041*beat,.22*pose.z)
	joints[15]=Vector3(-.18*settle,.11*pose.y+.050*beat,.30*pose.z)

	# Overlay bustle only before a commitment or after it settles. Leave the
	# contact shoulder, weapon geometry and native directional solver untouched.
	var free_pose:float=(1.0-pressure)*(1.0-finish.falling)
	var p:Vector3=Finish.KINETICS[finish.family]
	var react:Vector3=Finish.REACT[finish.family]
	var gait_load:float=finish.stomp*p.y
	var inhalation:float=finish.idle_tide*p.z
	var plant_load:float=finish.brace
	var wake_load:float=finish.activation
	var flinch_sign:=(-1.0 if kind%2==0 else 1.0)
	joints[0]+=Vector3((plant_load*.15+gait_load*.18+wake_load*.18)*free_pose,0.,gait_load*.15*free_pose)
	joints[1]+=Vector3((inhalation+plant_load*.12)*free_pose,-gait_load*.39*free_pose,0.)
	joints[2]+=Vector3((inhalation*.8+plant_load*.19+finish.startle*react.x)*free_pose,-gait_load*.54*free_pose,finish.startle*react.y*flinch_sign*free_pose)
	joints[4]+=Vector3((-inhalation*.77-finish.startle*react.x-finish.activation*.15)*free_pose,.11*plant_load*free_pose,-.16*finish.startle*flinch_sign*free_pose)
	joints[8].x+=(finish.startle*react.z+plant_load*.18)*free_pose
	joints[11].x+=(finish.startle*react.z+.24*finish.check_guard+plant_load*.15)*free_pose
	joints[10].z+=-.10*finish.check_guard*free_pose
	joints[2].x+=.43*finish.death_tuck
	joints[4].x+=.51*finish.collapse
	joints[7]+=Vector3(.39*finish.death_tuck,-.10*finish.collapse,-.23*finish.collapse)
	joints[10]+=Vector3(.29*finish.death_tuck,.17*finish.collapse,.21*finish.collapse)
	joints[8].x+=.32*finish.collapse
	joints[11].x+=.36*finish.collapse
	joints[13].x+=.10*finish.lag_weight+.18*finish.death_tuck
	joints[14].x+=.21*finish.lag_weight+.32*finish.collapse
	joints[15].x+=.29*finish.lag_weight+.36*finish.collapse


func apply(rig:Node3D,alpha:float,dt:float=.0167) -> void:
	# Keep short anticipatory carry on a fresh move only, never on a contact frame.
	if applied_joints.size()!=KEY.size():
		applied_joints.resize(KEY.size())
		fade_from.resize(KEY.size())
		previous_style=current
	var armed:=prepare_left>.0
	if (previous_style!=current or not previous_armed or previous_hand!=handedness) and prepare_left>.061:
		handover_length=clampf(prepare_left*.37,.034,.114)*finish.tempo(current)
		handover=handover_length
		for i in range(KEY.size()):fade_from[i]=applied_joints[i]
	previous_style=current
	previous_armed=armed
	previous_hand=handedness
	var old_mix:float=soft(handover/handover_length)*soft(prepare_left/.066)
	handover=maxf(0.0,handover-dt) if armed else 0.0
	for i in range(KEY.size()):
		# Read the current frame's base, not last frame's full additive pose.
		var n:String=KEY[i]
		var base:Quaternion=rig.blend[n]
		var visual:=joints[i].lerp(fade_from[i],old_mix)
		applied_joints[i]=visual
		var add:=Basis.from_euler(visual).get_rotation_quaternion()
		var follow_alpha:float=maxf(alpha,.74) if attack_age>=0.0 and attack_age<.065 else alpha
		var result:=base*Quaternion.IDENTITY.slerp(add,follow_alpha)
		rig.skeleton.set_bone_pose_rotation(rig.bones[n],result)

func update_beast(root:Vector3,scale_in_world:float,hint:float,dt:float,teleport_cut:float=1.4) -> void:
	var hop:=Vector3.ZERO
	if has_world:hop=root-previous_world
	if hop.length()>teleport_cut:
		hop=Vector3.ZERO
		creature_steps.reset()
		beast_anchor.clear()
		beast_phase.clear()
		beast_release.clear()
	has_world=true
	previous_world=root
	var world_scale:=maxf(.08,scale_in_world)
	var cycle:=.55 if kind in [46,48] else .77
	var stride:=minf(hop.length()/world_scale,.24)/cycle
	var observed_speed:=hop.length()/world_scale/maxf(dt,.001)
	var beast_duty:float=.65 if kind==54 else (.57 if kind==41 else .67)
	pace=creature_steps.cadence(pace,stride,observed_speed,hint,gait_weight,beast_duty,kind in [48,54],dt,kind!=45,.045 if kind in [46,48,54] else 0.)
	var observed:=clampf(observed_speed/2.0,0,1)
	gait_weight=lerpf(gait_weight,maxf(observed,hint*.73),1.0-exp(-dt*12.0))

func plant(i:int,foot:Vector3,phase:float,stance:float,xf:Transform3D,dt:float,combat:float) -> Vector3:
	while beast_anchor.size()<=i:
		beast_anchor.append(xf*foot)
		beast_phase.append(1.0)
		beast_release.append(0.0)
	var p:=fposmod(phase,1.0)
	var planted:=p<stance
	var position_now:=xf*foot
	if planted and (beast_phase[i]>=stance or p<beast_phase[i]-.07):
		beast_anchor[i]=position_now
	beast_phase[i]=p
	var weight:=soft(p/.10)*soft((stance-p)/.12)*gait_weight*(1.0-combat*.83) if planted else 0.0
	beast_release[i]=lerpf(beast_release[i],weight,1.0-exp(-dt*24.0))
	if not planted:return foot
	var d:=beast_anchor[i]-position_now
	d.y=0.0
	if d.length()>.23:
		beast_anchor[i]=position_now+d.limit_length(.23)
		d=beast_anchor[i]-position_now
	return foot+xf.basis.inverse()*d*beast_release[i]

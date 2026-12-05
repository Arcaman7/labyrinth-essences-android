extends RefCounted
## Compact authored balance/tempo book. Native action, clock, facing and attack flags
## are inputs and never change. Metered blends are used for posture and recovery only.
# mass, forward commitment, phase sternum rise, asymmetry, ankle/stance spacing, gaze.
const BOSSES={
	2:[1.24,.93,-.079,.12,.038,-.105],    # Drowned Knight: low leading shield.
	6:[1.12,1.34,-.063,-.05,.040,.076],  # Sluice Keeper: tripodal ram-like weight.
	11:[.86,.66,.041,.14,.006,.118],     # Bellmaster: chest breath leads a toll.
	14:[1.05,1.06,-.024,-.15,.011,.053], # Tide ward: sideways weight.
	15:[1.18,.84,-.057,.05,.031,-.052],  # Vault sentinel: low anchored ward.
	18:[1.20,.83,.078,.13,.027,-.139],   # Crown: raised chin, late collapse.
	30:[1.28,1.13,-.049,-.11,.043,.023], # Waterworks: torque from hips.
	34:[.92,1.00,.021,.22,.034,.072],    # Collector: moves off centre.
	56:[.98,.83,.067,.25,.041,-.137],    # Thorn Mother: lifted sternum, open branches.
	57:[1.15,1.15,-.025,-.18,.017,0.0],  # Headless rider: counterturned shoulders.
	58:[1.31,1.21,-.062,.05,.046,-.093], # Iron Knight: heel-down, shield engaged.
	59:[.72,.69,.077,-.19,-.015,.17],    # Mirror witch: raised wrist and off-axis eye.
	60:[.89,.81,.024,.10,.003,.121],     # Clockmaker: wrists lead, body follows.
	61:[1.03,.82,.057,-.22,.041,-.19],    # Larkaz: opposite gravity shoulder.
	62:[1.38,1.06,-.091,.17,.061,-.117], # Furnace: heaviest compression.
	63:[1.15,1.08,.015,-.09,.025,.107],  # Siliart: stiff torso, precise narrow recovery.
	64:[1.28,1.19,-.057,.20,.052,-.049], # Cambormer: low hip and wide jaw.
	65:[1.25,1.04,-.037,-.13,.034,.077], # Flower Knight: off-hand protects pivot.
	66:[.76,.81,.032,.24,.003,.147],     # Mirror Usurper: fast reserve, off-axis start.
	67:[1.23,1.13,-.043,-.19,.042,-.13]  # Berthas: backswing falls through ash.
}
const GUARDIANS={
	Vector2i(3,24):[1.13,.96,-.065,.11,.050,-.061],
	Vector2i(13,25):[.81,.78,.062,-.24,.021,.168],
	Vector2i(15,17):[1.29,.83,-.061,.12,.042,-.060],
	Vector2i(15,19):[.93,.71,.034,-.22,.012,.124]
}
const GATHER_END=[.58,.53,.70,.49,.70,.69,.51,.65,.66,.65,.76,.72,.69,.76,.72,.54]
const COMMIT_START=[.65,.71,.76,.69,.82,.81,.69,.72,.70,.79,.80,.79,.73,.81,.76,.70]
const TORSION=[.94,.76,1.12,.62,.65,.81,.83,.59,1.18,.92,1.03,.83,.74,.87,1.04,.69]
# Shared motion language chosen by the job of the creature, not a random wobble.
# root drop, stride torque, idle reach, flinch, guard check, death roll and pitch.
const KINETICS=[
	Vector3(.032,.15,.035), # agile hunter
	Vector3(.051,.11,.025), # weighted plate/club
	Vector3(.017,.13,.048), # deliberate ranged fighter
	Vector3(.014,.064,.071), # planted ritualist
	Vector3(.044,.17,.061), # pitched non-humanoid
]
const REACT=[Vector3(.32,.23,.09),Vector3(.24,.18,.07),Vector3(.28,.29,.12),Vector3(.20,.35,.17),Vector3(.37,.16,.13)]
const FALL=[Vector2(1.38,-.29),Vector2(1.08,-.64),Vector2(1.43,-.31),Vector2(1.20,-.41),Vector2(1.28,-.48)]
var family:=0
var step_state:=0.0
var idle_tide:=0.0
var braking:=0.0
var stomp:=0.0
var startle:=0.0
var check_guard:=0.0
var falling:=0.0
var collapse:=0.0
var death_tuck:=0.0
var release_weight:=0.0
var lag_weight:=0.0
var brace:=0.0
var activation:=0.0
var mass:=1.0
var reach:=1.0
var phase_rise:=0.0
var asymmetry:=0.0
var widen:=0.0
var gaze:=0.0
var form:=0.0
var form_velocity:=0.0
var form_turn:=0.0
var anticipation:=0.0
var settling:=0.0
var raised_form:=0.0
var loaded_form:=0.0
var chest_lean:=Vector3.ZERO
var eye_lean:=Vector3.ZERO
var load_width:=0.0
var load_shift:=Vector3.ZERO
var open_form:=Vector2.ZERO

func configure(kind:int,zone:int,archetype:int,heavy:bool) -> void:
	if kind in [5,16,41,48,54]:family=4
	elif archetype in [4,9]:family=2
	elif archetype in [5,10,11,13]:family=3
	elif heavy or archetype in [2,3,14]:family=1
	else:family=0
	var record:Variant=GUARDIANS.get(Vector2i(kind,zone),BOSSES.get(kind,null))
	if record!=null:
		mass=record[0];reach=record[1];phase_rise=record[2];asymmetry=record[3];widen=record[4];gaze=record[5]
		return
	# Coordinated locomotion families: fearful / armoured / aerial / planted caster.
	mass=1.09 if heavy else (.96+.105*sin(float(kind)*1.59))
	if archetype in [2,3,7]:mass+=.11
	elif archetype in [4,5,9,10]:mass-=.08
	reach=1.0+.14*sin(float(kind)*.81+.21)
	phase_rise=.009*float((kind%3)-1)
	asymmetry=.074*sin(float(kind)*1.17+.59)
	widen=.011 if archetype in [2,3,7] else -.005 if archetype in [4,5,10] else .002
	gaze=.046*cos(float(kind)*1.38)

static func soft_gate(x:float) -> float:
	var a:=clampf(x,0.0,1.0)
	return a*a*(3.0-2.0*a)

func tempo(style:int) -> float:
	return clampf(1.07+(mass-1.0)*.38+(.034 if style in [2,3,8,14] else 0.0),.95,1.25)

func shot(style:int,phase:float) -> Vector3:
	# Two curved constraints: visibly take weight with the heel first; hand opens
	# in the last part. The entire preparation fades to zero exactly at contact.
	var end:float=GATHER_END[style]
	var start:float=COMMIT_START[style]
	var load:float=soft_gate(phase/end)
	var track:float=soft_gate((phase-start)/(1.0-start))
	var incl:=soft_gate(phase/.20)*(1.0-soft_gate((phase-end)/maxf(.05,.93-end)))
	return Vector3(load*(1.0-track),track,incl)

func aftermath(style:int,age:float,length:float) -> Vector2:
	var duration:=maxf(.05,length)*tempo(style)
	var q:=clampf(age/duration,0.0,1.0)
	var release:=1.0-soft_gate(q)
	# Squared work impulse yields tangent continuity at exact impact and at rest.
	var recoil:=sin(clampf(q*1.39,0.0,1.0)*PI)
	return Vector2(release,recoil*recoil*release*(.56+.20*mass))

func response(phase_index:int,swap:bool,wind_hint:float,moving:float,t:float,dt:float) -> void:
	var target:=clampf((float(phase_index)-1.0)*.64,0.0,1.0)
	var w:=8.4 if mass>1.13 else 11.6
	var off:=form-target
	var v:=form_velocity+off*w
	var gain:=exp(-w*dt)
	form=target+(off+v*dt)*gain
	form_velocity=(form_velocity-v*w*dt)*gain
	# A preparatory breath is a separate silhouette cue, not another strike.
	var wanted:=wind_hint if swap else 0.0
	form_turn=lerpf(form_turn,wanted,1.0-exp(-dt*(9.6 if swap else 7.4)))
	var breath:=sin(t*(1.76 if mass>1.12 else 2.45)+asymmetry*11.7)
	raised_form=form*(1.0-.33*moving)
	loaded_form=form_turn*(1.0-.47*moving)
	load_width=widen*(.32+.67*raised_form+.79*loaded_form)
	load_shift=Vector3(asymmetry*(.05+.19*raised_form+.25*loaded_form),phase_rise*(.42+.58*raised_form+.35*loaded_form),(-.035+.035*reach)*raised_form)
	chest_lean=Vector3(-phase_rise*.86*raised_form+gaze*.39*loaded_form,asymmetry*(.14+.24*raised_form+.36*loaded_form),asymmetry*.21*raised_form)
	eye_lean=Vector3(gaze*(.41+.36*raised_form+.56*loaded_form)+breath*.017, -asymmetry*.24*loaded_form, -.037*raised_form*signf(asymmetry))
	open_form=Vector2(asymmetry*(.31+.46*loaded_form),raised_form*(.026+.10*(1.3-mass))+loaded_form*.081)


func kinetics(t:float,dt:float,moving:float,gait:float,hurt:float,stun:float,guard:float,dead:float,entry:float,attack:float,follow:float) -> void:
	var local_dt:=clampf(dt,0.,.083)
	var delta:=moving-step_state
	step_state=lerpf(step_state,moving,1.0-exp(-local_dt*(13.0 if moving>step_state else 8.0)))
	var stopped:=clampf(-delta*3.1,0.,1.)
	braking=lerpf(braking,stopped,1.0-exp(-local_dt*(20.0 if stopped>braking else 8.0)))
	var foot_tick:=absf(sin(gait*TAU))
	stomp=soft_gate((foot_tick-.45)/.55)*step_state
	idle_tide=sin(t*(1.73 if family in [1,3] else 2.19)+asymmetry*8.6)*(1.0-step_state)
	startle=lerpf(startle,soft_gate(maxf(hurt/.22,stun*.62)),1.0-exp(-local_dt*(25. if hurt>.05 else 10.)))
	check_guard=lerpf(check_guard,clampf(guard,0.,1.),1.0-exp(-local_dt*(15. if guard>check_guard else 9.)))
	falling=soft_gate((dead-.09)/.91)
	collapse=soft_gate((dead-.35)/.65)
	death_tuck=sin(PI*clampf(dead,0.,1.))*soft_gate(dead/.26)
	release_weight=attack*attack
	lag_weight=follow*(.70+.30*mass)
	brace=soft_gate(braking/.70)
	activation=clampf(entry,0.,1.)*(1.0-dead)

extends RefCounted
## Additive animation channels for hero rigs only. All collision and strike times stay in Port.
const Fx=preload("res://essence_fx.gd")
const CastPhrase=preload("res://hero_skill_phrase_025.gd")
# cadence, reach, relaxed chest, power foot, asymmetry, casting dominant hand
const PERSONAL=[
	[.84,1.00,0.00,0.00,0.00,1.0], [.78,1.12,-.02,.16,-.05,-1.0],
	[.83,1.07,.06,.10,.04,1.0], [.80,.91,-.06,-.06,.07,0.0],
	[.87,1.18,.08,.23,-.04,-1.0], [.77,.88,-.08,-.08,.09,1.0],
	[.85,.99,.02,.03,-.08,-1.0], [.81,.94,-.03,.04,.05,0.0]
]

# Per-archetype biomechanics: duty, swing lift, stance width, guard bias,
# recoil scale, fall side and collapse tempo. Three visual groups may share
# the rig, never the moving/resting silhouette.
const GAIT=[
	[.630,.147,.130,.018,1.00,-1.,1.00],[.655,.119,.149,-.048,.91,1.,1.11],
	[.640,.140,.136,.030,.94,-1.,.98],[.595,.173,.115,.062,1.09,1.,.90],
	[.672,.113,.156,-.040,.82,1.,1.17],[.579,.175,.112,.049,1.12,-1.,.88],
	[.611,.132,.122,-.031,1.00,-1.,.96],[.605,.144,.139,.034,1.08,1.,1.03]
]
# Per-arm family: shoulders lag in balance recovery after the contact clock,
# not during release/aim. Last value is console-tolerant damping duration.
const AFTER=[
	[.092,.062,.27],[.067,.095,.21],[.081,.059,.26],[.140,.092,.37],
	[.060,.073,.22],[.110,.079,.32],[.076,.090,.26]
]
static func smooth_unit(x:float) -> float:
	var p:=clampf(x,0.,1.)
	return p*p*(3.-2.*p)

static func gait(c:int) -> Array:
	return GAIT[clampi(c,0,7)]

# Sharp chest response, then head/limbs follow, before a brief brace.
static func impact_pose(c:int,age:float) -> Vector3:
	if age<0.0 or age>.32:return Vector3.ZERO
	var p:=gait(c)
	var hit:=smooth_unit(age/.044)*(1.-smooth_unit((age-.05)/.174))
	var brace:=smooth_unit((age-.040)/.072)*(1.-smooth_unit((age-.133)/.170))
	var rattle:=smooth_unit((age-.026)/.035)*(1.-smooth_unit((age-.09)/.18))
	return Vector3(hit,brace,rattle)*float(p[4])

# Native death value remains the clock. Fold at the knee while the root is
# still nearly upright; then catch the weight on the shoulder and settle.
static func collapse(c:int,f:float) -> Vector4:
	var p:=gait(c)
	var t:=clampf(f,0.,1.)
	var delay:float=(float(p[6])-1.)*.22
	var knee:=smooth_unit((t-.02)/(.42+delay))
	var tip:=smooth_unit((t-.24-delay)/(.73-delay))
	var ground:=smooth_unit((t-.72)/.28)
	return Vector4(knee*(1.-tip*.78),tip,ground,float(p[5]))

# Post-impact body counterweight; no hidden slowdown, delay or new collision.
static func after_pose(weapon:int,age:float,hit:float) -> Vector2:
	if weapon<0 or weapon>6 or age<=hit:return Vector2.ZERO
	var t:=age-hit
	var p:Array=AFTER[weapon]
	var carry:=smooth_unit(t/.058)*(1.-smooth_unit((t-.073)/float(p[2])))
	var settle:=smooth_unit((t-.073)/.083)*(1.-smooth_unit((t-.155)/float(p[2])))
	return Vector2(carry*float(p[0]),settle*float(p[1]))

# Native socket descriptions distinguish placed/targeted moves from self buffs,
# remote puppet detonations and arm's-length pulses. Same IDs as SocketLoadout.
# Guard and summoner exceptions retain their individual gestures but no aim snap.
const DIRECTED_CAST_MASK=[215,223,122,255,183,254,255,146]

static func aims_cast(h:int,id:int,age:float) -> bool:
	return id>=0 and id<8 and age>=0.0 and age<Fx.LENGTH[id]*.78 and (DIRECTED_CAST_MASK[clampi(h,0,7)]&(1<<id))!=0

static func record(i:int) -> Array:
	return PERSONAL[clampi(i,0,7)]

static func motion(class_id:int,w:int,s:Vector4,age:float,ability:int,form:int) -> Array[Vector3]:
	var p:Array=record(class_id)
	var b:=Vector3.ZERO
	var r:=Vector3.ZERO
	var l:=Vector3.ZERO
	var head:=Vector3.ZERO
	var wrist:=Vector3.ZERO
	# Recover naturally rather than mirror the angle of the elbow through impact.
	match w:
		0,1,2:
			if class_id!=0:
				b=Vector3(0.,p[1]*(s.y*.18-s.x*.15),p[3]*s.x)
				r=Vector3(-.26*s.x+.12*s.y,.19*s.y-.15*s.x,-.14*s.x)
				l=Vector3(.34*s.y,-.11*s.x,.08*s.y)
				wrist=Vector3(.14*s.y,.27*s.y-.22*s.x,-.12*s.x)
		3:
			b=Vector3(0.,.10*s.y,-.15*s.x)
			r=Vector3(.20*s.x-.27*s.y,-.23*s.x,.21*s.x-.17*s.y)
			l=Vector3(.27*s.x-.25*s.y,.13*s.x,-.13*s.x-.14*s.y)
			wrist=Vector3(.22*s.x,.20*s.y,-.14*s.y)
		4:
			b=Vector3(0.,.36*s.x-.114*s.y,-.12*s.x)
			r=Vector3(-.23*s.x+.15*s.z,.36*s.x-.15*s.y,-.30*s.x)
			l=Vector3(.30*s.x-.13*s.y,-.44*s.x+.20*s.y,.29*s.x)
			head=Vector3(-.08*s.x,-.22*s.x,.11*s.x)
			wrist=Vector3(-.26*s.x,-.31*s.x+.38*s.y,.18*s.z)
		5:
			b=Vector3(0.,-.27*s.x+.29*s.y,.15*s.x)
			r=Vector3(-.34*s.x+.11*s.y,.16*s.y,.20*s.x)
			l=Vector3(.27*s.x+.24*s.y,-.12*s.y,-.22*s.x)
			wrist=Vector3(.34*s.x-.16*s.y,.22*s.y,-.19*s.y)
		6:
			b=Vector3(0.,.39*s.x-.22*s.y,.24*s.x)
			r=Vector3(.13*s.x-.13*s.y,.34*s.x+.28*s.y,.34*s.x)
			l=Vector3(.16*s.y,-.16*s.x,.16*s.y)
			wrist=Vector3(.32*s.y,-.23*s.x+.29*s.y,-.32*s.x)
	var phrase:=CastPhrase.motion(class_id,ability,form,age,float(p[5]))
	b+=phrase[0];r+=phrase[1];l+=phrase[2];head+=phrase[3];wrist+=phrase[4]
	return [b,r,l,head,wrist]

# Finger/forearm, forehand and support shoulder lag behind the torso in recovery.
# Seven weapon families retain their native timings and separate silhouettes.
static func joint_finish(h:int,weapon:int,event:Vector4,step:float,traverse:Vector3,flinch:float,evade:float) -> Array[Vector3]:
	var load:=event.x;var contact:=event.y;var tail:=event.z
	var torso:=.67 if h in [3,5,6] else 1.0
	var lead:=.83 if h in [1,4,7] else 1.0
	var reach:=Vector3.ZERO
	var draw:=Vector3.ZERO
	var thumb:=Vector3.ZERO
	var shoulder:=Vector3.ZERO
	match weapon:
		0: # one-handed cut, support hand counterbalances
			reach=Vector3(-.12*load+.22*tail, -.14*load+.21*contact, -.12*contact)
			draw=Vector3(.28*load+.21*tail,-.08*contact,.10*tail)
			thumb=Vector3(.14*load-.07*contact,.07*tail,-.13*contact)
		1: # short blades: elbows stay close and transfer lead
			reach=Vector3(.19*load-.12*contact,.22*contact,-.16*load+.09*tail)
			draw=Vector3(.30*load+.11*contact,-.22*load,.19*contact)
			thumb=Vector3(.17*load,-.19*contact,.14*tail)
		2: # shaft guides with the leading hand
			reach=Vector3(.19*load-.14*contact,.18*load-.08*contact,-.13*tail)
			draw=Vector3(.35*load-.14*contact,.19*contact,-.22*load-.07*tail)
			shoulder=Vector3(-.13*load,.14*contact,-.14*load)
		3: # heavy head settles after the handle stops
			reach=Vector3(.24*load+.37*tail,-.19*load,.16*tail)
			draw=Vector3(.25*load+.28*tail,.18*load,-.18*contact)
			thumb=Vector3(.22*tail,-.18*load,.14*contact)
			shoulder=Vector3(-.16*load,.13*tail,.18*load)
		4: # bow draw, release and restrained follow-through
			reach=Vector3(.29*load-.16*contact,.27*load-.09*tail,.24*load)
			draw=Vector3(.46*load-.24*contact,-.22*load-.18*contact,.17*load)
			thumb=Vector3(-.16*load+.24*contact,.18*contact,-.23*load)
			shoulder=Vector3(-.20*load,.21*load,.09*tail)
		5: # suspended censer leads with the elbow, then settles
			reach=Vector3(.24*tail,.14*load,-.24*contact)
			draw=Vector3(.31*load+.17*tail,-.16*tail,.17*load)
			thumb=Vector3(-.19*tail,.13*contact,.19*tail)
		6: # sling coils and pronates as it releases
			reach=Vector3(.16*load-.18*contact,.22*load+.17*tail,.19*load-.17*contact)
			draw=Vector3(.22*load-.11*tail,-.08*contact,-.13*load)
			thumb=Vector3(.17*contact,-.20*load+.12*tail,.14*load)
	reach+=Vector3(.12*flinch+.16*evade, traverse.x*.041*step,-.08*evade)
	draw+=Vector3(.18*flinch+.16*evade, traverse.x*.055*step,.06*evade)
	return [reach*lead,draw*torso,thumb,shoulder]

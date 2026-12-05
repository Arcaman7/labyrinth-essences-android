extends RefCounted
## Physical silhouette, not cast authority. Native poseCast clock starts on
## dispatch, so these attacks open with a quick accent and read in the release /
## reaction, never delay the already-resolved effect for a cosmetic windup.
## pose_extra[2] is a native branch, not necessarily a primary skill's morph.
enum {PLANT,SWEEP,DRAW,WARD,FAN,STAB,HAUL,CUT,FLARE,GLANCE,CROSS,STEP,TURN,RING,CHIME,POINT,CALL,MARIONETTE,RECALL,SHOVE,SHIVER,CLICK}
# Per slot authoring: gesture, dominant side (+ weapon / - off-hand), lift and extent.
# The same named gesture can articulate another height, arm and reach without new nodes.
const PHRASES=[
	[Vector4(PLANT,1,-.38,.83),Vector4(SWEEP,1,-.43,1.12),Vector4(POINT,-1,-.45,.95),Vector4(FLARE,1,.65,1.05),Vector4(RECALL,1,.33,.80),Vector4(DRAW,-1,.29,.80),Vector4(RING,1,.67,1.14),Vector4(STEP,-1,-.35,1.0)],
	[Vector4(CUT,-1,-.40,1.04),Vector4(WARD,-1,.16,1.13),Vector4(FAN,1,-.24,.90),Vector4(SHIVER,-1,-.41,1.03),Vector4(STAB,1,.15,1.17),Vector4(SHOVE,-1,-.10,.99),Vector4(FLARE,1,.68,.91),Vector4(CLICK,-1,.55,.88)],
	[Vector4(WARD,1,.34,.80),Vector4(STAB,1,.11,.99),Vector4(RING,1,.15,1.02),Vector4(FAN,-1,.55,1.23),Vector4(STAB,-1,.63,.94),Vector4(SHOVE,1,.25,1.12),Vector4(STEP,1,-.44,1.13),Vector4(RING,-1,.73,.92)],
	[Vector4(CROSS,1,.17,.91),Vector4(HAUL,-1,.38,.99),Vector4(HAUL,1,-.35,1.18),Vector4(CUT,-1,.38,1.12),Vector4(POINT,1,.62,1.03),Vector4(DRAW,-1,-.19,1.14),Vector4(STEP,1,.21,.92),Vector4(SWEEP,-1,.71,.99)],
	[Vector4(CHIME,-1,.65,1.04),Vector4(SHOVE,1,-.19,1.16),Vector4(POINT,-1,.23,1.04),Vector4(CHIME,1,.72,1.16),Vector4(SWEEP,-1,.16,1.08),Vector4(CUT,1,.41,1.0),Vector4(WARD,-1,.48,1.17),Vector4(TURN,-1,.31,.89)],
	[Vector4(GLANCE,1,-.20,.95),Vector4(CUT,1,.33,1.07),Vector4(PLANT,-1,.29,.91),Vector4(CROSS,1,.38,1.09),Vector4(STEP,1,-.66,1.18),Vector4(HAUL,1,-.17,.97),Vector4(TURN,-1,-.13,1.15),Vector4(CROSS,-1,.75,.98)],
	[Vector4(TURN,-1,.62,1.06),Vector4(FAN,1,.60,.94),Vector4(CLICK,1,.39,1.14),Vector4(STAB,-1,.52,1.24),Vector4(STAB,1,.74,1.21),Vector4(CROSS,-1,.53,1.08),Vector4(TURN,1,.38,1.12),Vector4(FAN,-1,.70,1.18)],
	[Vector4(CALL,1,-.47,1.08),Vector4(MARIONETTE,-1,.48,.96),Vector4(HAUL,1,.53,1.05),Vector4(RING,-1,.05,1.20),Vector4(POINT,1,-.14,1.27),Vector4(WARD,-1,.12,.87),Vector4(MARIONETTE,1,.77,1.17),Vector4(CALL,-1,.18,1.15)]
]
const LENGTH=[.53,.61,.48,.51,.60,.44,.58,.61]

static func dominant_joint(h:int,id:int) -> String:
	return "hand_r" if PHRASES[clampi(h,0,7)][clampi(id,0,7)].y>0.0 else "hand_l"

static func active(id:int,age:float) -> bool:
	return id>=0 and id<8 and age>=0.0 and age<LENGTH[id]

static func soft(t:float) -> float:
	var p:=clampf(t,0.0,1.0)
	return p*p*(3.0-2.0*p)

static func arc(t:float,a:float,b:float,c:float) -> float:
	return soft((t-a)/(b-a))*(1.0-soft((t-b)/(c-b)))

static func motion(class_id:int,id:int,form:int,age:float,preference:float=0.) -> Array[Vector3]:
	var b:=Vector3.ZERO
	var r:=Vector3.ZERO
	var l:=Vector3.ZERO
	var h:=Vector3.ZERO
	var w:=Vector3.ZERO
	if not active(id,age):return [b,r,l,h,w]
	var row:Vector4=PHRASES[clampi(class_id,0,7)][id]
	var t:float=age/LENGTH[id]
	var hand_sign:=row.y
	var vertical:=row.z
	var extent:=row.w
	# Short accents shift their crest slightly with the gesture; all use the same
	# native start and recovery bounds. Later beats are deliberately weaker.
	var k:=int(row.x)
	var load_in:=arc(t,0.,.130 if k in [CLICK,CHIME,POINT] else .18,.40)
	var out:=arc(t,.052,.25 if k in [STAB,SWEEP,CUT,CLICK] else .33,.73)
	var finish:=arc(t,.21,.54 if k in [FAN,RING,CHIME,SHIVER] else .48,1.0)
	var spin:=out-.55*finish
	var hand:=Vector3.ZERO
	var aid:=Vector3.ZERO
	match k:
		PLANT: # set down, hold centre while the supporting palm comes back
			b=Vector3(.34*out-.10*load_in,.16*spin,-.08*finish)
			hand=Vector3(-.72*out+.32*finish,.20*load_in,.25*out)
			aid=Vector3(.21*load_in+.28*finish,-.12*out,-.17*out)
		SWEEP: # draw a stripe; the elbow follows the hand
			b=Vector3(.05*out,.39*spin-.31*load_in,.10*out)
			hand=Vector3(-.24*load_in-.40*out+.38*finish,-.44*load_in+.56*spin,.20*out+.26*finish)
			aid=Vector3(.28*load_in+.38*out,-.15*spin,-.25*load_in)
		DRAW: # gather and compress into the chest
			b=Vector3(-.16*load_in+.10*finish,-.16*spin,.11*out)
			hand=Vector3(-.42*load_in+.70*out,-.32*out,.34*load_in+.58*finish)
			aid=Vector3(-.47*load_in+.53*out,.19*out,-.29*finish)
		WARD: # separate elbows but do not reach like a strike
			b=Vector3(.17*out,-.08*spin,-.18*load_in)
			hand=Vector3(.49*load_in+.56*out,.44*load_in-.18*out,.42*finish)
			aid=Vector3(.38*load_in+.52*out,-.38*load_in+.15*out,.25*finish)
		FAN: # open tall, then unfold in a wide edge
			b=Vector3(-.11*load_in-.11*out,.25*spin,.11*finish)
			hand=Vector3(.37*load_in-.33*out,-.26*load_in+.63*spin,.41*out)
			aid=Vector3(.27*load_in-.26*out,-.55*spin,-.23*finish)
		STAB: # horizontal arm spear, brace behind it
			b=Vector3(.09*out,.34*spin-.30*load_in,.16*load_in)
			hand=Vector3(.30*load_in-.70*out,.25*load_in+.31*spin,-.22*out)
			aid=Vector3(.44*out,.17*load_in,-.20*finish)
		HAUL: # opposite hand catches tension, then both draw in
			b=Vector3(-.31*out,.19*load_in-.12*finish,-.15*spin)
			hand=Vector3(-.45*load_in+.63*out,-.43*spin,.32*out)
			aid=Vector3(-.16*load_in+.39*finish,-.22*out,-.16*load_in-.28*finish)
		CUT: # crease and sever low across the body
			b=Vector3(.22*out,.50*spin-.34*load_in,-.13*out)
			hand=Vector3(-.31*load_in+.22*out,-.52*load_in+.58*spin,.24*finish)
			aid=Vector3(.25*load_in,-.39*out,-.11*finish)
		FLARE: # rise under the weight; opening palms trace upward
			b=Vector3(.14*load_in-.20*out,.08*spin,.09*load_in)
			hand=Vector3(.81*out-.27*finish,.32*load_in,.45*out)
			aid=Vector3(.64*out-.23*finish,-.27*load_in,-.22*out)
		GLANCE: # send a double with a short look over the shoulder
			b=Vector3(-.09*out,-.42*spin,.12*load_in)
			hand=Vector3(.12*load_in-.33*finish,.46*out,.18*finish)
			aid=Vector3(-.28*out,-.31*spin,-.21*out)
		CROSS: # diagonals cross quickly, then hands separate
			b=Vector3(.15*load_in-.12*out,.38*spin,-.15*finish)
			hand=Vector3(.31*load_in-.51*out,-.65*load_in+.46*finish,.27*out)
			aid=Vector3(-.44*out,-.51*load_in+.32*finish,-.24*finish)
		STEP: # visually bow into shift; position comes only from native
			b=Vector3(.37*out-.22*finish,.29*load_in-.37*spin,.30*out)
			hand=Vector3(.43*out,.31*finish,.24*load_in)
			aid=Vector3(-.60*out,.20*load_in,-.31*finish)
		TURN: # handle sweeps like a gate; body winds and releases the hold
			b=Vector3(-.19*out,-.58*load_in+.47*spin,.12*finish)
			hand=Vector3(.33*out,-.64*load_in+.43*out,.34*finish)
			aid=Vector3(.42*load_in-.31*out,-.41*finish,-.22*out)
		RING: # radial opening and palms settle at different times
			b=Vector3(.19*load_in-.13*out,.17*spin,.11*finish)
			hand=Vector3(.58*out,.50*load_in-.18*finish,.53*out)
			aid=Vector3(.50*out+.11*finish,-.44*load_in+.16*finish,-.36*out)
		CHIME: # suspended bell takes a stronger second weighted beat
			b=Vector3(.27*out-.13*finish,-.27*load_in+.32*spin,.12*out)
			hand=Vector3(.62*load_in-.57*out+.48*finish,.31*spin,.44*load_in-.30*finish)
			aid=Vector3(.27*load_in+.19*finish,-.30*out,-.17*load_in)
		POINT: # an indicated target, finger follows after shoulder stops
			b=Vector3(.19*out,.22*load_in-.19*finish,-.06*spin)
			hand=Vector3(-.52*out-.25*load_in,.44*out,-.29*finish)
			aid=Vector3(.36*load_in,-.16*finish,-.17*out)
		CALL: # cloth and elbows lift hands from a low bowl
			b=Vector3(.24*load_in-.29*out,.12*spin,.12*finish)
			hand=Vector3(-.52*load_in+.73*out,.37*load_in,.27*out+.15*finish)
			aid=Vector3(-.36*load_in+.61*out,-.34*load_in,-.33*out)
		MARIONETTE: # one elbow answers the other in the trailing beat
			b=Vector3(.09*out,-.28*load_in+.36*finish,.16*spin)
			hand=Vector3(.63*out-.34*finish,.24*finish,.39*load_in)
			aid=Vector3(.45*finish-.21*out,-.32*spin,-.27*out)
		RECALL: # lift lantern, then collect with the free hand
			b=Vector3(-.16*load_in+.31*out,.38*spin,-.13*out)
			hand=Vector3(.63*load_in-.36*out,.20*finish,.31*out)
			aid=Vector3(-.38*out-.28*finish,-.31*load_in,-.29*out)
		SHOVE: # weight-driven single hit with the rear arm countering
			b=Vector3(.25*out,.43*spin-.25*load_in,-.08*finish)
			hand=Vector3(.31*load_in-.57*out,.36*spin,.40*out)
			aid=Vector3(.41*load_in+.21*out,-.21*finish,-.33*load_in)
		SHIVER: # low crack ripples upward from hips, small second stress
			b=Vector3(.21*load_in-.28*out,.11*spin+.24*finish,-.19*out)
			hand=Vector3(-.32*out+.40*finish,.36*out,.42*finish)
			aid=Vector3(.14*load_in-.41*out,-.26*out,-.37*finish)
		CLICK: # pinch, prepared wrist, small snap without arm windmilling
			b=Vector3(.11*out,.27*spin-.15*load_in,-.10*out)
			hand=Vector3(.44*load_in-.61*out,.25*finish,.53*load_in-.29*out)
			aid=Vector3(.26*load_in,-.29*out,-.17*finish)
	b.y*=hand_sign
	b.z*=hand_sign
	var flavor:=clampi(form,-1,3)
	var shade:float=(float(flavor)-.5)
	b*=extent
	b.x+=vertical*(.045*load_in-.10*out)
	h=Vector3(.14*load_in-.22*out-vertical*.16*out,-b.y*.31-hand_sign*.095*finish,-.12*b.z)
	hand.x+=vertical*(.28*out+.14*load_in)
	hand.z+=shade*.045*finish
	aid.x+=shade*.035*load_in
	aid.y+=vertical*.10*out
	if hand_sign>0.0:
		r=hand*extent
		l=Vector3(aid.x,-absf(aid.y),-absf(aid.z))*extent
	else:
		r=aid*extent
		l=Vector3(hand.x,-hand.y,-hand.z)*extent
	var form_w:Vector3=[Vector3.ZERO,Vector3(.06,.03,-.08),Vector3(-.06,.08,.07),Vector3(.08,-.06,-.045),Vector3(-.08,-.045,.07)][flavor+1]
	w=Vector3((-.22*load_in+.33*out-.13*finish)*(1. if hand_sign>0 else .44),.31*spin*hand_sign,.18*vertical*out)+form_w*(out+.24*finish)
	r*=1.0+.06*preference
	l*=1.0-.06*preference
	return [b,r,l,h,w]

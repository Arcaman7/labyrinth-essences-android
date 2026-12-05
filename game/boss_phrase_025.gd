extends RefCounted
## Secondary assembly rhythm for elite headpieces and back-slot ornaments.
## This is staged weight and delay, not a second attack or animated collider.
## Every replaceable art node stays attached to its original skeletal slot.
const TAIL:=0.39
const CACHE:=&"boss_phrase_art_025"
# Each encounter's authored pitch/yaw/roll, vertical travel, and damped settle.
# Positive directions are attachment-local. Heavy armors settle quickly on
# impact; floating mirrors and relics overshoot with a visibly slower return.
const BOOK={
	2:Vector4(.71,-.25,-.27,.53),    # Drowned Knight, low crown.
	6:Vector4(.80,.12,.19,.61),      # Sluice Keeper, driven ring.
	11:Vector4(-.47,.36,-.22,.92),   # Bellmaster, swinging bell relic.
	14:Vector4(.54,-.74,.34,.65),    # Tide ward, crosscurrent.
	15:Vector4(.43,.21,-.37,.46),    # Stone/Vault sentinel, restrained ridge.
	18:Vector4(-.55,-.56,.25,.78),   # Hollow Crown, delayed crest.
	30:Vector4(.45,-.66,-.24,.67),   # Waterworks, geared rotation.
	34:Vector4(-.44,.78,.37,.87),    # Collector, opposing shoulder.
	56:Vector4(-.76,.29,-.39,.83),   # Thorn Mother, opening branches.
	57:Vector4(.26,-.53,.61,.88),    # Dullahan, slung relic.
	58:Vector4(.83,-.25,-.17,.43),   # Iron Knight, hard-set steel.
	59:Vector4(-.32,.93,-.62,.94),   # Mirara, shallow, wide reflections.
	60:Vector4(.20,.73,.41,.69),     # Clockmaker, pinion lead.
	61:Vector4(-.59,-.84,.50,.96),   # Larkaz, suspension.
	62:Vector4(.95,.12,-.33,.56),    # Furnace, heavy downward impact.
	63:Vector4(.56,.47,.19,.48),     # Siliart, brittle pinned crown.
	64:Vector4(-.76,.38,-.37,.91),   # Cambormer, long mantle delay.
	65:Vector4(.61,-.58,.36,.53),    # Flower Knight, diagonal check.
	66:Vector4(-.21,.86,.63,.88),    # Mirror Usurper, opposite echo.
	67:Vector4(.66,-.39,-.61,.76),   # Berthas, heavy ash settle.
	103:Vector4(-.34,.66,-.32,.92),  # Secret reliquary.
	113:Vector4(.63,-.44,.42,.71),   # Secret buckler.
	115:Vector4(-.63,.37,.72,.95),   # Luminous hidden guardian.
}
# Canonical native deep patterns 0–31 (older patterns use appropriately
# ordered row by their native ID). This shapes distinct roll, pause and rise.
const BEAT=[
	Vector3(-.26,.55,.42), Vector3(.29,.92,.19), Vector3(-.58,.31,.76), Vector3(.82,.22,-.31),
	Vector3(.29,-.20,.67), Vector3(-.22,.67,.91), Vector3(.54,.87,.16), Vector3(.89,.18,-.21),
	Vector3(.96,.41,-.43), Vector3(.77,-.32,-.33), Vector3(-.44,.23,.69), Vector3(-.20,.88,.44),
	Vector3(-.69,.40,.83), Vector3(-.42,-.57,.79), Vector3(.31,-.82,.38), Vector3(-.61,.56,.27),
	Vector3(.61,.35,.60), Vector3(.38,.93,.35), Vector3(.52,-.30,.58), Vector3(.67,-.39,-.40),
	Vector3(.35,.52,.79), Vector3(-.51,-.08,.90), Vector3(.36,-.90,.47), Vector3(.97,.36,.11),
	Vector3(-.31,-.69,.33), Vector3(.85,-.42,-.47), Vector3(-.71,.01,.77), Vector3(-.28,.96,.78),
	Vector3(.32,-.67,.59), Vector3(-.40,.75,.49), Vector3(.76,.56,-.56), Vector3(.49,-.80,.46),
]

static func key(kind:int,zone:int) -> int:
	if (kind==3 and zone==24) or (kind==13 and zone==25) or (kind==15 and zone==19):
		return kind+100
	return kind

static func soft(x:float) -> float:
	var a:=clampf(x,0.0,1.0)
	return a*a*(3.0-2.0*a)

static func envelope(p:Vector4,action:Vector3,e:Array,t:float,fallen:float) -> Vector4:
	var left:=maxf(0.0,float(e[8]))
	var stamp:=float(e[10])
	var age:=t-stamp
	var moving:=clampf(float(e[12]),0.0,1.0)
	var hit:=clampf(float(e[13])/.22,0.0,1.0)
	var phase:=clampf(float(e[14])-1.0,0.0,2.0)*.20
	var turns:=float(e[20]) if e.size()>=23 else 0.0
	var stun:=clampf(float(e[21])*2.4,0.0,1.0) if e.size()>=23 else 0.0
	var guard:=clampf(float(e[22]),0.0,1.0) if e.size()>=23 else 0.0
	var charge:=0.0
	var trail:=0.0
	if left>.00001:
		var progress:=1.0-clampf(left/maxf(.05,maxf(left,float(e[9]))),0.0,1.0)
		# Take the load then aim. At native stamp both sides meet at the same value.
		charge=.54*soft(progress/.52)+(.37+absf(action.x)*.18)*sin(progress*PI)*soft(progress/.19)
	elif stamp>0.0 and age>=-.00001 and age<TAIL*(.70+p.w*.63):
		var life:=clampf(age/(TAIL*(.70+p.w*.63)),0.0,1.0)
		charge=.54*(1.0-soft(life))
		trail=sin(life*TAU)*(1.0-soft(life))*(.36+.56*p.w)
	var breathing:=sin(t*(1.40+p.w*.73)+p.y*6.4)
	var step:=sin(float(e[11])*(1.05+p.w*.10)+.42)*moving
	var alive:=1.0-soft(fallen)
	var arrested:=1.0-.65*stun
	var pitch:float=p.x*(.092*charge+.067*trail*action.x+.027*step*arrested)+.035*hit*(.5+.25*p.w)+.024*guard*p.x
	var yaw:float=p.y*(.105*charge+.054*trail*action.y+.018*breathing)*arrested+.032*charge*action.y
	var roll:float=p.z*(.091*charge-.073*trail+.024*step*arrested)+.025*hit*p.y
	var rise:float=(.008*breathing+.025*phase+.046*action.z*charge+.022*trail+.009*guard)*p.w
	# On phase-turn windups the crown leans, without changing body or grapple.
	var transition:=clampf(absf(turns),0.0,1.0)
	if transition>0.0 and left>0.0:
		roll+=.015*p.z*charge*transition
		rise+=.016*charge*phase
	return Vector4(pitch*alive,yaw*alive,roll*alive,rise*alive)

static func phrase(kind:int,zone:int,e:Array,t:float,fallen:float) -> Vector4:
	var k:=key(kind,zone)
	var pr:Vector4=BOOK.get(k,Vector4(.42,.26,-.30,.69))
	var native:=int(e[19]) if e.size()>=23 else 0
	return envelope(pr,BEAT[posmod(native,BEAT.size())],e,t,fallen)

static func art(a:Node3D) -> Array:
	if a.has_meta(CACHE):return a.get_meta(CACHE)
	var records:Array=[]
	var f:Node3D=a.figure
	if is_instance_valid(f):
		for slot in [f.head_slot,f.back_slot]:
			for child in slot.get_children():
				if child is MeshInstance3D and String(child.name).begins_with("FoeArt_"):
					records.append([child,child.transform,slot==f.head_slot])
	a.set_meta(CACHE,records)
	return records

static func local_motion(sample:Vector4,is_head:bool) -> Transform3D:
	# Rotation-only on helmet profile around head center. Back-slot ornament
	# delays in the opposite direction and uses sub-centimetric drift.
	if is_head:
		return Transform3D(Basis.from_euler(Vector3(sample.x*.64,sample.y*.72,sample.z*.74)),Vector3(0,sample.w*.35,0))
	return Transform3D(Basis.from_euler(Vector3(-sample.x*.48,sample.y*.55,-sample.z*.64)),Vector3(sample.z*.048,-sample.w*.43,sample.x*.051))

static func present(a:Node3D,e:Array,t:float,fallen:float) -> void:
	if not a.boss or a.is_hero or e.size()<15:return
	var motion:=phrase(a.actor_kind,a.visual_zone,e,t,fallen)
	for row in art(a):
		if not is_instance_valid(row[0]):continue
		var element:Node3D=row[0]
		var rest:Transform3D=row[1]
		element.transform=rest*local_motion(motion,bool(row[2]))

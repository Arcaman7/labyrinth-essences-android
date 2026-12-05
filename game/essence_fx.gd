extends Node3D
## Presentation only: coordinates, phase and authoritative radius come from Port.
const U:=.021
const FX=preload("res://essence_fx.gdshader")
const Phrase=preload("res://hero_skill_phrase_025.gd")
const HUES=["f6ad63","e8d7ad","80c7d4","d68fa9","a89bd9","71c7af","b1d185","c8a576"]
const MASTER=["ddb17b","71c3a6","91bbdb","c49cda"]
# Secondary material hues (not eight brightness shifts): coal/andiron,
# brine/ivory, glass/silver, thread/berry, bell/bronze, ghost/mint,
# reed/copper, wet clay/pale ochre.
const ALLOY=["c05e38","b8dcce","d5e8f4","efd0d0","e4b26e","a9c5db","e6cc83","9fc7bf"]
const SKIN=[4,5,6,7,5,7,6,4]
# Four authored beats per class twice: onset shape, spread, phase skew and
# settling cadence. Distinct trajectories remain visible in monochrome.
const SIGNATURE=[
	[0,6,9,2,4,11,1,7], [5,3,7,10,8,2,6,0],
	[7,1,5,9,10,4,0,6], [3,0,8,6,5,11,2,9],
	[6,10,4,1,7,0,8,3], [8,2,10,5,0,7,3,11],
	[2,8,1,4,6,9,7,5], [10,5,3,0,1,6,9,8]
]
# Native skill gestures, not generic recolouring: stream, ember, petal, shift,
# barrier, cut, weave, mark, fan, focus, turn, orbit, rising pillar and glass.
const GRAMMAR=[
	[12,0,0,1,0,4,8,3], [5,4,8,9,9,11,6,13],
	[4,3,4,8,9,8,3,11], [6,6,6,5,6,6,3,10],
	[7,8,7,1,6,8,4,6], [3,5,12,5,3,7,3,5],
	[10,8,0,9,9,6,10,6], [12,10,6,1,9,4,6,12]
]
const LENGTH=Phrase.LENGTH
const CAP:=52
var pool:Array[MeshInstance3D]=[]
var common:ShaderMaterial
var pool_mats:Array[ShaderMaterial]=[]
var mesh_cache:Array[Dictionary]=[]
var builds:int=0
var vertex_updates:int=0
var htrail:Array[Vector3]=[]
var used:=0
var hero_stamp:float=-10000.0
var hit_stamps:Dictionary={}
var bursts:Array=[]
var last_time:float=-1.
var last_health:float=-1.
var last_pose:int=-1
var basis_camera:=Vector3(0,.63,.78)
var generated:=0
var max_used:=0

func _ready() -> void:
	common=ShaderMaterial.new()
	common.shader=FX

static func family(h:int,id:int) -> int:
	return GRAMMAR[clampi(h,0,7)][clampi(id,0,7)]

static func soft(v:float) -> float:
	var x:=clampf(v,0,1)
	return x*x*(3.0-2.0*x)

static func curve(age:float) -> Vector3:
	var t:=clampf(age,0,1)
	return Vector3(soft(t/.31)*(1.0-soft((t-.35)/.22)),soft((t-.23)/.25)*(1.0-soft((t-.55)/.43)),soft((t-.41)/.31)*(1.0-soft((t-.73)/.26)))

func point(a:Array,i:int) -> Vector3:
	return Vector3(float(a[i])*U,0,float(a[i+1])*U)

func heading(t:float) -> Vector3:
	return Vector3(cos(t),0,sin(t))

func node() -> MeshInstance3D:
	if used>=CAP:return null
	if used>=pool.size():
		var g:=MeshInstance3D.new()
		var mat:=common.duplicate() as ShaderMaterial
		g.material_override=mat
		pool_mats.append(mat)
		mesh_cache.append({})
		g.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g);pool.append(g)
	var out:=pool[used]
	used+=1;out.visible=true
	return out

func ribbon(line:PackedVector3Array,width:float,t:int,c:Color,alpha:float,phase:float,vertical:bool=false) -> void:
	if line.size()<2 or alpha<.014 or used>=CAP:return
	var xy:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for i in range(line.size()):
		var p:=line[i]
		var tang:=line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]
		var side:=tang.cross(basis_camera if vertical else Vector3.UP).normalized()
		if side.length_squared()<.1:side=tang.cross(Vector3.RIGHT).normalized()
		var q:=float(i)/float(line.size()-1)
		var fat:=width*(.36+.64*sin(PI*q))
		xy.append(p-side*fat);xy.append(p+side*fat)
		uv.append(Vector2(q,0));uv.append(Vector2(q,1))
		if i<line.size()-1:
			var j:=i*2
			idx.append_array(PackedInt32Array([j,j+2,j+1,j+1,j+2,j+3]))
	submit(xy,uv,idx,t,c,alpha,phase)

func submit(verts:PackedVector3Array,uv:PackedVector2Array,ids:PackedInt32Array,t:int,c:Color,alpha:float,phase:float) -> void:
	var visible_mesh:=node()
	if visible_mesh==null:return
	# Keep the immutable UV/index buffer for common VFX topologies. Move only
	# positions each frame; rebase to the effect origin so culling stays correct.
	var slot:int=used-1
	var sig:=Vector3i(verts.size(),ids.size(),ids[1])
	var hot:Dictionary=mesh_cache[slot]
	var axis:Vector3=verts[0]
	var local:=verts.duplicate()
	for i in range(local.size()):local[i]-=axis
	var plane:ArrayMesh=hot.get(sig)
	if is_instance_valid(plane):
		var raw:=local.to_byte_array()
		var format:int=plane.surface_get_format(0)
		var stride:int=RenderingServer.mesh_surface_get_format_vertex_stride(format,local.size())
		if raw.size()==stride*local.size() and stride==12:
			plane.surface_update_vertex_region(0,0,raw)
			vertex_updates+=1
		else:
			plane=null
	if plane==null:
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=local;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=ids
		plane=ArrayMesh.new();plane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		plane.custom_aabb=AABB(Vector3(-16,-4,-16),Vector3(32,8,32))
		if hot.size()>=4 and not hot.has(sig):hot.erase(hot.keys()[0])
		hot[sig]=plane
		builds+=1
	if visible_mesh.mesh!=plane:visible_mesh.mesh=plane
	visible_mesh.position=axis
	pool_mats[used-1].set_shader_parameter("pattern",t)
	pool_mats[used-1].set_shader_parameter("pigment",c)
	pool_mats[used-1].set_shader_parameter("opacity",alpha)
	pool_mats[used-1].set_shader_parameter("frame",phase)
	generated+=1

func rings(p:Vector3,r:float,h:float,angle:float,arc:float,tilt:float,color:Color,alpha:float,t:float,mode:int=0) -> void:
	var points:=PackedVector3Array()
	for j in range(19):
		var q:=float(j)/18.
		var a:=angle+arc*(q-.5)
		points.append(p+Vector3(cos(a)*r,h+sin(a-angle)*tilt,sin(a)*r))
	ribbon(points,.033+.038*r,mode,color,alpha,t,tilt>.08)

func spray(p:Vector3,d:Vector3,r:float,c:Color,a:float,t:float,seed:int,n:int,kind:int=0) -> void:
	if a<.02 or used>=CAP:return
	var verts:=PackedVector3Array();var uv:=PackedVector2Array();var ix:=PackedInt32Array()
	var up:=Vector3(0,basis_camera.z,-basis_camera.y)
	for j in range(n):
		var k:=float(j+seed*3)
		var spiral:=k*2.399963+float(kind)*.28
		var luck:=fposmod(sin(k*26.134)*4387.81,1.0)
		var travel:=r*(.18+luck*.82)*t
		var att:=p+Vector3(cos(spiral)*travel,(sin(t*PI)*(.34+luck*.85) if kind!=1 else t*.83),sin(spiral)*travel)+d*t*.4
		var long:float=(.045+luck*.11)*(1.0-.54*t)*(1.0+.55*float(kind==2))
		var vx:=Vector3(cos(spiral),0,sin(spiral))*long
		var vy:=up*long*(1.9 if kind==2 else .81)
		var m:=verts.size()
		verts.append_array(PackedVector3Array([att-vx-vy,att+vx-vy,att-vx+vy,att+vx+vy]))
		uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]))
		ix.append_array(PackedInt32Array([m,m+1,m+2,m+2,m+1,m+3]))
	submit(verts,uv,ix,1,c,a,t)

# One economical material accent per cast; primary gestures above/below it
# retain the native timing/heading. No anticipation graphic predicts damage.
func filigree(p:Vector3,d:Vector3,h:int,s:int,t:float,r:float,branch:int,amp:float) -> void:
	if used>=CAP-14 or amp<.035:return
	var hue:=Color(ALLOY[h])
	var mark:int=SIGNATURE[h][s]
	var tangent:=d.cross(Vector3.UP)
	var line:=PackedVector3Array()
	var pitch:=.14+float(mark%4)*.06
	var a:=atan2(d.z,d.x)
	for j in range(13):
		var q:=float(j)/12.
		var beat:=sin(q*PI)
		var pos:=Vector3.ZERO
		match h:
			0: # Lamp: rising convection with a tip curled back into the wick.
				var turn:=a+q*TAU*(.56+.04*mark)+t*1.9
				pos=d*q*r*.46+Vector3(cos(turn)*r*.39*beat,.24+q*(.93+pitch),sin(turn)*r*.39*beat)
			1: # Salt: mineral facet path with flat edges and a brine tang.
				var stair:=floorf(q*4.01)/4.
				pos=d*(q-.42)*r*1.47+tangent*(stair-q+.21)*r*(.8+pitch)+Vector3.UP*(.33+stair*.55)
			2: # Glass: an angular edge splits only once as it lifts.
				var facet:=absf(fposmod(q*(2.+float(mark%3)),1.)-.5)
				pos=d*q*r*1.21+tangent*(facet-.25)*r*1.49+Vector3.UP*(.61+beat*.48+pitch*facet)
			3: # Thread: stitched over/under silhouette and a drawn-in tail.
				var knot:=TAU*q*(1.+float(mark%4))+t*1.75
				pos=d*q*r*1.27+tangent*sin(knot)*(.16+pitch*beat)+Vector3.UP*(.55+cos(knot)*.14+beat*.22)
			4: # Bell: distinct crown with scalloped edge and decay widening.
				var turn:=a+(q-.5)*(2.40+pitch*2.9)+t*.78
				var rr:=r*(.61+.28*t+.12*cos(q*TAU*(2.+float(mark%3))))
				pos=Vector3(cos(turn)*rr,.43+beat*(.54+pitch),sin(turn)*rr)
			5: # Shadow: broken diagonal depth drawn behind and through the caster.
				pos=d*(q-.58)*r*(1.6+pitch)+tangent*sin(q*PI*1.43+.4)*r*.60+Vector3.UP*(.43+.33*sin(q*TAU*.76+t))
			6: # Arrow pilot: barb silhouette, aligned to cast not the current walk direction.
				var edge:=absf(2.*q-1.)
				pos=d*(1.-edge)*r*(1.25+pitch)+tangent*(q-.50)*r*.67+Vector3.UP*(.56+edge*.24)
			7: # Puppet: alternating string weight with a sag at the middle joint.
				var knot:=float(mark%4+2)*q*TAU+t*2.
				pos=d*(q-.31)*r*1.52+tangent*cos(knot)*r*.23+Vector3.UP*(.88-beat*.29+sin(knot)*pitch)
		line.append(p+pos+tangent*float(branch)*.025)
	ribbon(line,.033+pitch*.059,SKIN[h],hue,amp*(.58+.18*float(mark%3)),t+mark*.042,true)

func flourish(p:Vector3,d:Vector3,h:int,s:int,phase:float,branch:int,mag:float=1.0,hand_shift:=Vector3.ZERO) -> void:
	var t:=clampf(phase,0,1)
	var e:=curve(t)
	var color:=Color(HUES[h])
	var a:=atan2(d.z,d.x)
	var fam:=family(h,s)
	var side:=d.cross(Vector3.UP)
	var radius:float=(.43+.097*s)*mag
	# Vary phase and path even where the same gesture family appears twice.
	var skew:=.036*float((SIGNATURE[h][s]+branch*2)%7)
	var points:=PackedVector3Array()
	match fam:
		0,3,6,9,10: # directed rush, afterimage, interlace, lance or turning shot
			for i in range(17):
				var q:=float(i)/16.
				var wave:=sin(q*TAU*(2.0 if fam==6 else .5)+skew*8.+t*9.)
				var tail:=q*(.42+e.y*(1.05+skew))
				var rise:=sin(q*PI)*(.22+skew)
				points.append(p+d*tail+side*wave*(.07 if fam==9 else .17+skew)+Vector3.UP*(.83+rise)+hand_shift*pow(1.0-q,2.0))
			ribbon(points,(.025 if fam==6 or fam==9 else .068)*mag,2 if fam in [6,10] else 0,color,e.y*.66,t,true)
			if fam==6 or fam==3:
				var return_line:=PackedVector3Array()
				for q in points:return_line.append(q+side*(.10+skew)-Vector3.UP*.15)
				ribbon(return_line,.033,2,color,e.y*.42,t+.26,true)
		4,7,11,13: # plates of glass, seals and orbit wards
			rings(p,radius*(.66+.44*e.z),.52+e.x*.64,a+skew+t*.42,TAU if fam==11 else 2.8+skew, .22+skew,color,e.x*.42+e.y*.58,t,2)
			rings(p,radius*.79,.28+e.y*.58,a+PI-skew,2.8,-.25,color,e.y*.56,t+.41,3)
		2,5,8: # petal petals / horizontal shear / fanning blades
			rings(p+d*.22,radius*(.65+e.y*.55),.66+skew,a-.58+e.y*.78,1.8+e.y*.54,.47,color,e.y*.72,t)
			if fam!=5:
				rings(p+d*.22,radius*.78,.87,a+.73,1.50,-.31,color,e.y*.57,t+.32)
		1,12: # rising ember and spiral pillar
			for i in range(20):
				var q:=float(i)/19.
				var theta:=q*TAU+a+skew+t*1.7
				var r:=radius*(.29+(.61*sin(q*PI)))*(1.0-.38*e.z)
				points.append(p+d*.28+Vector3(cos(theta)*r,.22+q*(1.0+e.y*.65),sin(theta)*r)+hand_shift*(sin(q*PI)*.44))
			ribbon(points,.062+skew*.10,3,color,e.x*.29+e.y*.70,t,true)
	filigree(p,d,h,s,t,radius,branch,e.x*.23+e.y*.62+e.z*.13)
	spray(p+d*.55+Vector3.UP*.25,d,radius,color,e.y*.60+e.z*.45,.19+.81*t,h*17+s*3+branch,5+s%3,1 if fam in [1,12] else (2 if fam in [4,13] else 0))

func skill_span(start:Vector3,finish:Vector3,axis:Vector3,fam:int,t:float,width:float,c:Color,accent:Color,fade:float,skin:int) -> void:
	var line:=PackedVector3Array()
	var edge:=PackedVector3Array()
	var side:=axis.cross(Vector3.UP)
	for i in range(17):
		var q:=float(i)/16.
		var bell:=sin(q*PI)
		var drift:=sin(q*TAU*(2.0 if fam==6 else .5)-t*9.)
		var rise:=.16+bell*(.11+.5*float(fam in [0,3,7,10]))
		if fam==9:rise=.22+bell*.19
		if fam==5 or fam==8:drift=(1.-absf(2.*q-1.))*.88
		var point_at:=start.lerp(finish,q)+Vector3.UP*rise+side*drift*bell*(.22 if fam in [6,7,10] else .10)
		line.append(point_at)
		edge.append(point_at+side*bell*cos(q*TAU-t*8.)*.16+Vector3.UP*bell*.15)
	ribbon(line,width,skin,c,fade*.82,t,true)
	if used<CAP-9 and fam in [3,6,7,9,10]:
		ribbon(edge,width*.46,0,accent,fade*.52,t+.45,true)

func scene_event(raw:Array) -> void:
	var kind:int=raw[0]
	var t:float=clampf(float(raw[7]),0,1)
	var p:=point(raw,1)
	var dest:=point(raw,3)
	var r:=clampf(float(raw[5])*U,.20,4.87)
	var angle:float=raw[6]
	var stage:int=raw[9]
	var d:=heading(angle)
	var fade:=soft((t+.03)/.10)*(1.0-soft((t-.34)/.66))
	if kind in [181,182,183,184]:
		var family_id:=kind-181
		var c:=Color(MASTER[family_id])
		var rank:=1+clampi(stage/4,0,5)
		var cue:=stage%4
		var span:=dest-p
		var linked:=span.length_squared()>.04 and span.length_squared()<90.
		if linked and cue>0 and family_id!=2:
			skill_span(p,dest,span.normalized(),[5,6,7,10][family_id],t,.045+rank*.006,c,c.lightened(.37),fade,5+family_id%3)
		else:
			var arc:float=[2.6,4.6,2.1,TAU][family_id]
			rings(p,minf(r,2.4)*(.47+.42*t),.17+.47*t,angle+t*.30,arc,.15,c,fade*.61,t,5+family_id%3)
		spray((dest if linked and cue==2 else p)+Vector3.UP*.15,d,r*.68,c,fade*.57,t,stage,3+rank,2)
		return
	if float(raw[8])<0.0:return
	var hero:=clampi(int(raw[8]),0,7)
	var c:=Color(HUES[hero])
	var accent:=Color(ALLOY[hero])
	var mat:int=SKIN[hero]
	var diff:=dest-p
	var aimed:=diff.length()>.22 and diff.length()<9.0
	var branch:=3 if stage>=70 else 1
	var id:int=4+(stage-70)%4 if stage>=70 else (2+(stage-40)%2 if stage>=40 and stage<56 else clampi(stage,0,3))
	var fam:=family(hero,id)
	var size:=minf(r,2.75)
	var weight:=.036+float(SIGNATURE[hero][id]%4)*.009
	if aimed and fam in [0,1,3,5,6,7,8,9,10,12]:
		skill_span(p,dest,diff.normalized(),fam,t,weight,c,accent,fade,mat)
	elif fam in [4,7,11,13]:
		var ridge:float=[2.2,3.8,TAU,3.0][[4,7,11,13].find(fam)]
		rings(p,size*(.47+.31*t),.39+.40*t,angle+t*.56,ridge,.16,c,fade*.78,t,mat)
	elif fam in [1,12]:
		filigree(dest if aimed else p,d,hero,id,t,size,branch,fade*.64)
	else:
		rings(p,size*(.30+.54*t),.27+.11*t,angle+.36*t,2.5,.27,c,fade*.62,t,mat)
	spray((dest if aimed else p)+Vector3.UP*.17,d,size*.59,accent,fade*.69,t,hero*9+id,4+branch,1 if fam in [1,12] else (2 if fam in [4,13] else 0))

# This palette labels body-local RELEASE material only. Damage location,
# projectiles and placed objects are always shown from their own packets.
const BOSS_TINT={
	2:"b8b2a1",6:"9ad0cb",11:"c6bae8",14:"8fd9ca",18:"d7cb9e",
	23:"baa3d8",26:"a8bcad",27:"d0ca99",28:"91c6c7",29:"9cc2d3",30:"97c8dd",
	32:"95c9c4",33:"c1bba8",34:"91c6d6",35:"bdb9c2",36:"bcbdac",37:"acc2cc",
	56:"c2cd9b",57:"e4cb98",58:"c0ccd1",59:"cdb6e0",60:"e0c48d",61:"a5c9d6",
	62:"e7b879",63:"a2d8e6",64:"a6d8d1",65:"dcc5a9",66:"c7b1ee",67:"d8aa7b"
}

func foe_release(e:Array,now:float,foe:Node3D) -> void:
	if e.size()<20 or float(e[6])<=0.0:return
	var stamp:=float(e[10])
	var age:=now-stamp
	if stamp<=0. or age<0. or age>.23 or float(e[8])>.02:return
	var k:=int(e[1])
	var boss:=bool(e[23]) if e.size()>23 else BOSS_TINT.has(k)
	var p:=BodyTarget.center(foe) if is_instance_valid(foe) else point(e,2)+Vector3.UP*minf(1.7,float(e[4])*.034)
	var a:=float(e[5])
	var d:=heading(a)
	var side:=d.cross(Vector3.UP)
	var t:=age/.23
	var alpha:=sin(smoothstep(0.0,1.0,t)*PI)
	var weight:=clampf(float(e[4])*.018,.24,.86)
	var pattern:=int(e[19])
	var mode:=posmod(pattern+int(k/3),5)
	var c:=Color(BOSS_TINT.get(k,"bac4be")) if boss else Color("c6bea2")
	if not boss:
		if k in [19,20,21,45,47,49,53]:mode=2
		elif k in [22,44,55]:mode=1
		else:mode=0
	var line:=PackedVector3Array()
	for i in range(13):
		var q:=float(i)/12.
		var curveq:=sin(q*PI)
		var rot:float=a+(q-.5)*[2.30,1.18,1.6,3.54,2.50][mode]+(t-.43)*.49
		var point_at:=Vector3.ZERO
		match mode:
			0:point_at=heading(rot)*weight*(.57+.65*t)+Vector3.UP*(.33*curveq-.17)
			1:point_at=d*weight*(.58+t*.33)+side*(q-.5)*weight*2.7+Vector3.UP*(.10+curveq*.33)
			2:point_at=d*q*weight*(.70+t*.67)+side*sin(q*TAU)*.15+Vector3.UP*(.17+.46*q)
			3:point_at=heading(rot)*weight*(.83+t*.31)+Vector3.UP*(.28+sin(q*TAU)*.18)
			4:point_at=heading(rot)*weight*.55+Vector3.UP*(.70-absf(2.*q-1.)*.58+curveq*.12)
		line.append(p+point_at)
	ribbon(line,.066 if boss else .041,4+mode%4,c,alpha*(.71 if boss else .41),t,true)

# Hostile row phase at index 10: 0 flight, 1 returning flight,
# 2 resolved contact, 3 physical placed object. Index 9 is native struck.
func sigil_object(p:Vector3,t:float,now:float) -> void:
	var urgency:=1.0-t
	var shimmer:=.80+.20*sin(now*(8.0+urgency*11.0))
	var stone:=Color("add3ca")
	var light:=Color("dfd6a5")
	# A boot-sized plate, not an outline of the damage radius.
	rings(p,.27,.055,PI*.25,TAU,.0,stone,.82*shimmer,t)
	var tooth:=PackedVector3Array()
	for i in range(7):
		var q:=float(i)
		var a:=q*PI/3.0
		tooth.append(p+Vector3(cos(a)*.16,.06+float(i%2)*.11,sin(a)*.16))
	ribbon(tooth,.038,0,light,.74*shimmer,t,true)
	spray(p+Vector3.UP*.14,Vector3.ZERO,.21,stone,.61*shimmer,.28+urgency*.22,21,3,1)

func flying_head(p:Vector3,d:Vector3,t:float,now:float,returned:bool) -> void:
	var c:=Color("e9cf9a") if not returned else Color("acd3b4")
	var h:=.82+sin(t*PI)*.18
	var center:=p+Vector3.UP*h
	var side:=Vector3.RIGHT*cos(now*7.)+Vector3.FORWARD*sin(now*7.)
	var trail:=PackedVector3Array()
	for j in range(9):
		var q:=float(j)/8.
		trail.append(center-d*(1.-q)*(.55 if returned else .85)+Vector3.UP*sin(q*PI+now*8.)*.095)
	ribbon(trail,.072,3,c,.51,t,true)
	# Whirling skull silhouette with small hollows separated from the jaw.
	var skull:=PackedVector3Array()
	var shape:=[Vector2(-.15,-.065),Vector2(-.23,.035),Vector2(-.19,.17),Vector2(0,.23),Vector2(.19,.17),Vector2(.23,.035),Vector2(.15,-.065),Vector2(.11,-.19),Vector2(-.11,-.19),Vector2(-.15,-.065)]
	for v in shape:skull.append(center+side*v.x+Vector3.UP*v.y)
	ribbon(skull,.047,0,c,.97,t,true)
	for j in [-1,1]:
		var brow:=center+side*float(j)*.095+Vector3.UP*.035
		ribbon(PackedVector3Array([brow-side*.067,brow+Vector3.UP*.045,brow+side*.067]),.034,0,c,.90,t,true)

func hostile_visual(row:Array,now:float) -> void:
	var p:=point(row,1)
	var mode:int=row[0]
	var t:=clampf(float(row[5])/maxf(.05,float(row[6])),0,1)
	var phase:int=row[10] if row.size()>10 else (2 if int(row[9])!=0 else 0)
	if phase==3:
		sigil_object(p,t,now)
		return
	if mode<2 and phase==0:
		var to:=Vector3(float(row[3]),0,float(row[4])).normalized()
		var color:=Color("d7b78a") if mode==0 else Color("94d1ce")
		var len_d:=.62 if mode==0 else .79
		var line:=PackedVector3Array()
		for q in range(7):
			var u:=float(q)/6.
			var drift:=sin(u*TAU-t*TAU)*.08*mode*sin(u*PI)
			line.append(p-to*((1.0-u)*len_d)+Vector3.UP*(.56+(u-.4)*.15+absf(drift))+to.cross(Vector3.UP)*drift)
		ribbon(line,.035 if mode==0 else .068,7 if mode==1 else 6,color,.76,t,true)
		return
	var k:int=row[8]
	var c:=Color("e1ac79")
	if mode>=30:
		c=Color8((k >> 16)&255,(k >> 8)&255,k&255).lerp(Color("f3d9b1"),.29)
	elif mode<3:c=Color("dfc695") if mode==0 else Color("9fdad7")
	elif k in [56,59,61]:c=Color("beb5dc")
	elif k in [60,58,65]:c=Color("dfc6a9")
	elif k in [62,67]:c=Color("ed9b66")
	elif k in [63,55,64]:c=Color("a7ddee")
	elif k in [41,54,57]:c=Color("bac979")
	var face:=heading(float(row[3]))
	var size:=clampf(float(row[7])*U,.22,2.4)
	if phase==2:
		var fade:float=(1.0-soft(t))*.79
		if mode in [2,30,31]:
			# Resolution only. Local lift and particles, not a lingering warning.
			rings(p,clampf(size*(.21+.53*t),.12,.95),.12+t*.28,float(row[3]),4.6,.11,c,fade*.73,t,3)
		spray(p+Vector3.UP*.19,face,size*.68,c,fade,clampf(.17+t*.83,0,1),k%73*3+mode,5+mode%4,2 if mode>=30 or k in [58,60,63,65] else 1)
	elif mode==11:
		flying_head(p,face,t,now,phase==1)
	else:
		var height:=.61+sin(t*PI)*(1.30 if mode==12 else .27)
		var rot:=now*(6.0 if mode in [17,21] else 1.5)
		var line:=PackedVector3Array()
		var tail:float={10:.85,12:.46,17:.79,21:.58}.get(mode,.78)
		for pi in range(9):
			var q:=float(pi)/8.
			var flare:=sin(q*PI+rot)*(.24 if mode==17 else (.17 if mode==21 else .094))
			line.append(p-face*((1.0-q)*tail)+Vector3.UP*(height+flare*sin(q*PI))+face.cross(Vector3.UP)*flare)
		var style:int={10:6,12:4,17:7,21:5}.get(mode,3)
		ribbon(line,.088 if mode in [12,17,21] else .06,style,c,.77,t,true)

const DirectedSteel=preload("res://directed_steel.gd")
const DirectedGear=preload("res://directed_gear.gd")

func item_point(hero:Node3D) -> Vector3:
	var item:Node3D=hero.held_mesh
	var k:int=clampi(hero.state_weapon,0,6)
	if DirectedSteel.supported(k):return hero.weapon_tip(DirectedSteel.TIP[k])
	if DirectedGear.supported(k):return hero.weapon_tip(DirectedGear.TIPS[k-4])
	return item.to_global(Vector3(0,[.61,.39,.79,.53,.42,.41,.42][k],0))

const BodyTarget=preload("res://body_target.gd")

func body_shot(row:Array,hero:Node3D,actors:Dictionary) -> void:
	var age:float=clampf(float(row[5]),.0,1.0)
	var dir:=heading(float(row[3]))
	var length:float=float(row[4])*U
	var origin:=point(row,1)
	var raised:float=BodyTarget.source(hero).y
	var start:=origin+Vector3.UP*raised
	var finish:=start+dir*length
	# Lift the resolved native trace toward the real body at its endpoint, if
	# there is one. Flight/travel length and damage still come from World.
	var limit:=.51
	for actor in actors.values():
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():continue
		var d:=Vector2(finish.x-actor.global_position.x,finish.z-actor.global_position.z).length()
		if d>=limit:continue
		limit=d;finish.y=BodyTarget.center(actor).y
	var q:=1.0-pow(1.0-age,2.1)
	var front:=start.lerp(finish,.13+q*.87)
	var tail:=start.lerp(finish,maxf(.035,q-.23))
	var veil:=.79*(1.0-smoothstep(.55,1.0,age))
	ribbon(PackedVector3Array([tail,front]),.026 if int(row[0])==4 else .054,0,Color("d9d2a7"),veil,age,true)

# Bounded initial wake from the moving casting hand. The separately
# dispatched spatial effects, collision radius, target, and timing do not use it.
func cast_hand_shift(hero:Node3D,p:Vector3,d:Vector3,h:int,id:int) -> Vector3:
	var fig:Node3D=hero.get("figure")
	if not is_instance_valid(fig) or not is_instance_valid(fig.skeleton):return Vector3.ZERO
	var hand:Vector3=fig.skeleton.to_global(fig.skeleton.get_bone_global_pose(fig.bones[Phrase.dominant_joint(h,id)]).origin)
	return (hand-p-d*.14-Vector3.UP*.83).limit_length(.36)*.84

func present(f:Dictionary,hero:Node3D,actors:Dictionary={}) -> void:
	used=0;generated=0
	var now:float=f.time
	var h:Array=f.hero
	var hid:int=h[4]
	var live:bool=f.state==1 and is_instance_valid(hero) and hero.visible
	if now<last_time or hid!=last_pose or not live:
		htrail.clear();bursts.clear();hit_stamps.clear();hero_stamp=-10000.0;last_health=-1.
	if live:
		var pos:=point(h,0)
		var motion:Array=f.get("pose_extra",[-1,h[2],0])
		var skill:int=motion[0]
		var age:float=now-float(h[10])
		if skill>=0 and skill<=7 and age>=0 and age<LENGTH[skill]:
			var cast_dir:=heading(float(motion[1]))
			flourish(pos,cast_dir,hid,skill,age/LENGTH[skill],int(motion[2]),1.0,cast_hand_shift(hero,pos,cast_dir,hid,skill))
		var strike:float=float(h[9])
		var reach:float=h[15]
		var strike_age:float=now-strike
		if strike!=hero_stamp or not is_instance_valid(hero.held_mesh):
			htrail.clear();hero_stamp=strike
		if is_instance_valid(hero.held_mesh) and strike_age>=maxf(.015,reach-.085) and strike_age<reach+.17 and h[5] in [0,1,2,3,5]:
			var tip:=item_point(hero)
			if htrail.is_empty() or htrail[-1].distance_squared_to(tip)>.012:
				htrail.append(tip)
				if htrail.size()>12:htrail.pop_front()
			ribbon(PackedVector3Array(htrail),.084 if h[5]==3 else .069,0,Color("d4d0b1"),.56*(1.0-soft((strike_age-reach-.035)/.135)),strike_age,true)
		else:htrail.clear()
		for shot in f.get("body_shots",[]):
			if used>=CAP-14:break
			body_shot(shot,hero,actors)
		for projectile in f.get("hostile_fx",[]):
			if used>=CAP-10:break
			hostile_visual(projectile,now)
		# Use health/hit events after actual contact; never pre-paint an enemy danger area.
		if last_health>float(h[3])+.01 and last_health>=0:
			bursts.append([BodyTarget.center(hero),now,Color("c68c6e"),int(now*101.)])
		last_health=h[3]
		var seen:Dictionary={}
		for e in f.foes:
			var id:int=e[0]
			var hp:float=e[6]
			if hit_stamps.has(id) and hit_stamps[id]>hp+.01:
				var foe:Node3D=actors.get(id)
				var struck_at:=BodyTarget.center(foe) if is_instance_valid(foe) else point(e,2)+Vector3.UP*clampf(float(e[4])*.032,.47,1.5)
				bursts.append([struck_at,now,Color("d2b88a"),int(e[1])])
			seen[id]=hp
		hit_stamps=seen
		while bursts.size()>10:bursts.pop_front()
		for i in range(bursts.size()-1,-1,-1):
			var row:Array=bursts[i]
			var t:float=(now-float(row[1]))/.30
			if t>=1:bursts.remove_at(i)
			else:spray(row[0],Vector3.ZERO,.76,row[2],(.90-.72*soft(t))*1.12,t,row[3],7,2)

		var event_count:=0
		for entry in f.get("spatial_fx",[]):
			if event_count>=15 or used>=CAP-3:break
			scene_event(entry)
			event_count+=1
		var release_first:=used
		for boss_pass in [true,false]:
			for e in f.foes:
				if used>=CAP-2 or used-release_first>=5:break
				var k:=int(e[1])
				var boss:=bool(e[23]) if e.size()>23 else BOSS_TINT.has(k)
				if boss!=boss_pass:continue
				foe_release(e,now,actors.get(int(e[0])))
	last_time=now;last_pose=hid
	max_used=maxi(max_used,used)
	for i in range(used,pool.size()):pool[i].visible=false

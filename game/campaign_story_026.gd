extends RefCounted
## Site history, not collision. One reusable, opaque, vertex-colored batch per
## room. All pieces are authored in local coordinates; no runtime transforms.
const U:=.021
const STORY=[
	"submerged_steps","collapsed_vault","peat_crib","quarry_track","rooted_planter","falling_bell",
	"kiln_shards","broken_chain_drive","drowned_weir","broken_storeroom","ferry_mooring","lunar_instrument",
	"salt_incrusted_shrine","spillway_valve","current_divider","old_channel_pipe","wrecked_jetty",
	"collapsed_stall","assembly_yoke","split_coppice","sundered_tombs","pit_haulage","twisted_standing_stones",
	"broken_sky_bridge","fallen_lens","ash_clinker","cracked_ice_weir","broken_lock",
	"sunk_well","fallen_petal_gate","paired_stumps","slag_runoff"
]
# vertex colors intentionally muted: never look like loot, markers or lights.
const TONES=[
	["687568","494b38","676254"],["777567","494641","736451"],["5e6449","3c493c","6c5a43"],
	["826e59","4b443b","66564b"],["727057","495741","6d5f48"],["766b59","534b42","74634b"],
	["666762","455e5d","657f77"],["67635c","494749","776751"],["60736e","415956","686657"],
	["776351","544942","77634d"],["67766e","485856","6c6759"],["736f7c","4b5260","707d86"],
	["828273","5e6459","888575"],["687668","51594d","717969"],["6f7970","4c5956","6f695b"],
	["768275","515c52","717665"],["6c7a6a","48605a","756655"],["7d6a54","564740","826950"],
	["687680","495664","777877"],["647258","434c39","635e47"],["6d6d77","4f505a","73717a"],
	["7b695a","4d453d","786653"],["6d6478","4d4557","787080"],["7f8080","5c6262","888271"],
	["66677c","4b4d65","746982"],["765a50","4f3d37","806552"],["7e9198","526870","7b939b"],
	["718076","4d5b55","807767"],["778171","4f6454","797262"],["7c7583","555666","89808a"],
	["646375","4c605a","716b77"],["795948","51423c","835f50"],
]
var meshes:Dictionary={}
var mat:=StandardMaterial3D.new()
var world_polys:Array[PackedVector2Array]=[]
var world_bounds:Array[Rect2]=[]
var strokes:SurfaceTool

func _init()->void:
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.91
	mat.metallic_specular=.28

func face(a:Vector3,b:Vector3,c:Vector3,tone:Color)->void:
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.is_zero_approx():return
	for p in [a,b,c]:
		strokes.set_color(tone)
		strokes.set_normal(n)
		strokes.add_vertex(p)

func prism(xz:Array,y0:float,y1:float,tone:Color,at:Vector3=Vector3.ZERO,rot:Vector3=Vector3.ZERO,sz:Vector3=Vector3.ONE)->void:
	# Positive winding in XZ viewed from below; invert bottom cap convention.
	var basis:=Basis.from_euler(rot).scaled_local(sz)
	var lo:Array[Vector3]=[]
	var hi:Array[Vector3]=[]
	for p:Vector2 in xz:
		lo.append(at+basis*Vector3(p.x,y0,p.y))
		hi.append(at+basis*Vector3(p.x,y1,p.y))
	for i in range(1,hi.size()-1):
		face(hi[0],hi[i],hi[i+1],tone.lightened(.11))
		face(lo[0],lo[i+1],lo[i],tone.darkened(.13))
	for i in range(lo.size()):
		var j: int=(i+1)%lo.size()
		var tint:=tone.lerp(tone.darkened(.21),float((i*3+1)%7)/7.)
		face(lo[i],lo[j],hi[j],tint)
		face(lo[i],hi[j],hi[i],tint)

func slab(p:Vector3,siz:Vector3,col:Color,rot:Vector3=Vector3.ZERO,chip:float=.22)->void:
	var a:=.5
	var b:=a-chip
	prism([Vector2(-b,-a),Vector2(b,-a),Vector2(a,-b),Vector2(a,b),Vector2(b,a),Vector2(-b,a),Vector2(-a,b),Vector2(-a,-b)],-.5,.5,col,p,rot,siz)

func rubble(p:Vector3,siz:Vector3,col:Color,yaw:float=0.)->void:
	prism([Vector2(-.52,-.37),Vector2(.23,-.52),Vector2(.52,-.20),Vector2(.43,.39),Vector2(-.34,.53)],-.5,.5,col,p,Vector3(.32,yaw,.12),siz)

func tooth(p:Vector3,siz:Vector3,col:Color,lean:float)->void:
	var basis:=Basis.from_euler(Vector3(.08,-.32,lean)).scaled_local(siz)
	var pts: Array[Vector3]=[]
	for v in [Vector3(-.5,0,-.25),Vector3(.36,0,-.39),Vector3(.5,0,.26),Vector3(-.32,0,.46),Vector3(.14,1.0,.04)]:
		pts.append(p+basis*v)
	for i in range(4):face(pts[(i+1)%4],pts[i],pts[4],col.darkened(float(i)*.07))

func metal_rod(a:Vector3,b:Vector3,wide:float,col:Color)->void:
	var axis:Vector3=(b-a).normalized()
	# Short tapered timber or iron with unlit ends. Segment can point any way.
	var v:=axis.cross(Vector3.FORWARD).normalized() if absf(axis.dot(Vector3.FORWARD))<.8 else axis.cross(Vector3.UP).normalized()
	var w:=axis.cross(v).normalized()
	for i in range(6):
		var th:=float(i)*TAU/6.;var nt:=float(i+1)*TAU/6.
		var q:=v*cos(th)+w*sin(th);var r:=v*cos(nt)+w*sin(nt)
		var a0:=a+q*wide;var a1:=a+r*wide;var b0:=b+q*wide*.76;var b1:=b+r*wide*.76
		var t:=col.darkened(float((i+1)%4)*.06)
		face(a0,b0,b1,t);face(a0,b1,a1,t)
		face(a,a0,a1,t.darkened(.17));face(b,b1,b0,t.lightened(.12))

func rim(p:Vector3,r:float,h:float,col:Color,axis:int=0,gap:int=-1)->void:
	# Deliberately polygonal hand-laid ring made from tapering voussoirs.
	for i in range(9):
		if i==gap or i==gap+1 and gap>=0:continue
		var a:=TAU*float(i)/9.
		var v:=Vector3(cos(a)*r,0,sin(a)*r) if axis==0 else Vector3(cos(a)*r,sin(a)*r,0)
		var rot:=Vector3(0,-a+PI*.5,0) if axis==0 else Vector3(0,0,a+PI*.5)
		slab(p+v,Vector3(r*.73,h,r*.34),col.darkened(.075*float(i%3)),rot,.11)

func stair(c:Color,a:Color,b:Color,mode:int)->void:
	for i in range(5):
		var y:=(-.73+float(i)*.155) if mode==0 else (-.34+float(i)*.127)
		var p:=Vector3(-.62+float(i)*.23,y,-.09 if mode==0 else .03)
		slab(p,Vector3(.31,.28,1.03-float(i)*.08),c.lerp(a,float(4-i)*.12),Vector3(.025,float((i+mode)%3-1)*.067,-.02))
	slab(Vector3(.43,-.23,-.39),Vector3(.31,.55,.13),a,Vector3(.05,-.13,-.28))
	if mode==0:
		metal_rod(Vector3(-.30,-.46,.44),Vector3(.52,-.09,.45),.026,b)
	else:
		rubble(Vector3(-.66,-.32,.37),Vector3(.39,.21,.23),b,.35)

func beamwork(c:Color,a:Color,b:Color,mode:int)->void:
	var p:=Vector3(-.54,-.27,.13)
	var q:=Vector3(.49,.51,-.28)
	if mode in [2,3,7]:q.y=.31
	if mode in [2,5,7]:q.z=.29
	slab(Vector3(-.55,-.34,.06),Vector3(.42,.42,.76),c,Vector3(.08,-.13,.14))
	slab(Vector3(.58,-.34,-.04),Vector3(.40,.37,.69),c,Vector3(.12,.23,-.09))
	metal_rod(p,q,.072,a)
	metal_rod(p+Vector3(.12,.035,-.28),q+Vector3(.03,-.12,-.22),.051,b)
	metal_rod(Vector3(-.42,-.22,.31),Vector3(-.17,.25,-.16),.043,b)
	if mode in [0,2,6,7]:
		for i in range(3):
			slab(Vector3(-.44+.35*float(i),-.11+.10*float(i),-.11),Vector3(.36,.105,.48),b,Vector3(.16,-.25+.15*float(i),.3))
	else:rim(Vector3(.10,.12,-.18),.32,.094,b,1,mode%5)

func fallenvault(c:Color,a:Color,b:Color,mode:int)->void:
	rim(Vector3(-.17,.18,-.13),.50,.24,c,1,mode%4)
	for i in range(4):
		var f:=float(i)
		rubble(Vector3(.16+f*.13,-.28+f*.024,.23-f*.13),Vector3(.30,.20,.27),a.lerp(c,f*.16),f*.31)
	slab(Vector3(-.58,-.24,.15),Vector3(.52,.46,.39),b,Vector3(.12,.24,.17))
	if mode==3:slab(Vector3(.29,.06,-.12),Vector3(.53,.20,.23),a,Vector3(.23,-.44,-.21))

func woodland(c:Color,a:Color,b:Color,mode:int)->void:
	var stump:=Vector3(-.29,-.39,.05)
	var crest:=Vector3(-.39,.53,-.19)
	metal_rod(stump,crest,.23,a)
	metal_rod(Vector3(.40,-.39,-.06),Vector3(.25,.32,.11),.16,c.darkened(.13))
	for i in range(5):
		var t:=float(i)*TAU/5. + float(mode)*.41
		var v:=Vector3(cos(t),0,sin(t))
		metal_rod(stump+Vector3.UP*.11,stump+v*.54-Vector3.UP*.04,.078,c.darkened(.11))
		if i%2==0:metal_rod(stump.lerp(crest,.54),stump.lerp(crest,.63)+v*.42+Vector3.UP*.14,.041,b.darkened(.14))
	if mode in [1,3]:
		slab(Vector3(.17,-.22,.21),Vector3(.65,.20,.39),c,Vector3(.14,.25,-.13))
		tooth(Vector3(.32,-.24,-.31),Vector3(.18,.50,.23),b,-.21)

func crystals(c:Color,a:Color,b:Color,mode:int)->void:
	for i in range(5):
		var f:=float(i)
		var tip:=Vector3(-.55+f*.27,-.37,-.13+float(i%3)*.10)
		rubble(tip+Vector3(0.06,.04,.07),Vector3(.51,.28,.52),a,float(i)*.45)
		tooth(tip,Vector3(.33+float(i%2)*.08,.40+float((i*2+mode)%5)*.136,.30),c.lerp(b,float((i+mode)%5)*.16),-.38+.17*f)

func weir(c:Color,a:Color,b:Color,mode:int)->void:
	for i in range(3):
		var p:=Vector3(-.48+float(i)*.47,-.35+float(i%2)*.09,.18-float(i)*.13)
		slab(p,Vector3(.48,.46,.62),c,Vector3(.14,float(i-1)*.29,.15*float(i-1)))
	metal_rod(Vector3(-.51,-.27,.17),Vector3(-.41,.63,-.21),.059,a)
	metal_rod(Vector3(.48,-.27,-.21),Vector3(.57,.46,.16),.075,b)
	if mode in [1,2,4,5]:
		rim(Vector3(.12,.09,.04),.35,.124,b,1,mode%3)
	else:metal_rod(Vector3(-.55,.09,.14),Vector3(.42,.04,-.05),.038,a)

func broken_bell(c:Color,a:Color,b:Color)->void:
	var q:=Vector3(.32,-.13,-.11)
	# Patinated bell split along one side. A clapper is visible in the breach.
	for i in range(10):
		if i in [3,4]:continue
		var t:=TAU*float(i)/10.;var nt:=TAU*float(i+1)/10.
		var v:=Vector3(cos(t),0,sin(t));var w:=Vector3(cos(nt),0,sin(nt))
		var top:=q+Vector3.UP*.43
		var h:=q+Vector3.UP*.25
		var tone:=b.lerp(c,float((i*3)%7)*.09)
		face(q+v*.39,q+w*.39,h+w*.23,tone);face(q+v*.39,h+w*.23,h+v*.23,tone)
		face(h+v*.23,h+w*.23,top,tone.darkened(.11))
		face(h+w*.20,q+w*.35,q+v*.35,tone.darkened(.27))
		face(h+v*.20,h+w*.20,q+v*.35,tone.darkened(.27))
	metal_rod(q+Vector3.UP*.36,q-Vector3.UP*.11,.047,a)
	metal_rod(Vector3(-.72,-.26,.20),Vector3(-.06,.40,.03),.097,c.darkened(.23))
	slab(Vector3(-.49,-.29,-.16),Vector3(.42,.28,.55),c,Vector3(.16,.18,-.21))

func haul_rail(c:Color,a:Color,b:Color,crusher:bool)->void:
	for i in range(4):
		var x:float=float(i)*.34-.55
		slab(Vector3(x,-.25+float(i)*.024,.05),Vector3(.11,.11,.73),a,Vector3(.10,.19*float(i-2),-.09))
		if i%2==0:rubble(Vector3(x,-.30,-.34),Vector3(.26,.26,.39),c,float(i)*.37)
	metal_rod(Vector3(-.69,-.18,.24),Vector3(.66,-.13,.22),.042,b)
	metal_rod(Vector3(-.69,-.17,-.16),Vector3(.28,-.076,-.26),.046,b.darkened(.09))
	if crusher:
		rim(Vector3(.37,.13,-.22),.32,.095,c,1,1)
		metal_rod(Vector3(.18,-.16,-.21),Vector3(.42,.20,-.23),.08,a)
	else:
		metal_rod(Vector3(.37,-.10,-.27),Vector3(.69,-.03,-.43),.039,b)
		rubble(Vector3(-.56,-.18,-.21),Vector3(.58,.50,.53),c,.74)

func market_lean(c:Color,a:Color,b:Color)->void:
	metal_rod(Vector3(-.67,-.37,.19),Vector3(-.45,.63,.24),.060,a)
	metal_rod(Vector3(.49,-.37,.15),Vector3(.39,.30,.15),.049,a)
	metal_rod(Vector3(-.44,.63,.24),Vector3(.43,.34,.15),.048,b)
	var p:=Vector3(-.43,.57,.225)
	var q:=Vector3(.42,.27,.15)
	var r:=Vector3(-.49,.20,-.37)
	var z:=Vector3(.21,-.055,-.29)
	var h:=Vector3(-.19,.08,-.43)
	# Folded, torn canopy represented by an intentionally jagged three-fold shell.
	for uv in [[p,q,h],[p,h,r],[h,q,z]]:
		face(uv[0],uv[1],uv[2],b.lerp(c,.35));face(uv[0],uv[2],uv[1],b.darkened(.26))
	for i in range(3):
		rubble(Vector3(-.55+float(i)*.45,-.29,.34),Vector3(.28,.22,.24),c,float(i)*.41)

func tombs(c:Color,a:Color,b:Color)->void:
	for side in [-1,1]:
		var f:=float(side)
		var p:=Vector3(f*.34,-.32,-f*.15)
		var angle:=Vector3(.12*f,.34*f,.08)
		slab(p,Vector3(.51,.21,.79),a,angle,.15)
		slab(p+Vector3(f*.12,.16,-f*.08),Vector3(.43,.17,.65),c,Vector3(.24*f,-.62*f,.13),.17)
		tooth(p+Vector3(.09,.04,-.32),Vector3(.24,.51,.28),b,.67*f)

func instrument(c:Color,a:Color,b:Color,mode:int)->void:
	var tilt:=Vector3(0,0,.24 if mode==0 else -.78)
	slab(Vector3(-.32,-.30,-.01),Vector3(.66,.34,.61),a,Vector3(.13,.25,.08))
	slab(Vector3(-.39,-.07,-.04),Vector3(.50,.29,.43),c,tilt,.20)
	rim(Vector3(.02,.31,-.17),.47,.112,b,1,mode)
	rim(Vector3(.02,.31,-.11),.28,.071,c,1,(mode+3)%5)
	metal_rod(Vector3(-.62,.45,-.13),Vector3(.37,.20,-.16),.037,b.darkened(.14))
	rubble(Vector3(.59,-.31,.24),Vector3(.31,.28,.53),a,.71)

func model(style:int)->ArrayMesh:
	if meshes.has(style):return meshes[style]
	strokes=SurfaceTool.new()
	strokes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c:=Color(TONES[style][0]);var a:=Color(TONES[style][1]);var b:=Color(TONES[style][2])
	match style:
		0:stair(c,a,b,0)
		1:fallenvault(c,a,b,0)
		2:woodland(c,a,b,0)
		3:haul_rail(c,a,b,false)
		4:woodland(c,a,b,1)
		5:broken_bell(c,a,b)
		6:crystals(c,a,b,0)
		7:beamwork(c,a,b,1)
		8:weir(c,a,b,0)
		9:beamwork(c,a,b,5)
		10:weir(c,a,b,3)
		11:instrument(c,a,b,0)
		12:crystals(c,a,b,2)
		13:weir(c,a,b,1)
		14:stair(c,a,b,1)
		15:weir(c,a,b,4)
		16:beamwork(c,a,b,3)
		17:market_lean(c,a,b)
		18:weir(c,a,b,5)
		19:woodland(c,a,b,2)
		20:tombs(c,a,b)
		21:haul_rail(c,a,b,true)
		22:woodland(c,a,b,3)
		23:stair(c,a,b,2)
		24:instrument(c,a,b,2)
		25:crystals(c,a,b,3)
		26:crystals(c,a,b,1)
		27:beamwork(c,a,b,4)
		28:rim(Vector3(.01,-.16,-.06),.61,.26,c,0,2);woodland(a,c,b,2)
		29:fallenvault(c,a,b,4)
		30:woodland(c,a,b,4)
		31:crystals(c,a,b,4)
	strokes.index()
	var out:=strokes.commit()
	out.resource_name=STORY[style]
	meshes[style]=out
	return out

func load_world(entries:Array)->void:
	if world_polys.size()==entries.size():return
	world_polys.clear();world_bounds.clear()
	for e:Array in entries:
		var s:Array=e[0]
		var p:=PackedVector2Array()
		for q in range(0,s.size(),2):
			p.append(Vector2(s[q],s[q+1])*U)
		var bound:=Rect2(p[0],Vector2.ZERO)
		for v in p:bound=bound.expand(v)
		world_polys.append(p);world_bounds.append(bound)

static func outline(bounds:AABB,tr:Transform3D,world_center:Vector2)->PackedVector2Array:
	var poly:=PackedVector2Array()
	var p:=bounds.position;var e:=bounds.end
	for w in [Vector3(p.x,0,p.z),Vector3(e.x,0,p.z),Vector3(e.x,0,e.z),Vector3(p.x,0,e.z)]:
		var v:Vector3=tr*w
		poly.append(world_center+Vector2(v.x,v.z))
	return poly

func blocked(poly:PackedVector2Array)->bool:
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for v in poly:rect=rect.expand(v)
	for i in range(world_polys.size()):
		if not world_bounds[i].intersects(rect):continue
		if not Geometry2D.intersect_polygons(poly,world_polys[i]).is_empty():return true
	return false

func dress(d:Node3D,room:Node3D,points:PackedVector2Array,edges:Array,style:int,id:int,hallway:bool)->void:
	load_world(d.cells)
	style=clampi(style,0,STORY.size()-1)
	var model_mesh:=model(style)
	var bounds:=model_mesh.get_aabb().grow(.035)
	var wc:=Vector2(room.position.x,room.position.z)
	var choices:Array=[]
	for i in range(points.size()):
		if not edges[i]:continue
		var a:=points[i]
		var b:=points[(i+1)%points.size()]
		var v:Vector2=(b-a).normalized()
		if v.is_zero_approx():continue
		var outward:=Vector2(v.y,-v.x)
		if Geometry2D.is_point_in_polygon((a+b)*.5+outward*.08,points):outward=-outward
		# Main sight-lines stay clean; side faces first, rear next, foreground last.
		var score:=a.distance_to(b)*.53+absf(outward.x)*.34-outward.y*.40+float((i*7+id*13)%17)*.017
		choices.append([score,i,outward,v])
	choices.sort_custom(func(a:Array,b:Array)->bool:return a[0]>b[0])
	var trs:Array=[]
	var indices:=PackedInt32Array()
	var visited:=PackedVector2Array()
	for option:Array in choices:
		var idx:int=option[1]
		var a:=points[idx]
		var b:=points[(idx+1)%points.size()]
		var n:Vector2=option[2];var v:Vector2=option[3]
		# Don't span the mouth of an opening: shrink groups along shortest edge.
		for attempt in range(4):
			var sz:=clampf(a.distance_to(b)*.82,.33,.79 if hallway else 1.08)-float(attempt)*.045
			var motion:=.45+float((idx+id*3)%3)*.06
			var spot:=a.lerp(b,motion)+n*(.96+float(attempt)*.24)
			var clear:=true
			for occupied in visited:
				if spot.distance_to(occupied)<2.1:clear=false;break
			if not clear:continue
			var y:=.02 if style in [0,8,10,14,15,16,26,28] else .15
			var axis:=Basis(Vector3(v.x,0,v.y),Vector3.UP,Vector3(-v.y,0,v.x))
			var tr:=Transform3D(axis.scaled_local(Vector3(sz,sz,sz)),Vector3(spot.x,y,spot.y))
			if blocked(outline(bounds,tr,wc)):continue
			trs.append([tr,Color.WHITE])
			indices.append(idx)
			visited.append(spot)
			break
		if trs.size()>=(1 if hallway else 2):break
	if trs.is_empty():return
	# Dungeon.mult owns portable serialization of each batch transform.
	d.mult(room,model_mesh,trs,mat,true)
	var group:=room.get_child(room.get_child_count()-1)
	group.name="Story_"+STORY[style]
	group.set_meta("campaign_story_026",style)
	group.set_meta("closed_edge_indices",indices)
	var placements:Array[Transform3D]=[]
	for member:Array in trs:placements.append(member[0])
	group.set_meta("placement_transforms",placements)
	group.set_meta("placement_hull",bounds)
	# Intentionally static, no independent lights, paths, or collision nodes.

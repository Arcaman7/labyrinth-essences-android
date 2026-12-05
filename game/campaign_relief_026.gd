extends RefCounted
## Pure visual scenery. Sculpt-like lofts represent layered bedrock, cut benches,
## battered masonry, root banks, salt shelves, mineral fans and volcanic breaks.
## Generated only for a baked room, not on the render path.
const U:=.021
const DIALECT=[0,2,3,1,3,2,5,2,4,2,4,5,4,2,4,2,4,2,5,3,2,1,3,2,5,6,5,2,3,2,3,6]
const BURIED=[-.13,-.11,-.13,-.12,-.50,-.13,-.17]
# Each layer is width, depth, then vertical fraction, inside a conservative box.
# The sculptural profiles deliberately have ledges with a sharp crest and an uneven
# toe: the secondary silhouette makes them read as pieces of a larger stratum.
const SILHOUETTES=[
	[[1.,.98,0.],[.91,1.,.18],[1.,.91,.29],[.85,.85,.39],[.87,.76,.56],[.74,.61,.66],[.67,.55,.92]],
	[[1.,1.,0.],[1.,.95,.28],[.77,.68,.29],[.77,.68,.56],[.55,.47,.57],[.55,.47,.92]],
	[[1.,1.,0.],[1.,.88,.18],[.79,.74,.19],[.77,.65,.68],[.86,.71,.72],[.64,.52,.86],[.53,.39,.98]],
	[[1.,1.,0.],[1.,.98,.16],[.76,.65,.27],[.56,.54,.38],[.40,.41,.58],[.28,.32,.88],[.11,.16,1.]],
	[[1.,1.,0.],[.99,.99,.14],[.94,.97,.28],[.86,.90,.30],[.90,.75,.49],[.77,.72,.51],[.72,.59,.79]],
	[[1.,1.,0.],[.95,.95,.18],[.83,.77,.31],[.73,.69,.65],[.55,.52,.80],[.36,.41,.95],[.10,.15,1.]],
	[[1.,1.,0.],[.93,.89,.26],[.84,.92,.35],[.70,.69,.54],[.73,.74,.70],[.51,.55,.88],[.34,.40,.96]],
]
# Irregular, clockwise cross-sections. Different rock languages are built from
# their own outline and crest rhythm instead of a reused scaled cube.
const OUTLINES=[
	[Vector2(-.49,-.28),Vector2(-.31,-.49),Vector2(.16,-.44),Vector2(.45,-.28),Vector2(.48,.08),Vector2(.29,.44),Vector2(-.12,.47),Vector2(-.48,.24)],
	[Vector2(-.50,-.44),Vector2(-.27,-.46),Vector2(.34,-.43),Vector2(.5,-.32),Vector2(.48,.27),Vector2(.34,.44),Vector2(-.42,.43),Vector2(-.49,.29)],
	[Vector2(-.50,-.42),Vector2(-.32,-.47),Vector2(.36,-.45),Vector2(.48,-.41),Vector2(.50,.29),Vector2(.39,.46),Vector2(-.37,.46),Vector2(-.50,.36)],
	[Vector2(-.48,-.23),Vector2(-.20,-.44),Vector2(.09,-.48),Vector2(.44,-.16),Vector2(.49,.08),Vector2(.17,.43),Vector2(-.20,.46),Vector2(-.44,.19)],
	[Vector2(-.50,-.20),Vector2(-.35,-.47),Vector2(.22,-.43),Vector2(.46,-.25),Vector2(.50,.14),Vector2(.26,.46),Vector2(-.29,.47),Vector2(-.49,.29)],
	[Vector2(-.48,-.26),Vector2(-.04,-.48),Vector2(.31,-.38),Vector2(.48,-.07),Vector2(.41,.19),Vector2(.17,.44),Vector2(-.23,.39),Vector2(-.46,.11)],
	[Vector2(-.44,-.30),Vector2(-.25,-.45),Vector2(.14,-.47),Vector2(.45,-.24),Vector2(.47,.13),Vector2(.29,.47),Vector2(-.22,.42),Vector2(-.47,.21)],
]
var kit:Dictionary={}
var bounds:Array[Rect2]=[]
var polygons:Array[PackedVector2Array]=[]

func _polygon_table(d:Node)->void:
	if polygons.size()==d.cells.size():return
	for cell in d.cells:
		var v:=PackedVector2Array()
		for q in range(0,cell[0].size(),2):v.append(Vector2(cell[0][q],cell[0][q+1])*U)
		var b:=Rect2(v[0],Vector2.ZERO)
		for p in v:b=b.expand(p)
		bounds.append(b)
		polygons.append(v)

func _clear(rect:PackedVector2Array)->bool:
	var b:=Rect2(rect[0],Vector2.ZERO)
	for p in rect:b=b.expand(p)
	for i in bounds.size():
		if bounds[i].intersects(b,true) and not Geometry2D.intersect_polygons(rect,polygons[i]).is_empty():return false
	return true

static func footprint(p:Vector2,v:Vector2,outward:Vector2,width:float,depth:float)->PackedVector2Array:
	var x:=v*width*.5
	var z:=outward*depth*.5
	return PackedVector2Array([p-x-z,p+x-z,p+x+z,p-x+z])

func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,desired:Vector3)->void:
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.is_zero_approx():return
	if n.dot(desired)<0.0:
		var swap:=c;c=b;b=swap
		n=-n
	for p in [a,b,c]:
		st.set_normal(n)
		st.set_uv(Vector2(p.x+p.z*.21,p.y+p.z*.31))
		st.add_vertex(p)

func landform(family:int,chip:bool)->ArrayMesh:
	var k:=family*2+int(chip)
	if kit.has(k):return kit[k]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides:Array=OUTLINES[family]
	var rings:Array[PackedVector3Array]=[]
	var profile:Array=SILHOUETTES[family]
	for j in profile.size():
		var layer:Array=profile[j]
		var ring:=PackedVector3Array()
		for i in sides.size():
			var p:Vector2=sides[(i+2)%sides.size()] if chip else sides[i]
			var y:float=layer[2]
			var rugged:float=.022 if family in [1,2] else .054
			var cliff:float=sin(float(i)*2.399+float(family)*1.69)*sin(y*2.7+.3)*rugged
			var lean:float=y*(.16 if family in [3,5,6] else .056)
			var zz:float=y*(-.16 if family==3 else -.034)
			ring.append(Vector3(clampf(p.x*float(layer[0])+lean,-.50,.50),
				maxf(0.,y+cliff),clampf(p.y*float(layer[1])+zz,-.50,.50)))
		rings.append(ring)
	for j in rings.size()-1:
		for i in sides.size():
			var n:= (i+1)%sides.size()
			var a:Vector3=rings[j][i];var b:Vector3=rings[j][n]
			var c:Vector3=rings[j+1][n];var e:Vector3=rings[j+1][i]
			var outward:= (a+b)*.5
			outward.y=0.
			_triangle(st,a,b,c,outward)
			_triangle(st,a,c,e,outward)
	var ring:=rings.back() as PackedVector3Array
	var cap:=Vector3.ZERO
	for p in ring:cap+=p
	cap/=float(ring.size())
	cap.y+=.028 if family in [0,5,6] else .006
	for i in ring.size():_triangle(st,cap,ring[i],ring[(i+1)%ring.size()],Vector3.UP)
	var mesh:=st.commit()
	kit[k]=mesh
	return mesh

func dress(d:Node,room:Node3D,points:PackedVector2Array,closed:Array,style:int,room_id:int,hallway:bool,wall_skin:Material,trim_skin:Material)->void:
	_polygon_table(d)
	var family:int=DIALECT[clampi(style,0,DIALECT.size()-1)]
	var selected:Array[Dictionary]=[]
	var rr:=RandomNumberGenerator.new()
	rr.seed=416619+room_id*617+style*37
	var core:=Vector2(room.position.x,room.position.z)
	var cw:=Geometry2D.is_polygon_clockwise(points)
	var large:Array=[]
	var small:Array=[]
	var passage_edges:Array[Vector4]=[]
	for j in points.size():
		if not bool(closed[j]):
			var x:=points[j]+core
			var y:=points[(j+1)%points.size()]+core
			passage_edges.append(Vector4(x.x,x.y,y.x,y.y))
	for j in points.size():
		if not bool(closed[j]):continue
		var a:=points[j];var b:=points[(j+1)%points.size()]
		var width:=a.distance_to(b)
		if width<.045:continue
		var v:=(b-a)/width
		var edge_out:=Vector2(v.y,-v.x)*(-1. if cw else 1.)
		var mid:=a.lerp(b,rr.randf_range(.41,.59))
		var rear:float=-edge_out.y
		var score:=rear*1.65+clampf(width,.0,2.1)*.25+rr.randf_range(-.19,.17)
		selected.append({"q":j,"w":width,"v":v,"o":edge_out,"p":mid,"r":rear,"s":score})
	selected.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.s>b.s)
	var chosen:Array[Vector2]=[]
	var limit:=2 if hallway else 4
	var meta:=PackedInt32Array()
	for s in selected:
		if large.size()>=limit:break
		var v:Vector2=s.v;var o:Vector2=s.o;var mid:Vector2=s.p
		var crowded:=false
		for previous in chosen:
			if previous.distance_to(mid)<(1.49 if hallway else 2.44):crowded=true;break
		if crowded:continue
		var w:float=clampf(float(s.w)*1.42,.34 if hallway else .63,1.03 if hallway else 2.55)
		var dep:=clampf(w*.63,.33,1.37)
		var offset:=dep*.5+(.21 if hallway else .36)
		var backwards:float=maxf(.0,float(s.r))
		var high:float=(.37+backwards*.83)*(0.71 if hallway else 1.)
		if family in [0,1,2,5,6] and backwards>.26:
			high+=(.15 if hallway else .48)*rr.randf_range(.54,1.07)
		elif family==4:high*=.65
		if float(s.r)<-.34:high=minf(high,.27)
		var p:=mid+o*offset
		var area:=footprint(p+core,v,o,w+.065,dep+.065)
		var near_gap:=false
		for line in passage_edges:
			var gap:=Geometry2D.get_closest_point_to_segment(p+core,Vector2(line.x,line.y),Vector2(line.z,line.w))
			if gap.distance_to(p+core)<.19+Vector2(w,dep).length()*.53:near_gap=true;break
		if near_gap or not _clear(area):continue
		var tone:=rr.randf_range(.72,1.05)
		var tint:=Color(tone,tone,tone,1.)
		if family==4:tint=Color(tone*.84,tone*.96,tone,1.)
		if family==6:tint=Color(tone,tone*.89,tone*.79,1.)
		var yaw:=-v.angle()
		d.block(large,Vector3(p.x,BURIED[family],p.y),Vector3(w,high,dep),Vector3(0.,yaw,0.),tint)
		chosen.append(mid)
		meta.append(s.q)
		# Talus and fractured crest pieces live beyond, not inside, the actual wall.
		for k in (1 if hallway else 2):
			var frac:=rr.randf_range(.22,.40)
			var ww:=w*frac;var dd:=dep*rr.randf_range(.39,.59)
			var chip:=p+o*(dep*.64)+v*w*(-.25 if k==0 else .30)
			if not _clear(footprint(chip+core,v,o,ww+.08,dd+.08)):continue
			d.block(small,Vector3(chip.x,BURIED[family]+.025,chip.y),Vector3(ww,high*.54,dd),Vector3(0.,yaw,0.),tint.lightened(.04))
	# A handful of connectors are physically bookended by other rooms almost
	# touching their walls. Use one narrow cut bank rather than a wide formation.
	if large.is_empty():
		for s in selected:
			var v:Vector2=s.v;var o:Vector2=s.o;var mid:Vector2=s.p
			var width:=clampf(float(s.w)*1.69,.105,.28)
			var depth:=.13
			for dx in [.13,.26,.38,.53,.73,.92,1.18]:
				var p:Vector2=mid+o*float(dx)
				var near_gap:=false
				for line in passage_edges:
					var gap:=Geometry2D.get_closest_point_to_segment(p+core,Vector2(line.x,line.y),Vector2(line.z,line.w))
					if gap.distance_to(p+core)<.15:near_gap=true;break
				if near_gap or not _clear(footprint(p+core,v,o,width+.03,depth+.025)):continue
				d.block(large,Vector3(p.x,-.14,p.y),Vector3(width,.29 if float(s.r)<.05 else .55,depth),Vector3(0.,-v.angle(),0.),Color(.88,.9,.91))
				meta.append(s.q)
				break
			if not large.is_empty():break
	if not large.is_empty():
		d.mult(room,landform(family,false),large,wall_skin,true)
		var cluster:Node3D=room.get_child(room.get_child_count()-1)
		cluster.name="ExteriorRelief"
		cluster.set_meta("relief_family",family)
		cluster.set_meta("relief_edges",meta)
	if not small.is_empty():
		d.mult(room,landform(family,true),small,trim_skin,true)
		var crumbs:Node3D=room.get_child(room.get_child_count()-1)
		crumbs.name="ExteriorTalus"
		crumbs.set_meta("relief_family",family)
	room.set_meta("exterior_relief_026",large.size()+small.size())

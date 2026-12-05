extends Node
## Prefetch and prepare hidden render objects. The native packet is still the sole authority
## on where rooms have been seen and which foes currently exist / can be attacked.
const Actor=preload("res://actor.gd")
const FoeArt=preload("res://foe_visual.gd")
const Cast=preload("res://cast_surface_027.gd")
const TOTAL_WORLD_READ_CAP:=3
const ACTOR_READ_CAP:=2
const READY_FOE_CAP:=18
const SLEEP_FOE_CAP:=28
const U:=.021
const READ_AHEAD_CAP:=2
const PORTAL_APPROACH:=190.0
const ACTOR_RADIUS:=735.0
const ROSTER_BUCKET:=384.0
var world:Node3D
var avatars:Node3D
var cells:Array
var roster:Array
var room_jobs:Array[int]=[]
var actor_jobs:Array=[]
var room_priorities:Dictionary={}
var room_reads:Dictionary={}
var actor_reads:Dictionary={}
var max_total_reads:=0
var actor_source_refs:Dictionary={}
var actor_source_key:=Vector3i(-1,-1,-1)
var actor_asset_reads:=0
var prepared_actor_direct_reads:=0
var max_actor_warm_usec:=0
var max_room_warm_usec:=0
var room_unavailable:Dictionary={}
var foe_cells:Dictionary={}
var roster_index:Dictionary={}
var candidate_checks:=0
var full_scan_checks:=0
var room_centers:PackedVector2Array=PackedVector2Array()
var room_polygons:Array[PackedVector2Array]=[]
var last_visibility:Array=[]
var warmed_rooms:=0
var max_inflight:=0
var max_service_usec:=0
var cold_claim_usec:=0
var stock:Dictionary={}
var sleepers:Dictionary={}
var active:Dictionary={}
var last_bucket:=Vector2i(-2000,-2000)
var last_tile:=-999
var last_heading:=Vector2i(99,99)
var pos:=Vector2.ZERO
var service_count:=0
var cold_foes:=0
var ready_hits:=0
var dormant_hits:=0
var warm_foes:=0
var stock_total:=0
var prefer_actor:=false

func setup(d:Node3D,a:Node3D,layout:Dictionary) -> void:
	world=d;avatars=a;cells=layout.cells
	world.take_room_read=take_room_read
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/warm-roster.json"))
	roster=data if data is Array else []
	for index in range(roster.size()):
		var row:Array=roster[index]
		var at:=roster_bucket(Vector2(row[0],row[1]))
		if not roster_index.has(at):roster_index[at]=PackedInt32Array()
		var members:PackedInt32Array=roster_index[at]
		members.append(index)
		roster_index[at]=members
	for cell in cells:
		var polygon:=PackedVector2Array()
		for i in range(0,cell[0].size(),2):polygon.append(Vector2(cell[0][i],cell[0][i+1]))
		room_polygons.append(polygon)
		room_centers.append(Vector2(cell[4],cell[5]))

func roster_bucket(v:Vector2) -> Vector2i:
	return Vector2i(floori(v.x/ROSTER_BUCKET),floori(v.y/ROSTER_BUCKET))

func near_roster(center:Vector2) -> PackedInt32Array:
	var low:=roster_bucket(center-Vector2.ONE*ACTOR_RADIUS)
	var high:=roster_bucket(center+Vector2.ONE*ACTOR_RADIUS)
	var found:=PackedInt32Array()
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var k:=Vector2i(x,y)
			if roster_index.has(k):found.append_array(roster_index[k])
	# Match the old stable input ordering even when two scores are identical.
	found.sort()
	return found

func roster_cell(index:int) -> int:
	# Memoize only approached encounters rather than scanning the whole campaign at boot.
	if foe_cells.has(index):return foe_cells[index]
	var r:Array=roster[index]
	var p:=Vector2(r[0],r[1])
	var closest:=-1
	var distance:=INF
	for i in range(cells.size()):
		var sq:=p.distance_squared_to(room_centers[i])
		if sq>720.*720.:continue
		if Geometry2D.is_point_in_polygon(p,room_polygons[i]):
			closest=i
			break
		if sq<distance:closest=i;distance=sq
	foe_cells[index]=closest
	return closest

func key(kind:int,big:bool,zone:int) -> Vector3i:
	return Vector3i(kind,int(big),zone)

func key_of(a:Node3D) -> Vector3i:
	return key(a.actor_kind,a.boss,a.visual_zone)

func instantiate(kind:int,big:bool,zone:int) -> Node3D:
	var a:=Actor.new()
	a.hide()
	avatars.add_child(a)
	a.setup(world,kind,false,big,zone)
	return a

func claim(id:int,kind:int,big:bool,zone:int) -> Node3D:
	var k:=key(kind,big,zone)
	if sleepers.has(id):
		var a:Node3D=sleepers[id]
		sleepers.erase(id)
		if key_of(a)==k:
			dormant_hits+=1
			a.initial=true
			a.dead_time=-1.0
			if is_instance_valid(a.figure):a.figure.last_t=-1000.0
			return a
		a.queue_free()
	if stock.has(k) and not stock[k].is_empty():
		var pair:Array=stock[k].pop_back()
		stock_total-=1
		if stock[k].is_empty():stock.erase(k)
		ready_hits+=1
		return pair[0]
	cold_foes+=1
	poll_actor_source()
	var t:=Time.get_ticks_usec()
	var result:=instantiate(kind,big,zone)
	cold_claim_usec+=Time.get_ticks_usec()-t
	return result

func retire(id:int,a:Node3D) -> void:
	a.hide()
	if sleepers.has(id):sleepers[id].queue_free()
	sleepers[id]=a

func update_active(live:Dictionary) -> void:
	active.clear()
	for a in live.values():
		var k:=key_of(a)
		active[k]=int(active.get(k,0))+1
	for id in sleepers:
		var a:Node3D=sleepers[id]
		if Vector2(a.position.x,a.position.z).distance_squared_to(pos*U)<17.0*17.0:
			var k:=key_of(a)
			active[k]=int(active.get(k,0))+1

func portal_pos(link:Array) -> Vector2:
	var mid:float=(float(link[3])+float(link[4]))*.5
	return Vector2(float(link[2]),mid) if int(link[1]) in [1,2] else Vector2(mid,float(link[2]))

func plan(f:Dictionary) -> void:
	var h:Array=f.hero
	pos=Vector2(h[0],h[1])
	# 48 world units catches door swerves before the next room becomes visible.
	var bucket:=Vector2i(floori(pos.x/48.),floori(pos.y/48.))
	var c:int=int(f.vis[0][0]) if not f.vis.is_empty() else 0
	if c<0 or c>=cells.size():c=0
	var face:=Vector2.ZERO
	if h.size()>8:face=Vector2(h[7],h[8]).normalized()
	var face_tag:=Vector2i(roundi(face.x),roundi(face.y))
	if bucket==last_bucket and c==last_tile and face_tag==last_heading and f.vis==last_visibility:return
	last_bucket=bucket;last_tile=c;last_heading=face_tag
	last_visibility=f.vis.duplicate(true)
	var probe:=pos+face*PORTAL_APPROACH
	room_jobs.clear();actor_jobs.clear();room_priorities.clear()
	# The native packet controls all reveal. These scores schedule hidden assets only.
	var routes:Dictionary={c:0.}
	for link in cells[c][7]:
		var neighbor:int=link[0]
		var door:=portal_pos(link)
		var distance:=door.distance_to(probe)
		routes[neighbor]=distance+32.
		for branch in cells[neighbor][7]:
			var next:int=branch[0]
			if next==c:continue
			var score:=distance+door.distance_to(portal_pos(branch))*.64+93.
			routes[next]=minf(score,float(routes.get(next,INF)))
	for pair in f.vis:
		var id:int=pair[0]
		if id<0 or id>=cells.size() or id==c:continue
		routes[id]=minf(float(routes.get(id,INF)),150.+float(pair[1])*180.+room_centers[id].distance_to(probe)*.25)
	var candidates:Array=[]
	for id:int in routes:
		var distance:=room_centers[id].distance_to(probe)
		if distance<1350. and not world.rooms.has(id) and not room_unavailable.has(id):
			candidates.append([float(routes[id])+distance*.22,id])
	candidates.sort_custom(func(a:Array,b:Array) -> bool:return a[0]<b[0])
	for i in range(mini(12,candidates.size())):
		var id:int=candidates[i][1]
		room_jobs.append(id);room_priorities[id]=candidates[i][0]
	var physical_candidates:=near_roster(probe)
	candidate_checks+=physical_candidates.size()
	full_scan_checks+=roster.size()
	for k:int in physical_candidates:
		var spec:Array=roster[k]
		var actual:=Vector2(spec[0],spec[1])
		var dist:=actual.distance_to(probe)
		if dist>ACTOR_RADIUS:continue
		var cell:=roster_cell(k)
		if not routes.has(cell) and actual.distance_squared_to(pos)>330.*330.:continue
		actor_jobs.append([dist*.64+float(routes.get(cell,510.))*.66,spec])
	actor_jobs.sort_custom(func(a:Array,b:Array) -> bool:return a[0]<b[0])

func trim() -> bool:
	if not world.pending_retire.is_empty():
		var room:Node3D=world.pending_retire.pop_front()
		room.queue_free()
		return true
	if not sleepers.is_empty():
		var id:Variant=sleepers.keys()[0]
		if sleepers.size()>SLEEP_FOE_CAP or Vector2(sleepers[id].position.x,sleepers[id].position.z).distance_squared_to(pos*U)>34.*34.:
			sleepers[id].queue_free()
			sleepers.erase(id)
			return true
	for k in stock:
		var row:Array=stock[k]
		if not row.is_empty() and Vector2(row[0][1]).distance_squared_to(pos)>1050.*1050.:
			var pair:Array=row.pop_front()
			pair[0].queue_free()
			stock_total-=1
			if row.is_empty():stock.erase(k)
			return true
	return false

func take_room_read(id:int) -> PackedScene:
	if not room_reads.has(id):return null
	# A room already requested by the native visibility packet is mandatory.
	# Join its sole outstanding read rather than launching a duplicate load.
	var path:String=room_reads[id]
	room_reads.erase(id)
	room_jobs.erase(id)
	return ResourceLoader.load_threaded_get(path) as PackedScene

func room_work(force:bool) -> bool:
	if force:
		# Deterministic tooling path only; normal frames never block on a predictive read.
		for id:int in room_jobs:
			if not world.rooms.has(id) and world.rooms.size()<world.ROOM_LIMIT and world.prepare_room(id,false):
				room_jobs.erase(id)
				warmed_rooms+=1
				return true
		return false
	var finished:=false
	for id:int in room_reads.keys():
		var path:String=room_reads[id]
		var state:=ResourceLoader.load_threaded_get_status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if state==ResourceLoader.THREAD_LOAD_LOADED:
			# Holding this instance keeps it in ResourceLoader's cache while
			# Dungeon.prepare_room binds the exact room data and transforms.
			var scene:=ResourceLoader.load_threaded_get(path) as PackedScene
			if scene!=null and room_priorities.has(id) and not world.rooms.has(id) and world.rooms.size()<world.ROOM_LIMIT:
				var started:=Time.get_ticks_usec()
				if world.prepare_room(id,false,scene):warmed_rooms+=1
				max_room_warm_usec=maxi(max_room_warm_usec,Time.get_ticks_usec()-started)
				finished=true
		else:
			if state==ResourceLoader.THREAD_LOAD_FAILED:ResourceLoader.load_threaded_get(path)
			room_unavailable[id]=true
		room_reads.erase(id)
		if finished:
			room_jobs.erase(id)
			return true
	if room_reads.size()>=READ_AHEAD_CAP or room_reads.size()+actor_reads.size()>=TOTAL_WORLD_READ_CAP or world.rooms.size()>=world.ROOM_LIMIT:return false
	for id:int in room_jobs:
		if world.rooms.has(id) or room_reads.has(id) or room_unavailable.has(id):continue
		var path:String=world.room_path(id)
		if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path,"PackedScene",false)!=OK:
			room_unavailable[id]=true
			continue
		room_reads[id]=path
		max_inflight=maxi(max_inflight,room_reads.size())
		max_total_reads=maxi(max_total_reads,room_reads.size()+actor_reads.size())
		break # Starting an I/O job is cheap: this frame may still construct a foe.
	return false

func poll_actor_source() -> void:
	for path:String in actor_reads.keys():
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var asset:Resource=null
		if status==ResourceLoader.THREAD_LOAD_LOADED or status==ResourceLoader.THREAD_LOAD_FAILED:
			asset=ResourceLoader.load_threaded_get(path)
		if path.begins_with(Cast.BUNDLES):Cast.accept(path,asset)
		# A turn can supersede this request; only retain non-texture assets
		# for the encounter currently being prepared.
		if asset==null or actor_reads[path]==actor_source_key:actor_source_refs[path]=asset
		actor_reads.erase(path)

func actor_source_ready(k:Vector3i) -> bool:
	if k!=actor_source_key:actor_source_refs.clear();actor_source_key=k
	var profile:String=Actor.model_profile(k.x,false,bool(k.y),k.z)
	var dependencies:Array[String]=[]
	if not profile.is_empty():
		dependencies.append("res://assets/figures/"+profile+".glb")
		var kit:String=FoeArt.LOOK.get(FoeArt.profile_id(k.x,k.z),FoeArt.LOOK[0])[0]+("_elite" if bool(k.y) else "")
		var weapon:int=FoeArt.weapon(k.x)
		if not FoeArt.built_mesh.has(kit):dependencies.append("res://assets/baked_foes/"+kit+".res")
		if not FoeArt.arm_meshes.has(weapon):dependencies.append("res://assets/baked_foes/arm_%02d.res"%weapon)
	dependencies.append_array(Cast.missing_paths(FoeArt.material_families(k.x,bool(k.y),k.z)))
	var waiting:=false
	for path in dependencies:
		if actor_source_refs.has(path):
			continue
		if actor_reads.has(path):
			actor_reads[path]=k
			waiting=true
			continue
		if ResourceLoader.has_cached(path):
			var cached:=ResourceLoader.get_cached_ref(path)
			if cached!=null:
				actor_source_refs[path]=cached
				if path.begins_with(Cast.BUNDLES):Cast.accept(path,cached)
				continue
		if not ResourceLoader.exists(path):continue
		if actor_reads.size()>=ACTOR_READ_CAP or actor_reads.size()+room_reads.size()>=TOTAL_WORLD_READ_CAP:
			waiting=true
			continue
		if ResourceLoader.load_threaded_request(path,"",false)==OK:
			actor_reads[path]=k
			actor_asset_reads+=1
			max_total_reads=maxi(max_total_reads,room_reads.size()+actor_reads.size())
			waiting=true
	return not waiting

func actor_work(force:bool) -> bool:
	if stock_total>=READY_FOE_CAP:return false
	var found:Dictionary={}
	for item in actor_jobs:
		var spec:Array=item[1]
		var k:=key(int(spec[2]),bool(spec[3]),int(spec[4]))
		found[k]=int(found.get(k,0))+1
		var buffered:int=stock[k].size() if stock.has(k) else 0
		if buffered+int(active.get(k,0))>=found[k]:continue
		if not force and not actor_source_ready(k):return false
		var started:=Time.get_ticks_usec()
		var first_reads:=Cast.direct_reads
		var a:=instantiate(k.x,bool(k.y),k.z)
		if not force:prepared_actor_direct_reads+=Cast.direct_reads-first_reads
		max_actor_warm_usec=maxi(max_actor_warm_usec,Time.get_ticks_usec()-started)
		if not stock.has(k):stock[k]=[]
		stock[k].append([a,Vector2(spec[0],spec[1])])
		stock_total+=1;warm_foes+=1
		return true
	return false

func service(force:bool=false,allow_actor:bool=true) -> void:
	var t:=Time.get_ticks_usec()
	do_service(force,allow_actor)
	max_service_usec=maxi(max_service_usec,Time.get_ticks_usec()-t)

func do_service(force:bool,allow_actor:bool) -> void:
	service_count+=1
	if not force:poll_actor_source()
	# At most one heavy scene job per rendered frame. Alternate rooms and foes.
	# Every few frames retire one invisible object, so large jumps never cause a batch destruction.
	if (service_count%4==0 or world.pending_retire.size()>3) and trim():return
	if not allow_actor:
		room_work(force)
		return
	prefer_actor=not prefer_actor
	if prefer_actor:
		if actor_work(force):return
		room_work(force)
	else:
		if room_work(force):return
		actor_work(force)

func _exit_tree() -> void:
	# Godot's loader exposes no cancellation; do not retain completed request refs
	# on scene teardown. Steady state uses a shared three-job I/O budget.
	for path:String in room_reads.values():
		ResourceLoader.load_threaded_get(path)
	room_reads.clear()
	for path:String in actor_reads:
		ResourceLoader.load_threaded_get(path)
	actor_reads.clear()

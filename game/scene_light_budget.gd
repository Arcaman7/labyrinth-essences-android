extends RefCounted
## Existing fixtures may keep their flame mesh visible without keeping a costly
## dynamic point-light on every tile. Rank nearby actual fixtures with hysteresis.
const LIMIT:=6
const REACH_SQ:=14.0*14.0
const STEP_SQ:=.30*.30
var last_position:=Vector3.INF
var active:Dictionary={}
var signature:=0
var peak:=0
var scans:=0

func update(owner:Node3D,vis:Dictionary,p:Vector3,time:float) -> void:
	var shape:=hash(vis)
	if last_position==Vector3.INF or shape!=signature or p.distance_squared_to(last_position)>STEP_SQ:
		signature=shape
		last_position=p
		scans+=1
		var ranked:Array=[]
		var count:=0
		for id in vis:
			if int(vis[id])>=3 or not owner.rooms.has(id):continue
			for light_node in owner.rooms[id].get_meta("fog_lights"):
				if not is_instance_valid(light_node):continue
				var l:OmniLight3D=light_node
				var dist:=p.distance_squared_to(l.global_position)
				if dist>REACH_SQ or l.light_energy<.006:
					if l.visible:l.hide()
					continue
				var iid:=l.get_instance_id()
				var value:=dist*(.81 if active.has(iid) else 1.0)*(.72 if vis[id]==1 else 1.0)
				l.hide()
				ranked.append([value,l])
		ranked.sort_custom(func(a:Array,b:Array) -> bool:return a[0]<b[0])
		# Don't keep references to rooms after eviction. Nodes in a culled room
		# deactivate naturally even if eviction happens between ranking samples.
		active.clear()
		for q in range(ranked.size()):
			var l:OmniLight3D=ranked[q][1]
			var should_show:=q<LIMIT
			# Preserve light instance state for unaffected practicals.
			if l.visible!=should_show:l.visible=should_show
			if should_show:
				active[l.get_instance_id()]=weakref(l)
				count+=1
		peak=maxi(peak,count)
	for entry in active.values():
		var lamp:OmniLight3D=entry.get_ref()
		if not is_instance_valid(lamp) or not lamp.is_visible_in_tree() or not lamp.has_meta("wavering"):continue
		var phase:float=lamp.get_meta("wavering")
		var fine:=sin(time*8.6+phase)*.086+sin(time*13.8+phase*1.72)*.045
		lamp.light_energy=2.04+sin(time*2.7+phase)*.14+fine

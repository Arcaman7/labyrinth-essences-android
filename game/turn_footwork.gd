extends RefCounted
## Low-speed turns settle onto one foot. Only the free foot is lifted and re-planted.
## This does not move the gameplay root, collision shape or attacks.
var locks:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var start:=Vector3.ZERO
var aimed:=Vector3.ZERO
var blend:=0.0
var step_age:=0.0
var active_leg:=-1
var next_leg:=0
var step_count:=0
var is_primed:=false
var previous_root:=Vector3.ZERO
var planted_drift:=0.0
var planted_yaw:=0.0
var pivot_pending:=false

static func soft(p:float) -> float:
	var x:=clampf(p,0.,1.)
	return x*x*(3.-2.*x)

func reset() -> void:
	is_primed=false
	blend=0.
	active_leg=-1
	pivot_pending=false

func solve(targets:Array[Vector3],root:Vector3,yaw:float,scale_by:float,speed:float,combat:float,dt:float) -> Array[Vector3]:
	var b:=Basis(Vector3.UP,yaw)
	var width:=scale_by
	var worlds:Array[Vector3]=[root+b*targets[0]*width,root+b*targets[1]*width]
	if (root-previous_root).length_squared()>.34:reset()
	previous_root=root
	var calm:=speed<.27 and combat<.30
	if not calm:
		blend=move_toward(blend,0.0,dt*13.0)
		if blend<=.001:
			reset()
			return targets
	else:
		if not is_primed:
			locks=worlds.duplicate()
			active_leg=-1
			planted_yaw=yaw
			pivot_pending=false
			is_primed=true
		blend=move_toward(blend,1.0,dt*12.0)
	if is_primed and calm:
		if absf(angle_difference(planted_yaw,yaw))>.145:pivot_pending=true
		if active_leg<0 and pivot_pending:
			var first:=worlds[next_leg].distance_to(locks[next_leg])
			var alternate:=1-next_leg
			if first>.087*width or worlds[alternate].distance_to(locks[alternate])>.121*width:
				active_leg=next_leg if first>.056*width else alternate
				step_age=0.0
				start=locks[active_leg]
				aimed=worlds[active_leg]
		elif active_leg>=0:
			step_age+=dt
			var q:=clampf(step_age/.155,0.,1.)
			aimed=aimed.lerp(worlds[active_leg],1.0-exp(-dt*(13.0+10.0*q)))
			if q>=1.0:
				locks[active_leg]=aimed
				var other:=1-active_leg
				if locks[other].distance_to(worlds[other])<.060*width:
					planted_yaw=yaw
					pivot_pending=false
				next_leg=other
				active_leg=-1
				step_count+=1
	var q:=clampf(step_age/.155,0.,1.)
	var out:Array[Vector3]=[]
	for i in range(2):
		var resting:=locks[i] if is_primed else worlds[i]
		var y:=0.
		if i==active_leg:
			resting=start.lerp(aimed,soft(q))
			y=sin(PI*q)*.115*blend
		var fix:=resting-worlds[i]
		fix.y=0.0
		fix=fix.limit_length(.18*width)
		planted_drift=fix.length()
		var p:=targets[i]+b.inverse()*fix*(blend/width)
		var side:=1.0 if i==1 else -1.0
		p.x=maxf(.045,p.x*side)*side
		p.y+=y
		out.append(p)
	return out

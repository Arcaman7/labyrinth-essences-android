extends RefCounted
## A visual gait continuation. The gameplay pose and timestamps never pass through it.
var previous_speed:=0.0
var remaining_phase:=0.0
var remaining_time:=0.0
var duration:=0.15
var landing_weight:=0.0
var initial_weight:=0.0
var land_count:=0
var contact_phase:=-1.0
var prior_attack:=1000.0
var previous_release:=0.0
var residual:=0.0

static func soft(p:float) -> float:
	var a:=clampf(p,0.0,1.0)
	return a*a*(3.0-2.0*a)

func reset() -> void:
	previous_speed=0.
	remaining_phase=0.;remaining_time=0.;landing_weight=0.;initial_weight=0.
	contact_phase=-1.;prior_attack=1000.;previous_release=0.;residual=0.

func cadence(phase:float,natural_step:float,speed:float,hint:float,weight:float,
		duty:float,heavy:bool,dt:float,free:bool=true,settle_offset:float=0.) -> float:
	if not free:
		remaining_time=0.;landing_weight=0.;previous_speed=speed
		return fposmod(phase+natural_step,1.0)
	var was_moving:=previous_speed>.32
	previous_speed=speed
	var moving:=speed>.19 or hint>.18
	if moving:
		remaining_time=0.;landing_weight=0.
		return fposmod(phase+natural_step,1.0)
	if was_moving and remaining_time<=0. and weight>.18:
		# There is one airborne foot outside the short overlapping stance window.
		var q:=fposmod(phase,.5)
		var overlap:=clampf(duty-.5-absf(settle_offset),.022,.18)
		if q>overlap+.008:
			remaining_phase=.5-q+.002
			duration=clampf(.096+remaining_phase*.20+(0.027 if heavy else 0.),.10,.195)
			remaining_time=duration
			initial_weight=weight
			contact_phase=fposmod(phase+remaining_phase,1.0)
	if remaining_time>0.:
		var old:=remaining_time
		remaining_time=maxf(0.,old-dt)
		var q0:=1.0-old/duration
		var q1:=1.0-remaining_time/duration
		var left:=remaining_phase*(soft(q1)-soft(q0))
		landing_weight=initial_weight*(1.0-soft(q1*.94))
		if remaining_time<=0.:
			land_count+=1
			landing_weight=0.
		return fposmod(phase+left,1.0)
	landing_weight=0.
	return fposmod(phase+natural_step,1.0)

func recoil(age:float,impact:float,after:float,weapon:int,dt:float) -> float:
	if age<prior_attack-.032 and age>=0.0 and age<.10:
		var weight:float=[.72,.42,.58,.98,.53,.78,.62][clampi(weapon,0,6)]
		residual=clampf(previous_release*weight,0.,.85) if prior_attack<.84 else 0.0
	prior_attack=age
	previous_release=after
	residual*=exp(-dt*(15.0 if weapon==3 else 21.0))
	# Residual weight is a shoulder/wrist offset only. It is zero at authoritative contact.
	return residual*(1.0-soft(age/maxf(.05,impact*.78)))

static func damped(pos:Vector2,speed:Vector2,target:Vector2,frequency:float,dt:float) -> Vector4:
	var k:=maxf(0.,dt)
	var off:=pos-target
	var v:=speed+off*frequency
	var gain:=exp(-frequency*k)
	var next:=target+(off+v*k)*gain
	var velocity:Vector2=(speed-v*frequency*k)*gain
	return Vector4(next.x,next.y,velocity.x,velocity.y)

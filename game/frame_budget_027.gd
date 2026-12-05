extends RefCounted
## Pixel budget for the 3D framebuffer only. No mid-fight resolution changes:
## resizing an active render target can itself create a frame spike.
const MOBILE_CAP:=1760.0*990.0
const FLOOR_SCALE:=.58
static func android_scale(window_px:Vector2,viewport_px:Vector2)->float:
	var x:=maxf(window_px.x,viewport_px.x)
	var y:=maxf(window_px.y,viewport_px.y)
	if x*y<=MOBILE_CAP:return 1.
	return clampf(floorf(sqrt(MOBILE_CAP/(x*y))*100.0)/100.0,FLOOR_SCALE,1.)

static func may_hold_3d(before:Dictionary,after:Dictionary,fall_pending:bool)->bool:
	if before.is_empty() or after.state==1:return false
	if fall_pending:return false
	# Title and the class picker hide world actors; their boundary still needs
	# a presentation pass. Static overlays do not need a new copy of the scene
	# when every actual visible gameplay field has the same value.
	if before.state!=after.state and (before.state in [0,6] or after.state in [0,6,4,5]):return false
	return after.time==before.time and after.cam==before.cam and after.hero==before.hero and after.vis==before.vis and after.closed==before.closed and after.foes==before.foes and after.get("pose_extra")==before.get("pose_extra")

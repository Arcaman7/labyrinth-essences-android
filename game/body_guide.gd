extends Node2D
# Ranged aim guide, projected from the same body-level origin as selection.
var ready_line:=false
var targeted:=false
var start:=Vector2.ZERO
var finish:=Vector2.ZERO
func update_line(a:Vector2,b:Vector2,selected:bool) -> void:
	start=a;finish=b;targeted=selected
	ready_line=a.distance_to(b)>5.
	queue_redraw()
func clear() -> void:
	if not ready_line:return
	ready_line=false
	queue_redraw()
func _draw() -> void:
	if not ready_line:return
	var hue:=Color(.67,.92,.79,.87) if targeted else Color(.77,.83,.76,.53)
	draw_line(start,finish,Color(.08,.14,.12,.65),3.7,true)
	draw_line(start,finish,hue,1.35,true)
	draw_arc(finish,4.6,0,TAU,24,hue,1.35,true)

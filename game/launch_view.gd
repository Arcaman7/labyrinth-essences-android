extends Control
## Stable launch surface shared by the lightweight entry and the live scene.
## Fraction represents ordered startup milestones; only resource I/O reports a measured sub-fraction.
const FontFace=preload("res://assets/NotoSans-Regular.ttf")
const TitleFace=preload("res://assets/NotoSerif-Bold.ttf")
const GOLD=Color("#e4b773")
const ICE=Color("#acc8c8")
var stage:=0
var fraction:=.03
var status:="Загрузка движка и ресурсов"
var error:=""
var stages:Array[int]=[0]
var phase:=0.0

func advance(next:int,progress:float,label:String) -> void:
	if not error.is_empty() or next<stage:return
	if next>stage:
		stage=next
		stages.append(next)
	fraction=maxf(fraction,clampf(progress,0.,.99 if stage<6 else 1.))
	status=label
	queue_redraw()

func fail(reason:String) -> void:
	error=reason
	set_process(false)
	queue_redraw()

func _process(dt:float) -> void:
	phase=fmod(phase+dt,12.)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101e26"))
	var scale:=clampf(minf(size.x/780.0,size.y/420.0),.40,1.35)
	var c:=size*.5
	draw_set_transform(c,0.,Vector2.ONE*scale)
	# Geometry only: the loader does not depend on world textures or models.
	var emblem:=Vector2(0,-100)
	draw_circle(emblem,58.,Color("#142832"))
	draw_arc(emblem,57.,0.,TAU,64,Color("#324954"),1.2,true)
	draw_arc(emblem,62.,-PI/2.,-PI/2.+TAU*fraction,56,GOLD if error.is_empty() else Color("#dc8e7c"),2.,true)
	for i in range(8):
		var angle:=TAU*float(i)/8.
		var dir:=Vector2(cos(angle),sin(angle))
		draw_line(emblem+dir*47.,emblem+dir*53.,Color("#526566"),1.2,true)
	var glow:=.72+.12*sin(phase*TAU) if error.is_empty() else .40
	var flame:=emblem+Vector2(0,5)
	draw_circle(flame,15.,Color(.72,.37,.11,.21*glow))
	draw_colored_polygon(PackedVector2Array([flame+Vector2(0,-19),flame+Vector2(10,4),flame+Vector2(7,12),flame+Vector2(-7,12),flame+Vector2(-10,4)]),Color(1.,.69,.32,glow))
	draw_polyline(PackedVector2Array([emblem+Vector2(-12,-22),emblem+Vector2(12,-22),emblem+Vector2(17,21),emblem+Vector2(-17,21),emblem+Vector2(-12,-22)]),GOLD,2.,true)
	draw_line(emblem+Vector2(-21,22),emblem+Vector2(21,22),GOLD,2.,true)
	draw_arc(emblem+Vector2(0,-23),8.,PI,TAU,20,GOLD,1.7,true)
	centered(TitleFace,"Лабиринт эссенций",0.,32,Color("#f1e4cb"))
	centered(FontFace,"3D  •  ПОДГОТОВКА К ЗАПУСКУ",31.,12,Color("#d1a878"))
	var lane:=Rect2(Vector2(-209,55),Vector2(418,8))
	draw_rect(lane,Color("#253b45"))
	draw_rect(Rect2(lane.position,Vector2(lane.size.x*fraction,lane.size.y)),GOLD if error.is_empty() else Color("#c47e6e"))
	if error.is_empty() and stage<6:
		var dot:=lane.position+Vector2(lane.size.x*fraction,4.)
		draw_circle(dot,3.8,Color(1.,.82,.54,glow))
	centered(FontFace,status if error.is_empty() else error,98.,18,ICE if error.is_empty() else Color("#f0b3a5"))
	if not error.is_empty():
		centered(FontFace,"Перезапустите игру. Сохранения не удалены.",130.,14,ICE)
	draw_set_transform(Vector2.ZERO)

func centered(face:Font,label:String,y:float,px:int,color:Color) -> void:
	var width:=face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1.,px).x
	draw_string(face,Vector2(-width*.5,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1.,px,color)

extends Node2D
var icon_paths: Array=[]
static var icon_bank:Dictionary={}
static var radial_bank:GradientTexture2D
var rounded:Dictionary={}
var labels:Dictionary={}
var label_fifo:Array[String]=[]
static var unit_oval:=PackedVector2Array()
static var oval_triangles:=PackedInt32Array()
var showing_revision:=0
var paint_meta:=true
var grid: Array=[]
var cols: Array=[]
var bars: Array=[]
var nodes: Array=[]
var status: String=""
var alert:=false
var font:=preload("res://assets/NotoSans-Regular.ttf")
var heavy:=preload("res://assets/NotoSans-Bold.ttf")
var serif:=preload("res://assets/NotoSerif-Bold.ttf")
var clip_set: Array[Rect2]=[]
var state:=0
var dark_layers: Array=[]
var sprite_region: Dictionary={}
var custom_hud:Dictionary={}
var radial: GradientTexture2D
var control_transform:=Transform2D.IDENTITY
# Keep the original draw packet/hit boxes intact, and tune only labels whose
# enclosing rectangles were checked at the native 1040x480 phone layout.
const PURPOSE_COPY:Dictionary={
	"КРУГИ":"ДРЕВО",
	"Два пальца меняют масштаб":"Масштаб: два пальца или + / −",
	"Вес узла растёт от I к VI":"Внешние круги дают больший эффект",
	"Открытые места · без телепорта":"Карта без телепорта",
	"Справа: базовый урон / пауза между ударами. Оружие доступно всем классам.":"Справа: урон / пауза между ударами. Оружие доступно всем.",
	"Нажми открытое умение, чтобы установить его":"Нажми открытое умение для установки",
	"СЛЕВА · ДВИЖЕНИЕ":"ДВИЖЕНИЕ · НАЖМИ СЛЕВА",
	"ПОТЯНИ ДЛЯ ПРИЦЕЛА":"ПОТЯНИ, ЧТОБЫ ПРИЦЕЛИТЬСЯ"
}
const UI_STATUS:Dictionary={"ПРОЙДЕНО":true,"ТЫ ЗДЕСЬ":true,"НЕ НАЙДЕНО":true,"В РУКЕ":true,"СБРОС":true,"ПРОБА":true}
const UI_NAV:Dictionary={"НАЗАД":true,"В БОЙ":true,"СБОРКИ":true,"УМЕНИЯ":true,"КАРТА":true,"СНАРЯЖЕНИЕ":true,"ОРУЖИЕ":true,"БРОНЯ":true,"РЕЛИКВИИ":true,"КУЗНИЦА":true}


func setup(lay: Dictionary) -> void:
	icon_paths=lay.atlas[0];grid=lay.atlas[1];cols=lay.atlas[2]
	if radial_bank==null:
		var gr:=Gradient.new()
		gr.set_color(0,Color.WHITE);gr.set_color(1,Color(1,1,1,0))
		radial_bank=GradientTexture2D.new();radial_bank.gradient=gr
		radial_bank.width=64;radial_bank.height=64
		radial_bank.fill=GradientTexture2D.FILL_RADIAL
		radial_bank.fill_from=Vector2(.5,.5);radial_bank.fill_to=Vector2(1,.5)
	radial=radial_bank
	if unit_oval.is_empty():
		unit_oval.resize(35)
		for i in range(35):
			var a:=i*TAU/34
			unit_oval[i]=Vector2(cos(a),sin(a))
		# All filled ellipses are convex and have the same topology.
		for i in range(1,33):
			oval_triangles.append_array(PackedInt32Array([0,i,i+1]))

func layer_texture(idx:int) -> Texture2D:
	if idx<0 or idx>=icon_paths.size():return null
	var path:String=icon_paths[idx]
	if not icon_bank.has(path):
		var uri:String="res://"+path if path.begins_with("assets/") else "res://assets/art/"+path
		icon_bank[path]=load(uri) if ResourceLoader.exists(uri) else null
	return icon_bank[path]

func preload_one(indices:Array) -> bool:
	for item in indices:
		if int(item[0])!=7:continue
		var idx:int=item[1]
		if idx>=0 and idx<icon_paths.size() and not icon_bank.has(icon_paths[idx]):
			layer_texture(idx)
			return true
	return false

func present_ui(content:Variant,mode:int,prompt:bool) -> void:
	var dirty:=mode!=state or prompt!=alert
	state=mode;alert=prompt
	if content is Array:
		nodes=content
		dirty=true
	if dirty:
		showing_revision+=1
		queue_redraw()

func argb(c: int) -> Color:
	return Color8((c>>16)&255,(c>>8)&255,c&255,(c>>24)&255)

func ellipse(p:Vector2,r:Vector2) -> PackedVector2Array:
	# Keep the point generation in native code (rather than 35 VM reads/writes).
	return Transform2D(Vector2(r.x,0),Vector2(0,r.y),p)*unit_oval

func label_line(type:Font,s:String,px:int) -> TextLine:
	var k:=str(type.get_instance_id())+":"+str(px)+":"+s
	var line:TextLine=labels.get(k)
	if line!=null:return line
	# Draw and measure with the same shaped line. FIFO eviction avoids a full
	# cache clear while first opening a dense screen, or after a tree zoom.
	if label_fifo.size()>=384:labels.erase(label_fifo.pop_front())
	line=TextLine.new()
	line.set_text_overrun_behavior(TextServer.OVERRUN_TRIM_CHAR)
	line.add_string(s,type,px)
	label_fifo.push_back(k)
	labels[k]=line
	return line

func label_size(type:Font,s:String,px:int) -> Vector2:
	return label_line(type,s,px).get_size()

func shade(text:String, p:Vector2, sz:int, c:Color, center:bool=true, type:Font=null) -> void:
	var pp:=p
	if type==null:type=serif
	var line:=label_line(type,text,sz)
	if center: pp.x-=line.get_size().x*.5
	# Font.draw_string measures from the baseline; TextLine.draw from the top.
	pp.y-=line.get_line_ascent()
	var canvas:=get_canvas_item()
	line.draw(canvas,pp+Vector2(1,2),Color(0,0,0,c.a*.7))
	line.draw(canvas,pp,c)

func within(r:Rect2) -> bool:
	return clip_set.is_empty() or clip_set.back().intersects(r.abs())

func ui_text(original:String) -> String:
	if not paint_meta:return original
	if original.begins_with("КРУГИ · "):
		return "ДРЕВО"+original.substr(5)
	if state==9 and original=="В БОЙ":return "НАЗАД"
	# The native zoom-out label is a glyph that can be absent on the phone.
	if state==3 and original in ["⎯","−","﹣","–","—","▯","➖","－"]:return "-"
	# The aim cue is already aligned to the attack circle. Keep it short so it
	# remains inside the safe area if the circle is moved near the right edge.
	if original=="ПОТЯНИ ДЛЯ ПРИЦЕЛА":return "ПРИЦЕЛ: ПОТЯНИ"
	return PURPOSE_COPY.get(original,original)

func ui_text_height(original:String,px:int) -> int:
	if not paint_meta:return px
	if UI_STATUS.has(original):return maxi(px,11)
	if UI_NAV.has(original) or original.begins_with("КРУГИ · "):return maxi(px,13)
	if original.begins_with("СОКЕТ ") or original.begins_with("Нужна вершина"):return maxi(px,12)
	if original in ["Проведи, чтобы сдвинуть","Два пальца меняют масштаб","Вес узла растёт от I к VI"]:return maxi(px,13)
	if original in ["ПРИЦЕЛ","ПОТЯНИ ДЛЯ ПРИЦЕЛА","СЛЕВА · ДВИЖЕНИЕ"]:return maxi(px,12)
	return px

func ui_text_tint(c:Color) -> Color:
	# Leave fades and decorative labels untouched. The low-light palette
	# remains recognizable; only dim body/status text on menu panels is lifted.
	if not paint_meta or c.a<.84 or state==1:return c
	var y:=c.get_luminance()
	return c.lerp(Color(.86,.91,.91,c.a),.24) if y<.47 else c

func render_one(a:Array) -> void:
	match int(a[0]):
		0,1,11:
			var r:=Rect2(a[1],a[2],a[3],a[4])
			if not within(r):return
			var c:=argb(int(a[6] if int(a[0])==1 else a[5]))
			if int(a[0])==1:
				var rk:=Vector2i(roundi(a[5]),int(a[6]))
				if not rounded.has(rk):
					if rounded.size()>96:rounded.clear()
					var style:=StyleBoxFlat.new()
					style.bg_color=c
					style.set_corner_radius_all(rk.x)
					rounded[rk]=style
				draw_style_box(rounded[rk],r)
			else:
				if not clip_set.is_empty():r=r.intersection(clip_set.back())
				draw_rect(r,c)
		2,3:
			var p:=Vector2(a[1],a[2])
			var r:=Vector2(absf(a[3]),absf(a[4]))
			if r.x<.025 or r.y<.025 or not within(Rect2(p-r,r*2)):return
			var v:=ellipse(p,r)
			var c:=argb(int(a[6] if int(a[0])==3 else a[5]))
			if int(a[0])==2:
				v.resize(34)
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),oval_triangles,v,PackedColorArray([c]))
			elif float(a[5])>0:draw_polyline(v,c,a[5],true)
		4:
			var a0:=Vector2(a[1],a[2]);var a1:=Vector2(a[3],a[4])
			if a0.distance_squared_to(a1)>.0005 and a[5]>0 and (clip_set.is_empty() or within(Rect2(a0,a1-a0).abs().grow(1))):
				draw_line(a0,a1,argb(int(a[6])),a[5],true)
		5:
			var p:=PackedVector2Array()
			for i in range(0,a[1].size()-1,2):
				var v:=Vector2(a[1][i],a[1][i+1])
				if p.is_empty() or not p[-1].is_equal_approx(v):p.append(v)
			if p.size()>=3:
				var triangles:=Geometry2D.triangulate_polygon(p)
				if not triangles.is_empty():
					RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,p,PackedColorArray([argb(int(a[2]))]))
		6:
			if str(a[1]).is_empty() or a[4]<1:return
			var p:=Vector2(a[2],a[3])
			var font_size:=ui_text_height(str(a[1]),roundi(a[4]))
			var type:Font=font if not a[6] else (serif if font_size>=24 else heavy)
			var line:=label_line(type,ui_text(a[1]),font_size)
			var box:=line.get_size()
			if a[7]:p.x-=box.x*.5
			if within(Rect2(p-Vector2(0,box.y),box*Vector2(1,1.3))):
				p.y-=line.get_line_ascent()
				var c:=ui_text_tint(argb(int(a[5])))
				# Small, fixed shadow keeps combat labels readable on bright
				# spells/water without changing their colored native status.
				if paint_meta and state==1 and font_size>=11:
					line.draw(get_canvas_item(),p+Vector2(1.,1.),Color(.018,.031,.038,c.a*.75))
				line.draw(get_canvas_item(),p,c)
		7:
			var idx:int=a[1];var sprite:int=a[2]
			if idx<0 or idx>=icon_paths.size() or sprite<0:return
			var r:=Rect2(a[3],a[4],a[5],a[6])
			if not within(r):return
			var texture:=layer_texture(idx)
			if texture==null:return
			var sz:int=grid[idx];var width:int=cols[idx]
			var source:=Rect2((sprite%width)*sz,floori(float(sprite)/float(width))*sz,sz,sz)
			if a.size()>9 and absf(a[9])>.01:
				var pivot:=Vector2(a[10],a[11])
				draw_set_transform_matrix(control_transform*Transform2D(a[9],pivot))
				r.position-=pivot
			if a[7]:r.size.x=-r.size.x
			draw_texture_rect_region(texture,r,source,Color(1,1,1,float(a[8])/255),false,true)
			if a.size()>9:draw_set_transform_matrix(control_transform)
		8:
			var sz:float=a[3]
			if sz>.05:
				draw_texture_rect(radial,Rect2(a[1]-sz,a[2]-sz,sz*2,sz*2),false,argb(int(a[4])))
		9:
			var r:=Rect2(a[1],a[2],a[3],a[4])
			if not clip_set.is_empty():r=r.intersection(clip_set.back())
			clip_set.append(r)
		10:
			if not clip_set.is_empty():clip_set.pop_back()

func _draw() -> void:
	var sz:=get_viewport_rect().size
	if state not in [0,6]:
		for bar in bars:
			var p:Vector2=bar[0]
			var q:float=bar[1]
			var edge:float=55.0 if bar[2] else 34.0
			draw_rect(Rect2(p.x-edge/2-1,p.y-1,edge+2,6),Color("121b22"))
			draw_rect(Rect2(p.x-edge/2,p.y,edge*q,4),Color("e5ba76") if bar[2] else Color("d48669"))
	clip_set.clear()
	var stick_drawn:=false
	var hide_group:=false
	control_transform=Transform2D.IDENTITY
	for x in nodes:
		match int(x[0]):
			12:
				var id:int=x[1]
				if id==1:stick_drawn=true
				if custom_hud.has(id):
					var entry:Array=custom_hud[id]
					hide_group=entry.size()>2 and bool(entry[2])
					if not hide_group:
						var new_at:Vector2=entry[0]
						var k:float=entry[1]
						control_transform=Transform2D(Vector2(k,0),Vector2(0,k),new_at-Vector2(x[2],x[3])*k)
						draw_set_transform_matrix(control_transform)
			13:
				hide_group=false
				control_transform=Transform2D.IDENTITY
				draw_set_transform_matrix(control_transform)
			_:
				if not hide_group:render_one(x)
	control_transform=Transform2D.IDENTITY
	draw_set_transform_matrix(control_transform)
	if state==1 and custom_hud.has(1) and not stick_drawn:
		var move:Array=custom_hud[1]
		draw_circle(move[0],54.*move[1],Color(.11,.20,.25,.25),true,-1,true)
		draw_arc(move[0],54.*move[1],0.,TAU,48,Color(.51,.68,.74,.36),1.5,true)
	if not paint_meta:return
	if state==0:
		shade("3D  •  "+str(ProjectSettings.get_setting("application/config/version")),Vector2(sz.x/2,sz.y-14),13,Color("d9b786"),true,heavy)
	if alert:
		var mid:=sz*.5
		draw_rect(Rect2(Vector2.ZERO,sz),Color(0.025,.04,.055,.83))
		var panel:=Rect2(mid-Vector2(240,73),Vector2(480,187))
		draw_rect(panel,Color("152830"))
		draw_rect(panel,Color("aa8760"),false,1)
		var cancel:=Rect2(mid+Vector2(-211,43),Vector2(198,49))
		var start:=Rect2(mid+Vector2(13,43),Vector2(198,49))
		draw_rect(cancel,Color("29414a"))
		draw_rect(cancel,Color("68838b"),false,1)
		draw_rect(start,Color("5a382b"))
		draw_rect(start,Color("d89b6d"),false,1.5)
		shade("Начать новый поход?",mid+Vector2(0,-29),23,Color("f2ddba"))
		shade("Текущая 3D-контрольная точка будет заменена.",mid+Vector2(0,5),16,Color("d9e3e3"),true,font)
		shade("Отмена",cancel.get_center()+Vector2(0,6),17,Color("e9f2f2"),true,heavy)
		shade("Новый поход",start.get_center()+Vector2(0,6),17,Color("f7d8a2"),true,heavy)
	if not status.is_empty():
		draw_rect(Rect2(Vector2.ZERO,sz),Color("102129"))
		shade("Лабиринт эссенций • 3D",sz*.5-Vector2(0,35),30,Color("ead5ae"))
		shade(status,sz*.5+Vector2(0,10),17,Color("aecccc"),true,font)

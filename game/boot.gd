extends Node
const WORLD:="res://labyrinth.tscn"
var requested:=false
@onready var launch_canvas:CanvasLayer=$LaunchCanvas
@onready var launch_view:Control=$LaunchCanvas/LaunchView

func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():return
	if ResourceLoader.load_threaded_request(WORLD,"PackedScene",false)!=OK:
		launch_view.fail("Не удалось загрузить ресурсы.")
		return
	requested=true

func _process(_delta:float) -> void:
	if not requested:return
	var progress:Array=[]
	var status:=ResourceLoader.load_threaded_get_status(WORLD,progress)
	if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			launch_view.advance(0,.03+.50*float(progress[0]),"Загрузка движка и ресурсов")
		return
	requested=false
	var scene:PackedScene
	if status in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
		scene=ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if scene==null:
		launch_view.fail("Не удалось открыть игровой мир.")
		return
	launch_view.advance(1,.55,"Чтение карты и сохранения")
	var next:=scene.instantiate()
	remove_child(launch_canvas)
	next.add_child(launch_canvas)
	if get_tree().change_scene_to_node(next)!=OK:
		next.remove_child(launch_canvas)
		add_child(launch_canvas)
		next.free()
		launch_view.fail("Не удалось открыть игровой мир.")

func _exit_tree() -> void:
	if requested:ResourceLoader.load_threaded_get(WORLD)

extends Node
const U = 0.021
const BodyTarget = preload("res://body_target.gd")
const FrameBudget027 = preload("res://frame_budget_027.gd")
const BodyGuide = preload("res://body_guide.gd")
const Dungeon = preload("res://dungeon.gd")
const SettingsPanel = preload("res://mobile_settings.gd")
const Painter = preload("res://ui.gd")
const Actor = preload("res://actor.gd")
const FoeContact = preload("res://foe_contact.gd")
const BossPhrase = preload("res://boss_phrase_025.gd")
const HeroMotion = preload("res://hero_motion.gd")
const Stream = preload("res://streaming.gd")
const SaveStream = preload("res://save_stream.gd")
const GroundLoot = preload("res://ground_loot.gd")
const Essence = preload("res://essence_fx.gd")
const GrottoLighting = preload("res://grotto_lighting.gd")
const CampaignLighting = preload("res://campaign_lighting.gd")
const SAVE = "user://camp-3d-v1.cfg"
const SETTINGS = "user://preferences-3d.cfg"
var terrain: Node3D
var grotto_lighting: Node3D
var campaign_lighting: Node3D
var overlay: Node2D
var settings_panel: Control
var effect_layer: Node2D
var health_layer: Node2D
var essence: Node3D
var ground_loot: Node3D
var avatars: Node3D
var actors: Dictionary = {}
var deferred_foe_visuals: = 0


var death_motion_rows: Dictionary = {}
var witnessed_living_foes: Dictionary = {}
var death_motion_t: float = -1000.0
const DEATH_MOTION_HOLD: = 0.25
const DEATH_MOTION_BUDGET: = 8
var streaming: Node
var prep_frame: = 0
var last_work_usec: = 0
var held_world_frames: = 0
var presented_world_frames: = 0
var legend: Node3D
var pipe: FileAccess
var pipe_pid: int = 0
var backend: Object
var wrapper: Object
var app_init: bool = false
var startup_code: String = ""
var on_android: bool = OS.has_feature("android")
var frame: Dictionary = {}
var run_fixture: Dictionary = {}
var old_prefs: String = ""
var memo_hero: int = -1
var layout: Dictionary = {}
var taps: Dictionary = {}
var down_at: Dictionary = {}
var touch_roles: Dictionary = {}
var control_anchors: Dictionary = {}
var touch_shift: Dictionary = {}
var body_guide: Node2D
var lens_grade: ShaderMaterial
var last_lens_biome: = -2
var display_size = Vector2(960, 540)
var savecfg = ConfigFile.new()
var prefs = ConfigFile.new()
var checkpoint_writer = SaveStream.new()
var players: Array[AudioStreamPlayer] = []
var ambience: AudioStreamPlayer
var current_ambient: String = ""
var ambient_bank: Dictionary = {}
var snd_cache: Dictionary = {}
var audio_cursor: = 0
var warm_sound_at: = 0
var audio_request: = ""
var sound_muted: = false
var audio_suspended: = false
var unavailable_audio: Dictionary = {}
const AMBIENT_KEYS: Array[String] = ["cave", "structure", "torrent", "air"]
const COMMON_AUDIO = ["ui", "step_stone", "step_water", "swing_0", "hit_soft", "hit_metal", "hurt", "enemy_hit", "dash", "threat", "cast_0"]
var debug_qa: String = ""
var debug_file: String = ""
var shot_at: = 0
var ticks: = 0
var runtime_ready: = false
var launch_screen: Control
var launch_presented: = false
var elapsed: = 0.0
var hero_fall: = 0.0
var accumulator: = 0.0

func _ready() -> void :
	launch_screen = get_node_or_null("LaunchCanvas/LaunchView")
	var staged: = on_android or is_instance_valid(launch_screen)
	var args: = OS.get_cmdline_user_args()
	for val in args:
		if val.begins_with("--fixture="): run_fixture = JSON.parse_string(FileAccess.get_file_as_string(val.substr(10)))
		if val.begins_with("--qa="): debug_qa = val.substr(5)
		if val.begins_with("--shot="): debug_file = val.substr(7)
		if val.begins_with("--at="): shot_at = int(val.substr(5))
		if val == "--stage-test": staged = true
	var top: = CanvasLayer.new();top.layer = 2;add_child(top)
	overlay = Painter.new();top.add_child(overlay)
	overlay.status = "Открываю игру…";overlay.queue_redraw()
	get_viewport().size_changed.connect(resized)
	if staged:

		await get_tree().process_frame
		await get_tree().process_frame
	var land: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	if not (land is Dictionary):
		overlay.status = "Не удалось загрузить карту.";overlay.queue_redraw()
		startup_failure("Не удалось загрузить карту.")
		push_error("Missing campaign world")
		return
	layout = land
	savecfg.load(SAVE);prefs.load(SETTINGS)
	var controls_layer: = CanvasLayer.new();controls_layer.layer = 3;add_child(controls_layer)
	settings_panel = SettingsPanel.new()
	settings_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_layer.add_child(settings_panel)
	settings_panel.setup(prefs.get_value("controls", "layout", {}), int(prefs.get_value("display", "fps", 60)), 
		prefs.get_value("controls", "move_float") if prefs.has_section_key("controls", "move_float") else null, 
		prefs.get_value("controls", "attack_float") if prefs.has_section_key("controls", "attack_float") else null, 
		bool(prefs.get_value("settings", "mute", false)))
	sound_muted = bool(prefs.get_value("settings", "mute", false))
	settings_panel.saved.connect(save_mobile_settings)
	overlay.setup(land)
	startup_step(2, 0.68, "Подготовка игрового мира")
	overlay.status = "Подготавливаю игровой мир…";overlay.queue_redraw()
	if staged: await get_tree().process_frame
	terrain = Dungeon.new();add_child(terrain);terrain.setup(land)
	grotto_lighting = GrottoLighting.new();terrain.add_child(grotto_lighting);grotto_lighting.setup(terrain, land)
	campaign_lighting = CampaignLighting.new();terrain.add_child(campaign_lighting);campaign_lighting.setup(terrain, grotto_lighting, land)
	avatars = Node3D.new();terrain.add_child(avatars)
	streaming = Stream.new();add_child(streaming);streaming.setup(terrain, avatars, land)
	essence = Essence.new();terrain.add_child(essence)
	ground_loot = GroundLoot.new();terrain.add_child(ground_loot)
	var fx: = CanvasLayer.new();fx.layer = 1;add_child(fx)
	effect_layer = Painter.new();fx.add_child(effect_layer);effect_layer.state = -1;effect_layer.setup(land)
	body_guide = BodyGuide.new();fx.add_child(body_guide)
	var glass: = CanvasLayer.new();glass.layer = 0;add_child(glass)
	var vignette: = ColorRect.new();glass.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens_grade = ShaderMaterial.new()
	lens_grade.shader = preload("res://vignette.gdshader")
	vignette.material = lens_grade
	for i in range(10):
		var player: = AudioStreamPlayer.new();add_child(player);players.append(player)
	ambience = AudioStreamPlayer.new();add_child(ambience)
	var hp_layer: = CanvasLayer.new();hp_layer.layer = 1;add_child(hp_layer)
	health_layer = Painter.new();hp_layer.add_child(health_layer);health_layer.state = -1;health_layer.paint_meta = false
	startup_step(3, 0.83, "Запуск игрового модуля")
	overlay.status = "Запускаю игровой модуль…";overlay.queue_redraw()
	if staged: await get_tree().process_frame
	if on_android:
		var jni: Object = Engine.get_singleton("JavaClassWrapper") if Engine.has_singleton("JavaClassWrapper") else null
		app_init = boot_android(jni)
	elif run_fixture.is_empty() and not OS.get_environment("LAB_CORE").is_empty():
		var cps: = OS.get_environment("LAB_CORE")
		var out: = OS.execute_with_pipe("/usr/bin/java", ["-Xmx192m", "-cp", cps, "app.cloister.mobile.Port"], true)
		if not out.is_empty():
			pipe = out.stdio;pipe_pid = out.pid
			pipe.store_line("init %d %d %s" % [int(prefs.get_value("settings", "hero", 0)), int(prefs.get_value("settings", "mute", false)), str(savecfg.get_value("camp", "data", ""))])
			if debug_qa != "": pipe.store_line("qa " + debug_qa)
			app_init = true
	elif not run_fixture.is_empty():
		app_init = true
	if not app_init:
		overlay.status = "Не удалось загрузить игровой модуль."
		if not startup_code.is_empty(): overlay.status += " Код: " + startup_code
		overlay.queue_redraw()
		startup_failure("Не удалось запустить игровой модуль" + (" (" + startup_code + ")" if not startup_code.is_empty() else "") + ".")
		push_error("Original campaign bridge unavailable " + startup_code)
		return
	overlay.status = ""
	overlay.queue_redraw()
	resized()
	startup_step(4, 0.93, "Подготовка первого кадра")
	runtime_ready = true

func startup_step(step: int, progress: float, label: String) -> void :
	if is_instance_valid(launch_screen): launch_screen.advance(step, progress, label)

func startup_failure(reason: String) -> void :
	if is_instance_valid(launch_screen): launch_screen.fail(reason)

func reveal_first_frame() -> void :


	startup_step(5, 0.98, "Первый кадр готов")
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(launch_screen) or not launch_screen.error.is_empty(): return
	startup_step(6, 1.0, "Готово")
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(launch_screen) or not launch_screen.error.is_empty(): return
	var layer: = launch_screen.get_parent()
	launch_screen = null
	layer.queue_free()

func boot_android(jni: Object) -> bool:

	backend = null
	wrapper = jni
	if jni == null:
		startup_code = "A1"
		return false
	var candidate: Object = jni.wrap("app.cloister.mobile.Port")
	if candidate == null or not candidate.has_java_method("framePacked") or not candidate.has_java_method("initialize"):
		startup_code = "A2"
		return false
	candidate.initialize(str(savecfg.get_value("camp", "data", "")), int(prefs.get_value("settings", "hero", 0)), bool(prefs.get_value("settings", "mute", false)))
	var ex: Variant = jni.get_exception()
	if ex != null:
		startup_code = "A3"
		if ex.has_java_method("getClass"):
			push_error("Java campaign initialization failed: " + str(ex.getClass().getName()))
		return false
	startup_code = ""
	backend = candidate
	return true

func resized() -> void :
	var vp: = get_viewport()
	display_size = vp.get_visible_rect().size
	if on_android:
		var render_scale: = FrameBudget027.android_scale(Vector2(DisplayServer.window_get_size()), display_size)
		if not is_equal_approx(vp.scaling_3d_scale, render_scale): vp.scaling_3d_scale = render_scale
	if is_instance_valid(overlay): overlay.queue_redraw()
	frame = {}
	var l: = 0.0; var r: = 0.0; var t: = 0.0; var b: = 0.0
	if on_android:
		var safe: = DisplayServer.get_display_safe_area()
		var scr: = DisplayServer.screen_get_size()
		if safe.size.x > 0 and scr.x > 0 and scr.y > 0:
			l = display_size.x * safe.position.x / scr.x
			r = display_size.x * maxi(0, scr.x - safe.end.x) / scr.x
			t = display_size.y * safe.position.y / scr.y
			b = display_size.y * maxi(0, scr.y - safe.end.y) / scr.y
	if is_instance_valid(settings_panel):
		var usable: = Vector2(maxf(1.0, display_size.x - l - r), maxf(1.0, display_size.y - t - b))
		settings_panel.viewport_change(Rect2(Vector2(l, t), usable))
		overlay.custom_hud = settings_panel.controls()
	if not app_init: return
	call_bridge("size", [display_size.x, display_size.y, l, r, t, b])
	if is_instance_valid(settings_panel): call_bridge("setCustomControls", [settings_panel.active()])
	cancel_touches()

func save_mobile_settings(layout: Dictionary, fps: int, move_mode: bool = true, attack_mode: bool = false, muted: Variant = null) -> void :
	prefs.set_value("controls", "layout", layout)
	prefs.set_value("display", "fps", fps)
	prefs.set_value("controls", "move_float", move_mode)
	prefs.set_value("controls", "attack_float", attack_mode)
	if muted is bool:
		prefs.set_value("settings", "mute", muted)
		apply_sound_state(muted)
		call_bridge("setAudioMuted", [muted])
	write_config(prefs, SETTINGS)
	overlay.custom_hud = settings_panel.controls()
	overlay.queue_redraw()
	call_bridge("setCustomControls", [settings_panel.active()])
	cancel_touches()

func call_bridge(method: String, data: Array = []) -> void :
	if backend != null:
		match method:
			"size": backend.size(float(data[0]), float(data[1]), float(data[2]), float(data[3]), float(data[4]), float(data[5]))
			"touch": backend.touch(int(data[0]), int(data[1]), float(data[2]), float(data[3]), float(data[4]), float(data[5]))
			"setAudioMuted": backend.setAudioMuted(bool(data[0]))
			"setCustomControls": backend.setCustomControls(bool(data[0]))
			"touchCustom": backend.touchCustom(int(data[0]), int(data[1]), float(data[2]), float(data[3]), float(data[4]), float(data[5]), int(data[6]), bool(data[7]), int(data[8]))
			"touchBody": backend.touchBody(int(data[0]), int(data[1]), float(data[2]), float(data[3]), float(data[4]), float(data[5]), int(data[6]), bool(data[7]))
			"modelAim": backend.modelAim(int(data[0]), int(data[1]), bool(data[2]))
			"key": backend.key(int(data[0]), float(data[1]), float(data[2]), bool(data[3]))
			"pause": backend.pause()
	elif pipe != null:
		var s: = method
		for v in data:
			s += " " + str(int(v) if v is bool else v)
		pipe.store_line(s)

func next_batch(steps: int) -> Dictionary:
	if not run_fixture.is_empty(): return run_fixture
	var held: Array = frame.get("model_aim", [])
	if frame.get("state", 0) == 1 and held.size() >= 4 and down_at.has(int(held[3])):
		var pointer: int = held[3]
		var choice: = aim_for(taps.get(pointer, down_at[pointer]) - down_at[pointer])
		call_bridge("modelAim", [pointer, choice.get("id", 0), not choice.is_empty()])
	var s: String = ""
	if backend != null:
		var reply = backend.framePacked(steps)
		if reply is String: s = reply
		else:
			var err = wrapper.get_exception()
			if err != null: push_error(str(err.toString()))
	elif pipe != null:
		pipe.store_line("packed %d" % steps)
		pipe.flush()
		s = pipe.get_line()
	var f = JSON.parse_string(s)
	return f if f is Dictionary else {}

func _process(real_delta: float) -> void :
	if not runtime_ready: return
	var started: = Time.get_ticks_usec()
	ticks += 1
	elapsed += real_delta
	var dt: = minf(real_delta, 0.067)
	accumulator += dt
	checkpoint_writer.poll()
	poll_audio_request()
	var steps: = mini(4, floori((accumulator + 1e-05) * 60.0))

	var repeats: = false
	if steps > 0:
		accumulator = maxf(0.0, accumulator - float(steps) / 60.0)
		var data: = next_batch(steps)
		if data.is_empty() or data.has("error"):
			runtime_ready = false
			overlay.status = "Ошибка запуска 3D-версии; старая версия не изменена."
			startup_failure("Не удалось получить первый кадр.")
			push_error(str(data))
			overlay.queue_redraw()
			return
		if data.has("save"):
			if debug_qa == "" and run_fixture.is_empty():
				savecfg.set_value("camp", "data", data.save)
				write_config(savecfg, SAVE)
		repeats = same_scenery(frame, data)
		frame = data
		apply_sound_state(bool(data.muted))
		if not data.audio.is_empty(): play_audio(data.audio)
	if frame.is_empty(): return
	if steps == 0:
		if (frame.state == 0 or frame.state == 1) and Time.get_ticks_usec() - started < 3500: streaming.service()
		return
	if not repeats:
		present_scene(dt)
		presented_world_frames += 1
	else: held_world_frames += 1
	if frame.has("vfx"):
		effect_layer.present_ui(frame.vfx, -1, false)
	overlay.present_ui(frame.get("ui"), frame.state, frame.confirm)
	settings_panel.sync(int(frame.state), bool(frame.confirm), bool(frame.muted))
	if int(frame.state) != 1 and not touch_roles.is_empty(): clear_touch_state()
	if not launch_presented and is_instance_valid(launch_screen):
		launch_presented = true
		reveal_first_frame()
	select_ambience(frame)
	var hid: int = frame.hero[4]
	var mute: bool = frame.muted
	if debug_qa == "" and run_fixture.is_empty() and (memo_hero != hid or old_prefs != str(mute)):
		memo_hero = hid;old_prefs = str(mute)
		prefs.set_value("settings", "hero", hid);prefs.set_value("settings", "mute", mute)
		write_config(prefs, SETTINGS)
	prep_frame += 1
	last_work_usec = Time.get_ticks_usec() - started
	if frame.state == 0 or frame.state == 1:
		if (last_work_usec < 5400 and real_delta < 0.0365) or (prep_frame % 6 == 0 and last_work_usec < 14500):
			if not warm_optional(frame): streaming.service(false, last_work_usec < 5400 and real_delta < 0.027)
	if debug_file != "" and ticks == maxi(shot_at, 16):
		call_deferred("screen_capture")

func same_scenery(previous: Dictionary, current: Dictionary) -> bool:


	return FrameBudget027.may_hold_3d(previous, current, current.state == 5 and float(current.hero[3]) <= 0.0 and hero_fall < 1.0)

func present_scene(dt: float) -> void :
	streaming.plan(frame)
	terrain.present(frame, display_size.y)
	ground_loot.present(frame)
	present_characters(frame, dt)
	if is_instance_valid(legend) and legend.visible and is_instance_valid(legend.lantern_hinge):
		var lamp: Vector3 = legend.lantern_hinge.global_position
		var ftime: float = frame.time
		terrain.player_light.position = lamp + Vector3(0, - 0.15, 0)
		terrain.player_light.light_color = Color("f7c188")
		terrain.player_light.light_energy = 0.78 + 0.055 * sin(ftime * 7.4) + 0.036 * sin(ftime * 12.6 + 0.7)
		terrain.player_light.omni_range = 3.62
	else:
		terrain.player_light.light_color = Color("ffd19d")
		terrain.player_light.light_energy = 0.59
		terrain.player_light.omni_range = 3.8
	grotto_lighting.present(frame, legend)
	campaign_lighting.present(frame, legend)
	var r: int = campaign_lighting.lit_region
	if r != last_lens_biome:
		last_lens_biome = r
		lens_grade.set_shader_parameter("biome_wet", 1.0 if r in [0, 2, 7, 8, 10, 14, 15, 16, 18, 22, 24, 26] else 0.0)
	essence.present(frame, legend, actors)
	present_body_guide(frame)
func warm_optional(f: Dictionary) -> bool:

	if f.state not in [0, 6] or debug_qa != "" or not run_fixture.is_empty(): return false
	if not is_instance_valid(legend) or legend.actor_kind != int(f.hero[4]):
		ensure_legend(int(f.hero[4]))
		legend.hide()
		return true
	if prep_frame % 7 == 2 and ground_loot.warm_next(): return true
	if prep_frame % 4 != 0 or f.muted or not audio_request.is_empty(): return false


	for key in AMBIENT_KEYS:
		if not ambient_bank.has(key):
			request_audio("res://assets/amb/" + key + ".ogg")
			return false
	if warm_sound_at >= COMMON_AUDIO.size() * 2: return false
	var index: = floori(warm_sound_at * 0.5)
	var suffix: = "_b" if warm_sound_at % 2 == 1 else ""
	warm_sound_at += 1
	var path: = "res://assets/sfx/" + str(COMMON_AUDIO[index]) + suffix + ".wav"
	if not snd_cache.has(path): request_audio(path)
	return false

func request_audio(path: String) -> void :
	if not audio_request.is_empty() or unavailable_audio.has(path): return
	if not ResourceLoader.exists(path):
		unavailable_audio[path] = true
		return
	if ResourceLoader.load_threaded_request(path, "AudioStream", false) == OK: audio_request = path
	else: unavailable_audio[path] = true

func poll_audio_request() -> void :
	if audio_request.is_empty(): return
	var status: = ResourceLoader.load_threaded_get_status(audio_request)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
	if status in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED]:
		var asset: = ResourceLoader.load_threaded_get(audio_request)
		if asset is AudioStreamOggVorbis:
			asset.loop = true
			ambient_bank[audio_request.get_file().get_basename()] = asset
		elif asset is AudioStreamWAV: snd_cache[audio_request] = asset
		else: unavailable_audio[audio_request] = true
	audio_request = ""

func write_config(cfg: ConfigFile, path: String) -> void :
	checkpoint_writer.offer(path, cfg.encode_to_text())

func screen_capture() -> void :
	await RenderingServer.frame_post_draw
	var filename = debug_file
	if get_viewport().get_texture().get_image().save_jpg(filename, 0.96) == OK: print("CAPTURE_OK ", filename)
	get_tree().quit()

func apply_sound_state(muted: bool) -> void :
	if sound_muted == muted: return
	sound_muted = muted
	if muted: release_audio()

func play_audio(batch: Array) -> void :
	if sound_muted or audio_suspended or debug_qa != "" or not run_fixture.is_empty(): return
	for event in batch:
		var stem: = "res://assets/sfx/" + str(event[0])
		var file: = stem + ("_b.wav" if int(event[1]) != 0 else ".wav")
		if not snd_cache.has(file):
			var clip: AudioStream = load(file) as AudioStream if ResourceLoader.exists(file) else null
			if clip == null and int(event[1]) != 0:
				file = stem + ".wav"
				clip = snd_cache.get(file)
				if clip == null and ResourceLoader.exists(file): clip = load(file) as AudioStream
			if clip == null: continue
			snd_cache[file] = clip
		var p: = players[audio_cursor % players.size()]
		audio_cursor += 1
		p.stream = snd_cache[file]
		p.volume_db = linear_to_db(clampf(event[3] * 0.7, 0.001, 1.0))
		p.pitch_scale = event[4]
		p.stream_paused = false
		p.play()

func select_ambience(f: Dictionary) -> void :
	if f.muted or sound_muted or audio_suspended or f.state in [0, 6] or debug_qa != "" or not run_fixture.is_empty():
		if ambience.playing: ambience.stop()
		return
	var theme_id: int = 0
	if not f.vis.is_empty():
		var i: int = f.vis[0][0]
		if i >= 0 and i < layout.cells.size(): theme_id = int(layout.cells[i][2])
	var key: String = "cave"
	if theme_id > 17: key = "air"
	elif theme_id in [8, 12, 16, 15]: key = "torrent"
	elif theme_id > 0: key = "structure"
	if unavailable_audio.has("res://assets/amb/" + key + ".ogg"):
		if ambience.playing: return
		key = "cave"
	if key != current_ambient or not ambience.playing or ambience.stream_paused:
		if not ambient_bank.has(key):
			request_audio("res://assets/amb/" + key + ".ogg")
			return
		var music: AudioStreamOggVorbis = ambient_bank[key]
		current_ambient = key
		ambience.stream = music
		ambience.volume_db = -20
		ambience.stream_paused = false
		ambience.play()

func ensure_legend(hclass: int) -> void :
	if not is_instance_valid(legend) or legend.actor_kind != hclass:
		if is_instance_valid(legend):
			legend.hide();legend.queue_free()
		legend = Actor.new();legend.hide();avatars.add_child(legend);legend.setup(terrain, hclass, true, false)
		legend.scale = Vector3.ONE * 1.35

func present_characters(f: Dictionary, dt: float) -> void :
	var h: Array = f.hero
	var t: float = f.time
	var hclass: int = h[4]
	if t < death_motion_t:
		death_motion_rows.clear()
		witnessed_living_foes.clear()
		hero_fall = 0.0
		for a in actors.values(): a.dead_time = -1.0
		if is_instance_valid(legend): legend.dead_time = -1.0
	death_motion_t = t
	if f.state in [0, 6]:
		death_motion_rows.clear()
		witnessed_living_foes.clear()
		if is_instance_valid(legend): legend.hide()
		for id in actors: streaming.retire(id, actors[id])
		actors.clear()
		streaming.update_active(actors)
		if not health_layer.bars.is_empty():
			health_layer.bars = []
			health_layer.queue_redraw()
		return
	ensure_legend(hclass)
	legend.visible = true
	legend.position = Vector3(h[0] * U, 0, h[1] * U)
	legend.set_weapon(int(h[5]))
	legend.set_armor(int(h[6]))
	var swing: = clampf(1.0 - (t - float(h[9])) / 0.37, 0.0, 1.0)
	var cast: = clampf(1.0 - (t - float(h[10])) / 0.54, 0.0, 1.0)
	var cast_extra: Array = f.get("pose_extra", [-1, h[2], 0])
	var moving: = clampf(Vector2(h[7], h[8]).length() / 100.0, 0.0, 1.0)
	if moving < 0.04 and not Vector2(h[7], h[8]).is_zero_approx(): moving = 0.68
	var attack_age: = t - float(h[9])
	var attack_contact: = maxf(0.045, h[15])
	var cast_age: = t - float(h[10])
	var cast_id: int = cast_extra[0]
	var aim_cast: = HeroMotion.aims_cast(hclass, cast_id, cast_age)
	var attack_protected: bool = attack_age >= 0.0 and attack_age <= attack_contact + 0.065
	var heading: float = h[13] if swing > 0.02 else h[2]
	if aim_cast and not attack_protected: heading = cast_extra[1]
	var hurt: float = 1.0 if float(h[3]) <= 0 else 0.0
	if hurt > 0.0 and legend.dead_time < 0: legend.dead_time = t
	if hurt == 0.0: legend.dead_time = -1.0
	hero_fall = minf(1.0, hero_fall + dt * 2.7) if hurt > 0.0 else 0.0
	var fallen_hero: float = hero_fall
	legend.motion_events = {"attack": attack_age, "attack_face": float(h[13]), "contact": attack_contact, "cast": cast_age, "cast_aiming": aim_cast and not attack_protected, "dash": t - float(h[11]), "dash_face": float(h[16]) if h.size() > 16 else float(h[2]), "hurt": t - float(h[12]), "skill": cast_id, "form": int(cast_extra[2])}
	legend.pose(heading, h[14], moving, sin((1.0 - swing) * PI) if swing > 0.01 else 0.0, 0.0, cast, fallen_hero, t, dt)
	var keep: Dictionary = {}
	var living_now: Dictionary = {}
	var bars: Array = []
	var onscreen: = Rect2(Vector2.ZERO, display_size).grow(180.0)
	var offscreen_reserve: = onscreen.grow(80.0)
	for E in f.foes:
		var id: int = E[0]
		var dying: bool = float(E[6]) <= 0.0


		if dying and not witnessed_living_foes.has(id) and not death_motion_rows.has(id): continue
		var boss: bool = bool(E[23]) if E.size() > 23 else (float(E[4]) >= 26.0 and float(E[7]) >= 240.0)
		if not actors.has(id):
			var sc: = clampf(float(E[4]) / 16.5, 0.85, 2.1) * 1.13



			if not boss and not offscreen_reserve.has_point(terrain.cam.unproject_position(
				Vector3(float(E[2]) * U, 1.15 * sc, float(E[3]) * U))):
				deferred_foe_visuals += 1
				continue
			var a: Node3D = streaming.claim(id, int(E[1]), boss, int(E[18]) if E.size() > 18 else -1)
			a.scale = Vector3(sc * (1.2 if boss else 1.0), sc, sc * (1.13 if boss else 1.0))
			actors[id] = a
		var a: Node3D = actors[id]
		if not dying:
			a.dead_time = -1.0
			death_motion_rows.erase(id)
		elif a.dead_time < 0.0: a.dead_time = t
		var contact: RefCounted = FoeContact.for_actor(a)
		contact.update_root(a, E, t, dt)
		var projected: Vector2 = terrain.cam.unproject_position(a.position + Vector3.UP * (1.15 * a.scale.y))
		if not boss and not onscreen.has_point(projected):
			a.hide()
			contact.mark_visible(a, false)
			keep[id] = true
			continue
		var fallen: float = clampf((t - a.dead_time) / DEATH_MOTION_HOLD, 0, 1) if dying else 0.0
		if dying and fallen < 1.0 and (death_motion_rows.has(id) or death_motion_rows.size() < DEATH_MOTION_BUDGET):

			death_motion_rows[id] = E
		elif dying: death_motion_rows.erase(id)
		contact.pose(a, E, t, dt)
		if boss and fallen < 1.0: BossPhrase.present(a, E, t, fallen)
		a.visible = fallen < 1.0
		contact.mark_visible(a, a.visible and not dying)
		if a.visible and not dying: living_now[id] = true
		if a.visible and not dying and not boss:
			var z: Vector2 = terrain.cam.unproject_position(a.position + Vector3.UP * (1.62 * a.scale.y))
			if terrain.hero_visibility.marker_readable(z):
				bars.append([z, clampf(float(E[6]) / maxf(float(E[7]), 1.0), 0.0, 1.0), boss])
		keep[id] = true
	for id in actors.keys():
		if not keep.has(id):
			var a: Node3D = actors[id]
			if death_motion_rows.has(id) and a.dead_time >= 0.0 and t - a.dead_time < DEATH_MOTION_HOLD:
				var dead_row: Array = death_motion_rows[id]


				var contact: RefCounted = FoeContact.for_actor(a)
				contact.pose(a, dead_row, t, dt)
				if a.boss: BossPhrase.present(a, dead_row, t, clampf((t - a.dead_time) / DEATH_MOTION_HOLD, 0.0, 1.0))
				contact.mark_visible(a, false)
				continue
			death_motion_rows.erase(id)
			streaming.retire(id, a)
			actors.erase(id)
	witnessed_living_foes = living_now
	streaming.update_active(actors)
	if health_layer.bars != bars or health_layer.state != f.state:
		health_layer.state = f.state
		health_layer.bars = bars
		health_layer.queue_redraw()

func _input(e: InputEvent) -> void :
	if not runtime_ready or is_instance_valid(launch_screen) or not run_fixture.is_empty(): return
	if settings_panel.input_event(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		if e.canceled:
			cancel_touches()
			return
		var t: int = 0 if e.pressed else 2
		update_touch(t, e.index, e.position)
	elif e is InputEventScreenDrag:
		update_touch(1, e.index, e.position)
	elif e is InputEventMouseButton and not on_android and e.button_index == MOUSE_BUTTON_LEFT:
		update_touch(0 if e.pressed else 2, 100, e.position)
	elif e is InputEventMouseMotion and taps.has(100):
		update_touch(1, 100, e.position)
	elif e is InputEventKey and not e.echo:
		var c: = 0
		match e.physical_keycode:
			KEY_J: c = 1
			KEY_SPACE: c = 2
			KEY_K: c = 3
			KEY_L: c = 4
			KEY_SEMICOLON: c = 5
			KEY_ENTER: c = 6
			KEY_ESCAPE: c = 7
		if c != 0: call_bridge("key", [c, 0.0, 0.0, e.pressed])
		elif e.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			var x: float = float(int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)))
			var y: float = float(int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
			call_bridge("key", [0, x, y, true])

func aim_for(direction: Vector2) -> Dictionary:
	if frame.get("state", 0) != 1 or direction.length_squared() < 121.0 or not is_instance_valid(legend): return {}
	var h: Array = frame.hero
	if int(h[5]) == 3: return {}
	var reach: float = float(h[17]) * U if h.size() > 17 else 5.67
	return BodyTarget.pick(terrain.cam, legend, actors, frame.foes, direction, reach)

func present_body_guide(f: Dictionary) -> void :
	var aim: Array = f.get("model_aim", [])
	if aim.size() < 3 or f.state != 1 or int(f.hero[5]) not in [4, 6] or not is_instance_valid(legend):
		body_guide.clear()
		return
	var angle: float = aim[0]
	var from: = BodyTarget.source(legend)
	var endpoint: = from + Vector3(cos(angle), 0, sin(angle)) * float(aim[1]) * U
	var target: Node3D = actors.get(int(aim[2])) if aim[2] != null else null
	var guided: = is_instance_valid(target) and target.is_visible_in_tree()
	if guided:
		var target_pos: = BodyTarget.center(target)
		var dist: = Vector2(target_pos.x - from.x, target_pos.z - from.z).length()
		if dist < (float(aim[1]) * U + 0.22): endpoint = target_pos
		else: guided = false
	body_guide.update_line(terrain.cam.unproject_position(from), terrain.cam.unproject_position(endpoint), guided)

func refresh_control_art() -> void :
	if not is_instance_valid(settings_panel) or not is_instance_valid(overlay): return
	overlay.custom_hud = settings_panel.controls(control_anchors)
	overlay.queue_redraw()

func clear_touch_state() -> void :
	taps.clear();down_at.clear();touch_roles.clear();touch_shift.clear()
	if not control_anchors.is_empty():
		control_anchors.clear()
		refresh_control_art()

func cancel_touches() -> void :
	if app_init: call_bridge("touch", [3, 0, 0.0, 0.0, 0.0, 0.0])
	clear_touch_state()

func update_touch(verb: int, id: int, pos: Vector2) -> void :
	var custom: bool = settings_panel.active() and int(frame.get("state", 0)) == 1
	var role: int = 0
	if verb == 0 and custom:
		role = settings_panel.route(pos)
		if role in [1, 2]:
			if touch_roles.values().has(role):


				role = 0
			else:
				touch_roles[id] = role
				if role == 1 and not settings_panel.move_float:
					touch_shift[id] = settings_panel.place(1, settings_panel.committed) - pos
				if role == 1 and settings_panel.move_float or role == 2 and settings_panel.attack_float:
					control_anchors[role] = pos
					refresh_control_art()
	var adjusted: = pos + Vector2(touch_shift.get(id, Vector2.ZERO))
	var counterpart: = adjusted
	if verb == 0: down_at[id] = adjusted
	if verb != 2: taps[id] = adjusted
	for i in taps:
		if i != id:
			counterpart = taps[i]
			break
	var choice: = aim_for(adjusted - Vector2(down_at.get(id, adjusted))) if verb in [1, 2] else {}
	var args: Array = [verb, id, adjusted.x, adjusted.y, counterpart.x, counterpart.y, choice.get("id", 0), not choice.is_empty()]
	if custom:
		args.append(role)
		call_bridge("touchCustom", args)
	else: call_bridge("touchBody", args)
	if verb == 2:
		taps.erase(id);down_at.erase(id);touch_shift.erase(id)
		var released: int = int(touch_roles.get(id, 0))
		touch_roles.erase(id)
		if control_anchors.erase(released): refresh_control_art()

func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		audio_suspended = true
		release_audio()
		if runtime_ready: call_bridge("pause")
		checkpoint_writer.flush()
		clear_touch_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		audio_suspended = false


		release_audio()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(settings_panel) and settings_panel.open: settings_panel.close()
		elif runtime_ready and not is_instance_valid(launch_screen): call_bridge("key", [7, 0.0, 0.0, true])
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if pipe != null: pipe.store_line("quit")

func release_audio() -> void :
	if is_instance_valid(ambience):
		ambience.stop()
		ambience.stream = null
	for voice in players:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	current_ambient = ""

func _exit_tree() -> void :
	if not audio_request.is_empty():
		ResourceLoader.load_threaded_get(audio_request)
		audio_request = ""
	release_audio()
	checkpoint_writer.flush()
	if pipe != null:
		if pipe.is_open():
			pipe.store_line("quit")
			pipe.flush()
		pipe = null

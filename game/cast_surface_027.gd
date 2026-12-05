extends RefCounted
## High-fidelity material families are shared across the actors that actually wear them.
## Textures are loaded on first use; no all-roster texture array is loaded at startup.
const ROOT="res://assets/hd_cast/"
static var maps:Dictionary={}
static var fallback=false

const CHANNELS:Array[String]=["value","rough","normal"]
static var direct_reads:=0
static var background_reads:=0

const BUNDLES="res://cast_prefetch/"

static func bundle_path(keys:Array[String]) -> String:
	var keys_sorted:=keys.duplicate()
	keys_sorted.sort()
	return BUNDLES+"-".join(keys_sorted)+".tres"

static func missing_paths(keys:Array[String]) -> Array[String]:
	for key in keys:
		for channel in CHANNELS:
			if not maps.has(key+"-"+channel):return [bundle_path(keys)]
	return []

static func accept(path:String,asset:Resource) -> void:
	if not path.begins_with(BUNDLES) or asset==null:return
	for id:String in asset.get_meta("maps",{}):
		var value:Variant=asset.get_meta("maps")[id]
		if value is Texture2D and not maps.has(id):
			maps[id]=value
			background_reads+=1

static func texture(key:String,map:String) -> Texture2D:
	var id:=key+"-"+map
	if not maps.has(id):
		var path:=ROOT+id+".png"
		direct_reads+=1
		maps[id]=load(path) if ResourceLoader.exists(path) else null
		fallback=fallback or maps[id]==null
	return maps[id]

static func bind(mat:StandardMaterial3D,key:String,scale_uv:float,depth:float=0.47) -> StandardMaterial3D:
	mat.albedo_texture=texture(key,"value")
	mat.roughness_texture=texture(key,"rough")
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_texture=texture(key,"normal")
	mat.normal_enabled=mat.normal_texture!=null
	mat.normal_scale=depth
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.uv1_scale=Vector3.ONE*scale_uv
	return mat

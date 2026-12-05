shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D canvas_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas_rough : repeat_enable, filter_linear_mipmap;
varying vec3 material_tint;
varying float garment_height;

void vertex() {
	material_tint=COLOR.rgb;
	// Authored UV.y uses reference rig metres, so the damp hem moves with the fabric.
	garment_height=UV.y;
}

void fragment() {
	vec2 woven=UV*vec2(2.15,2.65);
	vec3 yarn=texture(canvas_albedo,woven).rgb;
	vec3 grain=texture(canvas_normal,woven).rgb;
	float dry_map=texture(canvas_rough,woven).r;
	float dye_variation=texture(canvas_rough,UV*vec2(.57,.74)+vec2(.13,.21)).r;
	float seam_edge=1.0-smoothstep(.011,.045,min(fract(UV.x),1.0-fract(UV.x)));
	float dry= smoothstep(.44,.67,garment_height+(dye_variation-.65)*.18);
	float wet=(1.0-dry)*smoothstep(.31,.77,dye_variation);
	vec3 tint=material_tint*mix(vec3(.79,.81,.76),vec3(1.09,1.05,.99),dry_map);
	tint*=mix(vec3(.65,.71,.66),vec3(1.0),dry);
	tint=mix(tint,tint*vec3(1.15,1.09,.92),seam_edge*.20);
	ALBEDO=tint*mix(vec3(1.0),yarn,.50);
	ROUGHNESS=mix(.83+.15*dry_map, .64+.15*dry_map,wet);
	SPECULAR=mix(.19,.28,wet);
	METALLIC=0.0;
	NORMAL_MAP=grain;
	NORMAL_MAP_DEPTH=mix(.37,.54,dry);
}


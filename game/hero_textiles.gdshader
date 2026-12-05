shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D wool_tone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_height : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D yarn_rough : repeat_enable, filter_linear_mipmap;
uniform vec3 fibre_tint=vec3(1.);
uniform vec2 thread_scale=vec2(2.4,2.85);
uniform float wax=.16;
varying vec3 dyed;
varying float height;

void vertex() {
	dyed=COLOR.rgb;
	height=UV.y;
}

void fragment() {
	vec2 woven=UV*thread_scale;
	// Long rain tracks interrupt the warp, with broader patchy wear along the hem.
	vec3 yarn=texture(wool_tone,woven).rgb;
	vec3 thread=texture(weave_height,woven).rgb;
	float rough=texture(yarn_rough,woven).r;
	float cloud=texture(yarn_rough,UV*vec2(1.05,.26)+vec2(.13,.21)).r;
	float hem=1.0-smoothstep(.40,.91,height+(cloud-.73)*.23);
	float rim=min(fract(UV.x),1.0-fract(UV.x));
	float worn=1.0-smoothstep(.006,.026,rim);
	float seam=smoothstep(.012,.036,rim)*(1.0-smoothstep(.045,.074,rim));
	float damp=hem*smoothstep(.39,.73,cloud);
	float dull_fray=worn*(1.0-hem*.59);
	vec3 hue=dyed*fibre_tint*mix(vec3(.82,.83,.80),vec3(1.10,1.075,1.02),cloud);
	hue*=mix(vec3(1.),vec3(.69,.72,.70),hem);
	hue*=1.0-.07*seam;
	hue=mix(hue,hue*vec3(1.17,1.12,1.03),dull_fray*.31);
	ALBEDO=hue*mix(vec3(1.),yarn,.63);
	ROUGHNESS=clamp(.84+.13*rough-(.13+.10*wax)*damp-.08*wax+.043*dull_fray,.65,.98);
	SPECULAR=.14+.095*wax+.069*damp;
	METALLIC=0.;
	AO=clamp(1.0-.10*seam-.11*(1.0-rough)*hem,.85,1.0);
	NORMAL_MAP=vec3(.5+(thread.x-.5)*1.12,.5+(thread.y-.5)*.88,thread.z);
	NORMAL_MAP_DEPTH=mix(.57,.46,wax)*(1.0-.22*damp);
}

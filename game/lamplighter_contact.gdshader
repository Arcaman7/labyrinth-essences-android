shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform float pressure : hint_range(0,1) = .42;
void fragment() {
	vec2 x=(UV-vec2(.5))*2.0;
	float inner=1.0-smoothstep(.04,1.0,dot(x,x));
	ALBEDO=vec3(.035,.047,.044);
	ALPHA=pressure*inner*inner;
}


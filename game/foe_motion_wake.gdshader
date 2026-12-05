shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
// Short resolved-charge carry. This material is never drawn during wind-up.
uniform float strength : hint_range(0.0,1.0) = 0.0;
uniform vec3 tint : source_color = vec3(.52,.60,.63);
void fragment(){
	float ahead = UV.x;
	float thin = pow(max(0.0,1.0-abs(UV.y*2.0-1.0)),3.0);
	float ribs = .67 + .33*cos(UV.y*37.0 + ahead*10.0);
	float ends = smoothstep(.02,.30,ahead)*(1.0-smoothstep(.94,1.0,ahead));
	float tip = smoothstep(.75,.92,ahead)*(1.0-smoothstep(.965,1.0,ahead));
	ALBEDO = tint;
	ALPHA = strength * (thin * ribs * ends * .21 + tip * thin * .135);
}

shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform sampler2D wall_map : repeat_enable, filter_linear;
uniform vec2 origin;
uniform vec2 basis_x;
uniform vec2 basis_y;
uniform vec2 hero;
uniform vec2 wall_origin;
const float TAU_F=6.28318530718;
float occlusion(float angle, float distance_from_sample) {
	float hit=texture(wall_map,vec2(angle,0.5)).r*12.5;
	return smoothstep(hit-.09,hit+1.14,distance_from_sample);
}
void fragment() {
	vec2 world = origin + basis_x*UV.x + basis_y*UV.y;
	vec2 from_wall_sample=world-wall_origin;
	float yaw=atan(from_wall_sample.y,from_wall_sample.x);
	float angle=yaw/TAU_F+0.5/128.0;
	float wall_dist=length(from_wall_sample);
	float distance_now=length(world-hero);
	float rad=smoothstep(4.1,9.6,distance_now);
	// Soft penumbra on corridor edges and corners. All three taps
	// are from the same 128-byte cached texture.
	float behind=occlusion(angle,wall_dist)*.52;
	behind+=.24*(occlusion(angle-.012,wall_dist)+occlusion(angle+.012,wall_dist));
	float shadow=behind*smoothstep(.57,2.1,distance_now);
	float fog=1.0-(1.0-rad*.91)*(1.0-shadow*.942);
	vec3 near_haze=vec3(.039,.070,.083);
	vec3 deep=vec3(.024,.043,.058);
	COLOR=vec4(mix(near_haze,deep,clamp(fog,0.0,1.0)),fog);
}

shader_type canvas_item;
render_mode unshaded;
uniform vec3 corner_water : source_color=vec3(.029,.053,.077);
uniform vec3 corner_land : source_color=vec3(.041,.045,.055);
uniform float biome_wet=1.0;
void fragment() {
 vec2 p=UV-vec2(.5,.46);
 float rim=smoothstep(.22,.76,length(p*vec2(1.0,.95)));
 float ground=smoothstep(.55,1.15,UV.y)*.136;
 float ceiling=(1.0-smoothstep(-.26,.21,UV.y))*.046;
 vec3 tint=mix(corner_land,corner_water,biome_wet);
 COLOR=vec4(tint,rim*.325+ground+ceiling);
}

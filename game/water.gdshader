shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D depth_grain: source_color,repeat_enable,filter_linear_mipmap;
uniform vec3 water_tint:source_color=vec3(0.055,0.11,0.131);
uniform float quiet=0.0;
// 0 cave water, 1 mire / silt, 2 moving channels, 3 quarry / ruins,
// 4 woodland, 5 ash, 6 glazed stone, 7 ice / salt, 8 high exposed ground.
uniform int ecology=0;
uniform vec3 walker=vec3(0.);
varying vec3 world_p;
void vertex() {
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
 vec2 uv=world_p.xz;
 float texture_scale=ecology==8?.19:(ecology==5?.34:.27);
 float grain=texture(depth_grain,uv*texture_scale).r;
 float broad=sin(dot(uv,vec2(.51,.21)))*sin(dot(uv,vec2(-.37,.64)));
 if(quiet>.5) {
  // Dry ground retains an uneven geological base rather than slow liquid
  // noise painted the colour of the act. Icy/salt surfaces stay still.
  float lamina=.5+.5*sin(dot(uv,vec2(.86,1.23))+broad*1.1);
  float seams=pow(lamina,7.);
  float relief=ecology==7? .092 : (ecology==6? .067 : .038);
  vec3 matrix=water_tint*(.54+grain*.58+broad*.071+seams*relief);
  ALBEDO=matrix;
  ROUGHNESS=ecology==7?.64:(ecology==6?.61:.91);
  METALLIC=0.;
  SPECULAR=.31;
 }else{
  vec2 axis=ecology==2?vec2(.874,.486):(ecology==1?vec2(.68,.73):vec2(.28,.96));
  vec2 cross_axis=vec2(-axis.y,axis.x);
  float along=dot(uv,axis), cross_stream=dot(uv,cross_axis);
  float travel=ecology==2?1.26:(ecology==1?.19:.51);
  float bend=sin(cross_stream*.66+along*.22);
  float a=along*1.37-TIME*travel+bend*.40;
  float b=cross_stream*2.7+along*.31-TIME*travel*.42;
  float slowwash=sin(a)*.58+sin(b)*.23;
  float crease=max(0.,sin(b+sin(a*.73)*.51));
  float gradient=max(0.,sin(a*.56+sin(b*.28)));
  float thin=pow(crease,8.)*(.25+.75*gradient);
  float strength=ecology==2?.90:(ecology==1?.24:.65);
  float local_light=1.-smoothstep(.4,4.2,length(walker.xz-uv));
  ALBEDO=water_tint*(.62+grain*.47+broad*.062+slowwash*.069*strength)
     + vec3(.028,.062,.060)*thin*strength
     + vec3(.048,.028,.011)*local_light*(.38+.35*slowwash);
  NORMAL_MAP=vec3(.5+.078*sin(b)*strength,.5+.073*cos(a)*strength,1.);
  NORMAL_MAP_DEPTH=1.;
  ROUGHNESS=(ecology==1?.58:.31)+slowwash*.048;
  METALLIC=ecology==1?.08:.16;
  SPECULAR=.52;
 }
}

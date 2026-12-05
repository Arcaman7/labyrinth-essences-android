shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
uniform int effect = 0;
varying vec3 world_p;
varying float rhythm;
varying float phase;
varying float tip;
void vertex() {
 vec3 base = (MODEL_MATRIX * vec4(0.,0.,0.,1.)).xyz;
 phase = dot(base.xz,vec2(2.07,1.31));
 if (effect == 0) {
  rhythm = sin(TIME*9.+phase)*.089 + sin(TIME*15.3+phase*3.)*.075;
  tip = clamp(VERTEX.y+.48,0.,1.);
  VERTEX.xz *= (1. + rhythm - tip*.56);
  VERTEX.x += (sin(TIME*5.2+phase)*.26 + cos(TIME*8.6+phase)*.082)*tip*tip;
  VERTEX.z += cos(TIME*4.83+phase*1.44)*.14*tip*tip;
  VERTEX.y *= 1.+rhythm;
 } else {
  rhythm = sin(TIME*1.14+phase)*.77;
  tip = clamp(VERTEX.y,0.,1.);
  float bend=tip*tip;
  VERTEX.x += (rhythm*.19+sin(TIME*1.67+phase)*.075)*bend;
  VERTEX.z += cos(TIME*.87+phase)*.24*bend;
 }
 world_p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
 if (effect == 0) {
  float core = smoothstep(.16,.71,UV.y)*(1.-smoothstep(.94,.99,UV.y));
  float curl = .80 + .20*sin(world_p.y*35.-TIME*12.+world_p.x*12.+phase*.37);
  float baseglow=smoothstep(.68,.95,UV.y);
  vec3 flame=mix(vec3(.64,.091,.012),vec3(.97,.65,.20),core*curl);
  flame=mix(flame,vec3(.60,.24,.080),baseglow*.42);
  ALBEDO=flame;
  EMISSION=flame*(.96+rhythm+core*.27);
 } else {
  float band = .91+.09*sin(world_p.y*37.+world_p.x*6.+phase);
  float midrib=1.-smoothstep(.0,.11,abs(UV.x-.50));
  vec3 leaf=COLOR.rgb*(.36+tip*.69)*band;
  ALBEDO=leaf*(.94+midrib*.21+max(0.,rhythm)*tip*.13);
 }
}

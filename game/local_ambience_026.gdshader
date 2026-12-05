shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
varying vec4 cue;
void vertex() {
 cue = INSTANCE_CUSTOM;
}
void fragment() {
 vec2 uv=UV*2.-1.;
 float family=floor(cue.b*8.+.5);
 float clock=fract(TIME*(.36+cue.g*.11)+cue.g*7.4);
 vec3 tint;
 if(cue.r<.12) {
  // A low-contrast reflected edge only; not a translucent full-room pass.
  float event=max(0.,(clock-.42)/.58);
  float r=length(uv*vec2(1.,1.16));
  float reach=.10+event*.76;
  float silver=(1.-smoothstep(.016,.043,abs(r-reach)));
  float next=(1.-smoothstep(.008,.025,abs(r-max(.04,reach-.18))));
  float fade=(smoothstep(.0,.13,event)*(1.-smoothstep(.38,.93,event)));
  float chop=.67+.33*sin(8.*uv.x+5.*uv.y+event*8.);
  float mask=(silver + next*.37)*fade*chop;
  if(mask<.21 || r>.95) discard;
  tint= family<.5 ? vec3(.105,.205,.191) : (family<1.5 ? vec3(.144,.202,.120) : vec3(.10,.211,.242));
  ALBEDO=tint*(cue.a*.83+mask*.31);
 } else if(cue.r<.40) {
  float down=clock/.42;
  float y=mix(-.83,.88,down);
  if(clock>.42 || length((uv-vec2(0.,y))*vec2(2.5,12.0))>1.0)discard;
  ALBEDO=vec3(.195,.270,.236)*(.70+.30*cue.a);
 } else {
  // Edge-only dust, ash, spores, slanted sleet or mineral glints. Compact,
  // opaque flecks avoid alpha overdraw across the combat camera.
  vec2 dir=family==7.0 ? vec2(.64,-1.) : (family==8.0 ? vec2(1.,-.12) : vec2(.69,.65));
  float q=fract(clock+cue.g*.16);
  vec2 drift=(q-.5)*dir+vec2(.15*sin(q*6.28),.0);
  vec2 p=uv-drift;
  float a=length(p*vec2(15.,family==7.0?7.:12.));
  float b=length((uv+vec2(.24,-.26)-drift*.63)*vec2(21.,15.));
  if(min(a,b)>1.0 || q<.12 || q>.90)discard;
  tint= family==5. ? vec3(.34,.17,.10) : (family==7.||family==8.?vec3(.218,.340,.397) : (family==6.?vec3(.266,.196,.329):vec3(.235,.227,.157)));
  ALBEDO=tint*(.70+.30*cue.a);
 }
}

shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Authored pigmentation, world-aligned bevel slopes XY and roughness share one map.
uniform sampler2D surface_data: repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 ground : source_color;
uniform vec3 deposits : source_color;
uniform vec3 detail_tint : source_color;
uniform vec3 traits = vec3(.38,.48,.42); // deposit, wet bias, relief
uniform int motif=0;
uniform float mark_scale=1.;
uniform float material_chemistry=0.;
uniform float seed=1.;
uniform float dimmed=0.;
uniform sampler2D wear_survey: repeat_disable, filter_linear;
uniform vec2 wear_tile_origin=vec2(0.);
uniform vec2 min_point = vec2(0.);
uniform vec2 inverse_extent = vec2(1.);
varying vec2 world_xz;
void vertex() { world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment() {
 vec2 p=world_xz;
 vec2 place=clamp((UV-min_point)*inverse_extent,0.,1.);
 vec3 wear=texture(wear_survey,wear_tile_origin+place*vec2(.060546875,.12109375)).rgb;
 // One pattern repeat spans several slabs so the high-resolution map stays
 // legible without making every tile identical. Offset and rotation differ per style.
 float t=.38+seed*.117;
 vec2 axis=vec2(cos(t),sin(t));
 vec2 ortho=vec2(-axis.y,axis.x);
 vec2 rot=vec2(dot(p,axis),dot(p,ortho));
 vec4 detail=texture(surface_data,rot*(.131*mark_scale)+vec2(seed*.061,seed*.027));
 // The second sample is a continuous mineral field, not a second high-cost
 // material stack: it uses the same resident texture and footprint-aware mipmaps.
 vec2 drift=texture(surface_data,(p+vec2(p.y*.07,-p.x*.12))*.027+vec2(seed*.12,-seed*.087)).ra;
 float field=(drift.x-.55)*1.8+(drift.y-detail.a)*.30;
 float relief=detail.r-.54;
 float open=wear.g;
 float corner=wear.r;
 float wet=traits.y*smoothstep(-.11,.23,-field+wear.b*.29+.065-corner*.12);
 if(motif==3 || motif==5) {wet*=.43;}
 float mineral=smoothstep(-.08,.24,field+relief*.47+corner*.26+wear.b*.24)*traits.x;
 vec3 base=mix(ground,deposits,clamp(.19+mineral*.52+wear.b*.13-open*.09,0.,.78));
 base*=clamp(.98+relief*1.52+field*.25-corner*.075+open*.068,.52,1.52);
 base=mix(base,detail_tint,clamp(mineral*.11+max(0.,relief)*.19,0.,.16));
 base*=mix(vec3(1.),vec3(.69,.78,.79),wet*.63);
 float chemistry=material_chemistry;
 if(motif==4) {
  // Calcium blooms make salt diffuse and pale; glacial beds have clearer blue facets.
  float bloom=smoothstep(-.015,.15,relief)*max(0.,chemistry);
  base=mix(base,base*1.20+vec3(.020,.016,.009),bloom*.45);
  base*=mix(vec3(1.),vec3(.80,.95,1.12),max(0.,-chemistry)*.52);
 }
 vec2 lean=(detail.gb*2.-1.)*(traits.z*.93+.27-wet*.26);
 if (motif==1 || motif==2) {
  // Slow reflection only where water actually collects.
  lean+=vec2(cos(rot.x*3.0-TIME*1.23+rot.y*1.3),sin(rot.y*2.7+TIME*1.13+rot.x*1.02))*.037*wet;
 }
 vec2 bend=axis*lean.x+ortho*lean.y;
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(bend.x,1.,bend.y)),0.)).xyz);
 ALBEDO=mix(base,base*.42+vec3(.014,.023,.030),dimmed);
 ROUGHNESS=clamp(detail.a*.82+.13-wet*.28+mineral*.06+chemistry*.15+dimmed*.08,.37,.99);
 SPECULAR=(.32+wet*.28+max(0.,relief)*.23)*(1.-dimmed*.68);
 METALLIC=motif==2 ? clamp((.76-detail.a)*.86,0.,.38) : 0.;
}

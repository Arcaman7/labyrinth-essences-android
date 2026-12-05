shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
varying float glow;
void vertex() {
 vec3 base = (MODEL_MATRIX * vec4(0.,0.,0.,1.)).xyz;
 float seed = dot(base,vec3(4.11,9.12,2.38));
 float phase = TIME*(.48+fract(seed)*.35)+seed;
 vec3 center = base + vec3(sin(phase*.45)*.38,sin(phase*.72)*.27,cos(phase*.49)*.33);
 glow = pow(.5+.5*sin(phase),2.);
 float radius = (.017+.036*fract(seed))*(.70+.30*glow);
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(center,1.0));
 VERTEX.xy *= radius;
}
void fragment() {
 float falloff = max(0.,1.-length(UV*2.-1.));
 ALBEDO = COLOR.rgb;
 ALPHA = falloff * falloff * glow * .44;
}

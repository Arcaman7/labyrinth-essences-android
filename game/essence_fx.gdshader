shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 pigment : source_color = vec4(.8,.57,.33,1.0);
uniform float opacity = 0.0;
uniform float frame = 0.0;
uniform int pattern = 0;
float hash(vec2 p) { return fract(sin(dot(p,vec2(79.13,145.7)))*43758.5453); }
void fragment(){
	vec2 uv=UV;
	float edge=min(uv.y,1.0-uv.y);
	float taper=smoothstep(0.0,.22,uv.x)*(1.0-smoothstep(.72,1.0,uv.x));
	float silk=smoothstep(.005,.29,edge);
	float core=exp(-pow((uv.y-.64)*11.0,2.0));
	float noise=hash(floor(vec2(uv.x*38.0,uv.y*9.0)));
	float a=silk*(.36+.64*core)*taper*(.70+.30*noise);
	if (pattern==1) {
		vec2 q=(uv-.5)*2.0;
		float r=length(q);
		float rays=.41+.59*pow(abs(cos(atan(q.y,q.x)*3.0+frame)),3.0);
		a=exp(-r*r*5.7)*(1.0-smoothstep(.56,1.0,r))*rays;
		core=exp(-r*r*16.0);
	} else if (pattern==2) {
		a=silk*taper*(.20+.80*pow(abs(sin((uv.x*9.0+frame)*6.283)),4.0));
		core=smoothstep(.29,.49,edge);
	} else if (pattern==3) {
		a=silk*taper*(.42+.58*noise);
		core=pow(abs(sin(uv.x*12.0-frame*3.0)),3.0)*silk;
	} else if (pattern==4) {
		// Coal/ember: an inner wick is surrounded by a stable granular fringe.
		float flow=.57+.43*pow(sin(uv.x*15.0-frame*6.0),2.0);
		core=exp(-pow((uv.y-.49)*10.0,2.0));
		a=taper*silk*(.28+core*.72)*flow*(.76+noise*.24);
	} else if (pattern==5) {
		// Shallow mixed etching; falls silent between the large stamped marks.
		float stamp=smoothstep(.22,.40,abs(sin((uv.x*8.0-frame*.50)*3.14159)));
		core=exp(-pow((uv.y-.49)*12.0,2.0));
		a=taper*silk*(.37+stamp*.63)*(.35+core*.65);
	} else if (pattern==6) {
		// Asymmetric faceted cut. Keep clear negative space down the bevel.
		float bevel=.56+.11*sin(uv.x*12.566-frame*3.0);
		float side_band=exp(-pow((uv.y-bevel)*13.0,2.0));
		core=exp(-pow((uv.y-.32)*12.0,2.0));
		a=taper*silk*(core*.83+side_band*.51);
	} else if (pattern==7) {
		// Twisted thread/shadow; two strands exchange luminance without flashing.
		float twist=sin(uv.x*25.132-frame*4.4)*.145;
		float strand=exp(-pow((uv.y-.50-twist)*12.0,2.0));
		float braid=exp(-pow((uv.y-.50+twist)*13.0,2.0));
		core=max(strand,braid);
		a=taper*silk*(.56*strand+.33*braid);
	}
	ALBEDO=mix(pigment.rgb*.72,mix(pigment.rgb,vec3(.98,.93,.84),.31),core*.82);
	ALPHA=clamp(a*opacity,0.0,1.0);
}

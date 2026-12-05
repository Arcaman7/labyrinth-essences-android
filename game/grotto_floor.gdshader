shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D slate: source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slopes: repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wet_survey: repeat_disable, filter_linear;
uniform sampler2D wear_survey: repeat_disable, filter_linear;
uniform vec2 wear_tile_origin=vec2(0.);
uniform vec2 min_point = vec2(0.);
uniform vec2 inverse_extent = vec2(1.);
uniform float dimmed = 0.0;
varying vec2 world_xz;
void vertex() {
 world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
 vec2 axis=vec2(.96,-.28);
 vec2 uv=vec2(dot(world_xz,axis),dot(world_xz,vec2(-axis.y,axis.x)))*.164;
 vec3 dry=texture(slate,uv).rgb;
 // Weather follows much larger strata than the tiled slab map; no checkerboard lighting.
 float field=.55*sin(world_xz.x*.58+world_xz.y*.24+sin(world_xz.y*.52)*.61)
    +.30*sin(world_xz.y*.82-world_xz.x*.37)
    +.15*cos(world_xz.x*1.13+world_xz.y*.92);
 dry*=vec3(.94,.94,.92)+field*.11;
 dry=mix(dry,dry*vec3(.94,.99,.96),smoothstep(.06,.68,-field));
 vec3 slope=texture(slopes,uv).rgb;
 vec2 place=clamp((UV-min_point)*inverse_extent,0.,1.);
 vec2 water=texture(wet_survey,place).rg;
 vec3 wear=texture(wear_survey,wear_tile_origin+place*vec2(.060546875,.12109375)).rgb;
 float puddle=smoothstep(.35,.68,water.y);
 float capillary=max(water.x*.82,smoothstep(.08,.51,water.y)*.66);
 float mineral=max(smoothstep(.11,.47,water.x)*(1.-smoothstep(.44,.67,water.x)),wear.r*wear.b*.82)*(1.-puddle);
 mineral*=smoothstep(-.36,.63,field)*.35;
 vec2 lean=(slope.xy*2.-1.)*(1.10-capillary*.28-puddle*.32);
 float time=TIME;
 float r1=world_xz.x*11.+world_xz.y*6.-time*2.7;
 float r2=world_xz.y*12.-world_xz.x*4.+time*2.;
 lean+=vec2(sin(r1)+cos(r2)*.5,cos(r1)*.52+sin(r2))*.045*puddle;
 vec2 bend=axis*lean.x+vec2(-axis.y,axis.x)*lean.y;
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(bend.x,1.,bend.y)),0.)).xyz);
 dry*=1.+wear.g*.062-wear.r*.075;
 vec3 damp=dry*vec3(.58,.68,.67);
 dry=mix(dry,dry*vec3(1.13,1.08,.94)+vec3(.013,.009,.005),mineral);
 vec3 pool=dry*vec3(.50,.59,.63) + vec3(.005,.012,.014);
 float crook=.5+.5*sin(r1+sin(r2*.64));
 float moving_lattice=pow(crook,6.)*(.45+.55*pow(.5+.5*sin(r2),3.));
 float bank_pool=puddle*(1.-smoothstep(.73,.97,water.y));
 pool+=vec3(.017,.039,.043)*moving_lattice*(.52+bank_pool*.36);
 ALBEDO=mix(mix(dry,damp,capillary),pool,puddle*.84);
 ALBEDO=mix(ALBEDO,ALBEDO*.43+vec3(.019,.032,.038),dimmed);
 ROUGHNESS=mix(mix(clamp(slope.z+mineral*.04,.78,.99),.57,capillary),.22,puddle*(1.-dimmed*.7));
 METALLIC=0.;
 SPECULAR=mix(.28,.65,puddle)*(1.-dimmed*.74);
}

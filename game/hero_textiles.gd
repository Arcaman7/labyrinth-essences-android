extends RefCounted
const SHADER=preload("res://hero_textiles.gdshader")
# Legacy Glass Cloak accessors; the mesh/material contract stays unchanged.
const CanvasAlbedo=preload("res://assets/figures/canvas-albedo.png")
const LinenNormal=preload("res://assets/figures/linen-normal.png")
const LinenRough=preload("res://assets/figures/linen-rough.png")
const Cast=preload("res://cast_surface_027.gd")
const FABRIC=["sailcloth","sailcloth","linen","twill","linen","sailcloth","twill","linen"]
const PLATE=["bronze","bronze","silver","iron","bronze","iron","bronze","silver"]
const TINT=[Vector3.ONE,Vector3(1.18,1.03,.82),Vector3(.91,.97,.99),Vector3(1.09,.90,.86),
	Vector3(.98,.89,1.07),Vector3(.89,1.08,.94),Vector3(1.08,1.07,.91),Vector3(1.03,.89,1.08)]
const WEAVE=[Vector2(2.45,3.55),Vector2(2.4,3.8),Vector2(2.8,2.6),Vector2(2.5,4.2),Vector2(3.2,2.45),
	Vector2(2.75,3.6),Vector2(2.75,3.25),Vector2(2.4,2.7)]
const WAX=[.31,.38,.19,.25,.10,.46,.24,.14]
static var textile:Dictionary={}

static func surface(index:int, old:StandardMaterial3D) -> Material:
	match old.resource_name:
		"Waxed canvas":
			if not textile.has(index):
				var s:=ShaderMaterial.new()
				s.shader=SHADER
				s.set_shader_parameter("wool_tone",Cast.texture(FABRIC[index],"value"))
				s.set_shader_parameter("weave_height",Cast.texture(FABRIC[index],"normal"))
				s.set_shader_parameter("yarn_rough",Cast.texture(FABRIC[index],"rough"))
				s.set_shader_parameter("fibre_tint",TINT[index])
				s.set_shader_parameter("thread_scale",WEAVE[index])
				s.set_shader_parameter("wax",WAX[index])
				textile[index]=s
			return textile[index]
		"Tailored fabric":
			Cast.bind(old,FABRIC[index],2.20,.36)
			old.albedo_color=Color("dce5d2") if index==0 else old.albedo_color
			old.roughness=.97
			old.metallic_specular=.22
		"Worn leather":
			old.albedo_color=Color("f7ead9")
			Cast.bind(old,"leather",1.82,.41)
			old.roughness=.91
			old.metallic_specular=.28
		"Weathered plate":
			old.albedo_color=Color("eae3db")
			Cast.bind(old,PLATE[index],1.90,.43)
			old.roughness=.78
			old.metallic=.63
		"Ice patina":
			old.albedo_color=Color("bad0c9")
			Cast.bind(old,"ice",1.75,.39)
			old.metallic=.39
			old.roughness=.64
			old.emission_energy_multiplier=.13
		"Skin and leather":
			Cast.bind(old,"flesh",1.60,.31)
			old.roughness=.84
			old.metallic_specular=.21
	return old

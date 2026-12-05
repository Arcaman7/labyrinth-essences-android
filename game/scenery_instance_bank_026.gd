extends RefCounted
## Godot server's headless per-instance setters do not round-trip. Pack one
## row-major RenderingServer-compatible buffer so ResourceSaver preloads real
## transforms and linear instance colors without creating geometry at reveal.
static func pack(transforms:Array,colors:Array=[],custom:Array=[])->PackedFloat32Array:
	var n:=transforms.size()
	assert(colors.is_empty() or colors.size()==n)
	assert(custom.is_empty() or custom.size()==n)
	var stride:=12+int(not colors.is_empty())*4+int(not custom.is_empty())*4
	var b:=PackedFloat32Array()
	b.resize(n*stride)
	for i in range(n):
		var q:=i*stride
		var t:Transform3D=transforms[i]
		var x:Vector3=t.basis.x
		var y:Vector3=t.basis.y
		var z:Vector3=t.basis.z
		b[q]=x.x;b[q+1]=y.x;b[q+2]=z.x;b[q+3]=t.origin.x
		b[q+4]=x.y;b[q+5]=y.y;b[q+6]=z.y;b[q+7]=t.origin.y
		b[q+8]=x.z;b[q+9]=y.z;b[q+10]=z.z;b[q+11]=t.origin.z
		q+=12
		if not colors.is_empty():
			var c:Color=colors[i]
			b[q]=c.r;b[q+1]=c.g;b[q+2]=c.b;b[q+3]=c.a
			q+=4
		if not custom.is_empty():
			var c:Color=custom[i]
			b[q]=c.r;b[q+1]=c.g;b[q+2]=c.b;b[q+3]=c.a
	return b

static func store(instance:MultiMeshInstance3D,transforms:Array,colors:Array=[],custom:Array=[])->void:
	var m:MultiMesh=instance.multimesh
	assert(m!=null and m.instance_count==transforms.size())
	assert(m.use_colors==not colors.is_empty() and m.use_custom_data==not custom.is_empty())
	m.buffer=pack(transforms,colors,custom)
	# If local CPU preparation uses a dummy renderer, explicitly derive
	# group bounds from the transforms; avoid both collapsed culling and work
	# to calculate bounds on the first visible frame.
	var extent:=m.mesh.get_aabb()
	var merged:=AABB()
	for i in range(transforms.size()):
		var t:Transform3D=transforms[i]
		var placed:=t*extent
		merged=placed if i==0 else merged.merge(placed)
	m.custom_aabb=merged.grow(.15)

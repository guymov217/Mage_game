extends RefCounted
## The tree grows a breakable hurdle. Keep the oak mesh's proven
## dimensions, joints and rubble, but replace its painted vertex colours
## only on these instances. A practice target elsewhere stays painted.
const TIMBER := """
shader_type spatial;
render_mode specular_disabled;
varying vec3 plank;
void vertex() {
	plank = VERTEX - NORMAL * 0.0095;
}
void fragment() {
	vec3 cell = floor(plank*50.0);
	float fleck = fract(dot(cell, vec3(0.3789, 0.0733, 0.3529)));
	float seam = abs(fract((cell.x+60.0)/8.0)-0.5);
	float wave = sin(cell.x*1.17+0.47*sin(cell.y*0.19)+0.28*cos(cell.z));
	float wood = clamp(0.42+0.28*wave+0.26*fleck,0.0,1.0);
	vec3 bark = mix(vec3(0.063,0.023,0.010), vec3(0.29,0.096,0.031), wood);
	if (seam>0.42) { bark *= 0.68; }
	float growth = step(0.79,plank.y*0.47+0.14*wave+0.26*fleck);
	vec3 moss = mix(vec3(0.021,0.115,0.047),vec3(0.10,0.29,0.063),fleck);
	ALBEDO = mix(bark,moss,growth);
	ROUGHNESS = 0.91;
}
"""
static var _timber: ShaderMaterial


static func dress(wall: Breakable, tall := false) -> void:
	if not is_instance_valid(wall.visual):
		return
	if _timber == null:
		_timber = ShaderMaterial.new()
		_timber.shader = Shader.new()
		_timber.shader.code = TIMBER
	for part: MeshInstance3D in VoxelArt._mesh_instances(wall.visual):
		_shade(part)
	# Breakable creates its chunk meshes on the first significant chip.
	# Skin each before release, so the rings never reappear on fragments.
	wall.child_entered_tree.connect(_await_pieces)
	if tall:
		return
	var tendrils := VoxelShape.new()
	tendrils.name = "Shoots"
	wall.visual.add_child(tendrils)
	tendrils.set_cubes(_leaves())


static func _await_pieces(node: Node) -> void:
	if node.name==&"ac_wood_screen_chunks":
		node.child_entered_tree.connect(_shade)


static func _shade(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = _timber


static func _leaves() -> Array:
	var out := []
	# Both sides are walkable. Different branching on every stem breaks
	# the repeated plank silhouette without adding an aim-point or a sigil.
	for s: float in [-1.0,1.0]:
		for i in 4:
			var lean := -1.0 if i%2==0 else 1.0
			var limit := 16 if i%2==0 else 13
			var base := (i-1.5)*0.53
			for j in limit:
				var h := 0.121*j
				var x := base+lean*0.239*sin(h*2.73+i)+0.096*sin(h*5.73-i)
				var node := Vector3(x,h+0.091,s*0.13)
				var leaf := (Color("2c653d") if (j+i)%3==0 else Color("588337"))
				out.append(VoxelShape.cube(node,0.148,Color("3b5221"),0.09))
				if j%2==0:
					var dir := Vector3(lean if j%4 else -lean,0.67,s*0.32)
					out.append(VoxelShape.cube(node+dir*0.113,0.172,leaf,0.14))
					out.append(VoxelShape.cube(node+dir*0.216,0.131,leaf.lightened(0.12),0.14))
				if j==limit-1 or j==7:
					out.append(VoxelShape.cube(node+Vector3(0,0.113,s*0.07),0.124,Color("9fa347"),0.24))
					out.append(VoxelShape.cube(node+Vector3(0.041,0.198,s*0.07),0.099,Color("edaa68"),0.23))
	return out

extends Node3D
## One gilded thing of Illusion + Alchemy: a table, a chest or a stand of the hall (or a screen the spell set up) under a skin of
## heavy yellow metal with its own grain still showing. The true one goes off whole at the first hard blow or at a body thrown on
## it. The others only look it: struck, they drop their skin and are wood again. The true one sheds a grain of gold now and then.
const SKIN := """shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
uniform vec3 from_at; uniform float grown = 0.0; uniform float fade = 1.0; uniform float cell = 0.085;
varying vec3 world_at;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.7, 78.2, 37.7))) * 4375.5); }
void vertex() { world_at = VERTEX; }
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(w, from_at);
	if (d > grown) { discard; }
	vec3 q = floor(world_at / cell + 0.013);
	float h = hash(q);
	vec3 deep = vec3(0.62, 0.36, 0.035);
	vec3 pale = vec3(1.0, 0.80, 0.24);
	ALBEDO = mix(deep, pale, 0.25 + 0.75 * h);
	METALLIC = 0.72; ROUGHNESS = 0.2 + 0.24 * h; SPECULAR = 0.8;
	float front = smoothstep(grown - 0.16, grown, d);
	EMISSION = vec3(1.0, 0.62, 0.12) * (0.07 + 0.22 * step(0.93, h) + 1.6 * front);
	ALPHA = 0.88 * fade;
}"""
const GOLD := [Color("e2ab2c"), Color("ffd45c"), Color("b67a16")]
const UP := Vector3.UP
static var _shader: Shader
var cast: Node
var host: Breakable
var made := false            # the spell set it up itself: drawn here, gone with the spell
var true_ := false
var reach := 3.0
var face := false            # load-bearing masonry: a plate on its face, and the block stays
var mid := Vector3.ZERO
var box := AABB()             # its own box, measured once
var size := Vector3.ONE
var spark_from := Vector3.ZERO
var born := 0.0
var until := 0.0
var gone := false
var fuse := INF
var _blow := {}
var _skin: ShaderMaterial
var _worn: Array = []
var _look_at := 0.0
var _grain := 0.0


static func box_of(b: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := b.global_transform.affine_inverse()
	for cs: CollisionShape3D in b.find_children("*", "CollisionShape3D", true, false):
		if cs.shape == null or cs.disabled:
			continue
		var piece: AABB = inv * cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		out = piece if first else out.merge(piece)
		first = false
	return out


func gild(c: Node, b: Breakable, from: Vector3, real: bool, r: float, seconds: float, own := false, delay := 0.0) -> void:
	cast = c
	host = b
	true_ = real
	reach = r
	made = own
	face = b.masonry
	born = float(c.age) + delay
	until = born + seconds
	box = box_of(b)
	mid = b.global_transform * box.get_center()
	size = box.size
	spark_from = from if from.is_finite() else mid
	b.set_meta(&"ord_gilt", self)
	b.hit.connect(_struck)
	b.broke.connect(_broken)
	if DisplayServer.get_name() != "headless" and not own:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SKIN
		_skin = ShaderMaterial.new()
		_skin.shader = _shader
		_skin.set_shader_parameter("from_at", spark_from)


func _dress() -> void:
	if _skin == null or not is_instance_valid(host):
		return
	for g: MeshInstance3D in host.find_children("*", "MeshInstance3D", true, false):
		if g.material_overlay == null:
			g.material_overlay = _skin
			_worn.append(g)


func _undress() -> void:
	for g: Variant in _worn:
		if is_instance_valid(g) and g.material_overlay == _skin:
			g.material_overlay = null
	_worn.clear()


func _struck(_b: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	if gone or cast.age < born + float(cast.cfg.safe_s) or J < float(cast.cfg.crack_J):
		return
	_blow = {"at": at, "dir": dir, "J": J}


func _broken(_b: Breakable) -> void:
	if not gone and _blow.is_empty():
		_blow = {"at": mid, "dir": UP, "J": 20.0}


func light_fuse(seconds: float) -> void:
	if not gone and true_:
		fuse = minf(fuse, cast.age + seconds)


## A man thrown on it is as good as a shot.
func _bodies() -> void:
	if cast.age < born + float(cast.cfg.safe_s):
		return
	var inv := host.global_transform.affine_inverse()
	var near := box.grow(0.22)
	for f: Fighter in cast.others() + [cast.source]:
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(mid) > size.length() * 0.5 + 1.2:
			continue
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and p.linear_velocity.length() >= float(cast.cfg.ram_mps) and near.has_point(inv * p.global_position):
				if f.torso.linear_velocity.length() < float(cast.cfg.ram_mps) * 0.7:
					continue
				_blow = {"at": p.global_position, "dir": p.linear_velocity.normalized(), "J": 24.0}
				cast.note("rammed", f.get_instance_id())
				return


func step(_dt: float) -> void:
	if gone:
		return
	if _blow.is_empty() and (not is_instance_valid(host) or host.broken):
		drop("lost")
		return
	var t: float = cast.age - born
	if t < 0.0:
		return
	if _skin != null:
		if cast.age >= _look_at:
			_look_at = cast.age + 0.1
			_dress()
		var full := float(cast.cfg.face_m) if face else size.length() + 0.6
		_skin.set_shader_parameter("grown", full * smoothstep(0.0, float(cast.cfg.spread_s), t) * (1.0 - smoothstep(until - 0.4, until, cast.age)))
	if _blow.is_empty() and true_:
		_bodies()
	if _blow.is_empty() and cast.age >= fuse:
		_blow = {"at": mid, "dir": UP, "J": 24.0}
	if not _blow.is_empty():
		_answer()
		return
	if true_ and cast.age >= _grain:
		_grain = cast.age + 0.42
		var side := Vector3(cast.rnd(int(cast.age * 60.0), 3) - 0.5, 0.1, cast.rnd(int(cast.age * 60.0), 4) - 0.5) * size
		cast.fling(mid + side, Vector3(0, 0.3, 0), 0.03, GOLD[1], 1.2, 0.9)
	if cast.age >= until:
		drop("dulled")


func _answer() -> void:
	var b := _blow
	if not true_:
		# It only looked it.
		cast.note("false", mid)
		cast.splash(b.at, UP, 14, 2.2, 0.05, [Color("e5b0fa"), Color("fff09b")], 0.4)
		cast.cue("snow_glint", b.at)
		drop("bared")
		return
	gone = true
	var at := mid
	at.y = maxf(at.y, float(host.global_position.y) + 0.35) if is_instance_valid(host) else at.y
	cast.goes_off(self, at, b.dir)
	if is_instance_valid(host) and not host.broken and not face:
		if not host.quiet and not made:
			host._assemble()
			_dress()
		host.hp = 0.0
		host.collapse(b.at, b.dir, maxf(float(b.J), float(cast.cfg.smash_J)))
	elif face:
		_undress()
	_dull()
	_loose()


## The gold on the pieces goes dull and is gone in the time its splinters lie.
func _dull() -> void:
	if _skin == null or not is_inside_tree():
		return
	_skin.set_shader_parameter("grown", 60.0)
	var skin := _skin
	var tw := get_tree().create_tween()
	tw.tween_interval(float(cast.cfg.lie_s) - 1.0)
	tw.tween_method(func(v: float): skin.set_shader_parameter("fade", v), 1.0, 0.0, 1.0)


func _loose() -> void:
	if is_instance_valid(host):
		if host.hit.is_connected(_struck):
			host.hit.disconnect(_struck)
		if host.broke.is_connected(_broken):
			host.broke.disconnect(_broken)
		if host.has_meta(&"ord_gilt") and host.get_meta(&"ord_gilt") == self:
			host.remove_meta(&"ord_gilt")


func drop(why := "") -> void:
	if gone and _worn.is_empty():
		return
	gone = true
	_undress()
	_loose()
	if made and is_instance_valid(host) and not host.broken:
		host.away()
	if why != "" and is_instance_valid(cast) and not cast.retired:
		cast.note(why, mid)


func _exit_tree() -> void:
	if not gone:
		drop()


## Only what the spell set up itself is drawn here, in cubes of the same metal.
func paint(out: Array) -> void:
	if gone or not made or not is_instance_valid(host) or cast.age < born:
		return
	var up_: float = smoothstep(0.0, 0.35, cast.age - born) * (1.0 - smoothstep(until - 0.35, until, cast.age))
	var s := float(cast.cfg.cube_m)
	var n := Vector3i(maxi(1, roundi(box.size.x / s)), maxi(1, roundi(box.size.y / s)), maxi(1, roundi(box.size.z / s)))
	var c := Vector3(box.size.x / n.x, box.size.y / n.y, box.size.z / n.z)
	for x in n.x:
		for y in n.y:
			for z in n.z:
				if x > 0 and x < n.x - 1 and y < n.y - 1 and z > 0 and z < n.z - 1:
					continue
				var lp := box.position + Vector3((x + 0.5) * c.x, (y + 0.5) * c.y * up_, (z + 0.5) * c.z)
				var h: float = cast.rnd(x * 7 + y * 13 + z * 29, 5)
				var hue: Color = GOLD[0].lerp(GOLD[1], h) if h < 0.8 else GOLD[2]
				out.append(VoxelShape.cube(host.global_transform * lp, minf(c.x, c.y) * 1.02, hue, 0.12 + (0.5 if h > 0.95 else 0.0), 0.16, 0.95))

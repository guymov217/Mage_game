class_name Weapon
extends RigidBody3D
## A weapon (or shield) built from a voxel design: each voxel has a material and a job (edge,
## point, blunt, grip). Voxels of the same material and job are merged into boxes, the body's
## weight and inertia come from the voxels, and hard knocks chip voxels off (weapon.js and
## durability.js in the web game).

const CHIP_THRESHOLDS := [24.0, 44.0, 68.0]   # (20, 38, 60: blades chipped too easily: user)

var design: Dictionary = {}
var bow_geo: Array = []             # what a bow's drawing asks of its design's voxels, worked out once (Throwables._bow_geo)
var bow_stats: Array = []           # what a bow is by its blocks, worked out once and again when a block comes off (Throwables._bow_stats, BowDesign)
var stats: Dictionary = {}
var vs := 0.04                     # voxel size (scaled)
var vox: Array = []                # [x, y, z, mat, type]
var alive := PackedByteArray()
var vox_ver := 0                   # counts the times voxels have come off it (the swing's halo is measured again then: SwingTrail)
var box_of: Array = []             # voxel index -> box dict
var holder: Node = null            # the Fighter holding it
var thrower: Node = null
var thrown_t := 0.0
var own_by: Node = null            # the fighter it just left, ignored for `own_t` more
var own_t := 0.0
var is_shield := false
var welded := false
var chain_cap := 17.0   # the speed the chain's links are held under this step (guard_chain)
var grip_t := 0.0
var grip_main := Vector3.ZERO      # local
var grip_off := Vector3.ZERO
var reach := 0.6
var reach_full := 0.6   # its reach as it was made (reach is what is left of it once it breaks)
var _far0 := 0.0        # how far its business end reached past the hand as made
var mm: MultiMesh
var vis: MultiMeshInstance3D = null   # its voxels, drawn where it is this frame (_process)
var net_id := -1
var _next_box := 0
# A head on a chain (flail, meteor hammer, whip): links and a head of their own,
# swinging on ball joints from the top of the handle.
const CHAIN_LINK := 0.07
const MAX_LINKS := 10.0

## How many links a chain design is built with (a long one gets fewer, longer links).
## Which way the cutting edge faces across the blade, along the weapon's local x: +1 or -1
## for an axe's single edge, 0 for a blade sharp on both sides (or none at all).
func edge_side() -> float:
	if has_meta("edge_side"):
		return float(get_meta("edge_side"))
	var sx := 0.0
	var n := 0
	for v in vox:
		if str(v[4]) == "edge":
			sx += float(v[0])
			n += 1
	var side := 0.0 if n == 0 or absf(sx / n) < 0.5 else signf(sx)
	set_meta("edge_side", side)
	return side

## Whether any of it cuts or pierces (an edge or a point anywhere, a nail-studded plank's
## nails): a plain club or hammer has nothing to lead a stroke with.
func bites() -> bool:
	if not has_meta("bites"):
		set_meta("bites", vox.any(func(v): return str(v[4]) == "edge" or str(v[4]) == "point"))
	return bool(get_meta("bites"))

static func links_of(d: Dictionary) -> int:
	var c = d.get("chain")
	if not (c is Dictionary):
		return 0
	return int(round(float(c.links) / ceili(float(c.links) / MAX_LINKS)))
var chain_links: Array = []
var chain_head: Weapon = null
var chain_parent: Weapon = null
var chain_len := 0.07
var chain_anchor := Vector3.ZERO
var head_anchor := Vector3.ZERO
var mass_scale := 1.0
## How hard the whole weapon is, its voxels by their weight (a rubber chicken's bronze band is not a bronze
## weapon): what a soft one hits like, whatever voxel touches.
var mean_hardness := 0.5
var shatters := false              # made of what bursts under a blow (clay, marble): it breaks on the ground or a wall it is thrown at or brought down on too (Combat.report)
var is_hazard := false             # a trap: a weapon nobody holds, moved by the arena
var hazard_vel := Vector3.ZERO
var hazard_spin := Vector3.ZERO
var on_struck := Callable()        # a trap that minds a man's weapon striking it (the race's team): (point, J, the man), the host's
var last_side := ""
var wscale := 1.0


static var _slip_mat: PhysicsMaterial
static func _slip() -> PhysicsMaterial:
	if _slip_mat == null:
		_slip_mat = PhysicsMaterial.new()
		_slip_mat.friction = 0.3
	return _slip_mat

func setup(d: Dictionary, scale_ := 1.0) -> void:
	design = d.duplicate(true)
	wscale = scale_
	mass_scale = float(d.get("massScale", 1.0))
	name = "Weapon_" + str(d.get("name", "weapon")).replace(" ", "_")
	is_shield = d.get("kind", "weapon") == "shield"
	vs = Data.weapon_voxel * scale_
	vox = d.get("voxels", [])
	alive.resize(vox.size())
	alive.fill(1)
	_box_cache = null
	_sound_class = ""
	_mat_n.clear()
	_crusher = null
	_durability = -1.0
	_point_first = null
	box_of.resize(vox.size())
	# Weight, centre and inertia from the voxels.
	var m := 0.0
	var hm := 0.0
	var com := Vector3.ZERO
	_kg.resize(vox.size())
	var vi := 0
	for v in vox:
		var mv: float = Data.material(v[3]).get("mass", 0.02) * scale_ * scale_ * mass_scale
		_kg[vi] = mv
		vi += 1
		m += mv
		hm += mv * float(Data.material(v[3]).get("hardness", 0.5))
		com += Vector3(v[0], v[1], v[2]) * vs * mv
	mean_hardness = hm / m if m > 0.0 else 0.5
	m = maxf(0.05, m)
	com /= m
	var ix := 0.0; var iy := 0.0; var iz := 0.0
	for v in vox:
		var mv: float = Data.material(v[3]).get("mass", 0.02) * scale_ * scale_ * mass_scale
		var r := Vector3(v[0], v[1], v[2]) * vs - com
		ix += mv * (r.y * r.y + r.z * r.z + vs * vs / 6.0)
		iy += mv * (r.x * r.x + r.z * r.z + vs * vs / 6.0)
		iz += mv * (r.x * r.x + r.y * r.y + vs * vs / 6.0)
	mass = m
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = com
	inertia = Vector3(maxf(ix, 1e-4), maxf(iy, 1e-4), maxf(iz, 1e-4))
	shatters = vox.any(func(v): return shatter_of(str(v[3])) > 0.0)
	stats = d.get("stats", {}).duplicate()
	if stats.is_empty() and not vox.is_empty():
		stats = ForgeLib.compute_stats(d)   # a forged weapon: its reach, speed and edges from its voxels
	stats["mass"] = m
	reach = float(stats.get("reach", 0.6)) * scale_
	reach_full = reach
	var grips := _grip_points()
	grip_main = grips[0] * vs
	grip_off = grips[1] * vs
	_tip_dir = _business_dir()
	_far0 = _far_from_grip()
	_swing0 = float(stats.get("inertia", 0.0))
	_swing_all = _swing_sum()
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	# Iron on sand slips: at the ground's full grip a blade or a haft that touched down in a low
	# stroke was held there, and the arms could not get it back up.
	physics_material_override = _slip()
	collision_layer = VoxelPart.LAYER_WEAPON
	collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE
	var all := []
	for i in vox.size():
		all.append(i)
	for b in _build_boxes(all):
		_add_box(b)
	_build_mesh()
	_coat()
	_torch_flame()

## The voxels a coating is on (their places in `voxels`): the edge and the point, or all but the grip of a weapon that has neither.
static func coat_points(d: Dictionary, voxels: Array) -> Array:
	var pts := []
	for i in voxels.size():
		if voxels[i][4] == "edge" or voxels[i][4] == "point":
			pts.append(i)
	if pts.is_empty():
		for i in voxels.size():
			if voxels[i][4] != "grip":
				pts.append(i)
	# (A torch burns at its head only: from the voxel row `coatFrom` up.)
	var from_y := int(d.get("coatFrom", -9999))
	if from_y > -9999:
		pts = pts.filter(func(i): return int(voxels[i][1]) >= from_y)
	return pts

## A coating's tint on a voxel's colour (_vcolor, and the shop's picture of a coated weapon).
static func coat_tinted(c: Color, coat: String) -> Color:
	return c.lerp(COAT_TINT[coat], 0.55 if coat == "fire" else 0.4) if COAT_TINT.has(coat) else c

## A coated weapon looks it: the edge tinted, and flames, drips of venom or a breath of frost
## along it as it moves (left behind in the air by a swing).
const COAT_TINT := {"venom": Color(0.42, 0.85, 0.22), "fire": Color(1.0, 0.32, 0.04), "frost": Color(0.62, 0.86, 1.0)}
const COAT_FX := {"venom": ["venom", 6], "fire": ["blade_fire", 28], "frost": ["frost", 8]}
func _coat() -> void:
	var c: String = design.get("imbue", "")
	if not COAT_TINT.has(c) or vox.is_empty():
		return
	var pts := coat_points(design, vox)
	if pts.is_empty():
		return
	for i in pts:
		_coat_pts[i] = true
		mm.set_instance_color(i, _vcolor(i))
	if Fx.current == null:
		return
	if c == "fire" and Fx.current.quality != "low":
		# The burning head lights what is round it.
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.55, 0.2)
		glow.light_energy = 1.2
		glow.omni_range = 1.6
		glow.shadow_enabled = false
		var mid: int = pts[pts.size() / 2]
		glow.position = Vector3(vox[mid][0], vox[mid][1], vox[mid][2]) * vs
		add_child(glow)
	var g := grip_main
	pts.sort_custom(func(a, b): return (Vector3(vox[a][0], vox[a][1], vox[a][2]) * vs).distance_squared_to(g) < (Vector3(vox[b][0], vox[b][1], vox[b][2]) * vs).distance_squared_to(g))
	for q in [0.3, 0.65, 1.0]:
		var i: int = pts[int(q * (pts.size() - 1))]
		var ps := Fx.current.emitter(COAT_FX[c][0], self, COAT_FX[c][1], vs * 2.0)
		if ps:
			ps.position = Vector3(vox[i][0], vox[i][1], vox[i][2]) * vs
		# Burning pitch smokes: a thin trail of it off the blade.
		if c == "fire" and q > 0.5:
			var sm := Fx.current.emitter("fire_smoke", self, 10, vs * 2.0)
			if sm:
				sm.position = Vector3(vox[i][0], vox[i][1], vox[i][2]) * vs

## A torch's flame (drawing only): a tapering stack of boxes of fire, lit from within, from deep
## orange at the head to white-hot at the tip, standing up out of what is left of the head, each
## growing and shrinking at its own pace and swaying a little more the higher it is, however the
## torch is swung. It shrinks as the head burns away (`flame_size`, 1 whole to a little).
var _flames: Array = []
var flame_size := 1.0
var _foot = null   # where the flame stands: the top of the head (local), null when it must be found again
const FLAME_BOX := [Vector3(0.085, 0.07, 0.085), Vector3(0.07, 0.08, 0.07), Vector3(0.052, 0.085, 0.052), Vector3(0.036, 0.085, 0.036), Vector3(0.022, 0.07, 0.022)]
const FLAME_COLOR := [Color(1.0, 0.36, 0.05), Color(1.0, 0.5, 0.08), Color(1.0, 0.68, 0.14), Color(1.0, 0.85, 0.34), Color(1.0, 0.96, 0.7)]
const FLAME_UP := [0.0, 0.058, 0.118, 0.182, 0.245]   # (m, over the head, at full size)
func _torch_flame() -> void:
	if not design.get("torch", false) or Fx.current == null or Fx.current.headless:
		return
	for i in FLAME_BOX.size():
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = (FLAME_BOX[i] as Vector3) * wscale
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = FLAME_COLOR[i]
		bm.material = mat
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed each frame, like `vis`
		add_child(mi)
		_flames.append(mi)

## The top of the head as it is now (local): the flame stands on it.
func _flame_foot() -> Vector3:
	if _foot == null:
		var from_y := int(design.get("headFrom", 0))
		var top := -INF
		for i in vox.size():
			if alive[i] and int(vox[i][1]) >= from_y:
				top = maxf(top, float(vox[i][1]))
		_foot = Vector3(0.0, ((top if top > -INF else float(from_y)) + 0.5) * vs, 0.0)
	return _foot

func _flicker_flames(xf: Transform3D) -> void:
	var foot: Vector3 = xf * _flame_foot()
	var t := Time.get_ticks_msec() * 0.001
	var k0 := float(get_instance_id() % 97)
	var shown: bool = vis != null and vis.is_visible_in_tree()
	for i in _flames.size():
		var mi: MeshInstance3D = _flames[i]
		if not is_instance_valid(mi):
			continue
		mi.visible = shown
		var k := k0 + 1.7 * i
		var sy := (1.0 + 0.24 * sin(t * (6.3 + 1.9 * i) + k) + 0.09 * sin(t * (15.0 + 3.0 * i) + 2.0 * k)) * flame_size
		var sxz := (1.0 + 0.12 * sin(t * (9.0 + 1.3 * i) + 0.6 * k)) * flame_size
		var sway := Vector3(sin(t * (2.6 + 0.7 * i) + k), 0.0, cos(t * (2.2 + 0.5 * i) + 1.3 * k)) * 0.007 * float(i) * wscale * flame_size
		var h: float = (mi.mesh as BoxMesh).size.y
		mi.global_transform = Transform3D(Basis.from_scale(Vector3(sxz, sy, sxz)), foot + sway + Vector3.UP * (float(FLAME_UP[i]) * wscale * flame_size + h * sy * 0.5))

## Where the other hand takes hold when both hands take it (local), or null when its grip is too
## short for two fists (ForgeLib.two_hand_points).
func two_hand_off() -> Variant:
	var g = ForgeLib.two_hand_points({"voxels": vox, "twoHanded": design.get("twoHanded", false), "grips": design.get("grips")})
	return (g.off as Vector3) * vs if g != null else null

func _grip_points() -> Array:
	# Where the builder put the hands (the forge's Hand tool), while there is grip there still.
	if design.get("grips") is Dictionary:
		var g = ForgeLib.grip_points({"voxels": vox, "twoHanded": design.get("twoHanded", false), "grips": design.grips})
		if g != null:
			if design.get("twoHanded", false):
				g = ForgeLib.spread_hands(vox, g)
			return [g.main, g.off]
	var grips := []
	for v in vox:
		if v[4] == "grip":
			grips.append(v)
	if grips.is_empty():
		var c := Vector3(0, 0, 0)
		return [c, c + Vector3(0, -2, 0)]
	grips.sort_custom(func(a, b): return a[1] < b[1])
	var avg := func(list: Array) -> Vector3:
		var p := Vector3.ZERO
		for g in list:
			p += Vector3(g[0], g[1], g[2])
		return p / float(maxi(1, list.size()))
	if not design.get("twoHanded", false) or grips.size() < 2:
		var mid: Vector3 = avg.call(grips)
		return [mid, mid + Vector3(0, -2, 0)]
	var top := grips.slice(int(grips.size() / 2))
	var bottom := grips.slice(0, maxi(1, int(grips.size() / 3)))
	var g2 := ForgeLib.spread_hands(vox, {"main": avg.call(top), "off": avg.call(bottom)})
	return [g2.main, g2.off]

# ---------- Boxes ----------

func _kind(i: int) -> String:
	return "%s|%s" % [vox[i][3], vox[i][4]]

func _build_boxes(indices: Array) -> Array:
	var at := {}
	for i in indices:
		at[Vector3i(vox[i][0], vox[i][1], vox[i][2])] = i
	var used := {}
	var out := []
	var list := indices.duplicate()
	list.sort_custom(func(a, b):
		var va: Array = vox[a]; var vb: Array = vox[b]
		if va[2] != vb[2]: return va[2] < vb[2]
		if va[1] != vb[1]: return va[1] < vb[1]
		return va[0] < vb[0])
	for i in list:
		if used.has(i):
			continue
		var k := _kind(i)
		var x0: int = vox[i][0]; var y0: int = vox[i][1]; var z0: int = vox[i][2]
		var ok := func(x: int, y: int, z: int) -> bool:
			var j = at.get(Vector3i(x, y, z), -1)
			return j >= 0 and not used.has(j) and _kind(j) == k
		var x1 := x0
		while ok.call(x1 + 1, y0, z0):
			x1 += 1
		var row := func(y: int, z: int) -> bool:
			for x in range(x0, x1 + 1):
				if not ok.call(x, y, z):
					return false
			return true
		var y1 := y0
		while row.call(y1 + 1, z0):
			y1 += 1
		var slab := func(z: int) -> bool:
			for y in range(y0, y1 + 1):
				if not row.call(y, z):
					return false
			return true
		var z1 := z0
		while slab.call(z1 + 1):
			z1 += 1
		var members := []
		for z in range(z0, z1 + 1):
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var j: int = at[Vector3i(x, y, z)]
					used[j] = true
					members.append(j)
		_next_box += 1
		out.append({"id": _next_box, "min": Vector3i(x0, y0, z0), "max": Vector3i(x1, y1, z1), "indices": members, "mat": vox[i][3], "type": vox[i][4], "shape": null})
	return out

func _add_box(b: Dictionary) -> void:
	_box_memo.clear()
	for i in b.indices:
		box_of[i] = b
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var mn: Vector3i = b.min; var mx: Vector3i = b.max
	shape.size = Vector3(mx.x - mn.x + 1, mx.y - mn.y + 1, mx.z - mn.z + 1) * vs
	cs.shape = shape
	cs.position = Vector3(mn.x + mx.x, mn.y + mx.y, mn.z + mx.z) * 0.5 * vs
	cs.set_meta("box", b)
	add_child(cs)
	b.shape = cs

func _drop_box(b: Dictionary) -> void:
	_box_memo.clear()
	if b.shape:
		b.shape.queue_free()
		remove_child(b.shape)
		b.shape = null

## The box a contact touched (from a shape index on this body). Kept by the shape's index while the weapon's shapes are the ones it was asked of (_add_box and
## _drop_box are all that change them): a blade in a melee is asked sixty times a step, four questions of the engine each.
var _box_memo := {}
func box_for_shape(shape_idx: int) -> Dictionary:
	var kept = _box_memo.get(shape_idx)
	if kept != null:
		return kept
	var owner_id := shape_find_owner(shape_idx)
	var node = shape_owner_get_owner(owner_id)
	if node and node.has_meta("box"):
		var b: Dictionary = node.get_meta("box")
		_box_memo[shape_idx] = b
		return b
	return {}

## The voxel of a box nearest a world point (which one a blow chipped).
func voxel_near(b: Dictionary, p: Vector3) -> int:
	var lp := global_transform.affine_inverse() * p / vs
	var best := -1
	var bd := INF
	for i in b.get("indices", []):
		if alive[i] == 0:
			continue
		var v: Array = vox[i]
		var d := Vector3(v[0], v[1], v[2]).distance_squared_to(lp)
		if d < bd:
			bd = d
			best = i
	return best

var _sound_class := ""
## What this weapon is as a sound (ClashSound.weapon_class), worked out once.
func sound_class() -> String:
	if _sound_class == "":
		var wood := 0
		for v in vox:
			if v[3] == "wood":
				wood += 1
		_sound_class = ClashSound.weapon_class("shield" if is_shield else "weapon", stats, float(wood) / maxf(1.0, float(vox.size())), design.get("chain") != null)
	return _sound_class

## How far along its length a touch of the box `b` near the world point `p` was: 0 at the hilt's end, 1 at the far one (ClashSound.HILT and TIP).
func contact_zone(b: Dictionary, p: Vector3) -> float:
	var i := voxel_near(b, p)
	var bx := local_box()
	if i < 0 or bx.size.y < 0.001:
		return 0.5
	return clampf((float(vox[i][1]) * vs - bx.position.y) / bx.size.y, 0.0, 1.0)

## The blade a cut was made with, measured where it touched (its voxel `index`, at the world point
## `p`): x, how thick it is there across its flat (the voxels through it, side to side); y and z,
## how far its keen run reaches along the weapon from `p`, towards its low end and towards its high
## end (the rows that carry an edge or a point, unbroken from that voxel's row). In metres; zero for
## a voxel that is gone. (A cut is the size of the blade that made it: Fighter.apply_hit "blade".)
func blade_at(index: int, p: Vector3) -> Vector3:
	if index < 0 or index >= vox.size() or alive[index] == 0:
		return Vector3.ZERO
	var v0: Array = vox[index]
	var through := {}
	var keen := {}
	for i in vox.size():
		if alive[i] == 0:
			continue
		var v: Array = vox[i]
		if int(v[0]) == int(v0[0]) and int(v[1]) == int(v0[1]):
			through[int(v[2])] = true
		if v[4] == "edge" or v[4] == "point":
			keen[int(v[1])] = true
	var thick := 1
	var z := int(v0[2]) + 1
	while through.has(z):
		thick += 1
		z += 1
	z = int(v0[2]) - 1
	while through.has(z):
		thick += 1
		z -= 1
	var y0 := int(v0[1])
	var y1 := y0
	while keen.has(y0 - 1):
		y0 -= 1
	while keen.has(y1 + 1):
		y1 += 1
	var at := clampf((global_transform.affine_inverse() * p).y / vs, y0 - 0.5, y1 + 0.5)
	return Vector3(thick, at - (y0 - 0.5), (y1 + 0.5) - at) * vs

# ---------- Drawing ----------

static func voxel_color(mat: String, type: String) -> Color:
	var c := Color.hex(int(Data.material(mat).get("color", 0xffffff)) << 8 | 0xff)
	if type == "edge":
		c = c.lightened(0.12)
	elif type == "point":
		c = c.lightened(0.18)
	return c

## The drawing of a weapon's voxels as it is made: a cube a voxel at `vs_`, each in its colour, its edges and points shaped (the tapers) and each of the stuff it is made of, in the
## body's material. [the MultiMesh, the tapers]. One for the weapon in a hand (_build_mesh) and for the smith's pictures and anvil (drawing_of): what is shown for sale is the weapon sold.
static func mesh_of(voxels: Array, vs_: float) -> Array:
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * vs_ * 0.98
	bm.material = VoxelPart.body_material()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = bm
	m.instance_count = voxels.size()
	for i in voxels.size():
		var v: Array = voxels[i]
		m.set_instance_transform(i, Transform3D(Basis(), Vector3(v[0], v[1], v[2]) * vs_))
		m.set_instance_color(i, voxel_color(v[3], v[4]))
	var tp := taper_of(voxels)
	for i in voxels.size():
		m.set_instance_custom_data(i, custom_of(str(voxels[i][3]), tp[i]))
	return [m, tp]

## The box of a weapon's voxels in its own space, a voxel and a half wider all round: chipped voxels are scaled to nothing, which would shrink the auto box (see VoxelPart).
static func mesh_box(voxels: Array, vs_: float) -> AABB:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for v in voxels:
		var q := Vector3(v[0], v[1], v[2]) * vs_
		lo = lo.min(q); hi = hi.max(q)
	return AABB(lo - Vector3.ONE * vs_, hi - lo + Vector3.ONE * vs_ * 2.0) if not voxels.is_empty() else AABB()

## A design's voxels drawn as the weapon made of them is drawn in a hand, with no body to it (the smith's pictures, his anvil, the weapon turned round to look at): the same cubes, colours,
## shaped edges and points, the same material and stitched grip, a coating's tint on its edge. The user: "the pictures in the smith's shop are not the weapon one gets" (they were plain
## cubes in a paler paint of their own: no points, no edges, light wood for dark, grey iron for black). `voxels`: the design's own, or those with a chain's links and head hung on (Thumbs.model).
static func drawing_of(d: Dictionary, voxels: Array = []) -> MultiMeshInstance3D:
	var all: Array = voxels if not voxels.is_empty() else (d.get("voxels", []) as Array)
	var vs_: float = Data.weapon_voxel
	var made := mesh_of(all, vs_)
	var m: MultiMesh = made[0]
	var coat := String(d.get("imbue", ""))
	if COAT_TINT.has(coat):
		for i in coat_points(d, all):
			m.set_instance_color(i, coat_tinted(voxel_color(all[i][3], all[i][4]), coat))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = m
	mmi.set_instance_shader_parameter("held_item", 1.0)
	if not all.is_empty():
		mmi.custom_aabb = mesh_box(all, vs_)
		m.custom_aabb = mmi.custom_aabb
	return mmi

func _build_mesh() -> void:
	var made := mesh_of(vox, vs)
	mm = made[0]
	taper = made[1]
	for i in vox.size():
		mm.set_instance_custom_data(i, _custom(i))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # see VoxelPart
	mmi.top_level = true   # placed each frame where the physics' interpolation has the weapon
	vis = mmi
	mmi.set_instance_shader_parameter("held_item", 1.0)
	# Fixed box: chipped voxels are scaled to nothing, which would shrink the auto box (see VoxelPart).
	if not vox.is_empty():
		mmi.custom_aabb = mesh_box(vox, vs)
		mm.custom_aabb = mmi.custom_aabb
	add_child(mmi)
	# A fast swing leaves a faint sweep in the air behind what cuts (swing_trail.gd; drawing only).
	if Fx.current != null and not Fx.current.headless and Fx.current.quality != "low" and get_node_or_null("SwingTrail") == null:
		add_child(load("res://scripts/fighter/swing_trail.gd").new(self))

## The sharp voxels' taper (VoxelPart.taper_code), from the weapon as it was made: when sharp
## voxels break off, the ones left behind them are not sharpened (the edge is broken, not new).
var taper := PackedInt32Array()
static func taper_of(voxels: Array) -> PackedInt32Array:
	var cells := {}
	var faces := {}
	for v in voxels:
		var k := Vector3i(roundi(float(v[0])), roundi(float(v[1])), roundi(float(v[2])))
		cells[k] = str(v[4])
		# (A sixth entry: the way the smith set the edge or point to face, ForgeLib.face_of.)
		var f := ForgeLib.face_of(v)
		if f >= 0:
			faces[k] = f
	var out := PackedInt32Array()
	out.resize(voxels.size())
	var memo := {}
	for i in voxels.size():
		var k := Vector3i(roundi(float(voxels[i][0])), roundi(float(voxels[i][1])), roundi(float(voxels[i][2])))
		out[i] = VoxelPart.taper_code(cells, k, int(faces.get(k, -1)), faces, memo)
	return out

## A voxel's custom data as the weapon is made: its kind and its taper (_custom adds what has come to it since: fire, acid, blood).
static func custom_of(mat: String, taper_: int) -> Color:
	return VoxelPart.kind_data(VoxelPart.kind_of_material(mat), 0, taper_)

## A voxel's custom data for the shader: its kind and taper, and while it lies in fire or acid
## (set_burn) how hot it glows and how poisoned.
func _custom(i: int) -> Color:
	var k := VoxelPart.kind_of_material(str(vox[i][3]))
	var c := VoxelPart.kind_data(k, 0, taper[i] if i < taper.size() else 0)
	if _burn.x:
		match BurnFx.surface_of_kind(k):
			"wood", "cloth": c.g = 0.9
			"metal": c.g = 0.35
			_: c.g = 0.2
	c.b = 0.7 if _burn.y else 0.0
	# Wet blood on it (bloody): the shader reads green below nought as how wet, a gloss.
	if not _burn.x and _blood_on(i) > 0.5:
		var b: Array = bloodied[i]
		var wet := (1.0 - clampf(float(b[1]) / BLOOD_DRY_T, 0.0, 1.0))
		if wet > 0.02:
			c.g = -wet
	return c

## The voxels a coating tints (_coat), and the blood on it (bloody): voxel -> [how much 0..1,
## how long it has been drying, seconds]. Drawing only.
var _coat_pts := {}
var bloodied := {}
const BLOOD_WET := Color(0.46, 0.02, 0.03)
const BLOOD_DRY := Color(0.22, 0.07, 0.05)
const BLOOD_DRY_T := 90.0
const RUST := Color(0.42, 0.3, 0.22)
var _blood_t := 0.0

## How much of voxel i the blood covers: blood lies in a patch round where it went in, with a
## ragged edge and a few drops beyond it, each voxel wholly covered or not (a thin wash of red
## over bright steel reads pink); the rest keep a faint film. 0 none, else 0.1..1.
func _blood_on(i: int) -> float:
	if not bloodied.has(i):
		return 0.0
	var much := float(bloodied[i][0])
	var v: Array = vox[i]
	var h := fposmod(sin(float(v[0]) * 12.9898 + float(v[1]) * 78.233 + float(v[2]) * 37.719) * 43758.5453, 1.0)
	return 0.85 + 0.15 * much if much + 0.3 * (h - 0.5) > 0.42 else 0.12 * much

## A voxel's colour as it is now: its stuff, a coating's tint along what cuts, the edge going to
## rust as it dulls (wear_edge), and the blood on it, wet red drying to the brown of old blood.
func _vcolor(i: int) -> Color:
	var c := voxel_color(vox[i][3], vox[i][4])
	var coat: String = design.get("imbue", "")
	if _coat_pts.has(i) and COAT_TINT.has(coat):
		c = coat_tinted(c, coat)
	if dull > 0.0 and (vox[i][4] == "edge" or vox[i][4] == "point"):
		c = c.lerp(RUST, dull * 0.75)
	if bloodied.has(i):
		var b: Array = bloodied[i]
		c = c.lerp(BLOOD_WET.lerp(BLOOD_DRY, clampf(float(b[1]) / BLOOD_DRY_T, 0.0, 1.0)), _blood_on(i))
	return c

## Blood on it where it struck into flesh (drawing only): the voxels round world point `at`, the
## nearer the more, wet and red; it dries to brown over a minute and a half (_process). Every
## blow that draws blood adds to it and wets it again.
func bloody(at: Vector3, amount: float, later = null) -> void:
	if mm == null or amount <= 0.0 or vox.is_empty():
		return
	var q := to_local(at) / vs
	var r := 2.6
	var touched := []
	var places := voxel_places()
	# (The voxels round it found by the C++ core where there is one: every voxel of a shield was
	# gone over here for each of the eight spots a blow's blood throws on it.)
	var nc = Greedy.core()
	var near: PackedInt32Array = nc.points_near(places, alive, _vgrip, q, r) if nc != null and nc.has_method("points_near") else PackedInt32Array(range(vox.size()))
	for i in near:
		if alive[i] == 0 or _vgrip[i] == 1:
			continue
		var d := places[i].distance_to(q)
		if d > r:
			continue
		var b: Array = bloodied.get(i, [0.0, 0.0])
		b[0] = minf(0.85, float(b[0]) + amount * (1.0 - d / (r + 0.6)))
		b[1] = 0.0
		bloodied[i] = b
		touched.append(i)
	# (`later`, a dictionary: the voxels are drawn once for all the spots a blow throws on it,
	# draw_blood, not again for each.)
	if later is Dictionary:
		for i in touched:
			later[i] = true
		return
	draw_blood(touched)

## The voxels `list` drawn as the blood on them has them now (bloody).
func draw_blood(list: Array) -> void:
	if mm == null:
		return
	for i in list:
		mm.set_instance_color(i, _vcolor(i))
		mm.set_instance_custom_data(i, _custom(i))

## Where its voxels are (in voxels, as `vox` has them), and which are its grip (_vgrip): worked
## out once, for the searches over them (bloody, Match._spray_on).
var _vplaces := PackedVector3Array()
var _vgrip := PackedByteArray()
func voxel_places() -> PackedVector3Array:
	if _vplaces.size() != vox.size():
		var pl := PackedVector3Array()
		var gr := PackedByteArray()
		pl.resize(vox.size())
		gr.resize(vox.size())
		for i in vox.size():
			pl[i] = Vector3(vox[i][0], vox[i][1], vox[i][2])
			gr[i] = 1 if vox[i][4] == "grip" else 0
		_vplaces = pl
		_vgrip = gr
	return _vplaces

## (One weapon's blood is drawn drier in a frame; the next one due waits for the next frame, and
## dries by as much the longer when its turn comes. The weapons one blow's blood wetted came due
## together, every second: six of them were 5 ms of that frame, user: the frame rate drops.)
static var _dry_frame := -1
static var _dry_who := 0
func _dry_blood(dt: float) -> void:
	_blood_t += dt
	if _blood_t < 1.0 or mm == null:
		return
	var frame := Engine.get_process_frames()
	if _dry_frame == frame and _dry_who != get_instance_id():
		return
	_dry_frame = frame
	_dry_who = get_instance_id()
	var step := _blood_t
	_blood_t = 0.0
	for i in bloodied:
		var b: Array = bloodied[i]
		if float(b[1]) >= BLOOD_DRY_T:
			continue
		b[1] = float(b[1]) + step
		if i < vox.size() and alive[i]:
			mm.set_instance_color(i, _vcolor(i))
			mm.set_instance_custom_data(i, _custom(i))

## The box the voxels still on it fill, in its own frame (a shield's cover, see Fighter).
## The gems set in it that are still there: {"ruby": n, ...} (Match._gems).
const GEMS := ["ruby", "sapphire", "emerald"]
func gem_counts() -> Dictionary:
	var out := {}
	for i in vox.size():
		if alive[i] and GEMS.has(vox[i][3]):
			out[vox[i][3]] = int(out.get(vox[i][3], 0)) + 1
	return out

## The voxels of `mat` still on it within `r` voxels of world point `p` (Match._materials).
func voxels_near(p: Vector3, r: float, mat: String) -> Array:
	var q := to_local(p) / vs
	var out := []
	for i in vox.size():
		if alive[i] and vox[i][3] == mat and Vector3(vox[i][0], vox[i][1], vox[i][2]).distance_to(q) <= r:
			out.append(i)
	return out

func refresh_gem(i: int) -> void:
	_mat_n.clear()
	if is_instance_valid(mm) and i<mm.instance_count and i<alive.size() and alive[i]:
		mm.set_instance_color(i,_vcolor(i))
		mm.set_instance_custom_data(i,_custom(i))


func material_count(mats: Array) -> int:
	var got = _mat_n.get(mats)
	if got != null:
		return got
	var n := 0
	for i in vox.size():
		if alive[i] and mats.has(vox[i][3]):
			n += 1
	_mat_n[mats.duplicate()] = n
	return n
var _mat_n := {}   # material_count() by what was asked, until voxels come off (remove_voxels, setup): the magnets' look over every weapon asks it ten times a second

## Where the voxels of `mat` are, in the world (the middle of them).
func material_centre(mat: String) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for i in vox.size():
		if alive[i] and vox[i][3] == mat:
			sum += Vector3(vox[i][0], vox[i][1], vox[i][2])
			n += 1
	return global_transform * (sum / maxf(1.0, n) * vs)

var _box_cache = null   # local_box() until voxels come off (remove_voxels, setup)
func local_box() -> AABB:
	if _box_cache != null:
		return _box_cache
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in vox.size():
		if alive[i] == 0:
			continue
		var q := Vector3(vox[i][0], vox[i][1], vox[i][2]) * vs
		lo = lo.min(q)
		hi = hi.max(q)
	_box_cache = AABB() if lo == Vector3.INF else AABB(lo, hi - lo)
	return _box_cache

# ---------- Burning and poisoned (only the look) ----------

var _burn := Vector2i.ZERO          # what is shown now: x fire, y poison
var _burn_fx: GPUParticles3D = null
var _poison_fx: GPUParticles3D = null

## Shows the weapon burning (lying in fire) and/or poisoned (in acid): its voxels glow as their
## stuff burns (wood and leather well, metal a dull red-hot), flames, embers or fumes of the kind
## its main material gives off. Nothing about the weapon itself changes.
func set_burn(fire: bool, poison: bool) -> void:
	var want := Vector2i(1 if fire else 0, 1 if poison else 0)
	if mm == null or not mm.use_custom_data:
		return
	# (Its flames may wait a step for their turn to be made, BurnFx.may_make: asked again then.)
	var lacking := (fire and _burn_fx == null) or (poison and _poison_fx == null)
	if want == _burn and not (lacking and BurnFx.room() and BurnFx.may_make()):
		return
	if want != _burn:
		_burn = want
		for i in vox.size():
			mm.set_instance_custom_data(i, _custom(i))
	if lacking:
		var surface := _main_surface()
		var size := clampf(reach * 1.6, 0.6, 3.0)
		if fire and _burn_fx == null:
			_burn_fx = BurnFx.make(self, surface, true, size)
		if poison and _poison_fx == null:
			_poison_fx = BurnFx.make(self, surface, false, size)
	BurnFx.set_on(_burn_fx, fire)
	BurnFx.set_on(_poison_fx, poison)

## What most of the weapon's living voxels are made of, as a BurnFx surface.
func _main_surface() -> String:
	var count := {}
	for i in vox.size():
		if alive[i]:
			var s := BurnFx.surface_of_material(str(vox[i][3]))
			count[s] = int(count.get(s, 0)) + 1
	var best := "metal"
	for s in count:
		if count[s] > int(count.get(best, 0)):
			best = s
	return best

## Hides (or shows again) the leather string voxels, while a crossbow's string is drawn by
## cords instead (being cocked). Only the picture: the voxels are still there.
var _string_hidden := false
func set_string_hidden(on: bool) -> void:
	if on == _string_hidden or mm == null:
		return
	_string_hidden = on
	for i in vox.size():
		if vox[i][3] == "leather" and alive[i]:
			var v: Array = vox[i]
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO) if on else Basis(), Vector3(v[0], v[1], v[2]) * vs))

# ---------- Wear ----------

func remove_voxels(indices: Array) -> Array:
	var out := []
	var touched := {}
	var hidden := []   # buffer slots to zero (see VoxelPart.set_shown: single-instance writes hid the mesh)
	for i in indices:
		if i < 0 or i >= vox.size() or alive[i] == 0:
			continue
		alive[i] = 0
		_box_cache = null
		_mat_n.clear()
		_foot = null
		var v: Array = vox[i]
		out.append({"p": global_transform * (Vector3(v[0], v[1], v[2]) * vs), "color": voxel_color(v[3], v[4]), "kind": VoxelPart.kind_of_material(str(v[3])), "kg": _kg[i]})
		var b: int = i * 16
		var buf_i := [b, b + 1, b + 2, b + 3, b + 4, b + 5, b + 6, b + 7, b + 8, b + 9, b + 10, b + 11]
		hidden.append_array(buf_i)
		if box_of[i]:
			touched[box_of[i].id] = box_of[i]
	if not hidden.is_empty():
		# Per instance (a whole-buffer write did not reach the screen with physics interpolation
		# on; the fixed custom_aabb keeps single writes from culling the weapon).
		for k in range(0, hidden.size(), 12):
			mm.set_instance_transform(int(hidden[k] / 16), Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	for b in touched.values():
		_drop_box(b)
		var left := []
		for i in b.indices:
			if box_of[i] != null and box_of[i].id == b.id:
				box_of[i] = null
			if alive[i]:
				left.append(i)
		for nb in _build_boxes(left):
			_add_box(nb)
	if not out.is_empty():
		vox_ver += 1
		reweigh()
	return out

## What is left of it weighs what its voxels weigh (user: does a weapon's mass follow the voxels left on it once it breaks? It did not: its mass, its centre and its inertia were
## those it was made with, and a sword snapped off at the hilt fell, turned, burdened its man and asked as much of his arm as the whole sword; only its reach followed, and the
## piece that fell off was weighed anew, so a broken sword and its piece weighed more together than the sword had). So when voxels come off it (a chip, a break, a torch burning
## down, powder spent, the wear it comes to a fight with), its mass, centre and inertia are those of the voxels still on it, as `setup` has them of them all, and the inertia the
## arm feels (its stats': about the hand) is what it was in the measure of what is left. Every point of it keeps the velocity it had: the centre moves within a body that may be turning.
var _kg := PackedFloat64Array()   # what each voxel weighs (with the weapon's scale and its massScale)
var _swing0 := 0.0                # its stats' inertia as made, and the voxels' own sum about the hand then
var _swing_all := 0.0
func reweigh() -> void:
	var m := 0.0
	var com := Vector3.ZERO
	for i in vox.size():
		if alive[i]:
			var v: Array = vox[i]
			m += _kg[i]
			com += Vector3(v[0], v[1], v[2]) * vs * _kg[i]
	m = maxf(0.05, m)
	com /= m
	var ix := 0.0; var iy := 0.0; var iz := 0.0
	var swing := 0.0
	for i in vox.size():
		if alive[i]:
			var v: Array = vox[i]
			var q := Vector3(v[0], v[1], v[2]) * vs
			var r := q - com
			ix += _kg[i] * (r.y * r.y + r.z * r.z + vs * vs / 6.0)
			iy += _kg[i] * (r.x * r.x + r.z * r.z + vs * vs / 6.0)
			iz += _kg[i] * (r.x * r.x + r.y * r.y + vs * vs / 6.0)
			swing += _kg[i] * (q - grip_main).length_squared()
	if not freeze and is_inside_tree():
		linear_velocity += angular_velocity.cross(global_transform.basis * (com - center_of_mass))
	mass = m
	center_of_mass = com
	inertia = Vector3(maxf(ix, 1e-4), maxf(iy, 1e-4), maxf(iz, 1e-4))
	stats["mass"] = m
	# (A flail's is its head on its chain, a weapon of its own: the haft's chips do not make it lighter to swing.)
	if _swing_all > 0.0 and not (design.get("chain") is Dictionary):
		stats["inertia"] = _swing0 * clampf(swing / _swing_all, 0.0, 1.0)

## The inertia of the voxels on it about the main hand's place (the plain sum: against what it was as made it says how much of the stats' own is left; `reweigh` sums the same).
func _swing_sum() -> float:
	var sum := 0.0
	for i in vox.size():
		if alive[i]:
			var v: Array = vox[i]
			sum += _kg[i] * (Vector3(v[0], v[1], v[2]) * vs - grip_main).length_squared()
	return sum

func alive_count() -> int:
	var n := 0
	for a in alive:
		n += a
	return n

## Wear over a fight: every knock tires the metal around where it landed (`fatigue`), so the
## spot that takes the most blows is the one that chips and, in the end, breaks; an edge loses
## its keenness with every cut and every clang (`dull`, shown as a rusty dulling of the edge).
var fatigue := PackedFloat32Array()
var dull := 0.0
var _dull_shown := 0.0
const DULL_MAX := 0.65

## A crushing weapon (a mace, a hammer, a club): its head is blunt metal or wood all but a few
## studs or flanges, and those crush with the rest rather than stab (user: a mace breaks bone,
## it does not cut). A blade, an axe, a spear or a spiked star are not.
var _crusher = null
func crusher() -> bool:
	if _crusher == null:
		var blunt := 0
		var keen := 0
		for v in vox:
			if v[4] == "blunt":
				blunt += 1
			elif v[4] == "edge" or v[4] == "point":
				keen += 1
		_crusher = blunt > 0 and keen <= blunt * 0.08
	return _crusher

## How keen the edge still is, as a share of the smith's: 1 fresh from the forge.
func keenness() -> float:
	return 1.0 - dull

func wear_edge(amount: float) -> void:
	if amount <= 0.0 or float(design.get("sharpness", 0.0)) <= 0.0:
		return
	dull = minf(DULL_MAX, dull + amount)
	if dull - _dull_shown >= 0.04 and mm:
		_dull_shown = dull
		for i in vox.size():
			if alive[i] and (vox[i][4] == "edge" or vox[i][4] == "point"):
				mm.set_instance_color(i, _vcolor(i))

## A knock of `score` on voxel `index`: tires the metal round it, chips what gives way (the
## web game's sparing chip: a sound weapon keeps in one piece) and, once it is battered, breaks
## it where it is weakest, the piece away from the hand falling off. Returns the removed
## indices and their voxels ({} if nothing came off).
func knock(index: int, score: float) -> Dictionary:
	if index < 0 or index >= vox.size() or alive[index] == 0:
		return {}
	score /= durability()
	if fatigue.size() != vox.size():
		fatigue.resize(vox.size())
	var v0 := Vector3(vox[index][0], vox[index][1], vox[index][2])
	# (The worn spot counts for three quarters: counted whole, a few blows into flesh chipped a blade.)
	var eff := score + 0.75 * fatigue[index]
	var worn := []
	for i in vox.size():
		if alive[i]:
			var d := Vector3(vox[i][0], vox[i][1], vox[i][2]).distance_to(v0)
			if d <= 1.5:
				fatigue[i] += score * (FATIGUE_SPOT if d < 0.5 else FATIGUE_NEAR)
				if fatigue[i] >= wear_limit(i):
					worn.append(i)
	var idx := chip_indices(index, eff)
	# Worn out by use: the voxels round the place it is always struck with crumble away one by
	# one, even under blows too light to chip it (soft stuff sooner than steel).
	for i in worn:
		if not idx.has(i):
			idx.append(i)
	if shatter_of(str(vox[index][3])) <= 0.0:
		idx = sparing(idx)   # (what shatters is not spared: it breaks where it is struck, into as many pieces as it will)
	if idx.is_empty():
		return {}
	var voxels := remove_voxels(idx)
	Chunk.spawn(self, voxels.duplicate(), Vector3.UP)   # the chips fly off
	var pieces := split_plan()
	var fell := []
	var whole := []
	for pc in pieces:
		var keep := _piece_weapon(pc)
		var pv := remove_voxels(pc)
		idx.append_array(pc)
		voxels.append_array(pv)
		if keep.is_empty():
			fell.append(pv)
		else:
			whole.append(keep)
	for pv in fell:
		Chunk.spawn(self, pv, Vector3.DOWN)
	for d in whole:
		_drop_piece(d)
	if not pieces.is_empty():
		refit_reach()
	return {"indices": idx, "voxels": voxels, "broke": not pieces.is_empty()}

## How far what is left of it reaches out past the hand, the way its business end lay as made
## (_tip_dir): a hammer snapped above the grip keeps its haft below the hand, which strikes nothing
## (measured every way from the hand, the long haft still counted for half the hammer's reach).
var _tip_dir := Vector3.UP
func _far_from_grip() -> float:
	var far := 0.0
	for i in vox.size():
		if alive[i]:
			far = maxf(far, (Vector3(vox[i][0], vox[i][1], vox[i][2]) * vs - grip_main).dot(_tip_dir))
	return far

## The way from the hand to the farthest voxel of it as made.
func _business_dir() -> Vector3:
	var best := Vector3.UP
	var bd := -1.0
	for i in vox.size():
		var d: Vector3 = Vector3(vox[i][0], vox[i][1], vox[i][2]) * vs - grip_main
		if d.length() > bd:
			bd = d.length()
			best = d
	return best.normalized() if best.length() > 1e-4 else Vector3.UP

## Broken, it reaches only as far as what is left of it (it kept the reach it was made with: a
## giant whose hammer broke off at the haft stood off as if it were whole and swung the stump at
## the air, user).
func refit_reach() -> void:
	if _far0 <= 0.0:
		return
	reach = reach_full * clampf(_far_from_grip() / _far0, 0.0, 1.0)

## Broken down to a stump: not worth fighting with.
func is_stub() -> bool:
	return not is_shield and reach < reach_full * 0.4

## Voxels `idx` are spent (explosive powder gone off): they are gone, and what they held up falls
## off as its own piece. Returns every index removed.
func spend(idx: Array) -> Array:
	var voxels := remove_voxels(idx)
	Chunk.spawn(self, voxels, Vector3.UP)
	var out := idx.duplicate()
	for pc in split_plan():
		out.append_array(pc)
		var keep := _piece_weapon(pc)
		var pv := remove_voxels(pc)
		if keep.is_empty():
			Chunk.spawn(self, pv, Vector3.DOWN)
		else:
			_drop_piece(keep)
	refit_reach()
	return out

## A piece broken off big enough to fight with (half a blade snapped off its hilt, a hammer's
## head with the end of its haft): not debris but a weapon of its own, falling where it broke
## off and lying on the sand to be picked up and swung. It is held at its voxel nearest the
## hand it was broken from (its broken end, where a man would grab it), in one hand.
const PIECE_MIN := 8        # voxels, at the least
const PIECE_LONG := 4.0     # and at least this long (voxels), end to end
func _piece_weapon(pc: Array) -> Dictionary:
	# (A torch broken is ash and splinters: no "Broken Torch" lies on the sand to be picked up.)
	if pc.size() < PIECE_MIN or design.get("chain") != null or design.get("torch", false) or is_shield or not is_inside_tree():
		return {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var gl := grip_main / vs
	var near := Vector3.ZERO
	var best := INF
	var vs_out := []
	for i in pc:
		var v: Array = vox[i]
		var q := Vector3(v[0], v[1], v[2])
		lo = lo.min(q)
		hi = hi.max(q)
		if q.distance_to(gl) < best:
			best = q.distance_to(gl)
			near = q
		vs_out.append(v.duplicate())
	if (hi - lo).length() < PIECE_LONG:
		return {}
	var d := {}
	for k in ["kind", "gem", "sharpness", "serrated", "massScale"]:
		if design.has(k):
			d[k] = design[k]
	# ("Broken %s" in the player's language, never twice over when a broken piece breaks again.)
	var fmt := Loc.t("Broken %s")
	var at := fmt.find("%s")
	var pre := fmt.substr(0, at)
	var post := fmt.substr(at + 2)
	var base := str(design.get("name", "weapon"))
	if pre != "" and base.begins_with(pre):
		base = base.substr(pre.length())
	if post != "" and base.ends_with(post):
		base = base.substr(0, base.length() - post.length())
	d["name"] = fmt % base
	d["voxels"] = vs_out
	d["grips"] = {"main": [int(near.x), int(near.y), int(near.z)], "off": [int(near.x), int(near.y) - 2, int(near.z)]}
	d["broken"] = true
	var c := (lo + hi) * 0.5 * vs
	return {"design": d, "xf": global_transform, "vel": velocity_at(global_transform * c), "spin": angular_velocity}

func _drop_piece(info: Dictionary) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var w := Weapon.new()
	w.setup(info.design, wscale)
	parent.add_child(w)
	w.global_transform = info.xf
	w.linear_velocity = info.vel
	w.angular_velocity = info.spin
	w.snap_drawing()
	if Combat.current and not Combat.current.loose_weapons.has(w):
		Combat.current.loose_weapons.append(w)

## The 6-connected pieces of what is left.
func components() -> Array:
	var at := {}
	for i in vox.size():
		if alive[i]:
			at[Vector3i(vox[i][0], vox[i][1], vox[i][2])] = i
	var seen := {}
	var out := []
	for k in at:
		if seen.has(k):
			continue
		var comp := []
		var stack := [k]
		seen[k] = true
		while not stack.is_empty():
			var c: Vector3i = stack.pop_back()
			comp.append(at[c])
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var n: Vector3i = c + d
				if at.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(comp)
	return out

## How much better than its stuff alone a weapon stands its blows (a design's own "durability",
## else its preset's): the warhammer's stone head on its haft wore away in a few blows (user).
const DURABILITY := {"warhammer": 1.7}
var _durability := -1.0
func durability() -> float:
	if _durability < 0.0:
		_durability = maxf(0.2, float(design.get("durability", DURABILITY.get(Combat._preset_key(design), 1.0))))
	return _durability

## durability.js sparingChip: while it has lost less than a quarter of itself, only the voxels
## whose loss leaves it in one piece come off, unless the metal there is worn out (knocked in
## that one place over and over): there it gives way, and the blade breaks at its worst spot.
const FATIGUE_BREAK := 60.0
const FATIGUE_SPOT := 0.5        # of a knock's score, into the voxel struck
const FATIGUE_NEAR := 0.2        # and into those round it
const WEAR_LIMIT := 14.0         # the fatigue a steel voxel takes before it crumbles (at 7, two or
                                 # three good cuts into a man wore the edge off: user)

## How much use voxel `i` stands before it wears off: the harder the stuff the longer; a grip,
## wrapped and held, twice as long; a shield, made to take blows, half as long again.
func wear_limit(i: int) -> float:
	var h := float(Data.material(String(vox[i][3])).get("hardness", 0.5))
	if has_meta(&"ord_fool_edge"):
		var gilding: Dictionary = get_meta(&"ord_fool_edge")
		if is_instance_valid(holder) and is_instance_valid(gilding.f) and gilding.f==holder and gilding.f.alive and alive[gilding.i] and gilding.cells.has(i):
			h = float(Data.material("pyrite").hardness)
	return WEAR_LIMIT * (0.5 + h) / 1.5 * (2.0 if vox[i][4] == "grip" else 1.0) * (1.5 if design.get("kind", "") == "shield" else 1.0)
func sparing(idx: Array) -> Array:
	if idx.is_empty() or vox.size() - alive_count() >= vox.size() * 0.25:
		return idx
	var before := components().size()
	var ok := []
	for i in idx:
		if alive[i] == 0:
			continue
		alive[i] = 0
		if components().size() <= before or (fatigue.size() > i and fatigue[i] >= FATIGUE_BREAK):
			ok.append(i)
		else:
			alive[i] = 1
	for i in ok:
		alive[i] = 1
	return ok

## durability.js splitPlan: the piece with the grip (nearest the hand) stays, the rest fall off.
func split_plan() -> Array:
	var comps := components()
	if comps.size() <= 1:
		return []
	var gl := grip_main / vs
	var score := func(c: Array) -> float:
		var has_grip := c.any(func(i): return vox[i][4] == "grip")
		var near := INF
		for i in c:
			near = minf(near, Vector3(vox[i][0], vox[i][1], vox[i][2]).distance_to(gl))
		return (0.0 if has_grip else 1000.0) + near - c.size() * 0.001
	comps.sort_custom(func(a, b): return score.call(a) < score.call(b))
	return comps.slice(1)

## Voxels a knock of `score` takes off around voxel `index` (grip voxels are tougher).
func chip_indices(index: int, score: float) -> Array:
	if index < 0 or alive[index] == 0:
		return []
	var v: Array = vox[index]
	if v[4] == "grip":
		score *= 0.5
	if score < CHIP_THRESHOLDS[0]:
		return []
	var r := 1.5 if score >= CHIP_THRESHOLDS[2] else (1.0 if score >= CHIP_THRESHOLDS[1] else 0.0)
	# What shatters (baked clay, marble: `shatter` in data/materials.json, the loose things of the arenas, MapProps) goes in a burst about the blow, the wider the harder it was: an
	# amphora is gone in a blow or two, a marble bust in a few. Steel, wood and the rest chip as they did.
	var sh := shatter_of(str(v[3]))
	if sh > 0.0:
		r = maxf(r, minf(SHATTER_MAX, sqrt(score) * sh))
	var out := []
	for i in vox.size():
		if alive[i] and Vector3(vox[i][0], vox[i][1], vox[i][2]).distance_to(Vector3(v[0], v[1], v[2])) <= r:
			out.append(i)
	return out

## How readily a material bursts under a blow (0: it only chips).
const SHATTER_MAX := 9.0   # voxels: the most of it one blow takes, about the place it landed
static func shatter_of(mat: String) -> float:
	return float(Data.material(mat).get("shatter", 0.0))

static func chip_score(j: float, own_hardness: float, other_hardness: float) -> float:
	return (j * (0.4 + other_hardness)) / (own_hardness + 0.15)

## In a hand with the blade under the sand (put into a hanging arm, pressed down by its weight):
## it passes through the floor until the arm has it out, then meets the floor again, rather
## than jammed there with the hand stuck to it.
var _through_floor := false
## How low the lowest of a box's eight corners lies, the box placed by `xf`: the corner that takes, along each of the box's own axes, the end that lies lower.
## To the bit the least of the eight worked out one by one, as it was every step for every weapon (a sum is never smaller for a larger term, and the eight
## are sums of the same three terms): tests/test_materials.gd holds the two together.
static func box_low_y(xf: Transform3D, box: AABB) -> float:
	var bp := box.position
	var be := box.end
	return (xf * Vector3(bp.x if xf.basis.x.y >= 0.0 else be.x, bp.y if xf.basis.y.y >= 0.0 else be.y, bp.z if xf.basis.z.y >= 0.0 else be.z)).y

func _out_of_the_floor() -> void:
	if freeze or vox.is_empty():
		return
	# (One nobody holds can only be put back through the floor's world layer it was taken out of, and is not under it unless it was: asked of the loose ones, a dozen a step, nothing.)
	if holder == null and not _through_floor:
		return
	var low := box_low_y(global_transform, local_box())
	var under := holder != null and low < -0.04
	if under != _through_floor and (under or low > 0.02 or holder == null):
		_through_floor = under
		for b in bodies():
			if b is CollisionObject3D:
				b.collision_mask = (b.collision_mask & ~VoxelPart.LAYER_WORLD) if under else (b.collision_mask | VoxelPart.LAYER_WORLD)

func grip_world() -> Vector3:
	return global_transform * grip_main

## Where a hand holds it to throw it point first (local): on its shaft just behind where it
## balances, so the point leads (a javelin is thrown from its balance; held by its grip, a
## third of the way up from the butt, it went as a dart held by its tail: user). Never behind
## its grip.
const THROW_BEHIND := 0.05   # of its length
func throw_point() -> Vector3:
	var box := local_box()
	var y := center_of_mass.y - THROW_BEHIND * box.size.y
	return Vector3(grip_main.x, maxf(grip_main.y, y), grip_main.z)

func velocity_at(p: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(p - global_transform * center_of_mass)

func set_held_by(f: Node) -> void:
	holder = f
	if f:
		_lying = false
		_lie_t = 0.0
		collision_layer = VoxelPart.LAYER_WEAPON
		collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE

## Lying still on the sand a weapon is something a man walks over, as he does the dead (user:
## stepping on anything lying a little off the ground threw him down: the foot came down on the
## blade, it rolled, he fell): to a man on his feet it is ground, to one down on the sand it is
## a thing he lies on, and it is a weapon again (it hits) the moment it moves: kicked, thrown,
## taken up.
var _lying := false
var _lie_t := 0.0
func _lie(dt: float) -> void:
	if is_hazard or chain_parent != null or collision_layer == 0:
		return
	var still := holder == null and thrown_t <= 0.0 and stuck == null and not freeze and linear_velocity.length() < 0.6 and angular_velocity.length() < 2.0
	_lie_t = (_lie_t + dt) if still else 0.0
	var lie := _lie_t > 0.4 or (_lying and holder == null and linear_velocity.length() < 1.5)
	if lie == _lying:
		return
	_lying = lie
	for b in [self] + ([chain_head] if chain_head else []):
		b.collision_layer = VoxelPart.LAYER_CORPSE if lie else VoxelPart.LAYER_WEAPON
		b.collision_mask = (VoxelPart.LAYER_WORLD | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE) if lie else (VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE)

## Put in a hand where it already runs through someone (bought at the smith, who stands in front
## of the buyer): it passes through those parts until it is clear of them, rather than wounding
## him and pinning the buyer to him.
var spawned_in: Array = []
var _spawn_check := 0

func clear_spawn(others: Array) -> void:
	for c in others:
		if c == holder or not is_instance_valid(c) or not ("parts" in c):
			continue
		for p in c.parts:
			if p is PhysicsBody3D and not spawned_in.has(p) and _runs_through(p, 0.3):
				for b in bodies():
					b.add_collision_exception_with(p)
				spawned_in.append(p)

func _runs_through(p: Node3D, margin: float) -> bool:
	return local_box().grow(margin).has_point(global_transform.affine_inverse() * p.global_position)

func _let_go_spawned() -> void:
	for p in spawned_in.duplicate():
		if not is_instance_valid(p) or not _runs_through(p, 0.4):
			if is_instance_valid(p):
				for b in bodies():
					b.remove_collision_exception_with(p)
			spawned_in.erase(p)

## Out of the hand long enough: it no longer passes through the body that let it go.
func forget_owner() -> void:
	if own_by and is_instance_valid(own_by):
		for b in bodies():
			if not (b is PhysicsBody3D):
				continue
			for p in own_by.parts:
				b.remove_collision_exception_with(p)
			for o in own_by.weapons.values():
				if o and o != self:
					b.remove_collision_exception_with(o)
	own_by = null
	own_t = 0.0

var _snap_until := 0   # see VoxelPart.snap_drawing
func _ready() -> void:
	snap_drawing()

func snap_drawing() -> void:
	_snap_until = Engine.get_physics_frames() + 2

var draw_shift := Vector3.ZERO   # drawn this much off (world): with the hand that holds it
var draw_turn := Transform3D()    # and turned so (a hand below a broken bone swings)
func _process(_dt: float) -> void:
	if not bloodied.is_empty():
		_dry_blood(_dt)
	elif _flames.is_empty() and sleeping and holder is Fighter and holder.draw_rest_ready:
		return   # (in the hand of a man asleep, drawn where it lies: Fighter.draw_rest)
	if vis:
		var t0 := Time.get_ticks_usec() if FpsMeter.prof_on else 0
		var t := global_transform if Engine.get_physics_frames() < _snap_until else get_global_transform_interpolated()
		t = draw_turn * t
		t.origin += draw_shift
		if holder is Fighter and holder.draw_grow != 1.0:
			t = holder.draw_frame * t
		vis.global_transform = t
		if not _flames.is_empty():
			_flicker_flames(t)
		if t0 > 0:
			FpsMeter.prof_men_us += Time.get_ticks_usec() - t0

## Drawn where it is now, with the game paused (the kill cam's replay).
func draw_now() -> void:
	if vis:
		vis.global_transform = global_transform
	snap_drawing()

var rest_t := 0.0     # s it has lain still, loose (Combat._rest_weapons puts it to sleep)
var _under_t := 0.0   # s since it last looked under itself, asleep

func _physics_process(dt: float) -> void:
	# Asleep (lying loose, still: Combat._rest_weapons) it looks under itself now and then, as a part of a corpse does (VoxelPart): what
	# it lay on gone from under it (a body carried off the sand), it wakes and falls. (One in a hand is its man's: the yard puts it to
	# sleep with him and wakes it with him, Match._stands_idle; picking one up makes it sleepless, Fighter.pick_up.)
	if can_sleep and holder == null:
		if sleeping:
			_under_t += dt
			if _under_t >= 0.5:
				_under_t = 0.0
				if not freeze and not test_move(global_transform, Vector3(0.0, -0.05, 0.0)):
					rest_t = 0.0
					sleeping = false
		else:
			_under_t = 0.0
	# Through the sand (a heavy thing pressed or thrown into it): back up on top, at rest, not
	# lost for good under the arena.
	if global_position.y < -1.0 and not freeze:
		global_position = Vector3(global_position.x, 0.6, global_position.z)
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	_out_of_the_floor()
	if chain_head:
		# The head hits for whoever swings the handle.
		chain_head.holder = holder
		chain_head.thrower = thrower
		chain_head.thrown_t = thrown_t
		guard_chain()
	if thrown_t > 0.0:
		thrown_t -= dt
	# (Asleep and lying, nothing in _lie can change but the clock it has no more use of: it lies while it lies still, and while it does not it is awake.)
	if not (_lying and holder == null and sleeping):
		_lie(dt)
	if own_t > 0.0:
		own_t -= dt
		if own_t <= 0.0 and holder == null:
			forget_owner()
	if lodge_pending != null:
		_lodge_step()
	else:
		if stuck != null and stuck.has("need") and holder != null:
			_lodge_hold(dt)   # (let go of, it stays in him: it holds nobody to him)
		if stuck != null:
			_stick_hold(dt)
	if not spawned_in.is_empty():
		_spawn_check += 1
		if _spawn_check % 6 == 0:
			_let_go_spawned()

## How it flies when thrown (weaponDesign.js): a throwing axe spins, a javelin flies point first.
## A thrown blade or point that bit deep stays in the body it struck (weapon.js impale): welded
## to that part at the wound, its weight hanging off the limb, until someone pulls it out (G)
## or the part comes off.
var stuck = null   # {char, part, joint, mass}

func impale(c, part: VoxelPart, point: Vector3, dir := Vector3.ZERO, J := BURY_J_FULL, keen := BURY_KEEN_FULL) -> bool:
	if stuck != null or holder != null or not chain_links.is_empty() or part == null or part.severed or not is_inside_tree():
		return false
	# Where it sits in him: its keen end driven in along the way it came, as far as how hard it came and how keen it is take it (_bury), into the flesh of the part it struck or, where it was
	# stopped short of that, the part it is in front of.
	var at := _bury(c, part, point, dir, J, keen)
	if at != null:
		part = at
	else:
		# (None of him on its line, or no way in known: a hand's width on along its flight, as it always was.)
		var sp := linear_velocity.length()
		if sp > 0.5:
			global_position += linear_velocity * (0.1 * float(c.S) / sp)
	linear_velocity = part.linear_velocity
	angular_velocity = part.angular_velocity
	_carve_wound(c)
	for p in c.parts:
		add_collision_exception_with(p)
	var j := Generic6DOFJoint3D.new()
	c.add_child(j)
	j.global_position = point
	j.node_a = part.get_path()
	j.node_b = get_path()
	thrown_t = 0.0
	stuck = {"char": c, "part": part, "joint": j, "mass": mass, "lp": part.global_transform.affine_inverse() * point, "hold_n": _flesh_round(part, point)}
	c.stuck_load += mass
	return true

## How deep a thrown point or edge goes into the man it struck, as a share of the way through him on its line: BURY_SHARE of it for a blow of BURY_J_FULL (a full throw of a spear, 35; the weakest
## that sticks at all is 9: a quarter of that) with an edge of BURY_KEEN_FULL (hardness times sharpness, an iron spear's 0.8; 0.4 and under does not stick at all: two fifths of it). The
## spear, javelin and trident go to 60% of him, no deeper: at 70% they cut his spine (a belly throw, the legs at 80%). A dagger, a lighter blow, goes less far than a spear, a flint-edged
## spear less than an iron one.
const BURY_SHARE := 0.6
const BURY_J_FULL := 35.0
const BURY_KEEN_FULL := 0.8
const BURY_MIN := 0.03     # (metres) the least that is in him, for it to be seen to be
static func bury_share(J: float, keen: float) -> float:
	var pk := clampf((J - 9.0) / (BURY_J_FULL - 9.0), 0.0, 1.0)
	var sk := clampf((keen - 0.4) / (BURY_KEEN_FULL - 0.4), 0.0, 1.0)
	return BURY_SHARE * (0.25 + 0.75 * pk) * (0.4 + 0.6 * sk)

## Drives what was thrown into the man it struck (impale), so that its keen end is `bury_share(J, keen)` of the way through him on its line, at most as far as its keen part is long: a spear's
## point first, along its shaft; an axe's or a sword's edge or point, whichever touched him, along the way the blow came. It was stopped by the box round a part, at his skin or short of it
## (a bull's head box stands a hand's breadth off its flesh), and set a hand's width on from there along whatever way it went after the knock, however hard it came: 0 to 8 cm of a spear's head
## in a man a quarter of a metre deep, the rest of the head standing on him, a dagger's, sword's and axe's keen part 13 to 27 cm in the air before a bull, with no wound cut at all (user, #441:
## the spear is not really stuck in him at the point he was hit, a little in the air; then: every weapon is to go in by how hard it was thrown and how keen it is, and look more real).
## Returns the part it is in: the part it struck, but where the line meets another part of him nearer than that one, that part, and it is joined to it. The wound is cut where it sits then:
## its own shape in the flesh (_carve_wound). null: no keen end of it is known, or none of him is on its line within VoxelPart.BURY_REACH of it: it stays where the physics left it.
func _bury(c, part: VoxelPart, point: Vector3, dir: Vector3, J: float, keen: float) -> VoxelPart:
	var ax: Vector3
	var lead: Vector3
	if point_first():
		ax = (global_transform.basis * Vector3(0, 1, 0)).normalized()
		lead = tip_world()
	else:
		if dir.length_squared() < 0.25:
			return null
		ax = dir.normalized()
		var at := _keen_near(point)
		if at.x == INF:
			return null
		lead = at
	var reach_in := VoxelPart.BURY_REACH * float(c.S)
	var best := part
	var best_on: Vector2 = part.line_in(lead, ax, reach_in)
	if best_on.x > 0.0:
		for p in c.parts:
			if p == part or not is_instance_valid(p) or p.severed or p.alive_count <= 0 or p.global_position.distance_to(lead) > p.half_ext.length() + reach_in:
				continue
			var on: Vector2 = p.line_in(lead, ax, reach_in)
			if on.x < best_on.x:
				best = p
				best_on = on
	if best_on.x == INF:
		return null
	var depth := clampf(bury_share(J, keen) * (best_on.y - best_on.x), BURY_MIN, maxf(BURY_MIN, _keen_extent(lead, ax)))
	global_position += ax * maxf(-0.3, best_on.x + depth)
	return best

## The end of it that goes first, in the world: the living voxel furthest along its length (the point of a spear, a javelin).
func tip_world() -> Vector3:
	var best := -INF
	var at := Vector3.ZERO
	for i in vox.size():
		if alive.size() > i and alive[i] == 0:
			continue
		var v: Array = vox[i]
		if float(v[1]) > best:
			best = float(v[1])
			at = Vector3(v[0], v[1], v[2]) * vs
	return global_transform * at

## Its keen voxel (edge or point) nearest `point`, in the world; (INF, 0, 0) where it has none.
func _keen_near(point: Vector3) -> Vector3:
	var best := INF
	var at := Vector3(INF, 0.0, 0.0)
	var gt := global_transform
	for i in vox.size():
		if alive.size() > i and alive[i] == 0:
			continue
		var v: Array = vox[i]
		if v[4] != "edge" and v[4] != "point":
			continue
		var w: Vector3 = gt * (Vector3(v[0], v[1], v[2]) * vs)
		var d := w.distance_to(point)
		if d < best:
			best = d
			at = w
	return at

## How far its keen part reaches along `ax` from `lead` back (metres, a voxel's own length with it): all it can have in him before the guard, the eye of the head or the haft stops it.
func _keen_extent(lead: Vector3, ax: Vector3) -> float:
	var lo := 0.0
	var gt := global_transform
	for i in vox.size():
		if alive.size() > i and alive[i] == 0:
			continue
		var v: Array = vox[i]
		if v[4] != "edge" and v[4] != "point":
			continue
		var rel: Vector3 = gt * (Vector3(v[0], v[1], v[2]) * vs) - lead
		if rel.length() < 0.4:
			lo = minf(lo, rel.dot(ax))
	return -lo + vs

## A heavy blade driven hard into a body stays in the wound, still in the hand that struck
## (Combat.lodge_chance): it goes on into the flesh it opened for a step, as it would, then holds
## there, the man it is in on the end of it, until the hand wrenches it out (Fighter._wrench)
## or lets go of it. `need`: how hard it is to pull free (s of a good pull).
var lodge_pending = null   # {char, part, lp (in the part), steps, need}

## A giant's blow lands once: its weapon then goes on through the man it struck, and the weapons
## in his hands, for `secs` instead of carrying him off on it (a plank's low sweep took a downed
## man along at 13 m/s, his legs at 30; a chop on his head drove his sword, and him by it, into
## the sand at 18: what Fighter._no_fling takes off him each step, a weapon still pressing on
## him put back). Not through one it lodges in or sticks in: that keeps its own way through him.
var _passing := {}   # the struck fighter's id -> the bodies it passes through
func pass_through(c, secs: float) -> void:
	if not is_inside_tree() or c == null or not ("parts" in c) or _passing.has(c.get_instance_id()):
		return
	var id: int = c.get_instance_id()
	var his: Array = []
	for p in c.parts:
		if is_instance_valid(p):
			his.append(p)
	if "weapons" in c:
		for w2 in c.weapons.values():
			if w2 and is_instance_valid(w2) and w2 != self:
				his.append_array(w2.bodies())
	_passing[id] = his
	for b in bodies():
		if b is PhysicsBody3D:
			for o in his:
				if o is PhysicsBody3D:
					b.add_collision_exception_with(o)
	var me := weakref(self)
	var cr := weakref(c)
	get_tree().create_timer(secs, false, true).timeout.connect(func():
		var w = me.get_ref()
		if w == null:
			return
		var those: Array = w._passing.get(id, [])
		w._passing.erase(id)
		var cc = cr.get_ref()
		if cc != null and ((w.stuck != null and w.stuck.get("char") == cc) or (w.lodge_pending != null and w.lodge_pending.get("char") == cc)):
			return
		for b in w.bodies():
			if b is PhysicsBody3D:
				for o in those:
					if is_instance_valid(o) and o is PhysicsBody3D:
						b.remove_collision_exception_with(o))

func lodge_in(c, part: VoxelPart, point: Vector3, need: float) -> bool:
	if stuck != null or lodge_pending != null or holder == null or not chain_links.is_empty() or part == null or part.severed or not is_inside_tree():
		return false
	for b in bodies():
		if b is PhysicsBody3D:
			for p in c.parts:
				b.add_collision_exception_with(p)
	lodge_pending = {"char": c, "part": part, "lp": part.global_transform.affine_inverse() * point, "steps": 2, "need": need}
	return true

func _lodge_step() -> void:
	var lp: Dictionary = lodge_pending
	lp.steps -= 1
	if lp.steps > 0:
		return
	lodge_pending = null
	var c = lp.char
	var part = lp.part
	if holder == null or stuck != null or not is_instance_valid(c) or not is_instance_valid(part) or part.severed:
		if is_instance_valid(c) and c != holder:
			var me := weakref(self)
			var cr := weakref(c)
			get_tree().create_timer(0.4, false, true).timeout.connect(func():
				var w = me.get_ref()
				var cc = cr.get_ref()
				if w and cc and w.stuck == null:
					for p in cc.parts:
						if is_instance_valid(p):
							w.remove_collision_exception_with(p))
		return
	var at: Vector3 = part.global_transform * (lp.lp as Vector3)
	var j := Generic6DOFJoint3D.new()
	c.add_child(j)
	j.global_position = at
	j.node_a = part.get_path()
	j.node_b = get_path()
	stuck = {"char": c, "part": part, "joint": j, "mass": mass, "need": float(lp.need), "lp": lp.lp, "hold_n": _flesh_round(part, at)}
	c.stuck_load += mass
	if holder.has_signal("lodged"):
		holder.lodged.emit(holder, self, "in", at)

## No blade stays in a man for good: held there LODGE_HOLD seconds it works loose and comes out
## by itself, as if wrenched (however strong the arm on it, or however little it pulls); and the
## man it is in tears it out sooner the harder he pulls away from it (his walking off against the
## joint: the blade's own lag behind his trunk). Pinned to the end of it, he could not go anywhere.
const LODGE_HOLD := 3.0
func _lodge_hold(dt: float) -> void:
	var c = stuck.char
	stuck.age = float(stuck.get("age", 0.0)) + dt
	if is_instance_valid(c) and c.get("torso") and holder.get("torso"):
		var d0: float = float(stuck.get("d0", -1.0))
		var d: float = c.torso.global_position.distance_to(holder.torso.global_position)
		if d0 < 0.0:
			stuck.d0 = d
		elif d > d0 + 0.12 * float(c.S):
			stuck.age += dt * 2.0   # he is pulling himself off it
	if stuck.age < LODGE_HOLD:
		return
	var at := stuck_point()
	var part = stuck.part
	unstick()
	if is_instance_valid(part) and not part.severed:
		part.bleed += 0.8
	if holder and holder.has_signal("lodged"):
		holder.lodged.emit(holder, self, "free", at)

## A weapon stuck in a body is held by the flesh round it (the owner: "weapons stuck in an opponent must be able to fall off him if there is not enough flesh holding them"): what is alive of the part
## within STICK_R of its voxels of where it sits is counted as it goes in (`hold_n`: what the wound it cut left), and looked at again every STICK_LOOK seconds; with STICK_KEEP of that left, or less,
## it works loose: out of the wound, a thrown one falling to the sand, a lodged one staying in the hand that struck (the limb it is in, cut off, takes it along as it did).
const STICK_R := 3.0
const STICK_KEEP := 0.3
const STICK_LOOK := 0.2
func _flesh_round(part: VoxelPart, world_p: Vector3) -> int:
	return part.voxels_within(part.global_transform.affine_inverse() * world_p, STICK_R * part.vf * part.part_scale).size()

func _stick_hold(dt: float) -> void:
	stuck.look = float(stuck.get("look", 0.0)) + dt
	if stuck.look < STICK_LOOK:
		return
	stuck.look = 0.0
	var part = stuck.part
	var at := global_position
	if is_instance_valid(part):
		var n0: int = int(stuck.get("hold_n", 0))
		if n0 <= 0:
			return
		at = stuck_point()
		if float(_flesh_round(part, at)) > STICK_KEEP * float(n0):
			return
	unstick()
	if holder and holder.has_signal("lodged"):
		holder.lodged.emit(holder, self, "free", at)

## Where it is stuck in the body (world), while it is.
func stuck_point() -> Vector3:
	if stuck == null:
		return global_position
	if stuck.has("lp") and is_instance_valid(stuck.part):
		return stuck.part.global_transform * (stuck.lp as Vector3)
	return global_position

## The wound a stuck weapon makes is its own shape: every voxel of it that sits inside the body
## takes out the flesh where it is (a blade a slot, a point a narrow hole, an axe's bit a wedge),
## at most WOUND_MAX voxels from any one part.
const WOUND_MAX := 60
func _carve_wound(c) -> void:
	var pts := []
	for i in vox.size():
		if alive.size() > i and alive[i] == 0:
			continue
		var v: Array = vox[i]
		pts.append(global_transform * (Vector3(v[0], v[1], v[2]) * vs))
	for p: VoxelPart in c.parts:
		if p.severed or p.alive_count <= 0:
			continue
		var reach: float = p.half_ext.length() + vs
		var inv: Transform3D = p.global_transform.affine_inverse()
		var r: float = maxf(vs, p.vf * p.part_scale) * 0.55
		var hit := {}
		for wp in pts:
			if (wp as Vector3).distance_to(p.global_position) > reach:
				continue
			for k in p.voxels_within(inv * wp, r, 8):
				hit[k] = true
				if hit.size() >= WOUND_MAX:
					break
			if hit.size() >= WOUND_MAX:
				break
		if not hit.is_empty():
			p.remove_voxels(hit.keys())

func unstick() -> void:
	if stuck == null:
		return
	var st: Dictionary = stuck
	stuck = null
	if is_instance_valid(st.joint):
		st.joint.queue_free()
	if is_instance_valid(st.char):
		st.char.stuck_load = maxf(0.0, st.char.stuck_load - float(st.mass))
		# (Held by weak reference: a lambda that captures a node gone by the time it runs
		# reports an error, though it does nothing with it.)
		var ccr := weakref(st.char)
		var me := weakref(self)
		get_tree().create_timer(0.5, false, true).timeout.connect(func():
			var cc = ccr.get_ref()
			var w = me.get_ref()
			if cc and w and w.holder != cc:
				for p in cc.parts:
					if is_instance_valid(p):
						w.remove_collision_exception_with(p))

static func spins_in_flight(d: Dictionary) -> bool:
	if not d.get("throwable", false) or d.get("voxels", []).is_empty():
		return false
	if d.get("spins", false):
		return true
	var xs := []; var zs := []
	for v in d.voxels:
		xs.append(v[0]); zs.append(v[2])
	return maxi(xs.max() - xs.min(), zs.max() - zs.min()) + 1 >= 4

## flies_point_first of its own design (which never changes once set up), worked out once.
var _point_first = null
func point_first() -> bool:
	if _point_first == null:
		_point_first = flies_point_first(design)
	return _point_first

static func flies_point_first(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	if d.get("throwable", false):
		return not spins_in_flight(d)
	if d.get("kind", "weapon") == "shield" or d.get("chain") or d.get("voxels", []).is_empty():
		return false
	var ys := []; var xs := []; var zs := []
	for v in d.voxels:
		ys.append(v[1]); xs.append(v[0]); zs.append(v[2])
	var top: int = ys.max()
	var length: int = top - int(ys.min()) + 1
	var wide: int = maxi(xs.max() - xs.min(), zs.max() - zs.min()) + 1
	if length < 30 or wide > 5:
		return false
	for v in d.voxels:
		if v[1] >= top - 1 and v[4] == "point":
			return true
	return false

# ---------- Chains ----------

## Every body of the weapon: the handle, and a chain weapon's links and head.
func bodies() -> Array:
	var out: Array = [self]
	out.append_array(chain_links)
	if chain_head:
		out.append(chain_head)
	return out

## Lays out the chain straight up from the handle as it stands now and joins it up. Called
## once the handle is placed (Fighter.equip, or a weapon spawned loose).
func build_chain() -> void:
	var c = design.get("chain")
	if not (c is Dictionary) or chain_head != null or not is_inside_tree():
		return
	var whip: bool = c.get("whip", false)
	# A long chain is laid as fewer, longer links (the same length in all): two dozen little
	# links on pins are more than the solver can hold together, and the whip thrashed.
	var per := ceili(float(c.links) / MAX_LINKS)
	var n_links := links_of(design)
	chain_len = CHAIN_LINK * wscale * per
	if c.get("anchor") is Array:
		chain_anchor = Vector3(c.anchor[0], c.anchor[1], c.anchor[2]) * vs
	else:
		var top: Array = vox[0]
		for v in vox:
			if v[1] > top[1]:
				top = v
		chain_anchor = Vector3(top[0], top[1] + 0.5, top[2]) * vs
	var hv: Array = c.head.voxels
	var bottom: Array = hv[0]
	for v in hv:
		if v[1] < bottom[1]:
			bottom = v
	head_anchor = Vector3(bottom[0], bottom[1] - 0.5, bottom[2]) * vs
	var head_mass := 0.0
	for v in hv:
		head_mass += float(Data.material(v[3]).get("mass", 0.02)) * wscale * wscale
	var link_mesh := SphereMesh.new()
	link_mesh.radius = vs * 0.45
	link_mesh.height = vs * 0.9
	link_mesh.radial_segments = 6
	link_mesh.rings = 3
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color.hex(0x5a3a22ff if whip else 0x8a8f96ff)
	lm.metallic = 0.0 if whip else 0.7
	lm.roughness = 0.5
	link_mesh.material = lm
	var q := global_transform.basis.get_rotation_quaternion()
	var up := q * Vector3.UP
	var start := global_transform * chain_anchor
	var prev: RigidBody3D = self
	for i in n_links:
		var b := RigidBody3D.new()
		b.name = "%s_link%d" % [name, i]
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = vs * 0.4
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = link_mesh
		b.add_child(mi)
		# Links much lighter than the head let the joints stretch: they get a share of its weight.
		b.mass = (0.1 if whip else maxf(0.2, 0.35 * head_mass)) * per
		b.linear_damp = 0.3
		b.angular_damp = 1.0
		b.continuous_cd = true
		b.can_sleep = false
		b.collision_layer = 0
		b.collision_mask = VoxelPart.LAYER_WORLD
		get_parent().add_child(b)
		b.global_transform = Transform3D(Basis(q), start + up * chain_len * (i + 0.5))
		_pin(prev, b, start + up * chain_len * i)
		chain_links.append(b)
		prev = b
	var head := Weapon.new()
	head.chain_parent = self
	head.setup({"name": design.get("name", "chain"), "voxels": hv, "sharpness": design.get("sharpness", 0.0), "serrated": design.get("serrated", false), "imbue": design.get("imbue", ""), "massScale": 0.3 if whip else 1.0}, wscale)
	head.linear_damp = 0.05
	head.angular_damp = 0.4
	get_parent().add_child(head)
	var end := start + up * chain_len * n_links
	head.global_transform = Transform3D(Basis(q), end - q * head_anchor)
	head.add_collision_exception_with(self)
	_pin(prev, head, end)
	chain_head = head
	tree_exiting.connect(_free_chain)

func _pin(a: RigidBody3D, b: RigidBody3D, at: Vector3) -> void:
	var j := PinJoint3D.new()
	b.add_child(j)
	j.global_position = at
	j.node_a = a.get_path()
	j.node_b = b.get_path()

func _free_chain() -> void:
	for b in chain_links:
		if is_instance_valid(b):
			b.queue_free()
	if chain_head and is_instance_valid(chain_head):
		chain_head.queue_free()
	chain_links = []
	chain_head = null

## A chain the solver has torn apart (stretched far past its length, or flung at absurd speed)
## is laid straight again from the handle; ordinary fast links are held under a limit.
func guard_chain() -> void:
	if chain_head == null:
		return
	var t := global_position
	var reach_ := chain_len * (chain_links.size() + 2) * 2.0 + 0.5
	var broken := false
	var whip: bool = design.chain.get("whip", false)
	# The chain goes no faster than the hand that whirls it can send it: a few times the
	# handle's own speed (a whip's tip more), and hardly at all from a handle lying still or
	# in the fist of a man on the sand. Left free it was whipped about by every knock, the
	# handle's jolt on a fall or a drop sent the head flying over his head, and the solver's
	# own jitter between links on the ground fed on itself.
	var hv := linear_velocity
	var hs := hv.length()
	# (Getting up counts as down for a moment: the arm hauled up with the body whipped it.)
	var standing: bool = holder == null or not is_instance_valid(holder) or (holder.get("state") == "stand" and float(holder.get("time")) - float(holder.get("stood_at")) > 0.6)
	var cap := 30.0 if whip else 15.0
	# Relative to the handle: what the hand adds to the chain each step is what whirls it (a
	# flail's head swung hard outruns the hand well: held to a hand's pace it only patted men).
	var cap_rel: float = (minf(16.0, 4.0 + hs * 7.0) if whip else minf(9.0, 2.0 + hs * 2.6)) if standing else (2.0 if whip else 1.5)
	var damp := lerpf(5.0, 0.3, clampf(hs / 1.5, 0.0, 1.0)) if standing else 6.0
	for b in chain_links + [chain_head]:
		var p: Vector3 = b.global_position
		var sp: float = b.linear_velocity.length()
		if not is_finite(sp) or not p.is_finite() or p.distance_to(t) > reach_:
			broken = true
			break
		if sp > cap:
			b.linear_velocity *= cap / sp
		var rel: Vector3 = b.linear_velocity - hv
		var rs := rel.length()
		if rs > cap_rel:
			b.linear_velocity = hv + rel * (cap_rel / rs)
		var av: float = b.angular_velocity.length()
		if av > 25.0:
			b.angular_velocity *= 25.0 / av
		b.linear_damp = damp
	chain_cap = cap
	if not broken:
		_rope()
		return
	var q := global_transform.basis.get_rotation_quaternion()
	var up := q * Vector3.UP
	var start := global_transform * chain_anchor
	for i in chain_links.size():
		var b: RigidBody3D = chain_links[i]
		b.global_transform = Transform3D(Basis(q), start + up * chain_len * (i + 0.5))
		b.linear_velocity = linear_velocity
		b.angular_velocity = Vector3.ZERO
	chain_head.global_transform = Transform3D(Basis(q), start + up * chain_len * chain_links.size() - q * head_anchor)
	chain_head.linear_velocity = linear_velocity
	chain_head.angular_velocity = Vector3.ZERO

## A chain is a rope, not elastic: the pin joints between light links and a heavy head stretch
## under a hard swing (and that is what let them come apart). So every step, from the handle
## out, a link drawn well past its length from the one before is brought back to it and its
## speed away from the chain is taken off. Only past some slack: the joints always give a few
## per cent, and held to their exact length every step the links fought the joints, buzzed at
## a hundred metres a second and the whip thrashed even hanging still.
const ROPE_SLACK := 1.15
func _rope() -> void:
	if chain_links.is_empty():
		return
	# From the first link out (the pin on the handle itself is left to the joint: it gives
	# a little more there, and pulled back each step the first link set the whole whip shaking).
	var prev_p: Vector3 = chain_links[0].global_position
	var prev_v: Vector3 = chain_links[0].linear_velocity
	var seg := chain_len
	for b in chain_links.slice(1):
		var p: Vector3 = b.global_position
		var d := p - prev_p
		var l := d.length()
		var mx := seg * ROPE_SLACK
		if l > mx and l > 1e-6:
			var n := d / l
			b.global_position = prev_p + n * mx
			var rv: Vector3 = b.linear_velocity - prev_v
			var away := rv.dot(n)
			if away > 0.0:
				b.linear_velocity -= n * away
		prev_p = b.global_position
		prev_v = b.linear_velocity
		seg = chain_len
	var hp := chain_head.global_transform * head_anchor
	var dh := hp - prev_p
	var lh := dh.length()
	var mxh := chain_len * 0.5 * ROPE_SLACK
	if lh > mxh and lh > 1e-6:
		var nh := dh / lh
		chain_head.global_position -= nh * (lh - mxh)
		var rvh: Vector3 = chain_head.linear_velocity - prev_v
		var awayh := rvh.dot(nh)
		if awayh > 0.0:
			chain_head.linear_velocity -= nh * awayh

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# A chain's head is held to its speed inside the step too, not only between steps.
	if chain_parent and is_instance_valid(chain_parent) and chain_parent.design.get("chain") is Dictionary:
		var cap: float = chain_parent.chain_cap
		var sp := state.linear_velocity.length()
		if sp > cap:
			state.linear_velocity *= cap / sp
	if Combat.current and state.get_contact_count() > 0:
		Combat.current.report(self, state)

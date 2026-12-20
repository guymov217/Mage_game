class_name HubKit
extends RefCounted
## How the academy hub places its pieces (scripts/ordan/maps/academy_hub.gd; docs/style/hud_hub.md part B). Everything
## in the hub breaks (CLAUDE.md "EVERYTHING IN A MAP BREAKS"): every wall bay, pier, gable, roof slab, stair section,
## the duel arch and every prop is a Breakable made from the tools/gen_hub_art.py kit, each in a slot of its own (a
## Node3D at the map's origin that holds the Breakable and, once it breaks, its pieces), registered with HubRepair so
## the academy can put it back.
##
## Plan coordinates (the doc's): metres, the spawn at (0, 0), +y north toward the great hall. The game's frame: x east,
## y up, z = -north. HubKit.at(px, py, h) converts.
##
## Conversion when maps/everything-breaks lands (docs/tech/destruction.md): the masonry here (bays, piers, gables,
## roofs, stairs, the arch) becomes structure assets (Masonry.place) with a support graph, HubRepair restores graph
## nodes lowest first, floors become FloorLayer over bedrock, and the ward becomes AcademyWard. Props stay Breakables.

var root: Node3D
var repair: HubRepair
var visuals := true
var placed: Array = []          # every Breakable placed, in build order (the same on every peer)
var _models_warm := {}


func _init(root_: Node3D, repair_: HubRepair, visuals_: bool) -> void:
	root = root_
	repair = repair_
	visuals = visuals_


## The plan's (px, py) at height h, in the game's frame.
static func at(px: float, py: float, h := 0.0) -> Vector3:
	return Vector3(px, h, -py)


## The yaw that turns a model's front (+z) toward the plan direction (dx, dy).
static func yaw_to(dx: float, dy: float) -> float:
	return atan2(dx, -dy)


## A Breakable piece of model `model` (kind: its material in Breakable.KINDS) at `pos` (game frame), turned `yaw`, with
## the solid `shape` at `shape_at` (in the piece's frame); `rot` replaces the yaw-only turn when given (roof slabs).
## `dress` (Callable(b: Breakable)) adds what is not voxels (a lamp's light, a flame); it runs again on a repaired copy.
func piece(model: String, kind: String, pos: Vector3, yaw: float, shape: Shape3D, shape_at: Vector3, dress := Callable(), rot := Vector3(NAN, 0, 0), hp_mul := 1.0, zone := "") -> Breakable:
	var slot := Node3D.new()
	slot.name = "Slot"
	root.add_child(slot)
	var b := Breakable.make(slot, model, kind, pos, yaw, shape, shape_at, [], {}, visuals, hp_mul)
	if not is_nan(rot.x):
		b.rotation = rot
	b.name = model.trim_prefix("hub_").capitalize().replace(" ", "")
	# The practice yard's props are struck all the time: their pieces are made ready now. Everything else reads its
	# pieces at its first blow (the whole academy's would hold ~50 MB of chunk meshes and their shapes in memory).
	if zone == "yard" and not _models_warm.has(model):
		_models_warm[model] = true
		Breakable.warm(model)
	if dress.is_valid():
		dress.call(b)
	placed.append(b)
	if repair != null:
		repair.track(b, slot, shape, shape_at, dress, hp_mul, zone)
	return b


# ------------------------------------------------------------------------------------------------ shapes

static func box(sz: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = sz
	return b


static func cyl(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c


## A static solid made of boxes (AABBs in the piece's frame), for pieces with a way through them (a doorway, an arch):
## one concave shape, so the Breakable keeps its single whole shape until its pieces take over.
static func boxes(list: Array) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	for ab: AABB in list:
		var p := ab.position
		var q := ab.end
		var c := [Vector3(p.x, p.y, p.z), Vector3(q.x, p.y, p.z), Vector3(q.x, q.y, p.z), Vector3(p.x, q.y, p.z),
			Vector3(p.x, p.y, q.z), Vector3(q.x, p.y, q.z), Vector3(q.x, q.y, q.z), Vector3(p.x, q.y, q.z)]
		for f: Array in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
			faces.append_array([c[f[0]], c[f[2]], c[f[1]], c[f[0]], c[f[3]], c[f[2]]])
	var s := ConcavePolygonShape3D.new()
	s.set_faces(faces)
	s.backface_collision = true
	return s


## A convex solid through the given points (stairs as a ramp under the drawn steps, gables).
static func hull(points: Array) -> ConvexPolygonShape3D:
	var s := ConvexPolygonShape3D.new()
	s.points = PackedVector3Array(points)
	return s


# ------------------------------------------------------------------------------------------------ lights and dressing

## A warm point light (unshadowed unless `shadow`), as a child of `parent` at `local`.
static func lamp(parent: Node3D, local: Vector3, color: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.3
	l.shadow_enabled = shadow
	l.position = local
	parent.add_child(l)
	return l


## A small unshaded emissive bead (a candle's or a lamp's flame), additive, that flickers a little (HubFlicker).
static func flame(parent: Node3D, local: Vector3, r: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.6
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.2
	sm.material = m
	mi.mesh = sm
	mi.position = local
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A dark glossy water surface (a disc of radius r, or a box when size is given) at `local`.
static func water(parent: Node3D, local: Vector3, r: float, size := Vector2.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.03, 0.06, 0.1, 0.86)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.metallic = 0.4
	wm.roughness = 0.04
	wm.emission_enabled = true
	wm.emission = Color(0.01, 0.025, 0.05)
	if size == Vector2.ZERO:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		cm.radial_segments = 32
		cm.material = wm
		mi.mesh = cm
	else:
		var pm := PlaneMesh.new()
		pm.size = size
		pm.material = wm
		mi.mesh = pm
	mi.position = local
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

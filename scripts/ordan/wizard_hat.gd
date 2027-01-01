class_name WizardHat
extends Node3D
## The wizard's tall pointed hat (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים": a tall pointed hat that reads from
## 20 m; "כובע": the hat flies off on a hard blow, like an armour plate). Drawing and a plate, nothing of his body:
## - drawn: the fine cells of tools/gen_wizard_head.py ("hat" in data/fine_head_wizard_<identity>.json), in the head's
##   own frame and size (FineHead's transform: its voxels three to the head's, drawn hs smaller about the crown), lit as
##   smooth as the head is (FineSmooth), coloured per wizard (the felt in his robe's colour, darker; the band);
## - a plate: its cells round his head are an armour piece on the head ("hat_wizard_<identity>", Fighter._add_armor:
##   a cosmetic piece, whose coarse tiles are never drawn). The first of its plates a blow knocks off takes the whole
##   hat off his head: it flies as a body of its own, the way the blow drove his head, and lies where it falls. A hard
##   blow on his head anywhere (wizard.hat_blow_dmg of hurt or more: under the brim, on the face) knocks it off too,
##   as does a jolt to his head (its speed changed by wizard.hat_jolt_mps in one step: a fall on his head).

const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
const Gag := preload("res://scripts/duel/social_gag.gd")
const FELT_KIND := 8          # (voxel_body.gdshader: fur and hide, matte, as the robe's cloth)

var f: Fighter
var head: VoxelPart
var ad: Dictionary = {}       # the hat's plates (Fighter's armour record)
var mi: MultiMeshInstance3D
var flown := false
var body_: RigidBody3D
var cell_count := 0
var _middle := Vector3.ZERO    # the flown hat's middle, its body's frame
var top_local := 0.0          # the hat's tip, the head's frame (its highest cell's top)
var cell_xf: Array = []       # each cell's transform in the head's frame (what the multimesh draws; ClothLayout.of_hat)
var _was := Vector3.ZERO      # his head's velocity the step before (the jolt)
var _seen := false
var _struck := false          # a hard blow on his head this step (_on_hit): off it goes
var airy := false             # (social rooms, party.fun slow_hat) flown, it comes down as felt does: _air
var slips := false            # (social rooms, party.fun straight_hat) a push or a fall it stays on through leaves it sitting askew
var tilt := Vector2.ZERO:      # how it sits on his head, drawn only (rad: forward and back, to the side): a guest gets it with the pose
	set(v):
		tilt = v
		set_process(v != Vector2.ZERO or _tilted)
var _tilted := false
var still_t := 0.0            # (airy) how long it has lain still (s): a hat hanging at the top of its way has not come down
var _knock := 0.0             # the hardest jolt of this fall (m/s in a step)
var hold_t := 0.0             # (ORDAN, Knockback: a rock tilts the hat, never knocks it off) the jolt test is off this long


## The hat of `identity` drawn on wizard `w`'s head (WizardLook.dress), in `felt` and `band` colours.
static func put_on(w: Node, identity: String, felt: Color, band: Color) -> WizardHat:
	var fi: Fighter = w.get("f")
	if fi == null or fi.head == null:
		return null
	var t := FineHead.giant_template("wizard_" + identity)
	var hat_d = t.get("hat")
	if not (hat_d is Dictionary):
		return null
	var h := WizardHat.new()
	h.name = "Hat"
	h.f = fi
	h.head = fi.head
	h.process_priority = 1   # (after the head's own drawing)
	h.set_process(false)
	w.add_child(h)
	h._draw(hat_d, felt, band)
	fi.hit_taken.connect(h._on_hit)
	for a in fi.head.get_meta("armor", []):
		if String(a.id) == WizardLook.hat_id(identity):
			h.ad = a
			# (Its coarse tiles are never drawn: the hat is these fine cells.)
			if a.get("node") != null and is_instance_valid(a.node):
				WizardLook.mask_coarse_mesh(a.node as VisualInstance3D)
	return h


func _draw(hat_d: Dictionary, felt: Color, band: Color) -> void:
	var p := head
	var cells: Array = hat_d.cells
	var n := cells.size()
	cell_count = n
	var res := 3
	var vox := p.vf * p.part_scale
	var fsz := vox / float(res)
	var half := Vector3(p.grid) * vox * 0.5
	var pivot := Vector3(0.0, half.y, 0.0)
	var hs := FineBody.head_scale(String(f.get_meta("build", "")))
	var sc := Vector3(Tuning.f("wizard.hat_scale_x"), Tuning.f("wizard.hat_scale_yz"), Tuning.f("wizard.hat_scale_yz"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * fsz * Tuning.f("wizard.hat_cell_overlap")
	bm.material = FineHead.material()
	mm.mesh = bm
	mm.instance_count = n
	var cols := [felt, band, felt.darkened(Tuning.f("wizard.hat_inner_darken"))]
	var at := PackedInt32Array()
	at.resize(n * 3)
	var own := PackedColorArray()
	own.resize(n)
	top_local = -INF
	for s in n:
		var c: Array = cells[s]
		var lp := (Vector3(float(c[0]), float(c[1]), float(c[2])) + Vector3(0.5, 0.5, 0.5)) * fsz - half
		var tr := Transform3D(Basis().scaled(sc * hs), pivot + (lp * sc - pivot) * hs)
		top_local = maxf(top_local, tr.origin.y + fsz * hs * 0.5)
		mm.set_instance_transform(s, tr)
		cell_xf.append(tr)
		var col: Color = cols[clampi(int(c[3]), 0, 2)]
		var k := float(c[4])
		own[s] = Color(col.r * k, col.g * k, col.b * k)
		mm.set_instance_custom_data(s, VoxelPart.kind_data(FELT_KIND, int(c[5]), 0))
		at[s * 3] = int(c[0])
		at[s * 3 + 1] = int(c[1])
		at[s * 3 + 2] = int(c[2])
	var skin: ShaderMaterial = null
	if FineSmooth.live():
		var sol: Dictionary = FineSmooth.solid(at, PackedInt32Array(), res, true)
		var light: Dictionary = FineSmooth.blurred(sol, FineSmooth.HEAD_REACH)
		var na: PackedFloat32Array = FineSmooth.ways(at, light)
		for s in n:
			own[s].a = na[s]
		if FineSmooth.skinned():
			skin = FineSmooth.skin(FineSmooth.corners(at, sol, FineSmooth.blurred(sol, FineSmooth.HEAD_GEO_REACH), light), FineHead.material())
	for s in n:
		mm.set_instance_color(s, own[s])
	mi = MultiMeshInstance3D.new()
	mi.name = "HatCells"
	mi.multimesh = mm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	var ext := Vector3(half.x * 2.0, half.y * Tuning.f("wizard.hat_box_height_k"), half.z * Tuning.f("wizard.hat_box_depth_k"))
	mi.custom_aabb = AABB(-ext, ext * 2.0)
	mm.custom_aabb = mi.custom_aabb
	if skin != null:
		mi.material_override = skin
	p.add_child(mi)
	p.draw_with.append(mi)
	mi.global_transform = p.global_transform


## The hat's tip in the world (on his head or flown).
func tip_world() -> Vector3:
	if mi == null or not is_instance_valid(mi):
		return global_position
	return mi.global_transform * Vector3(0.0, top_local, 0.0)


func _physics_process(dt: float) -> void:
	if airy:
		_air(dt)
	if flown or ad.is_empty() or head == null or not is_instance_valid(head):
		return
	var gone: bool = int(ad.get("alive", 0)) < (ad.on as PackedByteArray).size() or head.severed or head.missing
	var v := head.linear_velocity
	if slips:
		_slip(v - _was if _seen else Vector3.ZERO)
	if hold_t > 0.0:
		hold_t = maxf(0.0, hold_t - dt)
		_was = v   # (a rock's snap: the hat tilts with his head and stays on)
		_struck = false   # (a rock on his head too: its blow is no hat-blow)
	if _struck or (_seen and hold_t <= 0.0 and (v - _was).length() > Tuning.f("wizard.hat_jolt_mps")):
		gone = true
	_was = v
	_seen = true
	if gone:
		fly()


## His head stopped and the hat went on a little: it sits the way the hardest jolt of the fall or the push threw it (party.hat_askew:
## the least jolt, the most degrees). Straight again only by his own hand (HatGesture).
func _slip(jolt: Vector3) -> void:
	if f.state != "down" and f.push_t <= 0.0:
		_knock = 0.0
		return
	var ask: Array = Tuning.arr("party.hat_askew")
	var hard := jolt.length()
	if hard < float(ask[0]) or hard <= _knock:
		return
	_knock = hard
	var way := head.global_transform.basis.orthonormalized().inverse() * -jolt
	var flat := Vector2(way.z, -way.x)
	if flat.length() > 0.05:
		# (thrown straight back or forward it would be seen by nobody before him: it goes over one ear as well)
		flat = flat.normalized()
		flat.y = maxf(absf(flat.y), 0.6) * (-1.0 if flat.y < 0.0 else 1.0)
		tilt = flat.normalized() * deg_to_rad(float(ask[1]))


## Drawn where his head is drawn (VoxelPart.draw_with), turned about the middle of the brim.
func _process(_dt: float) -> void:
	_tilted = tilt != Vector2.ZERO
	if flown or mi == null or not is_instance_valid(mi) or not is_instance_valid(head) or has_meta(&"hood_owner"):
		return
	var on: Transform3D = head.mmi.global_transform if is_instance_valid(head.mmi) else head.global_transform
	var brim := Vector3(0.0, head.half_ext.y, 0.0)
	mi.global_transform = on * Transform3D(Basis.IDENTITY, brim) * Transform3D(Basis(Vector3.RIGHT, tilt.x) * Basis(Vector3.BACK, tilt.y), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -brim)
	if not _tilted:
		set_process(false)


func _on_hit(_fi: Fighter, res: Dictionary) -> void:
	if not flown and String(res.get("part_name", "")) == "head" and float(res.get("dmg", 0.0)) >= Tuning.f("wizard.hat_blow_dmg"):
		_struck = true


## Off his head: the plates left on him knocked off quietly (the hat is one piece), the drawing handed to a body of
## its own that flies the way the blow drove his head, spinning a little, and lies where it falls.
func fly() -> void:
	if flown:
		return
	flown = true
	var v := Vector3.ZERO
	if head != null and is_instance_valid(head):
		v = head.linear_velocity
		for ci in (ad.on as PackedByteArray).size():
			if ad.on[ci] == 1:
				f._knock_plate(head, ad, ci, v, 0.0, false)
		head.draw_with.erase(mi)
	if mi == null or not is_instance_valid(mi):
		return
	var at := mi.global_transform
	# Discard only a transient shoulder roll when converting the hat to
	# a rigid body. Leave ordinary impacts and headless physics unchanged.
	if is_instance_valid(head) and f.rock_roll != Vector3.ZERO and f.reel_tilt_t > 0.0 and DisplayServer.get_name() != "headless":
		at = head.global_transform
	body_ = RigidBody3D.new()
	body_.name = "FlyingHat"
	body_.mass = Tuning.f("wizard.hat_mass_kg")
	# (Felt that lies about, like any piece knocked off him: a body left on the engine's own layer 1 is the world, and the lens, the aim
	# and every spell's sight took his flying hat for a wall.)
	body_.collision_layer = VoxelPart.LAYER_DEBRIS
	body_.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS | Breakable.LAYER_RUBBLE
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = Tuning.f("wizard.hat_body_radius_m")
	cyl.height = Tuning.f("wizard.hat_body_height_m")
	shape.shape = cyl
	shape.position = Vector3(0.0, head.half_ext.y + cyl.height * 0.5, 0.0) if head != null and is_instance_valid(head) else Vector3.ZERO
	body_.add_child(shape)
	_middle = shape.position
	airy = Gag.on("slow_hat", self)
	body_.set_meta(&"middle", _middle)
	# (Into the scene that holds him - the courtyard, the arena - and so gone with it: left at the tree's root, a hat
	# outlived its round, lay at the next round's wizard's feet and moved him; the same blows came out a voxel apart.)
	var w := get_parent()
	var world: Node = w.get_parent() if w != null and w.get_parent() != null else (get_tree().current_scene if get_tree().current_scene != null else get_tree().root)
	world.add_child(body_)
	body_.global_transform = Transform3D(at.basis.orthonormalized() * f.grown, at.origin)
	mi.get_parent().remove_child(mi)
	body_.add_child(mi)
	mi.top_level = false
	mi.transform = Transform3D(at.basis.orthonormalized().inverse() * at.basis / f.grown, Vector3.ZERO)
	var up := Tuning.f("wizard.hat_fly_up_mps")
	# (Knocked back off his brow: the way his face looks, behind him.)
	var back := -(at.basis.orthonormalized() * Vector3(0.0, 0.0, 1.0))
	back.y = 0.0
	body_.linear_velocity = v * Tuning.f("wizard.hat_fly_share") + Vector3.UP * up + back.normalized() * Tuning.f("wizard.hat_fly_back_mps")
	body_.angular_velocity = Vector3(v.z, 0.0, -v.x).normalized() * Tuning.f("wizard.hat_fly_spin") if v.length() > 0.01 else Vector3(1.0, 0.0, 0.0) * Tuning.f("wizard.hat_fly_spin")
	# (Once it is clear of his head, it never props him up: a 0.25 kg felt hat he was thrown down onto heaved his trunk up at
	# 2 m/s. He lies on it, it does not lift him.)
	if airy:
		_clear_wearer()   # (it hangs about him: it never touches him at all)
		return
	get_tree().create_timer(Tuning.f("wizard.hat_clear_s"), true, true).timeout.connect(_clear_wearer)


## A wide felt brim takes much air and a tip next to none (party.hat_air), so brim down is how it comes to hang, and as it
## swings the brim's push goes sideways with it: it rocks down, left and right, each time its own way. No axis gives back
## more than half of what it moves with in a step.
func _air(dt: float) -> void:
	if not is_instance_valid(body_) or body_.freeze or not body_.is_inside_tree():
		return
	var v := body_.linear_velocity
	var speed := v.length()
	still_t = still_t + dt if body_.sleeping or speed < 0.25 else 0.0
	if speed < 0.1:
		return
	var air: Dictionary = Tuning.value("party.hat_air")
	var tip := body_.global_transform.basis.y.normalized()
	var along := v.dot(tip)
	var side := v - tip * along
	var most := 0.5 * body_.mass / dt
	var push := -tip * along * minf(most, speed * float(air.brim if along < 0.0 else air.tip)) - side * minf(most, speed * float(air.side))
	body_.apply_force(push, body_.global_transform.basis * _middle + tip * float(air.over_m))
	var w := body_.angular_velocity
	body_.apply_torque(-w * minf(w.length() * float(air.spin), 0.5 * float(air.spin_most)))


func _clear_wearer() -> void:
	if is_instance_valid(body_) and is_instance_valid(f):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p):
				body_.add_collision_exception_with(p)

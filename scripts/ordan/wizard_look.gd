class_name WizardLook
extends RefCounted
## THE ONE PLACE FOR THE WIZARD'S LOOK (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים" and "לא מרובעים, ולא גלדיאטורים";
## CLAUDE.md: never blocky, never a gladiator). Everything here is drawing only: Wizard (scripts/ordan/wizard.gd) builds
## Wrecksmith's whole body (flesh, bones, organs) and always draws it in Physique "human" (FineBody / FineHead /
## FineSmooth); this file says WHO is drawn. Nothing here adds, removes or moves a voxel, an organ, a bone or a collider.
##
## A wizard is one of the identities of data/wizard_identities.json (the adept, the scholar, the master), each:
## - a body of its own, robe and all (tools/gen_wizard_body.py -> data/wizard_body.json): slender, no muscle drawn, the
##   robe as fine cloth voxels over him (fitted at the chest, sloped at the shoulders, a skirt falling loose to the shins,
##   wide bell sleeves, a sash, a collar, trim) and soft boots. His robe's colour is his own (FineBody.variant);
## - a head of its own (tools/gen_wizard_head.py -> data/fine_head_wizard_<identity>.json): an original face, his hair,
##   his beard; never the gladiator's head;
## - his hat (WizardHat): a tall pointed hat over that head, a plate that flies off on a hard blow.
## What a wound opens under the robe is the naked wizard's skin, fat, flesh and bone (the generator's `sub`): never hollow.
##
## Hooks Wizard calls, in order:
##   prepare(w)         before Fighter.build: his own head (Physique.head_of reads it), his skin
##   build_of(w)        -> String   the FineBody build to draw him in (Fighter.build opts "build")
##   kit(w)             -> Array    Data.armor ids he wears (his hat's plates: Fighter._add_armor)
##   dress(w)           after Fighter.build: his hat and his hands drawn
##   hands_live(w)      each frame: a hand drawn only while the flesh it is drawn over is there

const FILE := "res://data/wizard_identities.json"
const LargeHand := preload("res://scripts/ordan/large_hand.gd")
## Palette slots of the wizard builds (tools/gen_wizard_body.py P_*: a cell's paint - 1) that take his robe's colour.
const SLOT_ROBE := 1
const SLOT_LINING := 2
const LINING_K := 0.55        # (the generator's own: the lining is the robe this much as bright)
const SLOT_INSIDE := 8
const SLOT_TRIM := 3
const SLOT_SASH := 4
const SLOT_BOOT := 6
const SLOT_BOOT_SOLE := 7
const LEATHER_KIND := 2
const INSIDE_K := 0.42        # (the generator's own: the inside of a sleeve, in its shadow)
const CLOTH_KIND := 8

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var fa := FileAccess.open(FILE, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(fa.get_as_text()) if fa != null else null
		_data = parsed if parsed is Dictionary else {"order": [], "identities": {}}
	return _data


## The identities, in their order (the adept, the scholar, the master).
static func identities() -> Array:
	return data().get("order", [])


static func identity(id: String) -> Dictionary:
	return (data().get("identities", {}) as Dictionary).get(id, {})


## The fine model replaces a coarse mesh, but its owner still needs the
## visibility flag (SwingTrail reads it on the wand). Hide first so Forward+
## removes light pairs under the old layer mask before it becomes zero.
static func mask_coarse_mesh(mesh: VisualInstance3D) -> void:
	var drawn := mesh.visible
	mesh.hide()
	mesh.layers = 0
	mesh.visible = drawn


static func hex(h: String) -> Color:
	return Color.html(h)


static func _id_of(w: Node) -> String:
	var id := String(w.get("identity"))
	return id if identity(id).size() > 0 else String(identities()[0])


## The preset an identity is (the maker's presets: data/wizard_options.json).
const PRESETS := {"adept": "apprentice", "scholar": "scholar", "master": "old_master"}


static func preset_of(identity_: String) -> String:
	return String(PRESETS.get(identity_, "apprentice"))


## His designed look (LookData), or {} for a wizard drawn as his identity always was (bots, tests).
static func look_of(w: Node) -> Dictionary:
	var l: Variant = w.get("look")
	return l if l is Dictionary else {}


## The head file he wears (data/fine_head_wizard_<id>.json): his look's face, or his identity's.
static func head_of(w: Node) -> String:
	var l := look_of(w)
	return LookData.head_id(l) if not l.is_empty() else _id_of(w)


## The hat he wears: his look's, or his identity's.
static func hat_of(w: Node) -> String:
	var l := look_of(w)
	return LookData.hat_id(l) if not l.is_empty() else _id_of(w)


## His own head, and his skin's colour, set before his body is built (Fighter.build reads both).
static func prepare(w: Node) -> void:
	var fi: Fighter = w.get("f")
	fi.set_meta("own_head", "wizard_" + head_of(w))
	# Locked to the detailed look (Physique.dress honours it on every redress: an Options change, low graphics).
	fi.set_meta("physique_only", Wizard.PHYSIQUE)
	var tint := head_tint(look_of(w))
	if not tint.is_empty():
		fi.set_meta("head_tint", tint)


## The head's cells moved from the face's own colours to the look's (FineHead.retint), {} for an identity's own.
static func head_tint(l: Dictionary) -> Dictionary:
	if l.is_empty():
		return {}
	var base := LookData.face_base(l)
	if base.is_empty():
		return {}
	var hair := LookData.color("hair_c", String(l.hair_c), l)
	var beard := LookData.color("beard_c", String(l.beard_c), l)
	# (A face whose long hair hangs below the beard row: that hair is hers, its colour the hair's whatever beard_c is.)
	if bool(LookData.shape("face", String(l.get("face", ""))).get("hair_below", false)):
		beard = hair
	return {"skin_from": hex(String(base.skin)), "skin_to": LookData.color("skin", String(l.skin)),
		"hair_from": hex(String(base.hair)), "hair_to": hair,
		"beard_from": hex(String(base.beard)), "beard_to": beard,
		"brows_from": hex(String(base.brows)), "brows_to": hair.darkened(Tuning.f("look.brow_darken")),
		"iris_from": hex(String(base.iris)), "iris_to": LookData.color("iris", String(l.iris)),
		"beard_below": Tuning.f("look.beard_row")}


static func skin_color(w: Node) -> Color:
	var l := look_of(w)
	if not l.is_empty():
		return LookData.color("skin", String(l.skin))
	return hex(String(identity(_id_of(w)).get("skin_hex", "#d8b49a")))


static func skin_of(w: Node) -> int:
	return int(skin_color(w).to_rgba32() >> 8)


## The build he is drawn in: his identity's, in his robe's colour (w.robe); a designed look's palette whole (robe, its
## lining inside, trim, sash, boots: every colour a palette slot, so the clothes layer tears, burns and soaks them).
static func build_of(w: Node) -> String:
	var robe_: Color = w.get("robe")
	var l := look_of(w)
	if l.is_empty():
		var pal := {
			SLOT_ROBE: [robe_.r, robe_.g, robe_.b, CLOTH_KIND, 0],
			SLOT_LINING: [robe_.r * LINING_K, robe_.g * LINING_K, robe_.b * LINING_K, CLOTH_KIND, 0],
			SLOT_INSIDE: [robe_.r * INSIDE_K, robe_.g * INSIDE_K, robe_.b * INSIDE_K, CLOTH_KIND, 0],
		}
		return FineBody.variant(_id_of(w), pal)
	return FineBody.variant(_id_of(w), look_palette(l))


## A designed look's palette slots (tools/gen_wizard_body.py P_*): the lining swatch is the inside of the cloth, graded
## darker inward (spec 4.6: x look.lining_lip_k at the lip, x look.lining_deep_k deep in a sleeve).
static func look_palette(l: Dictionary) -> Dictionary:
	var robe_ := LookData.color("robe", String(l.robe))
	var lin := LookData.color("lining", String(l.lining))
	var trim := LookData.color("trim", String(l.trim))
	var sash := LookData.color("sash", String(l.sash))
	var boots := LookData.color("boots", String(l.boots))
	var lip := Tuning.f("look.lining_lip_k")
	var deep := Tuning.f("look.lining_deep_k")
	var sole := Tuning.f("look.boot_sole_k")
	return {
		SLOT_ROBE: [robe_.r, robe_.g, robe_.b, CLOTH_KIND, 0],
		SLOT_LINING: [lin.r * lip, lin.g * lip, lin.b * lip, CLOTH_KIND, 0],
		SLOT_TRIM: [trim.r, trim.g, trim.b, CLOTH_KIND, 0],
		SLOT_SASH: [sash.r, sash.g, sash.b, CLOTH_KIND, 0],
		SLOT_BOOT: [boots.r, boots.g, boots.b, LEATHER_KIND, 0],
		SLOT_BOOT_SOLE: [boots.r * sole, boots.g * sole, boots.b * sole, LEATHER_KIND, 0],
		SLOT_INSIDE: [lin.r * deep, lin.g * deep, lin.b * deep, CLOTH_KIND, 0],
	}


static func hat_id(id: String) -> String:
	return "hat_wizard_" + id


## His hat's plates, put in Data.armor once (the head's coarse cells it covers: tools/gen_wizard_head.py "plates").
## A hat_ piece: cosmetic (Fighter._cosmetic: it stops nothing, weighs nothing), but knocked off by a blow as a plate is.
static func kit(w: Node) -> Array:
	var id := hat_of(w)
	var hid := hat_id(id)
	if not Data.armor.has(hid):
		var t := FineHead.giant_template("wizard_" + id)
		var plates: Array = (t.get("hat", {}) as Dictionary).get("plates", [])
		if plates.is_empty():
			return []
		Data.armor[hid] = {"name": "Pointed hat", "mat": "leather", "color": hat_color(w).to_rgba32() >> 8, "parts": {"head": plates}}
	return [hid]


## The hat's felt: the robe's colour, darker (docs/style: the hat is the robe's).
static func hat_color(w: Node) -> Color:
	var robe_: Color = w.get("robe")
	var l := look_of(w)
	if not l.is_empty():
		robe_ = LookData.color("felt", String(l.felt), l)
	return robe_.darkened(Tuning.f("wizard.hat_darken"))


static func band_color(w: Node) -> Color:
	var l := look_of(w)
	if not l.is_empty():
		return LookData.color("band", String(l.band), l)
	return hex(String((identity(_id_of(w)).get("hat", {}) as Dictionary).get("band_hex", "#8f8a76")))


static func dress(w: Node) -> void:
	var h := WizardHat.put_on(w, hat_of(w), hat_color(w), band_color(w))
	w.set("hat", h)
	w.set("hands", put_hands(w))


## His hands drawn smooth, with fingers (the lead's review: hands with fingers, never mittens, no fist at rest): at a
## fine cell (1.4 cm) a hand's fingers run together into a ball, so each hand is drawn over its forearm's cells as
## the generator shaped it (the build's "hands": a palm, four fingers and a thumb, capsules in the forearm's frame;
## the right hand's fingers round the wand, the left one open). The fine cells under it, a little slimmer, are its
## flesh and bone (a wound, a burn, a cut-off hand are theirs). Drawing only. {side: MeshInstance3D}
static func put_hands(w: Node) -> Dictionary:
	var out := {}
	var fi: Fighter = w.get("f")
	if fi == null or DisplayServer.get_name() == "headless":
		return out
	var id := _id_of(w)
	var b: Dictionary = (FineBody.for_build(id).get("builds", {}) as Dictionary).get(id, {})
	var hd: Dictionary = b.get("hands", {})
	var mat := StandardMaterial3D.new()
	mat.albedo_color = skin_color(w)
	mat.roughness = Tuning.f("wizard.hand_roughness")
	var sides := Tuning.i("wizard.hand_sides")
	for side in ["R", "L"]:
		var fo: VoxelPart = fi.arm[side].fore
		if fo == null or not hd.has(side):
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Hand" + side
		mi.mesh = _hand_mesh(hd[side], fo.part_scale, sides)
		mi.material_override = mat
		mi.top_level = true
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		fo.add_child(mi)
		fo.draw_with.append(mi)
		mi.global_transform = fo.global_transform
		mi.set_meta("wrist", Vector3(0.0, Tuning.f("wizard.wrist_y_m"), 0.0) * fo.part_scale)
		mi.set_meta("hand_at", ((Vector3(hd[side][0][0], hd[side][0][1], hd[side][0][2]) + Vector3(hd[side][0][3], hd[side][0][4], hd[side][0][5])) * 0.5) * fo.part_scale)
		out[side] = mi
	return out


static func _hand_mesh(rows: Array, size: float, sides: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in rows:
		_capsule(st, Vector3(c[0], c[1], c[2]) * size, Vector3(c[3], c[4], c[5]) * size, float(c[6]) * size, float(c[7]) * size, sides)
	st.generate_normals()
	return st.commit()


## A tapered capsule from `a` (radius ra) to `b` (radius rb) into `st`: a cone's side and a ball at each end.
static func _capsule(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	var ax := b - a
	var ln := ax.length()
	if ln < 1e-5:
		return
	var y := ax / ln
	var basis := Basis(y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized(), y, Vector3.ZERO)
	basis.z = basis.x.cross(y).normalized()
	var cyl := CylinderMesh.new()
	cyl.height = ln
	cyl.bottom_radius = ra
	cyl.top_radius = rb
	cyl.radial_segments = sides
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	st.append_from(cyl, 0, Transform3D(basis, (a + b) * 0.5))
	for e: Array in [[a, ra], [b, rb]]:
		var sp := SphereMesh.new()
		sp.radius = float(e[1])
		sp.height = float(e[1]) * 2.0
		sp.radial_segments = sides
		sp.rings = maxi(4, sides / 2)
		st.append_from(sp, 0, Transform3D(Basis(), e[0]))


## A raised hand's wide sleeve slides down to the elbow (HatGesture; drawing only): `k` 0..1 how far, under 0 the left arm, over 0
## the right one, 0 both as they hang; `left`: the left one as well. The arm that comes bare is drawn as his hand is, over the flesh that is there.
static func sleeves_back(w: Node, k: float, left := 0.0) -> void:
	var fi: Fighter = w.get("f")
	var hs: Dictionary = w.get("hands")
	if fi == null or hs.is_empty():
		return
	for side: String in hs:
		var on := k if side == "R" else maxf(-k, left)
		var hand: MeshInstance3D = hs[side]
		var fo: VoxelPart = fi.arm[side].fore
		if not is_instance_valid(hand) or fo == null or not is_instance_valid(fo) or not (fo.fine.get("mi") is GeometryInstance3D):
			continue
		var bare := hand.get_node_or_null("Bare") as MeshInstance3D
		if on <= 0.001 or fo.severed or fo.missing:
			if bare != null and bare.visible:
				bare.visible = false
				bare.transform = Transform3D.IDENTITY
				_slide(fo, Vector4.ZERO, Vector4.ZERO)
			continue
		var wrist: Vector3 = hand.get_meta("wrist")
		if bare == null:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_capsule(st, wrist, fo.ca, float(Tuning.arr("wizard.bare_arm_m")[0]) * fo.part_scale, float(Tuning.arr("wizard.bare_arm_m")[1]) * fo.part_scale, Tuning.i("wizard.hand_sides"))
			st.generate_normals()
			bare = MeshInstance3D.new()
			bare.name = "Bare"
			bare.mesh = st.commit()
			bare.material_override = hand.material_override
			hand.add_child(bare)
		bare.visible = true
		if bare.has_meta("bent"):   # (as the forearm is drawn, before it is bent over again)
			bare.remove_meta("bent")
			bare.transform = Transform3D.IDENTITY
			hand.global_transform = fo.mmi.global_transform if is_instance_valid(fo.mmi) else fo.global_transform
		var elbow := hand.global_transform * fo.ca
		var out := (hand.global_transform * wrist - elbow).normalized()
		_slide(fo, Vector4(elbow.x, elbow.y, elbow.z, -on * Tuning.f("wizard.sleeve_back")),
			Vector4(out.x, out.y, out.z, float(Tuning.arr("wizard.bare_arm_m")[2]) * fo.part_scale * fi.grown))
		if w.get("hat") != null and is_instance_valid(w.hat) and w.hat.flown:
			palm_down(fi, side, hand, bare, on)


## Off his feet (held, thrown, falling) his wide sleeves hang as he does: of a hand that is over its elbow the sleeve falls back to the
## elbow, and hand and arm are seen; standing up round the hand it was a bulb on a stalk, a second head. Read off the pose alone,
## so a guest sees the same. Each frame; drawing only.
static func sleeves_fall(w: Node, dt: float) -> void:
	var fi: Fighter = w.get("f")
	if fi == null or (w.get("hands") as Dictionary).is_empty():
		return
	var was: Vector2 = w.get_meta(&"sleeves_fall", Vector2.ZERO)   # (right, left)
	var to := Vector2.ZERO
	if fi.state != "stand":
		var from := Tuning.arr("wizard.sleeve_fall")
		for i in 2:
			var fo: VoxelPart = fi.arm["RL"[i]].fore
			if fo != null and is_instance_valid(fo) and not fo.severed and not fo.missing:
				to[i] = smoothstep(float(from[0]), float(from[1]), -fo.global_basis.y.normalized().y)
	if was == Vector2.ZERO and to == Vector2.ZERO:
		return   # (the sleeves are somebody else's: HatGesture)
	var now := was.move_toward(to, dt / Tuning.f("wizard.sleeve_fall_s"))
	w.set_meta(&"sleeves_fall", now)
	sleeves_back(w, now.x, now.y)


## The forearm's drawing told of it, and past a break the far half's own (FineBody.dangle_on): that half of the sleeve stayed up alone.
static func _slide(fo: VoxelPart, at: Vector4, dir: Vector4) -> void:
	for key: String in ["mi", "far_mi"]:
		var skin: Variant = fo.fine.get(key)
		if is_instance_valid(skin):
			(skin as GeometryInstance3D).set_instance_shader_parameter(&"joint_at", at)
			(skin as GeometryInstance3D).set_instance_shader_parameter(&"joint_dir", dir)


static func wrist_world(fi: Fighter, side: String) -> Vector3:
	var fo: VoxelPart = fi.arm[side].fore
	return fo.global_transform * (Vector3(0.0, Tuning.f("wizard.wrist_y_m"), 0.0) * fo.part_scale)


## A bare hand by the crown of his bare head lies down flat on it, bent at the wrist (drawing only; the forearm stays where it
## is): the fingers over the crown, the palm to it, the more the nearer the wrist is. wizard.palm_down_m: [all the way, not yet].
static func palm_down(fi: Fighter, side: String, hand: MeshInstance3D, bare: MeshInstance3D, k: float) -> void:
	if fi.head == null or not is_instance_valid(fi.head) or fi.head.severed or fi.head.missing:
		return
	var as_is := hand.global_transform
	var wrist := as_is * (hand.get_meta("wrist") as Vector3)
	var on: Transform3D = fi.head.mmi.global_transform if is_instance_valid(fi.head.mmi) else fi.head.global_transform
	var top := on * Vector3(0.0, fi.head.half_ext.y, 0.0)
	var near := Tuning.arr("wizard.palm_down_m")
	k *= 1.0 - smoothstep(float(near[0]) * fi.S, float(near[1]) * fi.S, wrist.distance_to(top))
	var up := on.basis.y.normalized()
	var over := (top - wrist).slide(up)
	if k <= 0.001 or over.length() < 0.01:
		return
	over = over.normalized()
	var x := -up if side == "R" else up   # (the palm looks along the forearm's +x on the right, -x on the left)
	var want := Basis(x, -over, x.cross(-over))
	var turn := (want * as_is.basis.orthonormalized().inverse()).get_rotation_quaternion()
	turn = Quaternion.IDENTITY.slerp(turn, k)
	hand.global_transform = Transform3D(Basis(turn), wrist - turn * wrist) * as_is
	bare.global_transform = as_is
	bare.set_meta("bent", true)


## Each frame: a hand drawn only while its forearm is there and the flesh under the hand is (a hand burnt or cut away
## is the cells' own, never a drawn hand over nothing).
static func hands_live(w: Node) -> void:
	var hs: Dictionary = w.get("hands")
	var fi: Fighter = w.get("f")
	if hs.is_empty() or fi == null:
		return
	for side in hs:
		var mi: MeshInstance3D = hs[side]
		if not is_instance_valid(mi):
			continue
		var fo: VoxelPart = fi.arm[side].fore
		var on := fo != null and is_instance_valid(fo) and not fo.missing and fo.is_inside_tree()
		if on:
			var at: Vector3 = mi.get_meta("hand_at")
			var vox := fo.vf * fo.part_scale
			var j := fo._cell(floori(at.x / vox + float(fo.grid.x) * 0.5), floori(at.y / vox + float(fo.grid.y) * 0.5), floori(at.z / vox + float(fo.grid.z) * 0.5))
			on = j < 0 or fo.alive[j] != 0
		mi.visible = on
		_large(w, fi, side, mi)


## A hand made larger than his own (GrowingWizard.hand): a finer model of it (LargeHand) about its wrist; the one his size is not drawn under it.
static func _large(w: Node, fi: Fighter, side: String, mi: MeshInstance3D) -> void:
	var big := mi.get_node_or_null("Large") as Node3D
	var now: bool = fi.growing != null and fi.growing.hands.has(side)
	if not now and not mi.has_meta("large_k"):
		if big != null:
			mi.mesh = big.get_meta("own")
			big.free()
		return
	if big == null:
		big = _large_model(w, side, mi)
	if big == null:
		return      # (a few frames, and he is hardly larger yet: his own hand is drawn)
	var curl: PackedFloat32Array = big.get_meta("curl")
	if now:
		curl = fi.growing.hands[side].curl
	else:       # (a guest's, or one that lies cut off)
		LargeHand.bend(curl, String(mi.get_meta("large_pose", "rest")), mi.get_process_delta_time())
		big.set_meta("curl", curl)
	LargeHand.put(big, curl)
	var k := float(mi.get_meta("large_k")) if not now else float(fi.growing.hands[side].k)
	_lay_large(big, fi, side, mi, k)


## The model in the place of his own hand, or null while it is not made yet.
static func _large_model(w: Node, side: String, mi: MeshInstance3D) -> Node3D:
	var skin := skin_color(w)
	var deep: Array = Tuning.value("growing.hand").skin_k
	skin = Color(skin.r * float(deep[0]), skin.g * float(deep[1]), skin.b * float(deep[2]))
	if not LargeHand.ready(skin):
		return null
	var big := LargeHand.make(skin, side)
	big.set_meta("own", mi.mesh)
	big.set_meta("curl", LargeHand.curl("rest"))
	mi.add_child(big)
	mi.mesh = null
	return big


## (It comes out of his own, which is slimmer: no step in the first moment.)
static func _lay_large(big: Node3D, fi: Fighter, side: String, mi: MeshInstance3D, k: float) -> void:
	var size := k * (fi.arm[side].fore as VoxelPart).part_scale * lerpf(0.86, 1.0, clampf(k - 1.0, 0.0, 1.0))
	big.transform = Transform3D(Basis() * size, mi.get_meta("wrist"))


## His hand as it was at some moment of the match that is looked at again (ReplayStage), whatever it is now: `k` times its size, its fingers so.
static func hand_was(w: Node, side: String, k: float, pose: String) -> void:
	var fi: Fighter = w.get("f")
	var mi := (w.get("hands") as Dictionary).get(side) as MeshInstance3D
	if fi == null or not is_instance_valid(mi):
		return
	var big := mi.get_node_or_null("Large") as Node3D
	if k <= 1.01:
		if big != null:
			mi.mesh = big.get_meta("own")
			big.free()
		return
	if big == null:
		big = _large_model(w, side, mi)
	if big != null:
		LargeHand.put(big, LargeHand.curl(pose))
		_lay_large(big, fi, side, mi, k)

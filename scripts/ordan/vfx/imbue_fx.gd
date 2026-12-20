extends NovaFx
## Imbue shares AuraWrap's robe anchors, light pool, budget and fade clock.
## It has no Nova wave. The released glyph contracts into the selected carrier
## and paints a one-cell edge on its actual moving voxels (spell_vfx_bible 4.6).
## The supplied school, hand and item live on this cast only. No inventory edits.
const OWNER := &"ordan_imbue"
const AUTO := "auto"

var carrier := "body"
var item: Node3D
var glyph: Array = []
var body_rim: Array = []
var item_rim: Array = []
var _basis := Basis.IDENTITY
var _target := Vector3.ZERO


static func play(d: VfxDirector, opts: Dictionary) -> NovaFx:
	var w: Variant = opts.get("wizard")
	if not is_instance_valid(w) or not (w is Node3D) or not is_instance_valid(w.get("f")):
		return null
	var fx: Variant = load("res://scripts/ordan/vfx/imbue_fx.gd").new()
	if not fx._select(w, String(opts.get("imbue_target", AUTO))):
		fx.free()
		return null
	if w.has_meta(OWNER):
		var prior: Variant = w.get_meta(OWNER)
		if is_instance_valid(prior):
			prior.finish_now()
	w.set_meta(OWNER, fx)
	var o := opts.duplicate()
	o["aura"] = true
	o["hold_s"] = float(opts.get("hold_s", Tuning.f("spell.duration_s.imbue")))
	var idx := int(o.get("id", d._next_id))
	d._next_id = maxi(d._next_id, idx) + 1
	fx.setup(d, idx, o)
	d.add_child(fx)
	d.effects.append(fx)
	d.played += 1
	# Trials use CreatureSpells for their own contact. An unrestricted courtyard
	# uses the existing melee signal and does not gain a free area pulse.
	if not fx.draw_only and SolidLink.live() != null and o.get("imbue_spec") is SpellSpec:
		var gameplay: Variant = load("res://scripts/spells/duel_imbue.gd")
		gameplay.attach(w, fx, o.imbue_spec)
	return fx


func _select(w: Node3D, mode: String) -> bool:
	var held: Dictionary = w.get("f").get("weapons")
	var wand: Variant = w.get("_wand")
	var other: Node3D = null
	for hand: String in ["L", "R"]:
		var obj: Variant = held.get(hand)
		if is_instance_valid(obj) and obj != wand:
			other = obj
			break
	carrier = mode
	if mode == AUTO:
		carrier = "item" if other != null else "body"
	if carrier == "item":
		item = other
	elif carrier == "wand":
		item = wand if is_instance_valid(wand) and wand in held.values() else null
	elif carrier == "body":
		# A body mantle also shows a filament on the wand until it leaves
		# the hand. A wand-only charge ends when that actual wand is lost.
		if mode == AUTO and is_instance_valid(wand) and wand in held.values():
			item = wand
		return true
	return is_instance_valid(item)


func setup(d: VfxDirector, id_: int, o: Dictionary) -> void:
	super.setup(d, id_, o)
	form = "imbue"
	end_f = fire_f + maxi(1, roundi(hold_s * FPS))
	_target = contact_origin()
	_basis = SpellFx._basis_fwd(aim)
	glyph = VoxelShape.glyph_cells(school, glyph_m)
	set_meta("imbue_target", carrier)


func contact_origin() -> Vector3:
	if carrier != "body" and is_instance_valid(item) and item.is_inside_tree():
		return item.call("tip_world")
	if is_instance_valid(wizard) and is_instance_valid(wizard.get("f")):
		var torso: Variant = wizard.get("f").get("torso")
		if is_instance_valid(torso) and torso.is_inside_tree():
			return torso.global_position
	return _target


func attached() -> bool:
	if done or not is_instance_valid(wizard) or not wizard.is_inside_tree():
		return false
	var wearer: Variant = wizard.get("f")
	if not is_instance_valid(wearer) or not wearer.alive:
		return false
	if not is_instance_valid(item) or not item.is_inside_tree() or item not in wearer.weapons.values():
		item = null
		return carrier == "body"
	return true


func advance(dt: float, hold: bool, eye: Vector3) -> void:
	if not attached():
		finish_now()
		return
	origin = contact_origin()
	super.advance(dt, hold, eye)


func _nova_release() -> void:
	super._nova_release()
	shape.name = "ImbueRim"
	shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if carrier == "body":
		# These anchors retain the local position and normal of each chosen
		# robe cell, so the edge follows the sleeves as well as the torso.
		# The drawn folds and wide sleeves cover the coarse physics skin.
		# Place the effect two small cells outside it, in the part's own frame.
		var lift := VfxData.at("vfx.voxel_m", 0) * 2.0
		for cell: Array in anchors:
			cell[1] = (cell[1] as Vector3) + (cell[2] as Vector3) * lift
		body_rim = anchors.slice(0, anchors.size(), 2)
	if not is_instance_valid(item):
		return
	var cells: Array = item.get("vox")
	var vs := float(item.get("vs"))
	var step := maxi(1, ceili(float(cells.size()) / float(VfxData.dict("vfx.form.nova.aura").anchors)))
	for i in range(0, cells.size(), step):
		var v: Array = cells[i]
		var pos := Vector3(v[0], v[1], v[2]) * vs
		var dir := Vector3(pos.x, 0.0, pos.z).normalized()
		if dir.is_zero_approx():
			dir = Vector3.RIGHT if i % 2 == 0 else Vector3.LEFT
		item_rim.append([i, pos, dir])


func _aura_cubes(a: float) -> Array:
	var au := VfxData.dict("vfx.form.nova.aura")
	var u := clampf(a / float(au.wrap_frames), 0.0, 1.0)
	var fade := clampf((hold_s * FPS - a) / float(au.unwrap_frames), 0.0, 1.0)
	var g := NovaRing._ease(u) * fade
	_target = contact_origin()
	var out := []
	var edge := pal.color(school, "edge")
	var core := pal.color(school, "core")
	var v := VfxData.at("vfx.voxel_m", 0)
	var phase_ := a / FPS * TAU
	if u < 1.0:
		# A readable silhouette first, then a staggered collapse towards
		# chest, wand tip, or the held object. Never a new floor mark.
		for cell: Array in glyph:
			var q := clampf(1.0 - u * (1.4 - float(cell[1]) * 0.4), 0.0, 1.0)
			var p: Vector3 = cell[0]
			var plane := _basis * Vector3(p.x, -p.z, 0)
			var at := _target.lerp(from + plane, q)
			out.append(VoxelShape.cube(at, v * q * fade, core, 1.0, 0.0))
	if g > 0.0 and carrier == "body":
		if school != "blades":
			out = _idle(out, a, g)
		var cloth := pal.color(school, "body")
		for anchor: Array in body_rim:
			if not is_instance_valid(anchor[0]) or not anchor[0].is_inside_tree() or anchor[0].severed:
				continue
			var xf: Transform3D = anchor[0].global_transform
			var n := (xf.basis * (anchor[2] as Vector3)).normalized()
			var pos := xf * (anchor[1] as Vector3) + n * v
			var blink := 0.5 + 0.5 * sin(phase_ + float(anchor[4]) * TAU)
			out.append(VoxelShape.cube(pos, v * g, cloth.lerp(edge, blink), 0.6 + 0.5 * blink, 0.0))
			if school == "blades":
				out.append(VoxelShape.cube(pos + n * v, v * 0.75 * g, core, blink, 0.0))
		# The same short idle rides the upper seams. A front-on observer
		# still sees the school's motion above a raised wand or dark robe.
		var wearer: Variant = wizard.get("f")
		for side: String in ["R", "L"]:
			if is_instance_valid(item) and wearer.weapons.get(side) == item:
				continue
			var arm: Variant = wearer.by_name.get("upperArm" + side)
			if not is_instance_valid(arm) or arm.severed or arm.missing:
				continue
			var torso: Node3D = wearer.torso
			var right := torso.global_basis.x.normalized()
			var n := right if side == "L" else -right
			var at: Vector3 = arm.global_position + (n * 4.0 + torso.global_basis.y * 3.0) * v
			_school_idle(out, at, a, g, right)
	if g > 0.0 and is_instance_valid(item):
		var alive: PackedByteArray = item.get("alive")
		var sz := minf(v, float(item.get("vs"))) * g
		var xf := item.global_transform
		for cell: Array in item_rim:
			var i := int(cell[0])
			if i >= alive.size() or alive[i] == 0:
				continue
			var pos: Vector3 = xf * (cell[1] + cell[2] * sz)
			var q := fposmod(a / FPS + float(i) / float(item_rim.size()), 1.0)
			out.append(VoxelShape.cube(pos, sz, edge.lerp(core, q), 0.4 + q, 0.0))
			if i % 3 == 0:
				var offset := _drift(q, xf.basis, sz)
				out.append(VoxelShape.cube(pos + offset, sz * (1.0 - q), core, 1.0, 0.0))
		_school_idle(out, item.call("tip_world"), a, g, xf.basis.x.normalized())
	if _aura_light > 0:
		director.lights.move(_aura_light, _target)
		director.lights.set_dim(_aura_light, fade)
	return out


func _idle(out: Array, a: float, g: float) -> Array:
	var cubes := AuraWrap.draw(school, anchors, director.floor_y, a, g, k_size, VfxSeed.of(id, "imbue"), pal)
	var stride := maxi(1, ceili(float(cubes.size()) / float(maxi(1, anchors.size()))))
	for i in range(0, cubes.size(), stride):
		out.append(cubes[i])
	return out


# Give a foreshortened wand a silhouette as well as its one-voxel rim.
# Four short moving groups, at most 24 cubes. Even in the automatic mode
# these share the same MultiMesh as the robe and the item's coating.
func _school_idle(out: Array, centre: Vector3, a: float, g: float, right: Vector3) -> void:
	var body := pal.color(school, "body")
	var edge := pal.color(school, "edge")
	var v := VfxData.at("vfx.voxel_m", 0)
	var phase_ := TAU * a / FPS
	var radius := VfxData.at("vfx.size.orb_m", 0) * 0.5
	for j in 4:
		var t := float(j) * TAU / 4.0
		var spoke := Vector3(cos(t), sin(t), 0.0)
		var side := (float(j) - 1.5) * v * 1.5
		for i in 6:
			var q := float(i + 1) / 6.0
			var p := Vector3.ZERO
			var sz := v
			var col := body
			match school:
				"fire":
					var wave := sin(phase_ * 3.0 + t)
					p = right * (side + wave * v * q)
					p += Vector3.UP * q * radius * (1.7 + 0.6 * wave)
					sz *= 1.6 - q
					col = body.lerp(edge, q)
				"water":
					var drop := fposmod(a / FPS * 2.0 + float(j) / 4.0, 1.0)
					p = right * side + Vector3.DOWN * (drop + 0.7 * q) * radius
					sz *= 0.75 + 0.7 * q
					col = edge if i == 5 else body
				"ice":
					p = spoke * radius * q * (1.2 + 0.2 * sin(phase_ + t))
					sz *= 1.6 - q
					col = edge if i >= 4 else body
				"earth":
					# Four small plates turn one quarter at a time.
					var turn := t + snappedf(phase_ * 0.5, TAU / 4.0)
					p = Vector3(cos(turn), 0.0, sin(turn)) * radius
					p += Vector3(float(i % 2) - 0.5, floorf(i / 2.0) - 1.0, 0.0) * v
					col = edge if i == 1 else body
				"air":
					var twist := phase_ * 3.0 + t + q
					p = Vector3(cos(twist), q - 0.5, sin(twist)) * radius * 1.5
					col = edge if i >= 3 else body
				"telekinesis":
					var turn := t + q * TAU / 4.0
					p = Vector3(cos(turn), sin(turn), 0.0) * radius * (1.0 + 0.35 * sin(phase_ * 2.0))
					col = edge if i == 5 else body
				"blades":
					p = spoke.rotated(Vector3.BACK, phase_ + q * 0.6) * radius * q * 1.7
					sz *= 1.5 - q
					col = edge if i >= 3 else body
			out.append(VoxelShape.cube(centre + p, sz * g, col, 0.85, 0.0))


func _drift(q: float, frame: Basis, sz: float) -> Vector3:
	var d := sz * 3.0 * q
	match school:
		"fire":
			return Vector3.UP * d
		"water":
			return Vector3.DOWN * d
		"earth":
			return frame.x * sz * snappedf(q, 0.5)
		"ice":
			return (frame.y + frame.x) * d
		"air":
			return frame.x.rotated(frame.y, TAU * q) * d
		"blades":
			return frame.y * d
	return frame.z * (1.0 - q) * sz


func finish_now() -> void:
	if is_instance_valid(wizard) and wizard.has_meta(OWNER) and wizard.get_meta(OWNER) == self:
		wizard.remove_meta(OWNER)
	super.finish_now()

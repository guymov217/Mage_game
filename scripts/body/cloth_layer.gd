class_name ClothLayer
extends Node
## The clothes as their own breakable layer (Guy's order: "the clothes can be cut and destroyed in general, not only the
## player's body"; docs/DESIGN.md "הגוף והבגדים"; docs/tech/clothes.md). One per courtyard (Courtyard.build), after
## Combat, HitQueue and Matter in the step. The robe, the sleeves, the skirt, the sash, the hat and the boots have a
## threshold of their own, lower than the skin's: a light or glancing blow slits, holes or tears the cloth without a
## wound; a blow through loose cloth (a bell, the skirt, a sash tail, the hat's brim or tip) cuts it clean with no wound;
## a wound sits inside torn cloth. Fire eats the cloth from the contact before the skin, a wet robe does not burn, cold
## stiffens it and a blunt blow shatters it frozen, water darkens it and makes it heavy.
##
## The cloth reduces nothing: Fighter.apply_hit computes the blow exactly as before and hands its numbers here (the hook
## right before hit_taken). A cloth-only event fires no hit_taken and changes no focus, bleeding or stagger.
##
## Host-authoritative: what a blow does to the cloth is decided here as ops (slit, hole, cut, drop, ring, wear, dust,
## shatter, ignite, soak, frost, scorch, out): geometric instructions re-run on the shared layout, so a peer that applies
## the same ops draws the same cloth (state_hash). The flaps' swing, the pieces, ash and embers are local drawing.

const HAT_SLOT := 15

static var current: ClothLayer = null
static var enabled := true          # (tests: the layer off, the same blows, the same harm)

var ops: Array = []                 # every op applied, in order (the host's; NetMsg.CLOTH carries them)
var surfaces: Array = []            # ClothSurface, in the order made
var pieces: Array = []              # ClothPiece, oldest first (all wizards)
var spawned := 0                    # pieces made in all
var _warm := false
var op_us := {}                     # op kind -> [count, total µs, worst µs] (the budget's breakdown)
var hit_us: Array = []              # what each on_hit cost (µs), for the budget
var sweep_us: Array = []
var upload_us: Array = []
var tick_us := 0
var frame_us := 0
var steps := 0
var _soak := {}                     # fighter id -> mean wet of his robe (cached per change)


static func attach(holder: Node) -> ClothLayer:
	var c := ClothLayer.new()
	c.name = "ClothLayer"
	holder.add_child(c)
	return c


func _ready() -> void:
	current = self
	process_physics_priority = 12   # (after Matter's step)
	Fighter.cloth_hook = ClothLayer._hook
	Fighter.cloth_weight = ClothLayer.fall_k
	FineBody.cloth_sync = ClothLayer._sync


## His cloth made ready before the first blow (the layouts and surfaces of a wizard's parts and hat: the work of a first
## hit otherwise), a few parts a step from the first steps of the scene.
func _prewarm() -> void:
	var holder := get_parent()
	var ws = holder.get("wizards") if holder != null else null
	if not (ws is Array):
		_warm = true
		return
	var k := 0
	for w in ws:
		if not is_instance_valid(w) or (w as Wizard).f == null:
			continue
		var f: Fighter = (w as Wizard).f
		for p in f.parts:
			if is_instance_valid(p) and not p.has_meta("cloth") and ClothLayout.of_part(p) != null:
				surface(p)
				k += 1
				if k >= Tuning.i("cloth.warm_per_step"):
					return
		if hat_surface(f, false) == null and hat_surface(f) != null:
			k += 1
			if k >= Tuning.i("cloth.warm_per_step"):
				return
	_warm = (ws as Array).size() > 0


func _exit_tree() -> void:
	if current == self:
		current = null
		Fighter.cloth_hook = Callable()
		Fighter.cloth_weight = Callable()
		FineBody.cloth_sync = Callable()
	for pc in pieces:
		if is_instance_valid(pc):
			pc.queue_free()
	pieces.clear()


static func on() -> bool:
	return current != null and enabled and is_instance_valid(current)


# ------------------------------------------------------------------------------------------------ surfaces

## The cloth surface of a wizard's part (made on first need), or null (no cloth there: a gladiator, a head).
static func surface(p: VoxelPart, make := true) -> ClothSurface:
	if p == null or not is_instance_valid(p):
		return null
	var s = p.get_meta("cloth") if p.has_meta("cloth") else null
	if s != null and (s as ClothSurface).live():
		return s
	if not make:
		return null
	var L := ClothLayout.of_part(p)
	if L == null:
		return null
	var ns := ClothSurface.make(p, L)
	p.set_meta("cloth", ns)
	if current != null:
		current.surfaces.append(ns)
	return ns


static func wizard_of(f: Node) -> Node:
	var n := f
	while n != null:
		if n is Wizard:
			return n
		n = n.get_parent()
	return null


## The hat's surface (made on first need), or null.
static func hat_surface(f: Node, make := true) -> ClothSurface:
	var w := wizard_of(f)
	if w == null:
		return null
	var h: WizardHat = (w as Wizard).hat
	if h == null or not is_instance_valid(h) or h.mi == null or not is_instance_valid(h.mi):
		return null
	var s = h.get_meta("cloth") if h.has_meta("cloth") else null
	if s != null:
		return s
	if not make:
		return null
	var L := ClothLayout.of_hat(h)
	if L == null:
		return null
	var ns := ClothSurface.make(h.head, L, h)
	h.set_meta("cloth", ns)
	if current != null:
		current.surfaces.append(ns)
	return ns


## His surfaces made so far, in his parts' order (the hat last).
static func surfaces_of(f: Fighter) -> Array:
	var out := []
	for p in f.parts:
		var s := surface(p, false)
		if s != null:
			out.append(s)
	var h := hat_surface(f, false)
	if h != null:
		out.append(h)
	return out


## His cloth's state hash (every surface's bytes, in order): the same blows, the same hash, on every peer.
static func state_hash(f: Fighter) -> int:
	var hs := []
	for s: ClothSurface in surfaces_of(f):
		var b := s.px.duplicate()
		for c in s.n:
			if (b[c * 4] & ClothSurface.FLAP) != 0:
				b[c * 4] = (b[c * 4] & ~ClothSurface.FLAP) | ClothSurface.LINEN   # (a flap torn off or hanging: the same cloth)
		hs.append([s.slot_i, hash(b)])
	return hash(hs)


# ------------------------------------------------------------------------------------------------ the blow (Fighter.apply_hit)

static func _hook(f: Fighter, part: VoxelPart, hit: Dictionary, res: Dictionary, ctx: Dictionary) -> void:
	if not on() or ctx.is_empty() or hit.has("lining"):
		return
	current.on_hit(f, part, hit, res, ctx)


# ------------------------------------------------------------------------------------------------ the chips (HitChips)

## THE CLOTHES AND THE CHIPS (voxel loss, CLAUDE.md "every hit takes voxels": "where the hit lands on cloth the robe holes first
## and the voxels under it go only when the damage reaches through"). SpellHits.apply asks, BEFORE the blow, whether his cloth
## is whole where it lands (whole_at: a tight cloth cell on its line in, as on_hit's anchor finds it); after it,
## took_whole says whether the robe took the blow whole: then HitChips takes no voxels under it (res.cloth_only).
static func whole_at(part: VoxelPart, h: Dictionary) -> bool:
	if not on() or part == null or not is_instance_valid(part) or not h.has("point") or not h.has("dir"):
		return false
	var d: Vector3 = h.dir
	if d.length() < 0.001:
		return false
	var surf := surface(part)
	if surf == null:
		return false
	var lp: Vector3 = part.global_transform.affine_inverse() * (h.point as Vector3)
	var ld: Vector3 = (part.global_transform.basis.orthonormalized().inverse() * d).normalized()
	return _anchor(surf, lp, ld, Tuning.f("cloth.line_back_m")) >= 0


## Whether the robe, whole where blow `h` landed (whole_at, asked before it), took it whole: the blow opened no wound of its
## own on `part`, and it was an edge or a point (under the skin's threshold it only slits or holes the cloth, on_hit), a
## burn (the cloth burns before the skin, ignite), or a blunt blow that neither holed nor shattered the cloth (it only wore
## or dusted it). A blunt blow that holed it reaches through: its chips go, and the cloth opens over them (after_chips).
static func took_whole(part: VoxelPart, h: Dictionary, res: Dictionary) -> bool:
	if not on():
		return false
	for r in res.get("removed", []):
		if r.part == part:
			return false
	var type := String(h.get("type", "blunt"))
	if type == "edge" or type == "point":
		return true
	if String((h.get("chip", {}) as Dictionary).get("kind", "")) == "burn":
		return true
	var ops: Array = (res.get("cloth", {}) as Dictionary).get("ops", [])
	return not (ops.has("hole") or ops.has("shatter"))


## The voxels HitChips took after the blow (res.removed entries marked "chip"): the cloth over them opens as round any
## wound (a ring, on_hit), so no chip lies under whole cloth. Merged into res.cloth.
static func after_chips(f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if not on() or f == null or part == null or not is_instance_valid(part):
		return
	var v := PackedInt32Array()
	for r in res.get("removed", []):
		if r.part == part and (r as Dictionary).has("chip"):
			for i in r.indices:
				v.append(int(i))
	if v.is_empty():
		return
	var surf := surface(part)
	if surf == null:
		return
	var o := current._op(f, surf, "ring", {"v": v})
	var cl: Dictionary = res.get("cloth", {"ops": [], "opened": 0})
	(cl.ops as Array).append("ring")
	cl.opened = int(cl.opened) + int(o.get("_opened", 0))
	res["cloth"] = cl


static func _q3(v: Vector3) -> Vector3:
	return v.snappedf(0.0001)


## A blow `hit` that landed on `part` of `f` (`res` what it did, `ctx` its numbers as apply_hit worked them: type, lp, ld,
## la, J, hardness, sharpness), split between the cloth and the flesh. The flesh's share is as it was; this is the cloth's.
func on_hit(f: Fighter, part: VoxelPart, hit: Dictionary, res: Dictionary, ctx: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var surf := surface(part)
	var w := wizard_of(f)
	var made := []
	var type := String(ctx.get("type", "blunt"))
	var lp: Vector3 = ctx.lp
	var ld: Vector3 = (ctx.ld as Vector3).normalized()
	var la: Vector3 = (ctx.la as Vector3).normalized()
	var J := float(ctx.J)
	var removed := PackedInt32Array()
	for r in res.get("removed", []):
		if r.part == part:
			for i in r.indices:
				removed.append(int(i))
	var fall: bool = bool(hit.get("fall", false))
	var q := 0.0
	if type == "blunt":
		q = J / Tuning.f("cloth.blunt_ref_J")
	else:
		q = J * float(ctx.hardness) * float(ctx.sharpness)
	if bool(res.get("slid", false)) or float(res.get("glance", 0.0)) > 0.0:
		q = maxf(q, Tuning.f("cloth.tear_k"))
	var a := _slit_way(part, ld, la, hit)
	var nrm := a.cross(ld).normalized()
	if hat_surface(f) != null and part == f.head:
		made.append_array(_hat_ops(f, lp, ld, a, nrm, type, q, J, hit))
	if surf != null:
		var back := Tuning.f("cloth.line_back_m")
		var fs := surf.lay.fsz
		# Loose cloth on the blow's way in: cut clean (a blade), holed in and out (a point, a missile), no wound for it.
		if type == "edge" and q >= Tuning.f("cloth.mark_k"):
			made.append(_op(f, surf, "cut", {"c": _q3(lp), "n": _q3(nrm), "a": _q3(a), "ld": _q3(ld), "len": snappedf(_reach(hit), 0.0001), "wd": snappedf(fs * Tuning.f("cloth.cut_line_cells"), 0.0001), "back": back}))
		elif type == "point" and q >= Tuning.f("cloth.mark_k"):
			made.append(_op(f, surf, "pierce", {"a": _q3(lp - ld * back), "b": _q3(lp), "r": snappedf(fs * Tuning.f("cloth.hole_base_cells"), 0.0001)}))
		var anchor := _anchor(surf, lp, ld, back)
		# The frozen cloth a blunt blow, a fall or chips meet shatters (round where it met the cloth).
		if (type == "blunt" and J >= Tuning.f("cloth.shatter_J")) or fall:
			var at := surf.lay.pos[anchor] if anchor >= 0 else _snap(surf, lp)
			made.append(_op(f, surf, "shatter", {"c": _q3(at), "r": snappedf(fs * Tuning.f("cloth.shatter_r_cells"), 0.0001)}))
		if not removed.is_empty():
			# A wound: in torn cloth, never under whole cloth.
			made.append(_op(f, surf, "ring", {"v": removed}))
		if fall and anchor >= 0:
			# A landing scuffs what met the ground (the boots) round the contact, a wound there or not.
			var mk0 := surf.lay.material_k(anchor)
			made.append(_op(f, surf, "wear", {"c": _q3(surf.lay.pos[anchor]), "r": snappedf(fs * Tuning.f("cloth.fall_r_cells"), 0.0001), "k": snappedf(J * Tuning.f("cloth.fall_wear_per_J") / mk0, 0.0001)}))
		elif hit.has("tear") and anchor >= 0:
			# (He flew into a thing: the cloth tears where it caught him, a wound there or not. CrashWounds)
			made.append(_tear_op(f, surf, anchor, ld, float(hit.tear)))
		elif removed.is_empty() and anchor >= 0:
			var c := surf.lay.pos[anchor]
			var mk := surf.lay.material_k(anchor)
			var qq := q / mk
			if qq >= Tuning.f("cloth.tear_k"):
				match type:
					"edge":
						var ln := minf(_reach(hit), Tuning.f("cloth.slit_min_m") + Tuning.f("cloth.slit_len_k") * qq)
						made.append(_op(f, surf, "slit", {"c": _q3(c), "n": _q3(nrm), "a": _q3(a), "ld": _q3(ld), "len": snappedf(ln, 0.0001), "wd": snappedf(fs * Tuning.f("cloth.slit_w_cells"), 0.0001), "d": snappedf(fs * Tuning.f("cloth.slit_depth_cells"), 0.0001)}))
					"point":
						made.append(_op(f, surf, "hole", {"c": _q3(c), "ld": _q3(ld), "r": snappedf(fs * (Tuning.f("cloth.hole_base_cells") + Tuning.f("cloth.hole_k_cells") * sqrt(qq)), 0.0001), "d": snappedf(fs * Tuning.f("cloth.slit_depth_cells"), 0.0001)}))
					_:
						if float(hit.get("crush", 0.0)) > 0.0 or hit.has("blast") or J >= Tuning.f("cloth.blunt_tear_J"):
							made.append(_op(f, surf, "hole", {"c": _q3(c), "ld": _q3(ld), "r": snappedf(fs * Tuning.f("cloth.blunt_hole_cells"), 0.0001), "d": snappedf(fs * Tuning.f("cloth.slit_depth_cells"), 0.0001)}))
						else:
							made.append(_op(f, surf, "dust", {"c": _q3(c), "r": snappedf(fs * Tuning.f("cloth.touch_r_cells"), 0.0001), "k": snappedf(minf(1.0, qq) * Tuning.f("cloth.dust_char"), 0.0001)}))
			elif qq >= Tuning.f("cloth.mark_k"):
				made.append(_op(f, surf, "wear", {"c": _q3(c), "r": snappedf(fs * Tuning.f("cloth.touch_r_cells"), 0.0001), "k": snappedf(qq * Tuning.f("cloth.wear_gain"), 0.0001)}))
	var opened := 0
	var names := []
	for o in made:
		if o.is_empty():
			continue
		opened += int(o.get("_opened", 0))
		names.append(o.op)
	res["cloth"] = {"ops": names, "opened": opened}
	hit_us.append(Time.get_ticks_usec() - t0)


func _tear_op(f: Fighter, surf: ClothSurface, anchor: int, ld: Vector3, cells: float) -> Dictionary:
	var fs := surf.lay.fsz
	return _op(f, surf, "hole", {"c": _q3(surf.lay.pos[anchor]), "ld": _q3(ld), "r": snappedf(fs * cells, 0.0001), "d": snappedf(fs * Tuning.f("cloth.slit_depth_cells"), 0.0001), "crash": true})


## A guest's side of any wound: the voxels the host's pose says are gone (DuelPose) lie bare here too, never under whole cloth.
static func open_over(f: Fighter, part: VoxelPart, v: PackedInt32Array) -> void:
	var surf := surface(part) if is_instance_valid(current) and on() and not v.is_empty() else null
	if surf != null:
		current._op(f, surf, "ring", {"v": v})


## A guest's side of a crash (CrashWounds.receive): the same hole in the same robe as on_hit made on the host. `lp` / `ld`:
## the spot and the way in, the part's own frame.
static func tear(f: Fighter, part: VoxelPart, lp: Vector3, ld: Vector3, cells: float) -> void:
	var surf := surface(part) if is_instance_valid(current) and on() else null
	var anchor := _anchor(surf, lp, ld.normalized(), Tuning.f("cloth.line_back_m")) if surf != null else -1
	if anchor >= 0:
		current._tear_op(f, surf, anchor, ld.normalized(), cells)


## The way a slit runs on the cloth: along the blade (its axis), or across the blow where a spell's edge has no axis of
## its own (its axis is its way: then level, across it), in the part's frame.
static func _slit_way(part: VoxelPart, ld: Vector3, la: Vector3, hit: Dictionary) -> Vector3:
	var a := la
	if hit.has("edge") and (hit.edge as Vector3).length() > 0.001:
		a = (part.global_transform.basis.orthonormalized().inverse() * (hit.edge as Vector3)).normalized()
	if absf(a.dot(ld)) > 0.9:
		var up := part.global_transform.basis.orthonormalized().inverse() * Vector3.UP
		a = ld.cross(up)
		if a.length() < 0.1:
			a = ld.cross(Vector3.RIGHT)
	a = (a - ld * a.dot(ld)).normalized()
	return a


## How far along its edge a blade's cut reaches (Fighter.apply_hit's reach_lo + reach_hi).
static func _reach(hit: Dictionary) -> float:
	var blade: Vector3 = hit.get("blade", Vector3.ZERO)
	if blade.x > 0.0:
		return blade.y + blade.z
	return 2.0 * 0.24 * clampf(float(hit.get("wsz", 1.0)), 0.5, 4.0)


## The tight cloth the blow meets first: the nearest cell to its line in, from outside him to a little past the contact.
static func _anchor(surf: ClothSurface, lp: Vector3, ld: Vector3, back: float) -> int:
	var L := surf.lay
	var r := L.fsz * Tuning.f("cloth.anchor_cells")
	var best := -1
	var bd := INF
	for s in L.along_segment(lp - ld * back, lp + ld * Tuning.f("cloth.line_in_m"), r):
		if L.is_loose(s) or not surf.is_cloth(s):
			continue
		var d := (L.pos[s] - lp).dot(ld)
		if d < bd:
			bd = d
			best = s
	if best < 0:
		var near := L.nearest(lp, Tuning.f("cloth.anchor_m"))
		if near >= 0 and not L.is_loose(near):
			best = near
	return best


# ------------------------------------------------------------------------------------------------ ops

## Records op `kind` with `args` for surface `surf` of `f`, and applies it. Returns the op (with "_opened").
func _op(f: Fighter, surf: ClothSurface, kind: String, args: Dictionary) -> Dictionary:
	var w := wizard_of(f)
	var o := args.duplicate()
	o["t"] = "cloth"
	o["w"] = int(w.get("slot")) if w != null else -1
	o["s"] = surf.slot_i
	o["op"] = kind
	o["q"] = ops.size()
	ops.append(o.duplicate())
	var t0 := Time.get_ticks_usec()
	o["_opened"] = apply_op(f, o)
	var us := Time.get_ticks_usec() - t0
	var st: Array = op_us.get(kind, [0, 0, 0])
	op_us[kind] = [st[0] + 1, st[1] + us, maxi(st[2], us)]
	return o


## Applies an op to `f` (the host's own, or a peer's from the net): the same op on the same layout opens the same cells.
## Returns how many cells it opened.
func apply_op(f: Fighter, o: Dictionary) -> int:
	var surf: ClothSurface = hat_surface(f) if int(o.s) == HAT_SLOT else (surface(f.parts[int(o.s)]) if int(o.s) < f.parts.size() else null)
	if surf == null:
		return 0
	var L := surf.lay
	match String(o.op):
		"wind_dry":
			if not surf.fronts.is_empty():
				_out(surf)
			for cell_: int in surf.damp_cells.keys():
				surf.set_frost(cell_, 0.0)
				surf.set_wet(cell_, 0.0)
				surf.set_flag(cell_, ClothSurface.FROZEN, false)
			surf.damp = false
			_soak.erase(f.get_instance_id())
			return 0
		"slit":
			return _slit(f, surf, o)
		"cut":
			return _cut(f, surf, o)
		"seam_piece":
			# Only real, still attached boot or sash cells on this operation's slot.
			var kind_ := int(o.get("piece", -1))
			if kind_ not in [ClothLayout.BOOT, ClothLayout.SASH]:
				return 0
			var gone_ := PackedInt32Array()
			for s_: int in L.cl.size():
				if ClothLayout.cls(L.cl[s_]) == kind_ and not surf.opened(s_):
					gone_.append(s_)
			if gone_.is_empty():
				return 0
			var scraps := _piece_cells(surf, gone_)
			var gone_n := surf.open_all(gone_, false)
			_spawn_piece(f, surf, scraps, "cloth")
			return gone_n
		"drop":
			return _drop(f, o)
		"pierce":
			var cells := PackedInt32Array()
			for s in L.along_segment(o.a, o.b, float(o.r)):
				if L.is_loose(s) or L.hat:
					cells.append(s)
			return surf.open_all(cells)
		"hole":
			var cells := PackedInt32Array()
			for s in L.near(o.c, float(o.r)):
				if absf((L.pos[s] - (o.c as Vector3)).dot(o.ld)) <= float(o.d):
					cells.append(s)
			return surf.open_all(cells)
		"ring":
			return _ring(surf, o.v)
		"wear":
			var opened := PackedInt32Array()
			var r := float(o.r)
			for s in L.near(o.c, r):
				var k := float(o.k) * (1.0 - L.pos[s].distance_to(o.c) / maxf(r, 1e-5) * 0.5)
				surf.wear[s] += k
				surf.set_char(s, maxf(surf.char_of(s), minf(Tuning.f("cloth.dust_char"), surf.wear[s] * Tuning.f("cloth.dust_char"))))
				if surf.wear[s] >= Tuning.f("cloth.wear_tear") and not surf.opened(s):
					opened.append(s)
			return surf.open_all(opened)
		"dust":
			for s in L.near(o.c, float(o.r)):
				surf.set_char(s, maxf(surf.char_of(s), float(o.k)))
			return 0
		"shatter":
			return _shatter(f, surf, o)
		"ignite":
			_ignite(surf, o)
			return 0
		"soak":
			_soak_op(surf, o)
			return 0
		"frost":
			_frost_op(surf, o)
			return 0
		"scorch":
			var cells := L.near(o.c, float(o.r))
			var k := surf.open_all(cells)
			for s in L.near(o.c, float(o.r) * 1.6):
				surf.set_char(s, maxf(surf.char_of(s), Tuning.f("cloth.scorch_char")))
			return k
		"out":
			_out(surf)
			return 0
		"hatcut":
			return _hat_cut(f, surf, o)
	return 0


func _slit(f: Fighter, surf: ClothSurface, o: Dictionary) -> int:
	var L := surf.lay
	var c: Vector3 = o.c
	var n: Vector3 = o.n
	var a: Vector3 = o.a
	var ld: Vector3 = o.ld
	var half := float(o.len) * 0.5
	var w := float(o.wd)
	var dep := float(o.d)
	var cells := PackedInt32Array()
	var frozen := false
	for s in L.near(c, half + w):
		var d := L.pos[s] - c
		if absf(d.dot(n)) < w and absf(d.dot(a)) <= half and absf(d.dot(ld)) <= dep:
			cells.append(s)
			frozen = frozen or surf.has(s, ClothSurface.FROZEN)
	var k := surf.open_all(cells)
	if frozen:
		for s in cells:
			surf.set_frost(s, maxf(surf.frost_of(s), Tuning.f("cloth.crack_frost")))   # (frozen cloth cracks: its edge in frost)
	elif k > 0 and float(o.len) >= Tuning.f("cloth.flap_min_len_m"):
		_flap(f, surf, c, n, a, ld, half, w, dep)
	return k


## A loose cut: the loose cells the blade's slab crosses. Across enough of a region's round (a bell, the skirt) all of
## it below the cut comes away (drop); short of that, a slit in it.
func _cut(f: Fighter, surf: ClothSurface, o: Dictionary) -> int:
	var L := surf.lay
	var c: Vector3 = o.c
	var n: Vector3 = o.n
	var a: Vector3 = o.a
	var ld: Vector3 = o.ld
	var half := float(o.len) * 0.5
	var w := float(o.wd)
	var back := float(o.back)
	var by_region := {}
	var reach2 := (half + back + w) * (half + back + w)
	var regions: Array = L.loose.keys()
	regions.sort()
	for lr: int in regions:
		for s in L.near_plane(lr, c, n, w):
			if surf.opened(s) or L.pos[s].distance_squared_to(c) > reach2:
				continue
			var d := L.pos[s] - c
			var al := d.dot(ld)
			if absf(d.dot(n)) < w and absf(d.dot(a)) <= half and al >= -back and al <= L.fsz * 2.0:
				var r := ClothLayout.region(L.cl[s])
				if not by_region.has(r):
					by_region[r] = []
				(by_region[r] as Array).append(s)
	var k := 0
	var regs: Array = by_region.keys()
	regs.sort()
	for r: int in regs:
		var crossed: Array = by_region[r]
		var bt := {}
		for s: int in crossed:
			var b := ClothLayout.bin(L.cl[s])
			var t := ClothLayout.tq(L.cl[s])
			bt[b] = mini(int(bt.get(b, 999)), t)
		var need := ceili(Tuning.f("cloth.cutoff_bins_k") * float(L.region_bins.get(r, ClothLayout.BINS)))
		if bt.size() >= maxi(1, need):
			var pairs := PackedInt32Array()
			var bins: Array = bt.keys()
			bins.sort()
			for b: int in bins:
				pairs.append(b)
				pairs.append(int(bt[b]))
			var fam := "skirt" if ClothLayout.SKIRT_FAMILY.has(r) else "region"
			var d := _op(f, surf, "drop", {"fam": fam, "r": r, "bt": pairs, "burn": false})
			k += int(d.get("_opened", 0))
		else:
			k += surf.open_all(PackedInt32Array(crossed))
	return k


## All of a loose region below the cut in the bins it crossed comes away as one piece (or two: one each part): the
## skirt's shares on his trunk and both legs are one skirt (one t, one way round), a bell is its own.
func _drop(f: Fighter, o: Dictionary) -> int:
	var bt: PackedInt32Array = o.bt
	var fam := String(o.fam)
	var k := 0
	var targets := []
	if fam == "skirt":
		for p in f.parts:
			var nm := String(p.part_name)
			if nm == "torso" or nm.begins_with("thigh") or nm.begins_with("shin"):
				targets.append(p)
	else:
		targets.append(f.parts[int(o.s)])
	for p: VoxelPart in targets:
		var surf := surface(p)
		if surf == null:
			continue
		var regs: Array = ClothLayout.SKIRT_FAMILY if fam == "skirt" else [int(o.r)]
		var cells := PackedInt32Array()
		var top := PackedInt32Array()   # (the cut's own row: the rim frays there, not round every cell that fell)
		var row := roundi(Tuning.f("cloth.drop_row_t"))
		for r: int in regs:
			for q in bt.size() / 2:
				for s in surf.lay.slice_below(r, bt[q * 2], bt[q * 2 + 1]):
					if not surf.opened(s):
						cells.append(s)
						if ClothLayout.tq(surf.lay.cl[s]) < bt[q * 2 + 1] + row:
							top.append(s)
		var close := _skirt_rest(surf, bt) if fam == "skirt" else PackedInt32Array()
		k += surf.open_all(close, false)
		if cells.is_empty():
			continue
		# (`scrap`, 0..255 of the skirt's hang: only so much of it below the cut flies as a piece, the rest goes in the dust.)
		var fly := top if o.has("scrap") else cells
		if o.has("scrap"):
			fly = PackedInt32Array()
			for s in cells:
				for q in bt.size() / 2:
					if bt[q * 2] == ClothLayout.bin(surf.lay.cl[s]) and ClothLayout.tq(surf.lay.cl[s]) < bt[q * 2 + 1] + int(o.scrap):
						fly.append(s)
						break
		var bodies := _piece_cells(surf, fly)
		k += surf.open_all(cells, false)
		surf.rim(top)
		_spawn_piece(f, surf, bodies, "burn" if bool(o.get("burn", false)) else "cloth")
		# (Fronts on what fell go with it: ClothPiece carries the fire.)
		for fr in surf.fronts:
			var c: Vector3 = fr.c
			var nearest := surf.lay.nearest(c, surf.lay.fsz * 2.0)
			if nearest >= 0 and cells.has(nearest):
				fr.t_left = 0.0
	return k


## What else is skirt below the cut: where it lies against his knee (the trousers show), and its flat underside round the boot, which has no
## hang of its own (region: the leg below the hem, or the boot's, far off the leg). Left behind, a cuff sat on his knee and a disc hung at his ankle.
func _skirt_rest(surf: ClothSurface, bt: PackedInt32Array) -> PackedInt32Array:
	var L := surf.lay
	var cut := {}
	for q in bt.size() / 2:
		cut[bt[q * 2]] = mini(int(cut.get(bt[q * 2], 256)), bt[q * 2 + 1])
	var out := PackedInt32Array()
	for s in L.rest_of_skirt():
		var v := L.cl[s]
		var flat := ClothLayout.region(v) in [ClothLayout.R_LEG, ClothLayout.R_SHAFT]
		if (255 if flat else ClothLayout.tq(v)) < int(cut.get(ClothLayout.bin(v), 256)) or surf.opened(s):
			continue
		if flat:
			surf.set_flag(s, ClothSurface.GONE)
			if L.par[s] >= 0:
				surf.lin_want[L.par[s]] = true
				surf.lin_dirty = true
		else:
			out.append(s)
	return out


func _ring(surf: ClothSurface, v: PackedInt32Array) -> int:
	return surf.open_all(ring_cells(surf, v))


## The cells of `surf` within the ring of the removed voxels `v`.
static func ring_cells(surf: ClothSurface, v: PackedInt32Array) -> PackedInt32Array:
	var L := surf.lay
	var p := surf.p
	var r := L.fsz * Tuning.f("cloth.wound_frame_cells") + p.vf * p.part_scale * 0.5
	# (Cells near a removed voxel: looked for by blocks of two, each cell then measured against its own blocks' voxels alone.)
	var blocks := {}   # block -> its removed voxels
	var gone := {}
	for i in v:
		var key := Vector3i(p.fx[i] / 2, p.fy[i] / 2, p.fz[i] / 2)
		var row: PackedInt32Array = blocks.get(key, PackedInt32Array())
		row.append(i)
		blocks[key] = row
		gone[i] = true
	var cells := {}    # cell -> the blocks it is near
	for key: Vector3i in blocks:
		for s in L.near(p.local_of(blocks[key][0]), r + p.vf * p.part_scale):
			(cells.get_or_add(s, []) as Array).append(key)
	# (And every cell that lies over a removed voxel, a loose sleeve's that hangs past the coarse search included: a cut at
	# any angle (body/sever-anything) takes voxels under the sleeve's far cells, and no wound lies under whole cloth.)
	for i in v:
		var key := Vector3i(p.fx[i] / 2, p.fy[i] / 2, p.fz[i] / 2)
		for s in L.cells_over(i):
			(cells.get_or_add(s, []) as Array).append(key)
	var arr := PackedInt32Array(cells.keys())
	arr.sort()
	var keep := PackedInt32Array()
	var lps := p.local_positions()
	var far := r + p.vf * p.part_scale * 1.8   # (a block's corners are 1.74 voxels apart)
	for s in arr:
		if gone.has(L.par[s]):
			keep.append(s)
			continue
		var found := false
		for key: Vector3i in cells[s]:
			for i in blocks[key]:
				if L.pos[s].distance_squared_to(lps[i]) <= r * r:
					found = true
					break
			if found:
				break
		if not found:   # (a block whose own search stopped short of this cell: its far corner may still be near enough)
			for key: Vector3i in blocks:
				if L.pos[s].distance_squared_to(lps[blocks[key][0]]) <= far * far:
					for i in blocks[key]:
						if L.pos[s].distance_squared_to(lps[i]) <= r * r:
							found = true
							break
				if found:
					break
		if found:
			keep.append(s)
	return surf.open_wound(keep)


func _shatter(f: Fighter, surf: ClothSurface, o: Dictionary) -> int:
	var L := surf.lay
	var cells := PackedInt32Array()
	for s in L.near(o.c, float(o.r)):
		if surf.has(s, ClothSurface.FROZEN) and not surf.opened(s):
			cells.append(s)
	if cells.is_empty():
		return 0
	var bodies := _piece_cells(surf, cells)
	var k := surf.open_all(cells)
	for s in cells:
		surf.set_flag(s, ClothSurface.FROZEN, false)
	_spawn_piece(f, surf, bodies, "ice")
	return k


# ------------------------------------------------------------------------------------------------ near misses

## A spell's segment a..b (world) of radius `r` passing him this step: the loose cloth it goes through is cut ("cut"),
## holed ("stab", "blunt") or lit ("burn" with heat) with no wound and no hit_taken. Missiles, beams and blade arcs call
## this each step for every wizard whose box the segment meets. `edge` (world) is a blade's edge, its length the blade's:
## the cut is the sheet the edge sweeps along a..b (none: a missile's own width, `r`). Returns the cells opened.
static func sweep(f: Fighter, a: Vector3, b: Vector3, r: float, kind := "cut", heat := 0.0, edge := Vector3.ZERO) -> int:
	if not on() or f == null or not is_instance_valid(f):
		return 0
	var t0 := Time.get_ticks_usec()
	var k := 0
	var dir := (b - a).normalized() if a.distance_to(b) > 1e-5 else Vector3.DOWN
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var L := ClothLayout.of_part(p)
		if L == null or L.loose.is_empty():
			continue
		var inv := p.global_transform.affine_inverse()
		var la := inv * a
		var lb := inv * b
		var ext := Vector3(p.grid) * p.vf * p.part_scale * 0.5 + Vector3.ONE * (L.fsz * 34.0 + r)
		if not _seg_box(la, lb, ext):
			continue
		var hits := PackedInt32Array()
		for s in L.along_segment(la, lb, r):
			if L.is_loose(s):
				hits.append(s)
		if hits.is_empty():
			continue
		var surf := surface(p)
		var ld := (p.global_transform.basis.orthonormalized().inverse() * dir).normalized()
		var mid := Vector3.ZERO
		for s in hits:
			mid += L.pos[s]
		mid /= float(hits.size())
		if kind == "cut":
			# (The sheet: from a to b along the way, across it the edge's length, or the missile's own width.)
			var a2 := _slit_way(p, ld, ld, {"edge": edge} if edge.length() > 0.001 else {})
			var across := edge.length() + 2.0 * r
			k += int(current._op(f, surf, "cut", {"c": _q3(lb), "n": _q3(a2.cross(ld).normalized()), "a": _q3(a2), "ld": _q3(ld), "len": snappedf(across, 0.0001), "wd": snappedf(maxf(r, L.fsz * Tuning.f("cloth.cut_line_cells")), 0.0001), "back": snappedf(la.distance_to(lb), 0.0001)}).get("_opened", 0))
		else:
			k += int(current._op(f, surf, "pierce", {"a": _q3(la), "b": _q3(lb), "r": snappedf(r, 0.0001)}).get("_opened", 0))
		if heat > 0.0:
			current._op(f, surf, "ignite", {"c": _q3(mid), "heat": snappedf(heat, 0.001)})
	var h := hat_surface(f)
	if h != null and not h.hat.flown:
		var hinv := h.mi.global_transform.affine_inverse()
		var cells := h.lay.along_segment(hinv * a, hinv * b, r)
		if not cells.is_empty():
			if kind == "cut":
				var hl := (h.mi.global_transform.basis.orthonormalized().inverse() * dir).normalized()
				var ha := _slit_way(f.head, hl, hl, {"edge": edge} if edge.length() > 0.001 else {})
				var mid := Vector3.ZERO
				for s in cells:
					mid += h.lay.pos[s]
				mid /= float(cells.size())
				k += int(current._op(f, h, "hatcut", {"c": _q3(mid), "n": _q3(ha.cross(hl).normalized()), "wd": snappedf(maxf(r, h.lay.fsz), 0.0001)}).get("_opened", 0))
			else:
				k += int(current._op(f, h, "pierce", {"a": _q3(hinv * a), "b": _q3(hinv * b), "r": snappedf(r, 0.0001)}).get("_opened", 0))
	current.sweep_us.append(Time.get_ticks_usec() - t0)
	return k


static func _seg_box(a: Vector3, b: Vector3, he: Vector3) -> bool:
	var lo := a.min(b)
	var hi := a.max(b)
	return lo.x <= he.x and hi.x >= -he.x and lo.y <= he.y and hi.y >= -he.y and lo.z <= he.z and hi.z >= -he.z


# ------------------------------------------------------------------------------------------------ the hat

func _hat_ops(f: Fighter, lp: Vector3, ld: Vector3, a: Vector3, n: Vector3, type: String, q: float, J: float, hit: Dictionary) -> Array:
	var h := hat_surface(f)
	if h == null or h.hat.flown:
		return []
	var out := []
	var L := h.lay
	# (The head's frame is the hat's: its cells are drawn in the head's frame, WizardHat._draw.)
	var back := Tuning.f("cloth.line_back_m")
	var cells := L.along_segment(lp - ld * back, lp + ld * back, L.fsz * Tuning.f("cloth.anchor_cells"))
	if cells.is_empty():
		return out
	var qq := q / Tuning.f("cloth.felt_k")
	if qq < Tuning.f("cloth.mark_k"):
		return out
	var mid := Vector3.ZERO
	for s in cells:
		mid += L.pos[s]
	mid /= float(cells.size())
	match type:
		"edge":
			out.append(_op(f, h, "hatcut", {"c": _q3(mid), "n": _q3(n), "wd": snappedf(L.fsz * Tuning.f("cloth.cut_line_cells"), 0.0001)}))
		"point":
			out.append(_op(f, h, "pierce", {"a": _q3(lp - ld * back), "b": _q3(lp + ld * back), "r": snappedf(L.fsz * (Tuning.f("cloth.hole_base_cells") + Tuning.f("cloth.hole_k_cells") * sqrt(qq)), 0.0001)}))
	return out


## A cut through the hat: the cells in the blade's slab open; where it crosses its tip, all of the tip beyond the cut comes
## away and falls (the cone above the plane, on the side away from his head).
func _hat_cut(f: Fighter, surf: ClothSurface, o: Dictionary) -> int:
	var L := surf.lay
	var c: Vector3 = o.c
	var n: Vector3 = o.n
	var w := float(o.wd)
	var slab := PackedInt32Array()
	var tips := 0
	for s in L.n:
		if surf.opened(s):
			continue
		var d := (L.pos[s] - c).dot(n)
		if absf(d) < w:
			slab.append(s)
			if ClothLayout.region(L.cl[s]) == ClothLayout.R_HAT_TIP:
				tips += 1
	var k := 0
	if tips > 0:
		# The side of the plane the hat's top is on.
		var top := -1
		var hi := -INF
		for s in L.n:
			if L.pos[s].y > hi:
				hi = L.pos[s].y
				top = s
		var side := signf((L.pos[top] - c).dot(n))
		var off := PackedInt32Array()
		for s in L.n:
			if not surf.opened(s) and (L.pos[s] - c).dot(n) * side >= w and ClothLayout.tq(L.cl[s]) >= roundi(Tuning.f("cloth.hat_brim_t") * 255.0):
				off.append(s)
		if not off.is_empty():
			var bodies := _piece_cells(surf, off)
			k += surf.open_all(off, false)
			_spawn_piece(f, surf, bodies, "cloth")
	k += surf.open_all(slab)
	return k


# ------------------------------------------------------------------------------------------------ the elements

## Where an element that touched him at `lp` (his frame; a spell's contact lies on his box, outside the cloth) meets the
## cloth: the nearest cell within cloth.line_back_m, else `lp` itself.
static func _snap(surf: ClothSurface, lp: Vector3) -> Vector3:
	var r := Tuning.f("cloth.anchor_m")
	while true:
		var s := surf.lay.nearest(lp, r)
		if s >= 0:
			return surf.lay.pos[s]
		if r >= Tuning.f("cloth.line_back_m"):
			return lp
		r = minf(r * 2.0, Tuning.f("cloth.line_back_m"))   # (outward a ring at a time: the near buckets first)
	return lp


## A spell's heat on `part` at `at` (world): where the cloth there is whole and dry, the cloth catches (a front from the
## contact) and NOT the flesh; on wet cloth it steams and dries; where the cloth is gone (linen, skin) the flesh burns as
## before (Fire.add_spot: the caller's). True when the cloth took it.
static func ignite(f: Fighter, part: VoxelPart, at: Vector3, heat: float, lightless := false) -> bool:
	if not on() or f == null:
		return false
	var surf: ClothSurface = null
	var s := -1
	var h := hat_surface(f) if part == f.head else null
	if h != null and not h.hat.flown:
		var hl := h.mi.global_transform.affine_inverse() * at
		s = h.lay.nearest(hl, Tuning.f("cloth.ignite_m"))
		surf = h
	if s < 0:
		surf = surface(part)
		if surf == null:
			return false
		var lp := part.global_transform.affine_inverse() * at
		s = surf.lay.nearest(_snap(surf, lp), Tuning.f("cloth.ignite_m"))
	if s < 0 or surf.opened(s):
		return false
	if surf.wet_of(s) >= Tuning.f("cloth.wet_stop"):
		# (Wet: it steams and dries a little; it does not catch.)
		current._op(f, surf, "soak", {"c": _q3(surf.lay.pos[s]), "r": snappedf(surf.lay.fsz * Tuning.f("cloth.touch_r_cells"), 0.0001), "k": -snappedf(Tuning.f("cloth.dry_by_fire"), 0.0001)})
		return true
	var fire_args := {"c": _q3(surf.lay.pos[s]), "heat": snappedf(heat, 0.001)}
	if lightless:
		fire_args["lightless"] = true
	current._op(f, surf, "ignite", fire_args)
	return true


func _ignite(surf: ClothSurface, o: Dictionary) -> void:
	var c: Vector3 = o.c
	for fr in surf.fronts:
		if (fr.c as Vector3).distance_to(c) < surf.lay.fsz * 3.0 and float(fr.t_left) > 0.0:
			if not o.get("lightless",false):
				fr.erase("lightless")
			fr.t_left = maxf(float(fr.t_left), Tuning.f("cloth.burn_s") * float(o.heat))
			return
	var anchor := surf.lay.nearest(c, surf.lay.fsz * 2.0)
	var k := 1.0
	if anchor >= 0 and surf.lay.is_loose(anchor):
		k = Tuning.f("cloth.loose_burn_k")
	if anchor >= 0 and ClothLayout.cls(surf.lay.cl[anchor]) == ClothLayout.BOOT:
		k = Tuning.f("cloth.leather_burn_k")
	surf.fronts.append({"c": c, "r": surf.lay.fsz, "t_left": Tuning.f("cloth.burn_s") * float(o.heat), "age": 0.0, "k": k, "skin": false, "seq": int(o.q)})
	if o.get("lightless",false):
		surf.fronts.back()["lightless"] = true
	elif anchor >= 0:
		surf.set_flag(anchor, ClothSurface.BURN)


## Water on `part` at `at`: the cloth there soaks (darker, heavier), and a fire on it goes out.
static func soak(f: Fighter, part: VoxelPart, at: Vector3, amount: float) -> void:
	if not on() or f == null:
		return
	for surf in [surface(part), hat_surface(f) if part == f.head else null]:
		if surf == null:
			continue
		var base: Transform3D = (surf as ClothSurface).mi.global_transform if (surf as ClothSurface).hat != null else part.global_transform
		var lp: Vector3 = _snap(surf, base.affine_inverse() * at)
		current._op(f, surf, "soak", {"c": _q3(lp), "r": snappedf(Tuning.f("cloth.soak_r_m") * clampf(amount, 0.25, 2.0), 0.0001), "k": snappedf(minf(1.0, amount), 0.0001)})
	current._soak.erase(f.get_instance_id())


func _soak_op(surf: ClothSurface, o: Dictionary) -> void:
	var k := float(o.k)
	var r := float(o.r)
	for s in surf.lay.near(o.c, r):
		if k < 0.0:
			surf.set_wet(s, maxf(0.0, surf.wet_of(s) + k))
		else:
			surf.set_wet(s, maxf(surf.wet_of(s), k * (1.0 - 0.5 * surf.lay.pos[s].distance_to(o.c) / maxf(r, 1e-5))))
			if surf.has(s, ClothSurface.BURN):
				surf.set_flag(s, ClothSurface.BURN, false)
	if k > 0.0:
		for fr in surf.fronts:
			if (fr.c as Vector3).distance_to(o.c) <= r + float(fr.r):
				fr.t_left = 0.0


## The fire on the cloth of `part` put out (Matter.douse_part: water on him).
static func douse(p: VoxelPart) -> void:
	if not on() or p == null or p.fighter == null:
		return
	var surf := surface(p, false)
	if surf != null and not surf.fronts.is_empty():
		current._op(p.fighter, surf, "out", {})


func _out(surf: ClothSurface) -> void:
	for fr in surf.fronts:
		fr.t_left = 0.0
	for s in surf.n:
		if surf.has(s, ClothSurface.BURN):
			surf.set_flag(s, ClothSurface.BURN, false)


## Cold on `part` at `at`: frost on the cloth, frozen stiff where it is heavy enough (wet cloth at once, and hardest).
static func frost(f: Fighter, part: VoxelPart, at: Vector3, k: float) -> void:
	if not on() or f == null:
		return
	for surf in [surface(part), hat_surface(f) if part == f.head else null]:
		if surf == null:
			continue
		var base: Transform3D = (surf as ClothSurface).mi.global_transform if (surf as ClothSurface).hat != null else part.global_transform
		current._op(f, surf, "frost", {"c": _q3(_snap(surf, base.affine_inverse() * at)), "r": snappedf(Tuning.f("cloth.frost_r_m") * clampf(k, 0.25, 2.0), 0.0001), "k": snappedf(k, 0.0001)})


func _frost_op(surf: ClothSurface, o: Dictionary) -> void:
	var r := float(o.r)
	if surf.damp and is_instance_valid(surf.p) and preload("res://scripts/duel/pairs/liquid_delay.gd").holds(surf.p, surf.p.to_global(o.c)):
		return
	for s in surf.lay.near(o.c, r):
		if surf.opened(s) and not surf.has(s, ClothSurface.FLAP):   # (a flap hanging is cloth still: it freezes)
			continue
		var v := float(o.k) * Tuning.f("cloth.frost_gain") * (1.0 - 0.5 * surf.lay.pos[s].distance_to(o.c) / maxf(r, 1e-5))
		if surf.wet_of(s) > Tuning.f("cloth.wet_stop"):
			v = 1.0   # (water and ice: frozen at once, and hardest)
		var fr := maxf(surf.frost_of(s), minf(1.0, v))
		surf.set_frost(s, fr)
		if fr >= Tuning.f("cloth.freeze_at"):
			surf.set_flag(s, ClothSurface.FROZEN)
			surf.set_flag(s, ClothSurface.BURN, false)


## Lightning at `at`: a small charred hole where it went in.
static func scorch(f: Fighter, part: VoxelPart, at: Vector3, charge: float) -> void:
	if not on() or f == null:
		return
	var surf := surface(part)
	if surf == null:
		return
	current._op(f, surf, "scorch", {"c": _q3(_snap(surf, part.global_transform.affine_inverse() * at)), "r": snappedf(surf.lay.fsz * Tuning.f("cloth.scorch_r_cells") * clampf(absf(charge), 0.5, 1.5), 0.0001)})


## Whether his cloth is burning now (a glowing edge anywhere on it, his hat's too).
static func burning(f: Fighter) -> bool:
	if f == null:
		return false
	for s: ClothSurface in surfaces_of(f):
		for fr in s.fronts:
			if float(fr.t_left) > 0.0:
				return true
	return false


## "He is burning" (the +20% focus rule, docs "מה משנה את המשחק"): his flesh or his cloth.
static func on_fire(f: Fighter) -> bool:
	return Fire.is_burning(f) or burning(f)


## How soaked his robe is, 0..1 (its cloth's mean wet; the parts not yet touched dry).
static func soak_k(f: Fighter) -> float:
	if not on() or f == null:
		return 0.0
	var id := f.get_instance_id()
	if current._soak.has(id):
		return float(current._soak[id])
	var tot := 0
	var wet := 0.0
	for p in f.parts:
		var L := ClothLayout.of_part(p)
		if L == null:
			continue
		tot += L.cloth_n
		var s := surface(p, false)
		if s != null:
			for c in s.n:
				wet += float(s.px[c * 4 + 2]) / 255.0
	var k := wet / float(tot) if tot > 0 else 0.0
	current._soak[id] = k
	return k


## A fall's blow on a soaked man is this much harder (Fighter._land_hard: a wet robe is heavier).
static func fall_k(f: Fighter) -> float:
	return 1.0 + Tuning.f("cloth.wet_fall_k") * soak_k(f)


## A push on a soaked man is this much less (SpellHits: a wet robe weighs him down).
static func push_k(f: Fighter) -> float:
	return 1.0 - Tuning.f("cloth.wet_push_k") * soak_k(f)


# ------------------------------------------------------------------------------------------------ the slow step: fire, drying, thaw

func _physics_process(dt: float) -> void:
	if not _warm:
		_prewarm()
	var t0 := Time.get_ticks_usec()
	steps += 1
	var every := 1.0 / maxf(1.0, Tuning.f("cloth.tick_hz"))
	var due := 0
	var gone := []
	for s: ClothSurface in surfaces:
		if not s.live():
			gone.append(s)
			continue
		s.tick_phase += dt
		if s.tick_phase < every or due >= Tuning.i("cloth.ticks_per_step"):
			continue
		s.tick_phase -= every
		if _busy(s):
			due += 1
			_tick(s, every)
	for s in gone:
		surfaces.erase(s)
	tick_us = Time.get_ticks_usec() - t0


static func _busy(s: ClothSurface) -> bool:
	return not s.fronts.is_empty() or s.damp


func _tick(s: ClothSurface, dt: float) -> void:
	var L := s.lay
	var f = s.p.fighter
	# Drying and thawing (faster near a fire): frozen cloth thaws into wet cloth.
	var dry := Tuning.f("cloth.dry_per_s") * dt
	var thaw := Tuning.f("cloth.thaw_per_s") * dt
	var changed_wet := false
	var still_damp := false
	for c: int in s.damp_cells.keys():
		var fr := s.px[c * 4 + 3]
		if fr > 0:
			var nf := maxf(0.0, s.frost_of(c) - thaw)
			if s.frost_of(c) >= Tuning.f("cloth.freeze_at") and nf < Tuning.f("cloth.freeze_at"):
				s.set_flag(c, ClothSurface.FROZEN, false)
				s.set_wet(c, maxf(s.wet_of(c), Tuning.f("cloth.melt_wet")))
			s.set_frost(c, nf)
			still_damp = true
		elif s.px[c * 4 + 2] > 0:
			s.set_wet(c, maxf(0.0, s.wet_of(c) - dry))
			changed_wet = true
			still_damp = still_damp or s.px[c * 4 + 2] > 0
	s.damp = still_damp or not s.damp_cells.is_empty()
	if changed_wet and f != null:
		_soak.erase((f as Node).get_instance_id())
	# The fronts: each grows from its contact, chars and eats the cloth inside it, glows on its edge.
	var live := []
	var burnt_loose := {}
	for fr in s.fronts:
		if float(fr.t_left) <= 0.0:
			_front_out(s, fr)
			continue
		fr.age = float(fr.age) + dt
		fr.t_left = float(fr.t_left) - dt
		fr.r = minf(Tuning.f("cloth.front_max_m"), float(fr.r) + Tuning.f("cloth.burn_mps") * float(fr.k) * dt)
		var cw := L.fsz * Tuning.f("cloth.char_w_cells")
		var any_dry := false
		var rate := Tuning.f("cloth.char_per_s") * dt
		for c in L.near(fr.c, float(fr.r)):
			if s.opened(c):
				if s.has(c, ClothSurface.BURN):
					s.set_flag(c, ClothSurface.BURN, false)
				continue
			if s.wet_of(c) >= Tuning.f("cloth.wet_stop") or s.has(c, ClothSurface.FROZEN):
				s.set_wet(c, maxf(0.0, s.wet_of(c) - Tuning.f("cloth.dry_by_fire") * dt))
				continue
			any_dry = true
			var d := L.pos[c].distance_to(fr.c)
			var mk := Tuning.f("cloth.leather_burn_k") if ClothLayout.cls(L.cl[c]) == ClothLayout.BOOT else 1.0
			var ch := s.char_of(c) + rate * mk * (1.0 if d <= float(fr.r) - cw else 0.5)
			s.set_char(c, minf(1.0, ch))
			if ch >= 1.0:
				if s.open_cell(c):
					s.set_char(c, Tuning.f("cloth.linen_char"))
					if L.is_loose(c) and s.hat == null:
						var r := ClothLayout.region(L.cl[c])
						if not burnt_loose.has(r):
							burnt_loose[r] = []
						(burnt_loose[r] as Array).append(c)
			elif not fr.get("lightless",false):
				s.set_flag(c, ClothSurface.BURN, true)
		# The flesh under it burns where the cloth is gone and the fire still there (Fire.tick).
		if not bool(fr.skin) and float(fr.age) >= Tuning.f("cloth.skin_delay_s") and s.hat == null:
			var at := L.nearest(fr.c, L.fsz * 2.0)
			if at >= 0 and s.opened(at) and s.over_live(at):
				fr.skin = true
				Fire.add_spot(s.p, "fire", float(fr.t_left), s.p.global_transform * (fr.c as Vector3), bool(fr.get("lightless",false)))
		if not any_dry and float(fr.age) > dt * 1.5:
			fr.t_left = 0.0
		if float(fr.t_left) > 0.0:
			live.append(fr)
		else:
			_front_out(s, fr)
	s.fronts = live
	# A burnt band across a bell or the skirt: all below it falls, burning.
	if f != null:
		var regs: Array = burnt_loose.keys()
		regs.sort()
		for r: int in regs:
			var bt := {}
			for c: int in burnt_loose[r]:
				var b := ClothLayout.bin(L.cl[c])
				bt[b] = mini(int(bt.get(b, 999)), ClothLayout.tq(L.cl[c]))
			_band_drop(f, s, r, bt)


## A burnt band across a loose region: when the burnt cells (now and before) cross enough of its round, the cloth
## below them falls as a burning piece.
func _band_drop(f: Fighter, s: ClothSurface, r: int, bt_new: Dictionary) -> void:
	var L := s.lay
	var bt := {}
	if L.loose.has(r):
		var cells: PackedInt32Array = L.loose[r].cells
		for c in cells:
			if s.has(c, ClothSurface.GONE):
				var b := ClothLayout.bin(L.cl[c])
				var t := ClothLayout.tq(L.cl[c])
				# (the highest burnt row in each bin: what hangs below it is what falls)
				if bt_new.has(b) or bt.has(b):
					bt[b] = mini(int(bt.get(b, 999)), t)
	var need := ceili(Tuning.f("cloth.cutoff_bins_k") * float(L.region_bins.get(r, ClothLayout.BINS)))
	if bt.size() < maxi(1, need):
		return
	var pairs := PackedInt32Array()
	var bins: Array = bt.keys()
	bins.sort()
	for b: int in bins:
		pairs.append(b)
		pairs.append(int(bt[b]))
	_op(f, s, "drop", {"fam": "skirt" if ClothLayout.SKIRT_FAMILY.has(r) else "region", "r": r, "bt": pairs, "burn": true})


func _front_out(s: ClothSurface, fr: Dictionary) -> void:
	for c in s.lay.near(fr.c, float(fr.r) + s.lay.fsz):
		if s.has(c, ClothSurface.BURN):
			s.set_flag(c, ClothSurface.BURN, false)


# ------------------------------------------------------------------------------------------------ the drawing, each frame

func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	for s: ClothSurface in surfaces:
		if not s.live():
			continue
		if s.lin_dirty:
			s.linen_sync()
		if s.dirty:
			var u0 := Time.get_ticks_usec()
			s.upload()
			upload_us.append(Time.get_ticks_usec() - u0)
	frame_us = Time.get_ticks_usec() - t0


## (FineBody: a voxel bared by a wound, covered again, or gone: the linen over it follows.)
static func _sync(p: VoxelPart) -> void:
	var s = p.get_meta("cloth") if p.has_meta("cloth") else null
	if s != null:
		(s as ClothSurface).lin_dirty = true


# ------------------------------------------------------------------------------------------------ pieces and flaps

## What the cells `cells` look like now, in the world (before they are opened): [[Transform3D, Color]].
func _piece_cells(surf: ClothSurface, cells: PackedInt32Array) -> Array:
	var out := []
	var cap := Tuning.i("cloth.piece_cells_max")
	var step := maxi(1, cells.size() / maxi(1, cap))
	for k in range(0, cells.size(), step):
		var s := cells[k]
		var c := surf.cell_colour(s)
		var ch := surf.char_of(s)
		c = c.lerp(Fire.CHAR, ch)
		out.append([surf.cell_world(s), c, s])
	return out


func _spawn_piece(f: Fighter, surf: ClothSurface, cells: Array, kind: String) -> void:
	if cells.size() < Tuning.i("cloth.piece_min_cells"):
		return
	var host: Node = get_parent()
	var pc := ClothPiece.make(host, cells, surf.lay.fsz * (1.0 if surf.hat == null else 1.0), kind, surf.p.velocity_at(surf.p.global_position) if surf.p.has_method("velocity_at") else Vector3.ZERO, ops.size(), f)
	if pc == null:
		return
	pieces.append(pc)
	spawned += 1
	_cap_pieces(f)


## The caps (docs: 16 a wizard, 48 in the arena): his oldest goes first, then the arena's oldest (asleep before falling).
func _cap_pieces(f: Fighter) -> void:
	pieces = pieces.filter(func(x): return is_instance_valid(x))
	var mine := pieces.filter(func(x): return x.owner_f == f)
	var per := Tuning.i("cloth.pieces_per_wizard")
	while mine.size() > per:
		var old = mine.pop_front()
		pieces.erase(old)
		old.queue_free()
	var cap := Tuning.i("cloth.pieces_arena")
	while pieces.size() > cap:
		var k := 0
		for i in pieces.size():
			if pieces[i].asleep:
				k = i
				break
		var old = pieces.pop_at(k)
		old.queue_free()


## A long slit in tight cloth leaves a flap hanging from its uncut side (ClothFlap).
func _flap(f: Fighter, surf: ClothSurface, c: Vector3, n: Vector3, a: Vector3, ld: Vector3, half: float, w: float, dep: float) -> void:
	var L := surf.lay
	var depth := L.fsz * Tuning.f("cloth.flap_depth_cells")
	# (The side that hangs: the one lower on him as he stands, in the part's frame.)
	var up := surf.p.global_transform.basis.orthonormalized().inverse() * Vector3.UP
	var side := 1.0 if n.dot(up) > 0.0 else -1.0   # (above the slit, hinged along its top: a tongue hanging off him)
	var cells := PackedInt32Array()
	for s in L.near(c + n * side * (w + depth * 0.5), half + depth):
		if surf.opened(s) or L.is_loose(s) or not surf.is_cloth(s):
			continue
		var d := L.pos[s] - c
		var across := d.dot(n) * side
		if across >= w and across < w + depth and absf(d.dot(a)) <= half and absf(d.dot(ld)) <= dep:
			cells.append(s)
	if cells.size() < Tuning.i("cloth.piece_min_cells"):
		return
	var looks := _piece_cells(surf, cells)
	for s in cells:
		surf.set_flag(s, ClothSurface.FLAP)
		surf.set_flag(s, ClothSurface.EDGE, false)   # (on linen it says blood, and there is no wound here)
		surf.set_flag(s, ClothSurface.LINEN)
	var hinge := c + n * side * (w + depth)
	var fl := ClothFlap.make(surf, looks, hinge, a, f)
	if fl == null:
		return
	surf.flaps.append(fl)
	# The 7th flap on him tears his oldest off; one over his wand hand goes at once.
	var all := []
	for s2: ClothSurface in surfaces_of(f):
		for x in s2.flaps:
			if is_instance_valid(x) and not x.torn:
				all.append(x)
	all.sort_custom(func(x, y): return x.seq < y.seq)
	while all.size() > Tuning.i("cloth.flaps_per_wizard"):
		(all.pop_front() as ClothFlap).tear()
	var w2 := wizard_of(f)
	if w2 != null and String(surf.p.part_name) == "forearm" + (w2 as Wizard).wand_side():
		fl.tear()

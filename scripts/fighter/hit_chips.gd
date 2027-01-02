class_name HitChips
extends RefCounted
## EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT (Guy's order, CLAUDE.md; docs/DESIGN.md "החלטות על פיזיקה והרס":
## "כל מכה לוקחת ווקסלים מהגוף בנקודת הפגיעה (החלטה של גיא)"). Ordan's floor under Wrecksmith's wounds: a blow that did damage on a wizard and took too few voxels where it
## landed takes more there, as many as the damage says (chip.vox_per_dmg a point of damage, chip.vox_min..chip.vox_max), as deep
## as the damage says (one surface layer for a light hit, chip.depth_vox_per_dmg layers more per point, bone only from
## chip.bone_dmg), in the shape its element takes them (data/schools.json element.chip; data/tuning.json chip.shapes):
##   char     fire: a shallow wide patch, charred black with an ember edge, crumbling off as a few crumbs, smoke
##   shatter  frost: surface chips frosted blue-white, split into shards thrown outward
##   pit      lightning: a narrow scorched pit where it went in and a smaller one (chip.pit_exit_share) where it came out, always
##   sand     air: an OPEN scatter of single-voxel pits (at least shape.min) streaked along the gust, one layer deep, grit blown
##            downwind fast; pale dust rim, no glow
##   squeeze  telekinesis: a CLOSED smooth oval dent across the blow, dark violet lip, squeezed out slowly along the surface
##            normal (the pieces hang shape.hang s before they fall)
##   crater   a blunt blow (earth, metal, a falling column...): a ragged round bowl with a bruise rim
##   slice    an edge: a thin slab across the blow;   punch  a point: a short channel along it
##   erode    water (blood, alchemy, shadow): a shallow scoop, darkened wet;   scorch  light: a tiny shallow scorched patch
##   rot      necromancy;   crumble  time (dust-grey)
##   blow     the school strikes as its blow does: crater / slice / punch by the blow's type;  chaos: one of chip.chaos, by seed
##
## WHERE IT RUNS: entirely after the blow, from SpellHits.apply (HitChips.before / HitChips.after round Fighter.apply_hit), so
## Wrecksmith's Fighter is not touched at all, and only blows that carry a "chip" block (SpellHits.hit_dict sets it; Wrecksmith's
## own blows never do) are chipped: its suites are bit-identical. Never double-counted: what the blow itself took within
## chip.near_m of the impact counts toward the floor. The severing rules stay the blow's own (Wrecksmith's and the sever branch's):
##   - a blow that severed a part takes no chips at all (the cut faces and the bone in them stay exactly as the cut made them);
##   - an edge or a point that opened its own wound takes no chips (its cut IS the slice / the channel: the plane stays the blade's);
##   - chips never take a part below chip.keep_share of its voxels (a trap's blasts or a flurry of light hits never erode a limb
##     to nothing; what takes a part off is a blow's own cut or blast);
##   - a frozen part (petrified, a network guest's puppet) is never chipped: nothing of it may vanish without a piece.
## Never hollow: the chips are taken from the outside in (layer by layer from the open surface), so what opens is the flesh and
## the bone under it; organ voxels (brain, heart...) are never chipped. Every chip falls as a real piece (Chunk.spawn: local,
## compact clusters of at least chip.piece_min_vox, chip.pieces_by_dmg of them, under chip.pieces_max and Chunk's cap, put to sleep
## when still); none vanishes. The element marks the opening (chip.shapes.<shape>.rim: the 1-voxel lip, dark so a light hit reads
## at 12 m; tint: the walls round it; written to the wound's own drawing too: FineBody.wound_color reads part.fine.tint), puffs
## dust in the school's colour (chip.dust_*: Guy's glowing-dust decision, 40% energy), and the wizard's wounds are drawn dim
## (chip.wound_glow / chip.inner_flesh: a hole, not a lit cap).
##
## THE CLOTHES HOOK (task "clothes break too", not on main yet): `HitChips.cloth` is a Callable
##     cloth.call(part: VoxelPart, at: Vector3 (world), dir: Vector3, J: float (N s), school: String, kind: String) -> float
## returning the share of the blow that reaches the body through the robe (0..1). It is empty today (all of it reaches the body).
## It is called BEFORE the blow lands (HitChips.before, from SpellHits.apply), so when the clothes layer registers itself here and
## does the cloth's side (holes, slits, burns or shatters the robe; a wet robe resists fire), the body's side is scaled whole:
##   through 0 (a light or glancing hit, cloth only): Fighter.apply_hit is not called at all - no hit points, no bleeding, no
##     fracture, no wound mark, no body voxels; res.cloth_only is set; the blow's momentum still pushes the part (a plain impulse
##     at the point: the robe passes the push on);
##   0 < through < 1 (holed through): the body takes a blow of through x J (damage, bleeding, wound, voxels all for that share)
##     and the rest of the momentum pushes the part as a plain impulse.
## The hook is not asked for a hit the fighter cannot take (untouchable: the Ward's or a shield's way).

static var on := true                    ## (tests and probes: off = Wrecksmith's blows exactly as they were)
static var cloth: Callable = Callable()  ## the clothes hook (above)
static var calls := 0                    ## (tests: how many blows came through after() to be chipped)
static var spent_usec := 0               ## (tests: the time after() has taken, all told)
static var _tokens := 0.0                ## crumbs: pieces that may be made now (chip.crumb_pieces_per_s)
static var _pending := {}                ## crumbs waiting for a piece: "part id:cluster" -> {part, voxels}

const SIX: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## The chip shape of a school's blow of Wrecksmith `type` (point / edge / blunt).
static func shape_of(school: String, type: String, rng: RandomNumberGenerator = null) -> String:
	var e: Dictionary = Grammar.school(school).get("element", {}) if school != "" else {}
	var s := String(e.get("chip", "blow"))
	if s == "chaos":
		var pool: Array = Tuning.arr("chip.chaos")
		s = String(pool[(rng.randi() if rng != null else 0) % pool.size()]) if not pool.is_empty() else "blow"
	if s == "blow":
		s = "slice" if type == "edge" else ("punch" if type == "point" else "crater")
	return s


## How many voxels a blow of `dmg` takes at least.
static func target(dmg: float) -> int:
	if dmg <= Tuning.f("chip.min_dmg"):
		return 0
	return clampi(roundi(Tuning.f("chip.vox_per_dmg") * dmg), Tuning.i("chip.vox_min"), Tuning.i("chip.vox_max"))


static func _shape(name: String) -> Dictionary:
	var all: Dictionary = Tuning.value("chip.shapes")
	return all.get(name, all.crater)


# ------------------------------------------------------------------------------------------------ the two hooks (SpellHits.apply)

## Before the blow (SpellHits.apply): notes Chunk.made (the blow's pieces are finished the element's way) and asks the clothes
## hook for its share (above). Scales `h.impulse` to what reaches the body; the rest pushes the part.
static func before(f: Fighter, part: VoxelPart, h: Dictionary) -> void:
	if not on or not h.has("chip"):
		return
	var info: Dictionary = h.chip
	info["made0"] = Chunk.made
	if h.get("pure_edge", false) and h.type == "edge":
		# Still opens the cloth via the ordinary hit hook and after_chips.
		return
	if not cloth.is_valid() or f == null or f.untouchable or float(h.impulse) <= 0.0:
		return
	var dir: Vector3 = (h.dir as Vector3).normalized() if (h.dir as Vector3).length() > 0.001 else Vector3.DOWN
	var through := clampf(float(cloth.call(part, h.point as Vector3, dir, float(h.impulse), String(info.get("school", "")), String(info.get("kind", "")))), 0.0, 1.0)
	info["through"] = through
	if through >= 1.0:
		return
	var rest := float(h.impulse) * (1.0 - through)
	h.impulse = float(h.impulse) * through
	if not part.freeze:
		part.apply_impulse(dir * rest, (h.point as Vector3) - part.global_position)


## After the blow and its element side (SpellHits.apply): the chips, the lumps let go without a piece, the pieces finished the
## element's way, the opening marked, the dust, the wounds drawn dim. Writes res.chip {shape, target, took, at}.
static func after(f: Fighter, part: VoxelPart, h: Dictionary, res: Dictionary) -> void:
	if not on or not h.has("chip") or f == null or not is_instance_valid(f) or part == null or not is_instance_valid(part):
		return
	var info: Dictionary = h.chip
	if float(info.get("through", 1.0)) <= 0.0:
		res["cloth_only"] = true
		return
	if not res.has("removed") or bool(res.get("blocked", false)):
		return
	var t0 := Time.get_ticks_usec()
	var dir_w: Vector3 = (h.dir as Vector3).normalized() if (h.dir as Vector3).length() > 0.001 else Vector3.DOWN
	rescue(res, dir_w, _style_of(info))
	_take(f, part, h, res, dir_w)
	finish(res, int(info.get("made0", Chunk.made)))
	_dim(f)
	spent_usec += Time.get_ticks_usec() - t0


static func _take(f: Fighter, part: VoxelPart, h: Dictionary, res: Dictionary, dir_w: Vector3) -> void:
	if part.severed or part.missing or part.alive_count <= 0 or part.freeze:
		return
	var dmg := float(res.get("dmg", 0.0))
	var n := maxi(target(dmg), int((h.chip as Dictionary).get("vox", 0)))   # (a crash says how many itself: CrashWounds)
	if n <= 0:
		return
	calls += 1
	var info: Dictionary = h.chip
	var type := String(h.get("type", "blunt"))
	var inv := part.global_transform.affine_inverse()
	var lp: Vector3 = inv * (h.point as Vector3)
	var ld: Vector3 = (part.global_transform.basis.orthonormalized().inverse() * dir_w).normalized()
	var vfs := part.vf * part.part_scale
	var rng := RandomNumberGenerator.new()
	var cell := Vector3i((lp / vfs).round())
	rng.seed = hash([String(part.part_name), cell, roundi(dmg * 10.0), part.alive_count, String(info.get("school", "")), type])
	var shape := String(info.get("shape", "")) if String(info.get("shape", "")) != "" else shape_of(String(info.get("school", "")), type, rng)
	var sp := _shape(shape)
	# The blow's own voxels on this part (what it took is gone: their cells still lie where they were).
	var own := []
	for r: Dictionary in res.get("removed", []):
		if r.get("part") == part and not r.has("chip"):
			own.append_array(r.indices)
	var entry: Variant = _entry(part, lp, ld)
	var at: Vector3 = entry[0] if entry != null else lp
	var exit: Vector3 = entry[1] if entry != null else lp
	res["chip"] = {"shape": shape, "target": n, "took": 0, "at": part.global_transform * at, "style": _style_of(info)}
	var lps := part.local_positions()
	var have := 0
	var near := Tuning.f("chip.near_m")
	for i in own:
		if int(i) >= 0 and int(i) < lps.size() and lps[int(i)].distance_to(at) <= near:
			have += 1
	var want := n - have
	# The severing rules are the blow's own (header): a part off, or an edge or a point that opened its own cut, takes no chips.
	var severed := not (res.get("severed", []) as Array).is_empty()
	if severed or ((type == "edge" or type == "point") and not own.is_empty()):
		want = 0
	else:
		# A sparse shape's scatter is its mark, whatever the floor (air's grit).
		want = maxi(want, int(sp.get("min", 0)))
	# Chips never take a part below chip.keep_share of its voxels.
	var room := part.alive_count - ceili(Tuning.f("chip.keep_share") * float(part.fx.size()))
	want = mini(want, room)
	if info.get("crimson", false):
		want = mini(want, Tuning.i("chip.vox_min"))
	if h.has("drop_room"):
		want = mini(want, maxi(0, int(h.drop_room) - own.size()))
	if h.has("graze"):
		want = mini(n, mini(room, int(h.graze)))
	if h.has("toll"):   # (what one throw may take of his trunk and his head: PartySmash.toll)
		want = mini(want, maxi(0, int(h.toll.vox) - own.size()))
	var took := []
	if entry != null and want > 0:
		if h.has("graze"):
			sp = sp.duplicate()
			sp.merge({"rim": GRAZE_RIM, "rim_k": 0.45, "wall_k": 0.0}, true)
		took = _chips(f, part, h, at, exit, ld, want, dmg, shape, sp, rng, own, dir_w, res, room)
	(res.chip as Dictionary).took = took.size()
	# The opening marked the element's way (the lip dark so even a light hit reads at 12 m; the walls round it), and the dust.
	var opening := own.duplicate()
	opening.append_array(took)
	if not severed:
		_mark(part, opening, sp)
	_dust(part, part.global_transform * at, dir_w, dmg, String(info.get("school", "")), sp)


## `want` chips round `at` the shape's way (and, for a pit, at the exit), off the body in one go, in compact pieces. Returns
## their indices.
static func _chips(f: Fighter, part: VoxelPart, h: Dictionary, at: Vector3, exit: Vector3, ld: Vector3, want: int, dmg: float, shape: String, sp: Dictionary, rng: RandomNumberGenerator, own: Array, dir_w: Vector3, res: Dictionary, room: int) -> Array:
	var vfs := part.vf * part.part_scale
	var skip := {}
	for i in own:
		skip[int(i)] = true
	if h.has("toll") and h.toll.has("skin"):   # (the Bolt that only takes hold: what never was his skin stays, in the floor of an old wound too)
		sp = sp.duplicate()
		sp.skin = true
	var layers := 1 + int(floor(dmg * Tuning.f("chip.depth_vox_per_dmg")))
	if h.chip.get("emerald_plug",false):
		# Keep the existing target count and limb floor. Only the sample changes.
		sp = sp.duplicate()
		sp.u = 0.57
		sp.w = 0.57
		sp.a = 1.76
		sp.deep = 1.68
		sp.jit = 0.14
		res.chip["emerald_plug"] = true
	var ldn := ld
	var thick := 2.0 * (absf(ldn.x) * part.half_ext.x + absf(ldn.y) * part.half_ext.y + absf(ldn.z) * part.half_ext.z)
	var max_a := maxf(vfs * 1.01, Tuning.f("chip.depth_max_share") * thick * float(sp.get("deep", 1.0)))
	layers = maxi(1, mini(roundi(float(layers) * float(sp.get("deep", 1.0))), int(ceil(max_a / vfs))))
	# A paid Crimson lip also stops at skin. Never use the exposed-bone fallback on this strike.
	var lining := h.has("lining") or bool(h.chip.get("crimson", false))
	if h.get("seam_safe", false):
		lining = true
		want = mini(want, Tuning.i("chip.vox_min"))
	if h.has("drop_room"):
		lining = true
	var bone_ok := not lining and dmg >= Tuning.f("chip.bone_dmg")
	var la := la_of(h, part, ld)
	var main := graze(part, at, want) if h.has("graze") else _pick(part, at, ld, la, want, 1 if lining else layers, max_a, bone_ok, sp, rng, skip)
	if main.is_empty() and not bone_ok and not lining and not h.has("graze"):
		# (Where the bone lies bare under the skin - a hand, a shin's edge - a light hit chips the bone's surface: one layer.)
		main = _pick(part, at, ld, la, want, 1, max_a, true, sp, rng, skip)
	for i in main:
		skip[i] = true
	var groups := []   # [[indices], outward local]
	var k := _piece_count(dmg, main.size(), sp)
	# (A styled blow (a rune's own way of taking voxels, RuneTrap._vox_style, written on the chip block by SpellHits.apply) cuts
	# its chips itself: one group here, Chunk._spawn_styled cuts it into runs of at most its piece_max, tinted and flung its way.)
	var st := _style_of(h.get("chip", {}) as Dictionary)
	var most := Tuning.i("chip.pieces_max")
	var small := int((h.get("chip", {}) as Dictionary).get("piece_most", 0))
	if small > 0:   # (a blow that wants crumbs: no piece of more voxels than this, or one large flap read as a torn-off foot)
		most *= 2
		k = clampi(ceili(float(main.size()) / small), k, most)
	if int(st.get("piece_max", 0)) > 0:
		k = 1
	groups.append_array(_split(part, main, mini(k, most - 1 if shape == "pit" else most), -ld))
	var n_ := 0
	while small > 0 and int(st.get("piece_max", 0)) == 0 and n_ < groups.size() and groups.size() < most:
		if (groups[n_][0] as Array).size() > small:
			var two := _split(part, groups[n_][0], 2, groups[n_][1])
			if two.size() > 1:
				groups[n_] = two[0]
				groups.append(two[1])
				continue
		n_ += 1
	if shape == "pit" and not h.has("graze") and exit.distance_to(at) > 2.0 * vfs and room - main.size() > 0:
		var back := _pick(part, exit, -ld, la, mini(room - main.size(), maxi(1, roundi(float(want) * Tuning.f("chip.pit_exit_share")))), layers, max_a, bone_ok, sp, rng, skip)
		if not back.is_empty():
			groups.append([back, ld])
	var idx := []
	for g: Array in groups:
		idx.append_array(g[0])
	if idx.is_empty():
		return idx
	# Coloured the element's way, then off the body in ONE remove_voxels (one smear, one collider fit), then split into pieces.
	_colour(part, idx, sp)
	var vox := part.remove_voxels(idx, bool(sp.get("blood", true)))
	var by_i := {}
	for v: Dictionary in vox:
		by_i[int(v.i)] = v
	var basis := part.global_transform.basis.orthonormalized()
	for g: Array in groups:
		var gv := []
		var gi := []
		for i in g[0]:
			if by_i.has(int(i)):
				gv.append(by_i[int(i)])
				gi.append(int(i))
		if gv.is_empty():
			continue
		Chunk.style = st.duplicate()   # (a styled blow's chips fall its way: SpellHits.apply, RuneTrap._vox_style)
		var piece: Chunk = Chunk.spawn(part, gv, dir_w)
		Chunk.style = {}
		if piece != null and st.is_empty():   # (a styled blow's pieces keep the fling its own way gave them)
			var out_w := (basis * (g[1] as Vector3)).normalized()
			piece.linear_velocity = part.velocity_at(piece.global_position) + out_w * float(sp.get("out", 1.8)) + dir_w * float(sp.get("blow", 0.5)) + Vector3(0, float(sp.get("up", 0.4)), 0)
			var hang := float(sp.get("hang", 0.0))
			if hang > 0.0 and piece.is_inside_tree():
				piece.gravity_scale = 0.0
				var wr := weakref(piece)
				piece.get_tree().create_timer(hang, false, true).timeout.connect(func():
					var c = wr.get_ref()
					if c != null:
						(c as RigidBody3D).gravity_scale = 1.0)
		res.removed.append({"part": part, "indices": gi, "voxels": gv, "chunk": piece != null, "chip": shape})
	if own.is_empty():
		_loose(f, part, res, dir_w)
	return idx


## How many pieces: chip.pieces_by_dmg [light, heavy, at dmg] by the damage, never less than the shape's, never pieces of fewer
## than chip.piece_min_vox voxels.
static func _piece_count(dmg: float, n: int, sp: Dictionary) -> int:
	var pd: Array = Tuning.arr("chip.pieces_by_dmg")
	var k := roundi(lerpf(float(pd[0]), float(pd[1]), clampf(dmg / float(pd[2]), 0.0, 1.0)))
	k = maxi(k, int(sp.get("pieces", 1)))
	return clampi(mini(k, n / maxi(1, Tuning.i("chip.piece_min_vox"))), 1, Tuning.i("chip.pieces_max"))


## The blade's line in the part's frame (the blow's "axis"), never along the blow itself.
static func la_of(hit: Dictionary, part: VoxelPart, ld: Vector3) -> Vector3:
	var basis_inv := part.global_transform.basis.orthonormalized().inverse()
	var la: Vector3 = (basis_inv * (hit.get("axis", hit.dir) as Vector3)).normalized()
	if absf(la.dot(ld)) > 0.95:
		la = ld.cross(Vector3.UP if absf(ld.y) < 0.9 else Vector3.RIGHT)
	return (la - ld * la.dot(ld)).normalized()


## Where the blow meets the flesh: the first live voxel on its line (from outside the part, along `ld`, through `lp`), and the
## last (where a bolt would come out). [entry, exit] in the part's frame; null when the part has nothing left.
static func _entry(part: VoxelPart, lp: Vector3, ld: Vector3) -> Variant:
	var vfs := part.vf * part.part_scale
	var lps := part.local_positions()
	var reach := part.half_ext.length() * 2.0 + vfs * 4.0
	var o := lp - ld * reach
	var cand := part.voxels_within(lp, reach)
	for bore: float in [vfs * 0.9, vfs * 1.8, vfs * 3.5]:
		var lo := INF
		var hi := -INF
		var ilo := -1
		var ihi := -1
		for i in cand:
			var d := lps[i] - o
			var t := d.dot(ld)
			if (d - ld * t).length() >= bore:
				continue
			if t < lo:
				lo = t
				ilo = i
			if t > hi:
				hi = t
				ihi = i
		if ilo >= 0:
			return [lps[ilo], lps[ihi]]
	# (The line misses the flesh: the live voxel nearest the line, which is on the surface.)
	var best := -1
	var bd := INF
	for i in cand:
		var d := lps[i] - o
		var t := d.dot(ld)
		var off := (d - ld * t).length() + maxf(0.0, -t)
		if off < bd:
			bd = off
			best = i
	return null if best < 0 else [lps[best], lps[best]]


## `want` voxels round `at` (the surface), going in along `ld`, the shape's way: the lowest by the shape's distance (lateral
## along `la` and across it, depth along `ld`, each scaled by the shape; a crater's bowl, deepest at the centre) plus its cost per
## layer from the open surface; within `layers` layers and `max_a` deep; no organ, bone only when `bone_ok`; a sparse shape skips
## some (fill). Looks only as far as the wanted voxels need (the radius grows with sqrt(want)), wider only if that is short.
static func _pick(part: VoxelPart, at: Vector3, ld: Vector3, la: Vector3, want: int, layers: int, max_a: float, bone_ok: bool, sp: Dictionary, rng: RandomNumberGenerator, skip: Dictionary) -> Array:
	var vfs := part.vf * part.part_scale
	var lw := ld.cross(la).normalized()
	var ku := float(sp.get("u", 1.0))
	var kw := float(sp.get("w", 1.0))
	var ka := float(sp.get("a", 1.0))
	var lay_k := float(sp.get("lay", 0.5))
	var fill := clampf(float(sp.get("fill", 1.0)), 0.05, 1.0)
	var jit := float(sp.get("jit", Tuning.f("chip.jitter")))
	var cap_r := part.half_ext.length() * 2.0 + vfs
	# (The ellipse that holds the wanted voxels, `layers` deep and `fill` sparse, in the shape's own units; only the cells within
	# it, a ring wider and the slab the depth allows, are looked at: a sphere round it on a trunk was thousands of cells.)
	var r0 := 1.3 * sqrt(float(want) / (PI * ku * kw * fill * float(maxi(1, layers)))) + 1.5
	var front := float(sp.get("front", 6.0))   # (how far out of the entry a surface voxel may lie: round a limb's curve)
	var porg := part.organ
	var pbone := part.bone
	var skin_only: bool = sp.get("skin", false)
	var out := []
	for attempt in 3:
		var r := minf(cap_r, vfs * (maxf(ku, kw) * (r0 + 1.0) + float(layers) + 1.5))
		var lim2 := (r0 + 1.0 + jit) * (r0 + 1.0 + jit)
		var cand := part.voxels_within(at, r)
		var lps := part.local_positions()
		var pre := PackedInt32Array()
		var base := {}
		for i in cand:
			if skip.has(i):
				continue
			if porg.size() > i and porg[i] != 0:
				continue
			if pbone[i] != 0 and not bone_ok:
				continue
			if skin_only and not part.skin_at(i):
				continue
			var d := lps[i] - at
			var a := d.dot(ld)
			if a > max_a or a < -vfs * front:
				continue
			var du := d.dot(la) / (vfs * ku)
			var dw := d.dot(lw) / (vfs * kw)
			if du * du + dw * dw > lim2:
				continue
			var da := maxf(0.0, a) / (vfs * ka)
			pre.append(i)
			base[i] = sqrt(du * du + dw * dw + da * da)
		var depth := _layers(part, pre, layers)
		var scored := []
		for i in pre:
			if not depth.has(i):
				continue
			scored.append([float(base[i]) + lay_k * float(depth[i]) + jit * rng.randf(), i])
		scored.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
		out = []
		var left := scored.size()
		for e: Array in scored:
			if out.size() >= want:
				break
			left -= 1
			# (A sparse shape skips some of the nearest - never the first, at the impact itself - but never so many that it falls short.)
			if fill < 1.0 and not out.is_empty() and rng.randf() > fill and left >= want - out.size():
				continue
			out.append(e[1])
		if out.size() >= want or r >= cap_r:
			break
		r0 *= 1.6
	return out


## HIS HEAD AGAINST A WALL IS GRAZED, NOT DUG INTO (hit "graze": the most voxels it may take; CrashWounds, PartySmash.mark): a scrape as
## deep as his skin, one patch round the spot, and never of his eyes, his nose, his mouth or his beard (`face`: struck there, it is his
## brow or his cheek that is scraped). Nothing stands alone in it: a voxel left with one neighbour goes with the rest. By the head's own
## grid, not by what is drawn of it: a server draws nothing.
const GRAZE_RIM := "#6a2620"

static func face(part: VoxelPart, at: Vector3) -> bool:
	var u := at / part.half_ext
	return u.z > 0.2 and (u.y < -0.2 or u.y < 0.4 and absf(u.x) < 0.62)


static func graze(part: VoxelPart, at: Vector3, want: int) -> Array:
	var lps := part.local_positions()
	var may := []
	for i in part.fx.size():
		if part.alive[i] != 0 and part.bone[i] == 0 and (part.organ.size() <= i or part.organ[i] == 0) and part.skin_at(i) and not face(part, lps[i]):
			may.append(i)
	if may.is_empty() or want <= 0:
		return []
	var from := lps[may[0]]
	for i: int in may:
		if lps[i].distance_squared_to(at) < from.distance_squared_to(at):
			from = lps[i]
	may.sort_custom(func(a: int, b: int) -> bool:
		var da := lps[a].distance_squared_to(from)
		var db := lps[b].distance_squared_to(from)
		return da < db or da == db and a < b)
	var out := may.slice(0, maxi(1, want * 9 / 10))
	# (The tenth part that was kept back: what would stand alone now.)
	var gone := {}
	for i: int in out:
		gone[i] = true
	for i: int in may.slice(out.size(), out.size() + want * 2):
		if out.size() >= want:
			break
		var left := 0
		for o: Vector3i in SIX:
			var q := Vector3i(part.fx[i], part.fy[i], part.fz[i]) + o
			if q.x >= 0 and q.y >= 0 and q.z >= 0 and q.x < part.grid.x and q.y < part.grid.y and q.z < part.grid.z:
				var j: int = part.cellmap[(q.x * part.grid.y + q.y) * part.grid.z + q.z] - 1
				left += int(j >= 0 and part.alive[j] != 0 and not gone.has(j))
		if left <= 1:
			gone[i] = true
			out.append(i)
	return out


## Each candidate's layer from the open surface (0: a face of it is open), only those within `layers` (BFS over `cand`).
static func _layers(part: VoxelPart, cand: PackedInt32Array, layers: int) -> Dictionary:
	var inset := {}
	for i in cand:
		inset[i] = true
	var depth := {}
	var front := []
	var gx := part.grid.x
	var gy := part.grid.y
	var gz := part.grid.z
	var cm := part.cellmap
	var al := part.alive
	var pfx := part.fx
	var pfy := part.fy
	var pfz := part.fz
	for i in cand:
		var x := pfx[i]
		var y := pfy[i]
		var z := pfz[i]
		for o: Vector3i in SIX:
			var qx := x + o.x
			var qy := y + o.y
			var qz := z + o.z
			if qx < 0 or qy < 0 or qz < 0 or qx >= gx or qy >= gy or qz >= gz:
				depth[i] = 0
				front.append(i)
				break
			var j: int = cm[(qx * gy + qy) * gz + qz] - 1
			if j < 0 or al[j] == 0:
				depth[i] = 0
				front.append(i)
				break
	var lv := 0
	while not front.is_empty() and lv + 1 < layers:
		lv += 1
		var nxt := []
		for i in front:
			var x := pfx[i]
			var y := pfy[i]
			var z := pfz[i]
			for o: Vector3i in SIX:
				var qx := x + o.x
				var qy := y + o.y
				var qz := z + o.z
				if qx < 0 or qy < 0 or qz < 0 or qx >= gx or qy >= gy or qz >= gz:
					continue
				var j: int = cm[(qx * gy + qy) * gz + qz] - 1
				if j >= 0 and al[j] != 0 and inset.has(j) and not depth.has(j):
					depth[j] = lv
					nxt.append(j)
		front = nxt
	return depth


## The chips in at most `k` compact pieces (each a cluster round a seed: the seeds spread farthest apart; deterministic), none of
## fewer than chip.piece_min_vox voxels (a small one joins its nearest). [[indices], outward local].
static func _split(part: VoxelPart, idx: Array, k: int, outward: Vector3) -> Array:
	if idx.is_empty():
		return []
	k = clampi(k, 1, idx.size())
	if k <= 1:
		return [[idx, outward]]
	var lps := part.local_positions()
	var seeds := [int(idx[0])]
	var dmin := []
	for i in idx:
		dmin.append(lps[int(i)].distance_squared_to(lps[seeds[0]]))
	while seeds.size() < k:
		var bi := -1
		var bd := -1.0
		for n in idx.size():
			if float(dmin[n]) > bd:
				bd = float(dmin[n])
				bi = n
		if bd <= 0.0:
			break
		seeds.append(int(idx[bi]))
		for n in idx.size():
			dmin[n] = minf(float(dmin[n]), lps[int(idx[n])].distance_squared_to(lps[int(idx[bi])]))
	var g := []
	for s in seeds.size():
		g.append([])
	for i in idx:
		var best := 0
		var bd2 := INF
		for s in seeds.size():
			var d := lps[int(i)].distance_squared_to(lps[int(seeds[s])])
			if d < bd2:
				bd2 = d
				best = s
		(g[best] as Array).append(i)
	# (A piece too small to see joins the nearest bigger one.)
	var mn := maxi(1, Tuning.i("chip.piece_min_vox"))
	var merged := true
	while merged and g.size() > 1:
		merged = false
		for s in g.size():
			if (g[s] as Array).size() < mn:
				var c := lps[int(seeds[s])]
				var to := -1
				var td := INF
				for o in g.size():
					if o != s and lps[int(seeds[o])].distance_squared_to(c) < td:
						td = lps[int(seeds[o])].distance_squared_to(c)
						to = o
				(g[to] as Array).append_array(g[s])
				g.remove_at(s)
				seeds.remove_at(s)
				merged = true
				break
	var out := []
	for s in g.size():
		if not (g[s] as Array).is_empty():
			out.append([g[s], outward])
	return out


## The chips themselves coloured the element's way before they come off (their pieces read as char, ice, grit...).
static func _colour(part: VoxelPart, idx: Array, sp: Dictionary) -> void:
	var tint := _tint(String(sp.get("tint", "none")))
	var tk := float(sp.get("tint_k", 0.0))
	if idx.is_empty() or tint.a <= 0.0 or tk <= 0.0:
		return
	var touched := []
	for i in idx:
		if int(i) >= 0 and int(i) < part.colors.size() and part.alive[int(i)] != 0:
			part.colors[int(i)] = _mix(part.colors[int(i)], tint, tk)
			touched.append(int(i))
	if not touched.is_empty():
		part.refresh_colors(touched)


## The opening (`gone`: the cells the blow and the chips took) marked the element's way: the lip (the live cells against it,
## chip.rim_rings deep) in the shape's rim colour (chip.rim_dark when it has none: dark, so even a light notch reads at 12 m), with
## the shape's edge colour on the first ring when it has one (fire's ember); the next ring in its tint. On the skin's colour and
## on the wound's own drawing (part.fine.tint, read by FineBody.wound_color).
static func _mark(part: VoxelPart, gone: Array, sp: Dictionary) -> void:
	if gone.is_empty():
		return
	var rim := _tint(String(sp.get("rim", String(Tuning.value("chip.rim_dark")))))
	var rim_k := float(sp.get("rim_k", Tuning.f("chip.rim_dark_k")))
	var edge := _tint(String(sp.get("edge", "none")))
	var edge_k := float(sp.get("edge_k", 0.0))
	var tint := _tint(String(sp.get("tint", "none")))
	var wall_k := float(sp.get("wall_k", 0.0))
	# The rings out from the opening: the edge (one ring, when the shape has one: fire's ember), the lip (chip.rim_rings), the walls.
	var plan := []
	if edge.a > 0.0 and edge_k > 0.0:
		plan.append([edge, edge_k])
	for k in Tuning.i("chip.rim_rings"):
		plan.append([rim, rim_k])
	if wall_k > 0.0 and tint.a > 0.0:
		plan.append([tint, wall_k])
	var seen := {}
	for i in gone:
		seen[int(i)] = true
	var front := gone.duplicate()
	var gx := part.grid.x
	var gy := part.grid.y
	var gz := part.grid.z
	var cm := part.cellmap
	var al := part.alive
	var nf := part.fx.size()
	var pfx := part.fx
	var pfy := part.fy
	var pfz := part.fz
	var pbone := part.bone
	var ft: Dictionary = part.fine.get("tint", {}) if not part.fine.is_empty() else {}
	var touched := []
	for ring in plan.size():
		var nxt := []
		for i in front:
			var ii := int(i)
			if ii < 0 or ii >= nf:
				continue
			var x := pfx[ii]
			var y := pfy[ii]
			var z := pfz[ii]
			for o: Vector3i in SIX:
				var qx := x + o.x
				var qy := y + o.y
				var qz := z + o.z
				if qx < 0 or qy < 0 or qz < 0 or qx >= gx or qy >= gy or qz >= gz:
					continue
				var j: int = cm[(qx * gy + qy) * gz + qz] - 1
				if j >= 0 and al[j] != 0 and not seen.has(j):
					seen[j] = true
					nxt.append(j)
		front = nxt
		var col: Color = plan[ring][0]
		var k: float = plan[ring][1]
		if col.a <= 0.0 or k <= 0.0:
			continue
		for j in nxt:
			# (Bone keeps more of its own ivory: it shows in the wound.)
			var kk := k * (0.5 if pbone[j] != 0 else 1.0)
			part.colors[j] = _mix(part.colors[j], col, kk)
			if not part.fine.is_empty():
				ft[j] = Color(col.r, col.g, col.b, kk)
			touched.append(j)
	if not part.fine.is_empty():
		part.fine["tint"] = ft
	if not touched.is_empty():
		part.refresh_colors(touched)


## The puff where it struck: dust in the school's colour at chip.dust_energy (Guy: glowing-dust mode colours wound dust by the
## school, 40% energy; warm white with no school), chip.dust_n [light, heavy] grains by the damage; fire's char smokes too.
## Drawing only (none in a game with no screen).
## Who draws the impact dust instead of Fx's soft puff: Callable(at: Vector3, normal: Vector3, n: int, tint: Color, school: String)
## (VfxDirector sets it while it is in the scene). Empty: Fx's puff. It is kept on SolidLink.dust_hook, the effects' door with
## no compile-time tie: a VfxDirector writing HitChips.dust_hook pulled HitChips' chain (VoxelPart, Fighter, the autoloads)
## into the pure effect suites' compile (integration fix round 1).


static func _dust(part: VoxelPart, at_w: Vector3, dir_w: Vector3, dmg: float, school: String, sp: Dictionary) -> void:
	if Fx.current == null or Fx.current.headless or not part.is_inside_tree():
		return
	var dn: Array = Tuning.arr("chip.dust_n")
	var s := clampf(dmg / float(dn[2]), 0.0, 1.0)
	var n := roundi(lerpf(float(dn[0]), float(dn[1]), s))
	var col := Color(String(Grammar.school(school).get("color", Tuning.value("chip.dust_no_school")))) if school != "" else Color(String(Tuning.value("chip.dust_no_school")))
	var e := Tuning.f("chip.dust_energy")
	var tint := Color(lerpf(0.5, col.r, e), lerpf(0.5, col.g, e), lerpf(0.5, col.b, e), Tuning.f("chip.dust_alpha"))
	var normal := (-dir_w + Vector3.UP * 0.3).normalized()
	var dust_hook := SolidLink.dust_hook
	if dust_hook.is_valid():
		# (a scene with the spell VFX toolkit draws the dust in its own crisp voxels: the bible's dust is shaded cubes, never
		# a soft blob over the body)
		dust_hook.call(at_w, normal, n, tint, school)
		return
	# (Only the puff: Fx's dust flings sand-coloured grains under it, which on a body read as bright cream chunks of it - the
	# wound's real pieces are the chips' own Chunks.)
	for ps in Fx.current.make_burst("dust", at_w, n, normal, Tuning.f("chip.dust_speed"), tint):
		if ps is GPUParticles3D and (ps as GPUParticles3D).draw_pass_1 == Fx._draw_mesh("sandgrain"):
			(ps as GPUParticles3D).visible = false
	if String(sp.get("smoke", "")) != "":
		Fx.current.burst("smoke", at_w, maxi(2, n / 2), Vector3.UP, 1.0, Color(String(sp.smoke)))


## The wizard's wounds drawn dim (chip.wound_glow for what a wound bares, chip.inner_flesh for the skin seen from inside): a hole
## with flesh and bone in it, not a lit cap (Wrecksmith lights a man's wounds at 0.5-0.7; Ordan's night academy reads that as fire).
static func _dim(f: Fighter) -> void:
	if f == null or not is_instance_valid(f):
		return
	var g := Tuning.f("chip.wound_glow")
	var fl := Tuning.f("chip.inner_flesh")
	for p in f.parts:
		if not is_instance_valid(p) or (p as VoxelPart).fine.is_empty():
			continue
		var fine: Dictionary = (p as VoxelPart).fine
		for k in ["wmi", "fmi"]:
			var mi = fine.get(k)
			if mi != null and is_instance_valid(mi):
				(mi as GeometryInstance3D).set_instance_shader_parameter("bare_glow", g)
		if fine.get("inner_on", false):
			for k in ["mi", "far_mi", "jaw_mi"]:
				var o = fine.get(k)
				if o != null and is_instance_valid(o):
					(o as GeometryInstance3D).set_instance_shader_parameter("inner_flesh", fl)


static func _tint(name: String) -> Color:
	if name.begins_with("#"):
		return Color(name)
	match name:
		"char": return Fire.CHAR
		"frost": return Fire.FROST
		"scorch": return Fire.SCORCH
		"necrosis": return Fire.NECROSIS
	return Color(0, 0, 0, 0)


static func _mix(c: Color, t: Color, k: float) -> Color:
	var m := c.lerp(t, clampf(k, 0.0, 1.0))
	m.a = c.a
	return m


## Lumps of the part the chips cut loose (not a limb's end: chips never sever) fall as pieces.
static func _loose(f: Fighter, part: VoxelPart, res: Dictionary, dir_w: Vector3) -> void:
	if part == f.torso:
		return
	var before_n := part.alive_count
	for lump in part.loose_lumps():
		if part.near_child_anchor(lump) or lump.size() >= 0.4 * before_n or lump.size() == before_n:
			continue
		var idx := Array(lump)
		var vox := part.remove_voxels(idx, false)
		var piece = Chunk.spawn(part, vox, dir_w) if not vox.is_empty() else null
		res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": piece != null, "chip": "loose"})


## After the blow: a lump Wrecksmith let go without a piece (break_loose's two voxels or fewer) falls as one.
static func rescue(res: Dictionary, dir_w: Vector3, style: Dictionary = {}) -> int:
	var n := 0
	if not on:
		return n
	for r: Dictionary in res.get("removed", []):
		if not r.has("chunk") or bool(r.chunk) or (r.voxels as Array).is_empty():
			continue
		var part = r.part
		if not is_instance_valid(part) or not (part is VoxelPart) or (part as VoxelPart).freeze:
			continue
		Chunk.style = style.duplicate()
		var made := Chunk.spawn(part, r.voxels, dir_w) != null
		Chunk.style = {}
		if made:
			r.chunk = true
			n += 1
	return n


## The style a blow's own pieces fall in (SpellHits.apply writes it on the chip block: a rune's piece_max, tint and fling,
## RuneTrap._vox_style), for Chunk.style; empty for an unstyled blow (the shape's own pieces).
static func _style_of(info: Dictionary) -> Dictionary:
	return (info.get("style", {}) as Dictionary).duplicate()


## After the blow: every piece the blow knocked off this time (Chunk.made from `made0`: the chips, the blow's own wound, what it
## let go) comes off the element's way: the shape's piece colour mixed in (piece / piece_k; chip.piece_dark for the rest: flesh
## pieces shaded as flesh, not bright red), and drawn as piece_kind (frost: 7, ice - glassy, no wet flesh glow; fire, lightning,
## light, rot, time: 8, dry and matte), so a frost blow's shards read as ice and a fire blow's crumbs as char, however deep the
## blow cut on its own. Only the look of the pieces (their voxels, weight and the body are as they were). Returns how many pieces
## it finished.
static func finish(res: Dictionary, made0: int) -> int:
	var ci: Dictionary = res.get("chip", {})
	var shape := String(ci.get("shape", ""))
	if not on or shape == "" or Chunk.made <= made0:
		return 0
	var sp := _shape(shape)
	var tint := _tint(String(sp.get("piece", sp.get("tint", "none"))))
	var pk := float(sp.get("piece_k", 0.0))
	if tint.a <= 0.0 or pk <= 0.0:
		tint = _tint(String(Tuning.value("chip.piece_dark")))
		pk = Tuning.f("chip.piece_dark_k")
	var st: Dictionary = ci.get("style", {})
	if not st.is_empty() and (pk <= 0.0 or (st.get("tint", Color(0, 0, 0, 0)) as Color).a > 0.0 or not (sp.has("piece") or sp.has("piece_k"))):
		# (a styled blow's pieces keep the colour its own way gave them (Chunk._spawn_styled: a fire rune's char, an ice rune's
		# rime, a water rune's untinted spray): the shape's colour is not mixed over the blow's own)
		pk = 0.0
	var kind := int(sp.get("piece_kind", -1))
	# (What it took, as the result tells it, in the colour its pieces are drawn in.)
	for r: Dictionary in res.get("removed", []):
		for v: Dictionary in r.get("voxels", []):
			if v.has("color"):
				v.color = _mix(v.color as Color, tint, pk)
	var fresh := mini(Chunk.made - made0, Chunk.all.size())
	var n := 0
	for k in range(Chunk.all.size() - fresh, Chunk.all.size()):
		var ch = Chunk.all[k]
		if not is_instance_valid(ch):
			continue
		for c in (ch as Node).get_children():
			if not (c is MultiMeshInstance3D) or (c as MultiMeshInstance3D).multimesh == null:
				continue
			# (Through the buffer, as Chunk.spawn wrote it: 12 numbers of transform, then 4 of colour, then 4 of what it is.)
			var mm := (c as MultiMeshInstance3D).multimesh
			var buf := mm.buffer
			var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
			if mm.instance_count <= 0 or buf.size() < stride * mm.instance_count:
				continue
			for i in mm.instance_count:
				var o := i * stride + 12
				if pk > 0.0 and mm.use_colors:
					# (Torn cloth keeps the robe's colour: dyed through, a sleeve torn off lay there violet like a gut.)
					var cloth := mm.use_custom_data and buf[o + 7] > 0.5 and roundi(buf[o + 4] * 16.0) % 16 == 8
					var col := _mix(Color(buf[o], buf[o + 1], buf[o + 2], buf[o + 3]), tint, pk * (Tuning.f("chip.cloth_tint_k") if cloth else 1.0))
					buf[o] = col.r
					buf[o + 1] = col.g
					buf[o + 2] = col.b
				if kind >= 0 and mm.use_custom_data:
					var q := o + (4 if mm.use_colors else 0)
					if buf[q + 3] > 0.5:
						var kc := floori(buf[q] * 16.0 + 0.5)
						buf[q] = float(kc - posmod(kc, 16) + kind) / 16.0
			mm.buffer = buf
		n += 1
	return n


## Matter, after Fire.tick (`out`: its result): what the burn and the frostbite ate away (Wrecksmith only took those voxels)
## falls as crumbs, in their burnt or frozen colours: each spot's own (the voxels of a part gathered by chip.crumb_cluster_m
## cells of its frame, so a crumb is a local piece, never one rigid lump spanning a limb), at most chip.crumb_pieces_per_s pieces
## a second (a spot's crumbs wait and fall together when there is none to spare; none is lost). A frozen part's crumbs wait
## until it moves again.
static func crumbs(out: Dictionary, dt: float) -> int:
	if not on:
		return 0
	var rate := Tuning.f("chip.crumb_pieces_per_s")
	var cl := Tuning.f("chip.crumb_cluster_m")
	_tokens = minf(rate, _tokens + rate * dt)
	for r: Dictionary in out.get("removed", []):
		var p = r.part
		if not is_instance_valid(p) or (r.voxels as Array).is_empty():
			continue
		var part := p as VoxelPart
		if part.fighter is Fighter:
			_dim(part.fighter as Fighter)   # (a burn's wound is drawn as dim as a blow's)
		var lps := part.local_positions()
		var id: int = (p as Object).get_instance_id()
		for v: Dictionary in r.voxels:
			var lp: Vector3 = lps[int(v.i)] if v.has("i") and int(v.i) < lps.size() else part.to_local(v.p as Vector3)
			var key := "%d:%s" % [id, Vector3i((lp / cl).floor())]
			if not _pending.has(key):
				_pending[key] = {"part": p, "voxels": []}
			(_pending[key].voxels as Array).append(v)
	var made := 0
	for key in _pending.keys():
		if _tokens < 1.0:
			break
		var e: Dictionary = _pending[key]
		if not is_instance_valid(e.part):
			_pending.erase(key)
			continue
		if (e.part as VoxelPart).freeze:
			continue
		_pending.erase(key)
		var c: Chunk = Chunk.spawn(e.part, e.voxels, Vector3.ZERO)
		if c != null:
			c.linear_velocity = (e.part as VoxelPart).velocity_at(c.global_position) + Vector3(0, -0.2, 0)
			_tokens -= 1.0
			made += 1
	return made


## (Tests and probes: back to the start - chipping on, no clothes hook, no crumbs waiting, no crumb pieces to spare - so a run's
## result never depends on what ran before it.)
static func reset() -> void:
	on = true
	cloth = Callable()
	_tokens = 0.0
	_pending.clear()


## (Tests: crumbs still waiting for a piece.)
static func pending_voxels() -> int:
	var n := 0
	for k in _pending:
		n += (_pending[k].voxels as Array).size()
	return n

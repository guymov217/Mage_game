class_name HitChips
extends RefCounted
## EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT (Guy's order, CLAUDE.md; docs/DESIGN.md "החלטות על פיזיקה והרס":
## "כל מכה לוקחת ווקסלים מהגוף בנקודת הפגיעה (החלטה של גיא)"). Ordan's floor under Wrecksmith's wounds: a blow that did damage on a wizard and took too few voxels where it
## landed takes more there, as many as the damage says (chip.vox_per_dmg a point of damage, chip.vox_min..chip.vox_max), as deep
## as the damage says (one surface layer for a light hit, chip.depth_vox_per_dmg layers more per point, bone only from
## chip.bone_dmg), in the shape its element takes them (data/schools.json element.chip; data/tuning.json chip.shapes):
##   char     fire: a shallow wide patch, blackened, crumbling off as a few crumbs
##   shatter  frost: surface chips frosted white, split into chip.shapes.shatter.pieces shards thrown outward
##   pit      lightning: a narrow scorched pit where it went in and a smaller one (chip.pit_exit_share) where it came out
##   sand     air: a sparse one-voxel-deep disc of grit blown off along the gust, in a few small pieces
##   squeeze  telekinesis: a lens flattened across the blow, squeezed out along the surface normal
##   crater   a blunt blow (earth, metal, a falling column...): a round crater
##   slice    an edge: a thin slab across the blow;   punch  a point: a short channel along it
##   erode    water (blood, alchemy, shadow): a shallow scoop, darkened wet;   scorch  light: a tiny shallow scorched patch
##   rot      necromancy (Fire.NECROSIS);   crumble  time (dust-grey)
##   blow     the school strikes as its blow does: crater / slice / punch by the blow's type;  chaos: one of chip.chaos, by seed
## Only blows that carry a "chip" block are touched (SpellHits.hit_dict sets it; Wrecksmith's own blows never do, so its suites
## are bit-identical). Never double-counted: what the blow already took within chip.near_m of the impact counts toward the floor.
## Never hollow: the chips are taken from the outside in (layer by layer from the open surface), so what opens is the flesh and
## the bone under it; organ voxels (brain, heart...) are never chipped (they stay under Wrecksmith's own caps). Every chip falls
## as a real piece (Chunk.spawn: local, under Chunk's cap, put to sleep when still); none vanishes. The element marks the blow's
## own wound too, even where it took enough by itself: the voxels it cut and the rim round them take the shape's tint, and every
## piece the blow knocked off is drawn the element's way (finish: frost shards as ice, fire crumbs as char).
##
## THE CLOTHES HOOK (task "clothes break too", not on main yet): `HitChips.cloth` is a Callable
##     cloth.call(part: VoxelPart, at: Vector3 (world), dir: Vector3, dmg: float, school: String) -> float
## returning the share of the damage that reaches the body through the robe (0..1). It is empty today (all of it reaches the
## body). When the clothes layer lands it registers itself here and does the cloth's side first (holes, slits, burns or
## shatters the robe; a wet robe resists fire); it returns 0 for a light or glancing hit (cloth only: no wound, no body voxels:
## take() then returns [] and Wrecksmith's own crater or cut is suppressed too) and the remainder once the robe is holed through
## (the body loses voxels for that share only).

static var on := true                    ## (tests and probes: off = Wrecksmith's blows exactly as they were)
static var cloth: Callable = Callable()  ## the clothes hook (above)
static var calls := 0                    ## (tests: how many blows came through take())
static var _tokens := 0.0                ## crumbs: pieces that may be made now (chip.crumb_pieces_per_s)
static var _pending := {}                ## crumbs waiting for a piece: part instance id -> {part, voxels}

const SIX: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const DUST := Color(0.52, 0.5, 0.46)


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


## How many voxels a blow of `dmg` (after the clothes took their share) takes at least.
static func target(dmg: float) -> int:
	if dmg <= Tuning.f("chip.min_dmg"):
		return 0
	return clampi(roundi(Tuning.f("chip.vox_per_dmg") * dmg), Tuning.i("chip.vox_min"), Tuning.i("chip.vox_max"))


## Fighter.apply_hit's hook (just before its wound/removal block; `dmg` is final there). `lp`, `ld`: the impact point and the
## blow's way in the part's frame. Returns the blow's own remove set (unchanged, or [] when the clothes took the whole hit); the
## chips it adds are taken here, fall as pieces, and are written into res.removed ({"chip": shape}).
static func take(f: Fighter, part: VoxelPart, hit: Dictionary, lp: Vector3, ld: Vector3, dmg: float, type: String, remove: Array, res: Dictionary) -> Array:
	if not on or res.get("blocked", false) or part == null or part.severed or part.missing or part.alive_count <= 0:
		return remove
	calls += 1
	var info: Dictionary = hit.get("chip", {})
	var dir_w: Vector3 = (hit.dir as Vector3).normalized() if (hit.dir as Vector3).length() > 0.001 else Vector3.DOWN
	var through := 1.0
	if cloth.is_valid():
		through = clampf(float(cloth.call(part, part.global_transform * lp, dir_w, dmg, String(info.get("school", "")))), 0.0, 1.0)
		if through <= 0.0:
			res["cloth_only"] = true
			return []
	var eff := dmg * through
	var n := target(eff)
	if n <= 0:
		return remove
	var vfs := part.vf * part.part_scale
	var rng := RandomNumberGenerator.new()
	var cell := Vector3i((lp / vfs).round())
	rng.seed = hash([String(part.part_name), cell, roundi(eff * 10.0), part.alive_count, String(info.get("school", "")), type])
	var shape := String(info.get("shape", "")) if String(info.get("shape", "")) != "" else shape_of(String(info.get("school", "")), type, rng)
	var sp: Dictionary = (Tuning.value("chip.shapes") as Dictionary).get(shape, (Tuning.value("chip.shapes") as Dictionary).crater)
	var entry: Variant = _entry(part, lp, ld)
	if entry == null:
		return remove
	var at: Vector3 = entry[0]
	var exit: Vector3 = entry[1]
	# The element marks the blow's own wound too (frost-white shards, charred crumbs...), even where it took enough itself.
	_colour(part, remove, sp)
	# Never double-counted: what the blow itself took at the impact counts toward the floor.
	var near := Tuning.f("chip.near_m")
	var lps := part.local_positions()
	var have := 0
	for i in remove:
		if int(i) >= 0 and int(i) < lps.size() and lps[int(i)].distance_to(at) <= near:
			have += 1
	var want := n - have
	if want <= 0:
		res["chip"] = {"shape": shape, "target": n, "took": 0, "at": part.global_transform * at}
		return remove
	var skip := {}
	for i in remove:
		skip[int(i)] = true
	var layers := 1 + int(floor(eff * Tuning.f("chip.depth_vox_per_dmg")))
	var thick := 2.0 * (absf(ld.x) * part.half_ext.x + absf(ld.y) * part.half_ext.y + absf(ld.z) * part.half_ext.z)
	var max_a := maxf(vfs * 1.01, Tuning.f("chip.depth_max_share") * thick * float(sp.get("deep", 1.0)))
	layers = maxi(1, mini(roundi(float(layers) * float(sp.get("deep", 1.0))), int(ceil(max_a / vfs))))
	var bone_ok := eff >= Tuning.f("chip.bone_dmg")
	var groups := []   # [[indices], outward local]
	var main := _pick(part, at, ld, la_of(hit, part, ld), want, layers, max_a, bone_ok, sp, rng, skip)
	if main.is_empty() and not bone_ok:
		# (Where the bone lies bare under the skin - a hand, a shin's edge - a light hit chips the bone's surface: one layer.)
		main = _pick(part, at, ld, la_of(hit, part, ld), want, 1, max_a, true, sp, rng, skip)
	for i in main:
		skip[i] = true
	if shape == "pit" and exit.distance_to(at) > 2.0 * vfs:
		var back := _pick(part, exit, -ld, la_of(hit, part, ld), maxi(1, roundi(float(want) * Tuning.f("chip.pit_exit_share"))), layers, max_a, bone_ok, sp, rng, skip)
		if not back.is_empty():
			groups.append([back, ld])
	if main.is_empty() and groups.is_empty():
		return remove
	var k := mini(int(sp.get("pieces", 1)), Tuning.i("chip.pieces_max") - groups.size())
	groups = _split(part, main, at, ld, la_of(hit, part, ld), maxi(1, k), -ld) + groups
	var took := 0
	for g: Array in groups:
		took += (g[0] as Array).size()
		_drop(f, part, g[0], g[1], dir_w, sp, res, shape)
	res["chip"] = {"shape": shape, "target": n, "took": took, "at": part.global_transform * at}
	# Nothing of him is left hanging in the air: a lump the chips cut loose (which Wrecksmith's break_loose sees only when the
	# blow took voxels of its own) falls as a piece too; a limb's end never (chips never sever).
	if remove.is_empty():
		_loose(f, part, res, dir_w)
	return remove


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
	var al := part.alive
	var reach := part.half_ext.length() * 2.0 + vfs * 4.0
	var o := lp - ld * reach
	for bore: float in [vfs * 0.9, vfs * 1.8, vfs * 3.5]:
		var lo := INF
		var hi := -INF
		var ilo := -1
		var ihi := -1
		for i in part.voxels_within(lp, reach):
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
	for i in lps.size():
		if al[i] == 0:
			continue
		var d := lps[i] - o
		var t := d.dot(ld)
		var off := (d - ld * t).length() + maxf(0.0, -t)
		if off < bd:
			bd = off
			best = i
	return null if best < 0 else [lps[best], lps[best]]


## `want` voxels round `at` (the surface), going in along `ld`, the shape's way: the lowest by the shape's distance (lateral
## along `la` and across it, depth along `ld`, each scaled by the shape) plus its cost per layer from the open surface; within
## `layers` layers and `max_a` deep; no organ, bone only when `bone_ok`; a sparse shape skips some (fill).
static func _pick(part: VoxelPart, at: Vector3, ld: Vector3, la: Vector3, want: int, layers: int, max_a: float, bone_ok: bool, sp: Dictionary, rng: RandomNumberGenerator, skip: Dictionary) -> Array:
	var vfs := part.vf * part.part_scale
	var lw := ld.cross(la).normalized()
	var ku := float(sp.get("u", 1.0))
	var kw := float(sp.get("w", 1.0))
	var ka := float(sp.get("a", 1.0))
	var lay_k := float(sp.get("lay", 0.5))
	var fill := float(sp.get("fill", 1.0))
	var jit := Tuning.f("chip.jitter")
	var spread := maxf(ku, kw) / maxf(0.2, minf(1.0, fill))
	var r := minf(part.half_ext.length() * 2.0 + vfs, vfs * (2.5 + spread * (1.2 + sqrt(float(want)) * 0.9)) + vfs * float(layers))
	var cand := part.voxels_within(at, r)
	var lps := part.local_positions()
	var depth := _layers(part, cand, layers)
	var scored := []
	for i in cand:
		if skip.has(i) or not depth.has(i):
			continue
		if part.organ.size() > i and part.organ[i] != 0:
			continue
		if part.bone[i] != 0 and not bone_ok:
			continue
		var d := lps[i] - at
		var a := d.dot(ld)
		if a > max_a or a < -vfs * 6.0:
			continue
		var du := d.dot(la) / (vfs * ku)
		var dw := d.dot(lw) / (vfs * kw)
		var da := maxf(0.0, a) / (vfs * ka)
		var s := sqrt(du * du + dw * dw + da * da) + lay_k * float(depth[i]) + jit * rng.randf()
		scored.append([s, i])
	scored.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var out := []
	var left := scored.size()
	for e: Array in scored:
		if out.size() >= want:
			break
		left -= 1
		# (A sparse shape skips some of the nearest - never the first, at the impact itself - but never so many that it falls short.)
		if fill < 1.0 and not out.is_empty() and rng.randf() > fill and left >= want - out.size():
			continue
		out.append(e[1])
	return out


## Each candidate's layer from the open surface (0: a face of it is open), only those within `layers` (BFS over `cand`).
static func _layers(part: VoxelPart, cand: PackedInt32Array, layers: int) -> Dictionary:
	var inset := {}
	for i in cand:
		inset[i] = true
	var depth := {}
	var front := []
	for i in cand:
		for o: Vector3i in SIX:
			var j := part._cell(part.fx[i] + o.x, part.fy[i] + o.y, part.fz[i] + o.z)
			if j < 0 or part.alive[j] == 0:
				depth[i] = 0
				front.append(i)
				break
	var lv := 0
	while not front.is_empty() and lv + 1 < layers:
		lv += 1
		var nxt := []
		for i in front:
			for o: Vector3i in SIX:
				var j := part._cell(part.fx[i] + o.x, part.fy[i] + o.y, part.fz[i] + o.z)
				if j >= 0 and part.alive[j] != 0 and inset.has(j) and not depth.has(j):
					depth[j] = lv
					nxt.append(j)
		front = nxt
	return depth


## The chips in `k` pieces: by the angle round the blow's line (shards, crumbs, grit). [[indices], outward local].
static func _split(part: VoxelPart, idx: Array, at: Vector3, ld: Vector3, la: Vector3, k: int, outward: Vector3) -> Array:
	if idx.is_empty():
		return []
	k = mini(k, idx.size())
	if k <= 1:
		return [[idx, outward]]
	var lw := ld.cross(la).normalized()
	var lps := part.local_positions()
	var g := []
	for s in k:
		g.append([])
	for i in idx:
		var d: Vector3 = lps[i] - at
		var ang := atan2(d.dot(lw), d.dot(la)) + PI
		(g[clampi(int(ang / TAU * float(k)), 0, k - 1)] as Array).append(i)
	var out := []
	for s in k:
		if not (g[s] as Array).is_empty():
			out.append([g[s], outward])
	return out


## One group of chips off the body: coloured the element's way (the rim round it too), taken (Wrecksmith's remove_voxels:
## blood smeared where the shape bleeds), and dropped as a piece moving the shape's way.
static func _drop(f: Fighter, part: VoxelPart, idx: Array, outward: Vector3, dir_w: Vector3, sp: Dictionary, res: Dictionary, shape: String) -> void:
	_colour(part, idx, sp)
	var vox := part.remove_voxels(idx, bool(sp.get("blood", true)))
	var piece: Chunk = null
	if not part.freeze and not vox.is_empty():
		piece = Chunk.spawn(part, vox, dir_w)
		if piece != null:
			var basis := part.global_transform.basis.orthonormalized()
			var out_w := (basis * outward).normalized()
			piece.linear_velocity = part.velocity_at(piece.global_position) + out_w * float(sp.get("out", 0.5)) + dir_w * float(sp.get("blow", 0.5)) + Vector3(0, 0.4, 0)
	res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": piece != null, "chip": shape})


## `idx` (about to come off) and the rim round them coloured the element's way (chip.shapes.<shape>.tint / tint_k / rim_k).
static func _colour(part: VoxelPart, idx: Array, sp: Dictionary) -> void:
	var tint := _tint(String(sp.get("tint", "none")))
	if idx.is_empty() or tint.a <= 0.0:
		return
	var tk := float(sp.get("tint_k", 0.0))
	var rk := float(sp.get("rim_k", 0.0))
	var touched := []
	var lps := part.local_positions()
	var mine := {}
	var c := Vector3.ZERO
	for i in idx:
		if int(i) < 0 or int(i) >= lps.size() or part.alive[int(i)] == 0:
			continue
		mine[int(i)] = true
		c += lps[int(i)]
		if tk > 0.0:
			part.colors[int(i)] = _mix(part.colors[int(i)], tint, tk)
			touched.append(int(i))
	if mine.is_empty():
		return
	if rk > 0.0:
		var vfs := part.vf * part.part_scale
		c /= float(mine.size())
		for j in part.voxels_within(c, vfs * (Tuning.f("chip.rim_vox") + Tuning.f("chip.rim_per_cbrt") * pow(float(mine.size()), 1.0 / 3.0))):
			if not mine.has(j):
				part.colors[j] = _mix(part.colors[j], tint, rk * (0.5 if part.bone[j] != 0 else 1.0))
				touched.append(j)
	if not touched.is_empty():
		part.refresh_colors(touched)


static func _tint(name: String) -> Color:
	match name:
		"char": return Fire.CHAR
		"frost": return Fire.FROST
		"scorch": return Fire.SCORCH
		"necrosis": return Fire.NECROSIS
		"wet": return Color(0.0, 0.0, 0.0, 1.0)   # (darkened: soaked)
		"dust": return DUST
	return Color(0, 0, 0, 0)


static func _mix(c: Color, t: Color, k: float) -> Color:
	var m := c.lerp(t, clampf(k, 0.0, 1.0))
	m.a = c.a
	return m


## Lumps of the part the chips cut loose (not a limb's end: chips never sever) fall as pieces.
static func _loose(f: Fighter, part: VoxelPart, res: Dictionary, dir_w: Vector3) -> void:
	if part == f.torso:
		return
	var before := part.alive_count
	for lump in part.loose_lumps():
		if part.near_child_anchor(lump) or lump.size() >= 0.4 * before or lump.size() == before:
			continue
		var idx := Array(lump)
		var vox := part.remove_voxels(idx, false)
		var piece = Chunk.spawn(part, vox, dir_w) if not part.freeze and not vox.is_empty() else null
		res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": piece != null, "chip": "loose"})


## SpellHits.apply, after the blow: a lump Wrecksmith let go without a piece (break_loose's two voxels or fewer) falls as one.
static func rescue(res: Dictionary, dir_w: Vector3) -> int:
	var n := 0
	if not on:
		return n
	for r: Dictionary in res.get("removed", []):
		if not r.has("chunk") or bool(r.chunk) or (r.voxels as Array).is_empty():
			continue
		var part = r.part
		if not is_instance_valid(part) or not (part is VoxelPart) or (part as VoxelPart).freeze:
			continue
		if Chunk.spawn(part, r.voxels, dir_w) != null:
			r.chunk = true
			n += 1
	return n


## SpellHits.apply, after the blow: every piece the blow knocked off this time (Chunk.made from `made0`: the chips, the blow's
## own wound, what it let go) comes off the element's way: the shape's piece_k of its tint mixed in, and drawn as piece_kind
## (frost: 7, ice - glassy, no wet flesh glow; fire, lightning, light, rot, time: 8, dry and matte), so a frost blow's shards read as
## ice and a fire blow's crumbs as char, however deep the blow cut on its own. Only the look of the pieces (their voxels, weight and
## the body are as they were). Returns how many pieces it finished.
static func finish(res: Dictionary, made0: int) -> int:
	var ci: Dictionary = res.get("chip", {})
	var shape := String(ci.get("shape", ""))
	if not on or shape == "" or Chunk.made <= made0:
		return 0
	var sp: Dictionary = (Tuning.value("chip.shapes") as Dictionary).get(shape, {})
	var tint := _tint(String(sp.get("tint", "none")))
	var pk := float(sp.get("piece_k", 0.0))
	var kind := int(sp.get("piece_kind", -1))
	if tint.a <= 0.0 or (pk <= 0.0 and kind < 0):
		return 0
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
					var col := _mix(Color(buf[o], buf[o + 1], buf[o + 2], buf[o + 3]), tint, pk)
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
## falls as crumbs, in their burnt or frozen colours, at most chip.crumb_pieces_per_s pieces a second (a part's crumbs wait
## and fall together when there is none to spare; none is lost).
static func crumbs(out: Dictionary, dt: float) -> int:
	if not on:
		return 0
	var rate := Tuning.f("chip.crumb_pieces_per_s")
	_tokens = minf(rate, _tokens + rate * dt)
	for r: Dictionary in out.get("removed", []):
		var p = r.part
		if not is_instance_valid(p) or (r.voxels as Array).is_empty():
			continue
		var key: int = (p as Object).get_instance_id()
		if not _pending.has(key):
			_pending[key] = {"part": p, "voxels": []}
		(_pending[key].voxels as Array).append_array(r.voxels)
	var made := 0
	for key in _pending.keys():
		if _tokens < 1.0:
			break
		var e: Dictionary = _pending[key]
		_pending.erase(key)
		if not is_instance_valid(e.part) or (e.part as VoxelPart).freeze:
			continue
		var c: Chunk = Chunk.spawn(e.part, e.voxels, Vector3.ZERO)
		if c != null:
			c.linear_velocity = (e.part as VoxelPart).velocity_at(c.global_position) + Vector3(0, -0.2, 0)
			_tokens -= 1.0
			made += 1
	return made


## (Tests: crumbs still waiting for a piece.)
static func pending_voxels() -> int:
	var n := 0
	for k in _pending:
		n += (_pending[k].voxels as Array).size()
	return n

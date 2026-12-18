class_name ClutterGovernor
extends RefCounted
## The clutter governor (bible 6.10): at most 24 live effect emitters and 4000 live effect voxels (half at low graphics).
## A new effect is admitted by priority: it evicts the oldest effects of LOWER priority (tails first) until it fits, else it
## is scaled down into the room left, else refused. When more than 3 effects' boxes overlap, old effects dim: dissipation
## tails to 50% and ambient spawn to 50%, eased in with their age. Never dimmed, never evicted: protected effects (incoming
## spells aimed at the local player, cores, release and impact peaks, the Ward).
## Priority (draw order): threat > Ward > own release > impacts > own travel > tails > decals (vfx.light.priority's scale).
## Pure logic: the director applies what it says.

var emitters_max := 24
var voxels_max := 4000
var entries := {}                  # id -> {id, prio, born, emitters, voxels, aabb, protected, dim}
var evicted := 0
var refused := 0
var scaled := 0
var _prio := {}


func _init(low_graphics := false) -> void:
	emitters_max = VfxData.i("vfx.budget.emitters")
	voxels_max = VfxData.i("vfx.budget.voxels")
	if low_graphics:
		voxels_max = int(float(voxels_max) * VfxData.f("vfx.budget.low_voxel_mult"))
	_prio = VfxData.dict("vfx.light.priority")


func prio_of(kind: String) -> int:
	return int(_prio.get(kind, 0))


func emitters() -> int:
	var n := 0
	for e: Dictionary in entries.values():
		n += int(e.emitters)
	return n


func voxels() -> int:
	var n := 0
	for e: Dictionary in entries.values():
		n += int(e.voxels)
	return n


## Ask room for `emitters_n` emitters and `voxels_n` voxels at priority `kind` for effect `id` born on `frame`.
## Returns {ok: bool, scale: float (voxels x this), evict: [ids the caller must end now]}.
func admit(id: int, kind: String, emitters_n: int, voxels_n: int, frame: int, protected := false) -> Dictionary:
	var prio := prio_of(kind)
	var out := {"ok": true, "scale": 1.0, "evict": []}
	var e_room := emitters_max - emitters()
	var v_room := voxels_max - voxels()
	if emitters_n > e_room or voxels_n > v_room:
		# Evict lower priorities, the oldest first (never protected ones).
		var cands := entries.values().filter(func(x: Dictionary) -> bool: return not bool(x.protected) and (int(x.prio) < prio or (protected and int(x.prio) <= prio)) and int(x.id) != id)
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.prio) < int(b.prio) or (int(a.prio) == int(b.prio) and int(a.born) < int(b.born)))
		for c: Dictionary in cands:
			if emitters_n <= e_room and voxels_n <= v_room:
				break
			(out.evict as Array).append(int(c.id))
			e_room += int(c.emitters)
			v_room += int(c.voxels)
			entries.erase(int(c.id))
			evicted += 1
	if emitters_n > e_room:
		out.ok = false
		refused += 1
		return out
	if voxels_n > v_room:
		if v_room <= 0:
			out.ok = false
			refused += 1
			return out
		out.scale = float(v_room) / float(voxels_n)
		scaled += 1
	entries[id] = {"id": id, "prio": prio, "kind": kind, "born": frame, "emitters": emitters_n, "voxels": int(float(voxels_n) * float(out.scale)),
		"aabb": AABB(), "protected": protected, "dim": 1.0}
	return out


## An admitted effect grows (a stream adds emitters as it goes): same rules, the effect's own entry.
func grow(id: int, emitters_n: int, voxels_n: int, frame: int) -> Dictionary:
	if not entries.has(id):
		return {"ok": false, "scale": 0.0, "evict": []}
	var e: Dictionary = entries[id]
	entries.erase(id)
	var r := admit(id, String(e.kind), int(e.emitters) + emitters_n, int(e.voxels) + voxels_n, frame, bool(e.protected))
	if entries.has(id):
		entries[id].born = e.born
	else:
		entries[id] = e
	return r


## What an effect holds now (its live emitters and voxels: streams end, bursts die out).
func set_load(id: int, emitters_n: int, voxels_n: int) -> void:
	if entries.has(id):
		entries[id].emitters = emitters_n
		entries[id].voxels = voxels_n


func release(id: int) -> void:
	entries.erase(id)


func set_kind(id: int, kind: String) -> void:
	if entries.has(id):
		entries[id].kind = kind
		entries[id].prio = prio_of(kind)


func set_aabb(id: int, box: AABB) -> void:
	if entries.has(id):
		entries[id].aabb = box


## The dimming of every effect now ({id: factor}). Crowded = more than `overlap_n` effects' boxes intersect one another.
func dims(frame: int, fps := 60.0) -> Dictionary:
	var out := {}
	var n := VfxData.i("vfx.clutter.overlap_n")
	var tail_k := VfxData.f("vfx.clutter.dim_tail")
	var ages: Array = VfxData.arr("vfx.clutter.age_dim_s")
	var vals := entries.values()
	for e: Dictionary in vals:
		var box: AABB = e.aabb
		var over := 0
		for o: Dictionary in vals:
			if o != e and box.size != Vector3.ZERO and box.intersects(o.aabb):
				over += 1
		var d := 1.0
		if over >= n and not bool(e.protected):
			var age := float(frame - int(e.born)) / fps
			var k := clampf((age - float(ages[0])) / (float(ages[1]) - float(ages[0])), 0.0, 1.0)
			if String(e.kind) == "tail":
				k = 1.0
			d = lerpf(1.0, tail_k, k)
		e.dim = d
		out[int(e.id)] = d
	return out

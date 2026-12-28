extends "res://scripts/duel/pairs/heated_force.gd"
## A blunt force punch ends in one inward stamp. The black mark can
## outlast the hit, but only a piece of actual hot armour can keep hurting.
var prints := []
var plates := []
var limits := {}


func _dose(f: Fighter) -> float:
	return clampf(spec.power * Tuning.f("combo.payload_share") * SpellHits.damage_scale(ev.slot, f), 0.0, 1.12)


func resolve(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if not limits.has(id):
		limits[id] = {"n": int(cfg.print_n), "left": 1.0, "seen": []}
	var allowance: Dictionary = limits[id]
	var k := _dose(f)
	var slice := minf(float(allowance.left), 0.34 if spec.form == "beam" else 1.0)
	if slice <= 0.0 or k <= 0.0:
		return
	allowance.left = maxf(0.0, float(allowance.left) - slice)
	allowance.seen.append({"p":p, "lp":q.lp})
	if q.wet:
		k *= 0.5
		splash(q.at, UP, 12, 1.46, 0.11, Art.IVORY, 0.31)
		note("puff")
	note("heat", k)
	var local: Vector3 = q.lp
	var dir: Vector3 = q.dir
	var normal := (p.global_basis.orthonormalized().inverse() * -dir).normalized()
	var imprint := {"p":p, "lp":local, "normal":normal, "born":age, "end":age + float(cfg.after_s), "wet":q.wet}
	if not q.plate.is_empty():
		var ad: Dictionary = q.plate[0]
		var ci: int = q.plate[1]
		note("shield", p)
		cue("brand_clang", q.at)
		if ad.on[ci] and ad.alive > 0:
			plates.append({"ad":ad, "ci":ci, "p":p, "f":f, "born":age, "end":age + float(cfg.plate_s),
				"heat":k * slice, "normal":normal, "total":0.0})
		else:
			note("shed_hot")
		return
	var depth := 0.01 * Tuning.f("combo.arcane_fire.depth_cm") * k
	if spec.form == "burst":
		depth *= 0.69
	if spec.form == "beam":
		depth *= 0.76
	note("depth", depth)
	if not f is Creature:
		ClothLayer.scorch(f, p, q.at, minf(k, 0.95))
		var through := _imprint_cloth(f, p, q.at, dir, k * slice)
		if through:
			var count := mini(int(allowance.n), ceili(float(cfg.print_n) * slice * minf(k, 1.0)))
			var n := _carve(p, imprint, depth, count)
			allowance.n -= n
			if n > 0:
				p.hp = maxf(minf(1.0, p.hp), p.hp - float(cfg.brand_hp) * k * slice)
				note("crater", n)
		else:
			note("cloth")
	prints.append(imprint)
	cue("impact", q.at)
	cue("brand_sizzle", q.at)
	note("branded", p)


# Crisp heat can open a small hole in worn cloth. Do that through
# ClothLayer before reaching any underlying flesh. A weak mark which
# cannot open its own way remains on the garment.
func _imprint_cloth(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, dose: float) -> bool:
	var hit := {"point": at, "dir": dir}
	if not ClothLayer.whole_at(p, hit):
		return true
	if dose < 0.4 or not ClothLayer.on():
		return false
	var surf := ClothLayer.surface(p)
	var ld := (p.global_basis.orthonormalized().inverse() * dir).normalized()
	var anchor := ClothLayer._anchor(surf, p.to_local(at), ld, Tuning.f("cloth.line_back_m"))
	if anchor < 0:
		return false
	var size := minf(float(cfg.print_m), surf.lay.fsz * Tuning.f("cloth.blunt_hole_cells") * clampf(dose, 0.55, 1.0))
	ClothLayer.current._op(f, surf, "hole", {"c": ClothLayer._q3(surf.lay.pos[anchor]), "ld": ClothLayer._q3(ld),
		"r": snappedf(size, 0.0001), "d": snappedf(surf.lay.fsz * Tuning.f("cloth.slit_depth_cells"), 0.0001)})
	return not ClothLayer.whole_at(p, hit)


func _carve(p: VoxelPart, imprint: Dictionary, depth: float, count: int) -> int:
	if p.freeze or p.stone or count <= 0 or depth <= 0.0:
		return 0
	var spare := p.alive_count - ceili(Tuning.f("chip.keep_share") * float(p.fx.size()))
	if spare <= 0:
		return 0
	var axis: Vector3 = -imprint.normal
	var entry: Variant = HitChips._entry(p, imprint.lp, axis)
	if entry == null:
		return 0
	var a: Vector3 = entry[0]
	imprint.lp = a
	var pitch := p.vf * p.part_scale
	var w := minf(float(cfg.print_m), maxf(pitch * 1.49, p.half_ext.length() * 0.53))
	var lps := p.local_positions()
	var pick := []
	var black := []
	var bone_at := INF
	var reach := sqrt(depth * depth + w * w) + 1.51 * pitch
	for i in p.voxels_within(a, reach):
		if not p.alive[i]:
			continue
		var offset := lps[i] - a
		var z := offset.dot(axis)
		if z < -pitch or z > depth + pitch or offset.slide(axis).length() > w:
			continue
		if p.bone[i]:
			bone_at = minf(bone_at, z)
			continue
		var side := offset.slide(axis).length_squared() / maxf(0.00001, w * w)
		if z <= depth * (1.0 - side) and z >= -0.4 * pitch:
			pick.append([i, z, side + maxf(0.0, z) * 0.73])
		black.append([i, z])
	var changed := []
	for item: Array in black:
		if float(item[1]) < bone_at:
			var i: int = item[0]
			p.colors[i] = p.colors[i].lerp(Fire.CHAR, 0.82)
			changed.append(i)
	if not changed.is_empty():
		p.refresh_colors(changed)
	pick.sort_custom(func(x: Array, y: Array): return x[2] < y[2] if x[2] != y[2] else x[0] < y[0])
	var indices := []
	for item: Array in pick:
		if float(item[1]) < bone_at and indices.size() < mini(spare, count):
			indices.append(item[0])
	if indices.is_empty():
		return 0
	var removed := p.remove_voxels(indices, false)
	var receipt := {"removed":[{"part":p, "indices":indices, "voxels":removed, "chip":true}]}
	if p.fighter is Fighter:
		ClothLayer.after_chips(p.fighter, p, receipt)
	HitChips.crumbs(receipt, 0.0)
	return removed.size()


func trace(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if f is Creature or not limits.has(f.get_instance_id()) or not live_part(p):
		return
	var pool: Dictionary = limits[f.get_instance_id()]
	if float(pool.left) <= 0.0 or int(pool.n) <= 0:
		return
	for q: Dictionary in pool.seen:
		if q.p == p and p.to_global(q.lp).distance_to(at) < float(cfg.print_m) * 1.16:
			return
	resolve({"p":p, "f":f, "at":at, "lp":p.to_local(at), "dir":d, "plate":plate(f, p, at), "wet":Wet.wet(self, f)})


func _against(q: Dictionary, dt: float) -> void:
	var ad: Dictionary = q.ad
	if not live_part(q.p) or not home.can_hit(q.f) or not ad.on[q.ci] or not is_instance_valid(ad.node) or ad.node.is_queued_for_deletion():
		plates.erase(q)
		note("shed_hot")
		return
	if age >= float(q.end):
		plates.erase(q)
		note("cold_plate")
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if DuelDodge.passing(f):
		f._knock_plate(p, ad, q.ci, p.global_basis * (ad.pts[q.ci] as Vector3).normalized(), 36.0)
		f.armor_changed()
		plates.erase(q)
		note("shed_hot")
		return
	var loss := minf(maxf(0.0, p.hp - 1.0), float(q.heat) * float(cfg.plate_hp_s) * dt)
	p.hp -= loss
	q.total = float(q.total) + loss


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "space":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			p.state = SolidPieces.GONE
			broken = true
			note("swallowed")
			cue("orb_seat", at)
	dispel_field(at, r)


func water(at: Vector3, r: float) -> void:
	for q: Dictionary in plates.duplicate():
		if live_part(q.p) and q.p.to_global(q.ad.pts[q.ci]).distance_to(at) < r and sees(at, q.p.global_position):
			plates.erase(q)
			note("cold_plate")
			cue("steam_hiss", at)


func cold(_at: Vector3, _r: float) -> void:
	pass


func work(dt: float) -> void:
	super(dt)
	prints = prints.filter(func(q): return age < float(q.end) and live_part(q.p))
	for q: Dictionary in plates.duplicate():
		_against(q, dt)


func busy() -> bool:
	return super() or not prints.is_empty() or not plates.is_empty()


func retire() -> void:
	plates.clear()
	prints.clear()
	super()


func paint(out: Array) -> void:
	Art.brand(self, out)


func glows() -> Array:
	var out := []
	for q: Dictionary in plates.slice(0, 2):
		if live_part(q.p):
			out.append({"at":q.p.to_global(q.ad.pts[q.ci]), "c":Art.AMBER, "e":0.61, "r":1.44})
	for q: Dictionary in prints.slice(0, 1):
		if live_part(q.p):
			out.append({"at":q.p.to_global(q.lp), "c":Art.HOT, "e":0.32, "r":0.9})
	return out

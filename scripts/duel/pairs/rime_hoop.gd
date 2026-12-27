extends "res://scripts/duel/pairs/winter_bind.gd"
## A frost seal pauses only a real, attached stump. Its own bleeding
## state survives thawing. A genuine stitch can close it in the meantime.
const Bloom := preload("res://scripts/duel/pairs/hoop_bloom_art.gd")
var seals := {}
var reply := {}
var _check_to := 0.0


func release_look() -> Dictionary:
	return {"chunks": Winter.SAP, "sparks": [Winter.ICE[3]], "light": Winter.MINT, "n": 13}


func bolt() -> void:
	shoot(Bloom.bud)


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func burst() -> void:
	sweep(source.torso.global_position, float(cfg.burst_m), true)


func wall() -> void:
	fence()


func nova() -> void:
	sweep(source.torso.global_position, float(cfg.nova_m), false, true)


func rune() -> void:
	trap_at()


func raise() -> void:
	stand_pod()


func imbue() -> void:
	set_coat(_shed)
	help_friend(source, source.torso.global_position)
	cue("snow_glint", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0:
		return
	coat = 0.0
	reply = coat_hit(h, p.global_position) if h != null else coat_grab(source.grabbed_by, p.global_position)
	note("shed")


func help_friend(f: Fighter, at: Vector3) -> bool:
	var id := f.get_instance_id()
	if seals.has(id) or helped.has(id):
		return false
	var best: VoxelPart
	for p: VoxelPart in f.parts:
		if not _live(p) or not p.stump or p.has_meta(&"rime_stump") or SpellHits.cauterized(p):
			continue
		if p.stump_t >= 12.0 and p.bleed <= 0.0 and p.artery <= 0.0:
			continue
		if best == null or p.global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at):
			best = p
	if best == null:
		return false
	best.set_meta(&"rime_stump", self)
	seals[id] = {"f": f, "part": best, "end": age + float(cfg.seal_s), "born": age}
	helped[id] = true
	note("sealed", best)
	cue("snow_glint", best.global_position)
	return true


func _unseal(id: int, why: String) -> void:
	var mark: Dictionary = seals[id]
	seals.erase(id)
	if is_instance_valid(mark.part):
		var part: VoxelPart = mark.part
		if part.has_meta(&"rime_stump") and is_same(part.get_meta(&"rime_stump"), self):
			part.remove_meta(&"rime_stump")
		if not retired:
			_crackle(part.global_position, UP)
	if not retired:
		note(why)


func tend(_dt: float) -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_shed(null, source.torso)
	if not reply.is_empty():
		help_friend(source, reply.at)
		for q: Array in near(reply.at, float(cfg.coat_m)):
			var f: Fighter = q[0]
			if coat_from(f, reply) and not Care.friendly(self, f):
				var at := skin_at(f, reply.at)
				_reach(f, q[2], at, at - reply.at)
				break
		reply.clear()
	elif coat > 0.0 and age >= _check_to and not helped.has(source.get_instance_id()):
		_check_to = age + float(cfg.scan_s)
		help_friend(source, source.torso.global_position)
	for id: int in seals.keys():
		var mark: Dictionary = seals[id]
		if not is_instance_valid(mark.f) or not mark.f.alive or not is_instance_valid(mark.part) or not _live(mark.part) or not mark.part.stump:
			_unseal(id, "lost")
		elif not mark.part.has_meta(&"rime_stump") or SpellHits.cauterized(mark.part):
			_unseal(id, "stitched")
		elif age >= float(mark.end):
			_unseal(id, "thawed")


func exposed(at: Vector3, radius: float) -> void:
	for id: int in seals.keys():
		var mark: Dictionary = seals[id]
		if is_instance_valid(mark.part) and mark.part.global_position.distance_to(at) <= radius and sees(at, mark.part.global_position):
			_unseal(id, "thawed")


func stamp(f: Fighter) -> void:
	if retired or not knots.has(f.get_instance_id()) or not f.on_ground:
		return
	var q: Dictionary = knots[f.get_instance_id()]
	if not _live(q.p):
		return
	var p: VoxelPart = q.p
	var floor_ := ground(p.global_position)
	if not floor_.is_finite() or p.global_position.y - floor_.y > float(cfg.stamp_m):
		return
	p.apply_central_impulse(Vector3.DOWN * p.mass * float(cfg.stamp_mps))
	_release(f.get_instance_id(), "stamped")


func clear_work() -> void:
	reply.clear()
	for id: int in seals.keys():
		_unseal(id, "retired")


func busy() -> bool:
	return super() or not seals.is_empty() or not reply.is_empty()


func paint(out: Array) -> void:
	Winter.common(self, out, false)
	Bloom.paint(self, out)

extends "res://scripts/duel/pairs/bronze_cast.gd"
## The alchemical subject takes the one actual connected plate on one
## body part. Bare robes take heat. No invented or second piece.
const Bead := preload("res://scripts/duel/pairs/alchemy_bead.gd")


func bolt() -> void:
	Bead.cast(self, ev.lock_point, contact)
	cue("hand_out", ev.tip)


func burst() -> void:
	var dist := clampf(ev.tip.distance_to(ev.lock_point), 1.4, float(cfg.burst_m))
	for i: int in [0, -1, 1]:
		var d := ev.aim_dir.rotated(UP, float(cfg.fan_rad) * i)
		var share_ := 0.46 if i == 0 else 0.27
		var p := Bead.cast(self, ev.tip + d * dist, contact, share_)
		if p != null:
			p.set_meta(&"bronze_share", share_)
	cue("hand_out", ev.tip)


func unmake(at: Vector3, r: float) -> void:
	if retired:
		return
	Bead.deflect(self, at, r)
	super(at, r)


func _peel(q: Dictionary) -> void:
	if q.cell.is_empty() or not Surface.live(self, q.cell):
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var ad: Dictionary = q.cell.ad
	var total := int(ad.alive)
	# Use the same grouped hair rebuild as normal armour damage. The
	# molten shell leaves as one slug instead of hundreds of projectiles.
	f._tuck_hold += 1
	for i in ad.on.size():
		if ad.on[i]:
			f._knock_plate(p, ad, i, Vector3.DOWN, 0.0, false)
	f._tuck_end()
	f.armor_changed()
	note("melted", {"p":p, "id":ad.id, "cells":total})
	splash(q.at, -UP, 17, 2.21, 0.068, Brass.MELT, 0.93)
	cue("brand_clang", q.at)


func _lower(q: Dictionary) -> VoxelPart:
	var best := INF
	var part: VoxelPart
	for p: VoxelPart in q.f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p in q.touched or p == q.f.head:
			continue
		var point := _face(p, q.at)
		var d: Vector3 = point - q.at
		if d.y > -0.039 or d.length() > float(cfg.run_reach_m) * q.f.S or not sees(q.at, point):
			continue
		var rank := d.slide(UP).length() * 0.76 + absf(d.y + 0.39)
		if rank < best:
			best = rank
			part = p
	return part


func _run_on(q: Dictionary) -> void:
	if not q.began:
		q.began = true
		_peel(q)
		_unweight(q)
		sear(q, q.p, q.at, 0.94)
	else:
		var p := _lower(q)
		if p == null:
			q.next = q.end
			return
		sear(q, p, _face(p, q.at), 0.62 if q.steps == 1 else 0.47)
	if int(q.steps) >= int(cfg.seams_n) or q.f is Creature:
		q.next = q.end
	else:
		q.next = age + float(cfg.beat_s)

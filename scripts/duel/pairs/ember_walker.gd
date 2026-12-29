extends "res://scripts/duel/pairs/ossuary_guard.gd"
## Keep the real raised body's collision, floor sweeps and shared slots.
## A compact rib core is a burnable VoxelPart carried by that collider.
const PalmSweep := preload("res://scripts/duel/pairs/elemental_hand.gd")
var hand: PalmSweep
var born := 0.0
var grasp := false
var lit := true
var closed := false
var reason := ""
var slot := 0
var state := "stand"
var S := 1.0
var mods := {}
var parts := []
var torso: VoxelPart
var head: VoxelPart
var blood := 1.0
var draw_rest_ready := false
var by_name := {}


func wake(heavy: bool) -> void:
	hand = PalmSweep.new()
	add_child(hand)
	hand.add_exception(self)
	grasp = heavy
	born = pair.age
	slot = pair.source.slot
	origin = global_position
	hp = Tuning.f("necromancy.skeleton_J") * (1.0 if grasp else Tuning.f("combo.payload_share"))
	var n := 2 * int(Data.body_res)
	var cells := []
	for x in n:
		for y in n:
			for z in n:
				# Bone on the spine, glowing marrow and resin on the front.
				cells.append([x, y, z, Color("ebd9ba") if z == 0 else Color("a95526"), z == 0])
	torso = VoxelPart.new()
	torso.setup(self, {"name":"RibCore","dims":[2,2,2]}, cells, full.y * 0.061 / float(Data.body_voxel), 0.42)
	torso.freeze = true
	torso.collision_layer = 0
	torso.collision_mask = 0
	torso.main_shape.disabled = true
	add_child(torso)
	torso.position = UP * full.y * 0.09
	parts.append(torso)
	by_name.RibCore = torso
	Fire.add_spot(torso, "fire", float(pair.cfg.walk_s) + 0.4, torso.global_position + Vector3.BACK * 0.05)


func quench() -> void:
	if not lit:
		return
	lit = false
	torso.spots.clear()
	torso.set_flames(false)
	Fire.cool(torso)
	pair.note("doused", global_position)
	pair.cue("steam_hiss", global_position)


func fall(why: String) -> void:
	reason = why
	retire()


func arm_hit(at: Vector3) -> bool:
	var v := at - global_position
	return v.y >= full.y * 0.42 and v.y <= full.y * 0.745 and absf(v.dot(way.cross(UP))) >= full.x * 0.16


# Only a lit Pyre may use proximity. Damage then requires one of its
# moving splinters to meet a body, while a cold Pyre must land a hand.
func _fuse() -> void:
	if grasp or not lit:
		return
	if is_instance_valid(target) and pair.available(target):
		var from := global_position + UP * (full.y * 0.55)
		var at: Vector3 = pair.skin_at(target, from)
		if from.distance_to(at) <= float(pair.cfg.reach_m) + 0.19 and _clear(from, at):
			var p: VoxelPart = pair.brushes(target, from, float(pair.cfg.reach_m) + 0.29)
			if p != null:
				pair.encounter(self, target, p, at)
				return
	pause = 0.32
	pair.note("evaded")


func step(dt: float) -> void:
	if spent:
		return
	var t := float(pair.age) - born
	if t >= float(pair.cfg.walk_s):
		fall("spent")
		return
	_height(clampf(t / float(pair.cfg.rise_s), 0.06, 1.0))
	torso.position = UP * full.y * standing * 0.60
	if lit:
		var health := float(torso.hp)
		Fire.tick(self, dt)
		hp -= maxf(0.0, health - float(torso.hp)) * 0.23
		if hp <= 0.0:
			fall("cracked")
			return
		if not Fire.is_burning(self):
			quench()
	if standing < 1.0 or closed:
		return
	if not _floor(global_position).is_finite():
		fall("lost")
		return
	pause = maxf(0.0, pause - dt)
	if pause > 0.0:
		return
	if wind > 0.0:
		wind = maxf(0.0, wind - dt)
		if lit and not grasp:
			if wind <= 0.0:
				_fuse()
			return
		if not is_instance_valid(target) or not pair.available(target):
			wind = 0.0
			hand.cancel()
			pause = 0.32
			pair.note("evaded")
			return
		var progress := 1.0 - wind / float(pair.cfg.wind_s)
		var touch := hand.swing(progress,target)
		if not touch.is_empty() and pair.available(target) and _clear(global_position + UP * full.y * 0.55,touch.at):
			wind = 0.0
			pair.note("hand_contact",touch.part)
			pair.encounter(self,target,touch.part,touch.at)
			return
		if wind <= 0.0:
			hand.cancel()
			pause = 0.32
			pair.note("evaded")
		return
	var from := global_position + UP * full.y * 0.55
	var gap := INF
	target = null
	for f: Fighter in pair.others():
		if not pair.available(f):
			continue
		var at: Vector3 = pair.skin_at(f, from)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, pair.source, target, from.distance_to(at), gap) and _clear(from, at):
			gap = from.distance_to(at)
			var walk := (at - from).slide(UP).normalized()
			if not walk.is_zero_approx():
				way = walk
			target = f
	if target == null:
		return
	if gap <= float(pair.cfg.reach_m):
		var mark: Vector3 = pair.skin_at(target,from)
		var cocked := global_position + UP * (full.y * 0.60) + way.cross(UP) * (full.x * 0.49) + way * 0.18
		hand.draw_back(cocked,from.move_toward(mark,float(pair.cfg.reach_m)))
		wind = float(pair.cfg.wind_s)
		pair.note("winding")
		pair.cue("rock_roll", from)
		return
	var to := _floor(global_position + way * float(pair.cfg.walk_mps) * dt)
	if not to.is_finite():
		return
	var before := global_position
	move_and_collide(to - before)
	stride += global_position.distance_to(before) * (6.4 if grasp else 8.7)
	if not pair.told.has("march") and global_position.distance_to(origin) > 0.29:
		pair.note("march")

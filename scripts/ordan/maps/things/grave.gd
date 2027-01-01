extends "res://scripts/ordan/maps/map_thing.gd"
## An upright tomb of the graveyard, where the social rooms had the sentinel's stone: two thin panels and a niche between them.
## Whoever is thrown at it goes through it, lumps and all, and what was in the niche comes down with him (grave_goods.gd): a
## skeleton, a dried old wizard, or only stale air. Its broken foot stays for the rest of the round.
##   a spell   cracks it (the lumps stand apart); a strong one, or a second, bursts it. A dash: he falls through it.
const Art := preload("res://scripts/ordan/maps/things/grave_art.gd")
const Goods := preload("res://scripts/ordan/maps/things/grave_goods.gd")
const FOOT := 26                       # the lump that stays
const BODY := 1                        # `extra`: a man came in, flying or at a dash (`seat` says who)
const USED := 2                        #          + USED x (0 never opened before, 1 and 2 by turns): GraveGoods.inside
var goods: Node3D
var lumps: Array = []                  # (tests, films) the rubble of the last burst
var _look := {}                        # "whole", "cells", "foot", "cracked"


func build() -> void:
	room = Vector3(1.5, 2.0, 1.0)
	tail_s = 5.0
	marks = false
	add_shell(box(Vector3(1.40, 1.72, 0.68)), Transform3D(Basis.IDENTITY, Vector3(0, 1.16, 0)))
	add_shell(box(Vector3(1.54, 0.30, 0.80)), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)))
	if drawn:
		_look.whole = Art.shown("grave")
		_look.foot = Art.shown("grave", FOOT)
		_look.foot.position = Art.part("grave").lumps[FOOT].c
		for n: Node3D in _look.values():
			add_child(n)
		for i in FOOT:
			Art.mesh("grave", i)
		_show("whole")


func _show(what: String) -> void:
	for key: String in _look:
		_look[key].visible = key == what


func play_s() -> float:
	return float(Tuning.value("party.graves").play_s)


func armed(hit: Dictionary) -> void:
	extra = float((BODY if hit.has("f") else 0) + USED * Goods.used(self))


## He goes on through it: the stone takes its share of his way, no more. At a dash he goes down in it.
func took(f: Fighter, hit: Dictionary) -> void:
	if hit.by == "dash":
		if board.hold(self, f, 1.0):
			board.release(f, way() * 2.6 + Vector3.UP * 0.9)
		return
	var n: Vector3 = hit.normal
	var into := maxf(0.0, -(hit.incoming as Vector3).dot(n))
	var on: Vector3 = hit.incoming + n * into * (1.0 - float(Tuning.value("party.graves").carry))
	var push := on - Knockback.com_velocity(f)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.apply_central_impulse(push * q.mass)


func look(to: int, old: int) -> void:
	match to:
		READY:
			_show("cells" if _look.has("cells") else "whole")
		LOOSE:
			_crack()
		ACTIVE, SPENT:
			if old in [READY, LOOSE]:
				burst(to == SPENT or board.age_of(self) > 0.6)
			elif to == SPENT:
				shells[0].stand(false)


## Cracked: every lump a finger's breadth from the next.
func _crack() -> void:
	_noise("world.column_crack", 1.2)
	if not drawn:
		return
	DustFx.specks(to_global(Vector3(0, 1.3, 0.3)), Vector3.UP, 6.0, Color("8a8b9e"), 25.0)
	if not _look.has("cracked"):
		var all := Node3D.new()
		add_child(all)
		var rows: Array = Art.part("grave").lumps
		for i in rows.size():
			var m := Art.shown("grave", i)
			var c: Vector3 = rows[i].c
			var out := Vector3(c.x, (c.y - 1.0) * 0.6, c.z * 2.0)
			m.position = c + (out.normalized() * 0.022 if i != FOOT else Vector3.ZERO)
			m.rotation = Vector3(sin(i * 5.1), sin(i * 3.7), sin(i * 7.3)) * 0.02
			all.add_child(m)
		_look.cracked = all
	_show("cracked")


func _noise(id: String, up: float) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(id, global_position + Vector3.UP * up, String(name))


## Everywhere: it comes apart. `quiet`: this machine was not there; the ruin only lies as it does.
func burst(quiet := false) -> void:
	shells[0].stand(false)
	_show("foot")
	var c: Dictionary = Tuning.value("party.graves")
	var v := way() * (0.0 if quiet else strength())
	var man: Fighter = null
	if int(extra) & BODY and seat >= 0 and is_instance_valid(board._match):
		man = board._match.wizard(seat).f
	var rows: Array = Art.part("grave").lumps
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("grave %d %d" % [board.court.build_seed, board.things.find(self)])
	var near := -1.0 if global_basis.z.dot(way()) > 0.0 else 1.0      # which face he came to
	var to_him := global_position + Vector3.UP * (1.05 if man == null else clampf(Knockback.com(man).y, 0.5, 1.6))
	var dead: bool = goods.inside(self) == Goods.BODY
	lumps.clear()
	for i in FOOT:
		var mid: Vector3 = rows[i].c
		var at := to_global(mid)
		var hard := clampf(1.25 - at.distance_to(to_him) * 0.75, 0.15, 1.0)
		var out := (at - to_him).slide(way()) * 2.4
		var push := v * float(c.fling) * hard * rng.randf_range(0.7, 1.15) + out * minf(1.0, strength() * 0.2) + Vector3.UP * rng.randf_range(0.2, 1.4) * hard
		if mid.z * near > 0.1:
			push = push * 0.6 - v * 0.10 * hard      # (the panel he meets breaks round him; the far one flies)
		if mid.y > 1.6:
			push = v * 0.42 + Vector3(rng.randf_range(-0.5, 0.5), 0.9, rng.randf_range(-0.4, 0.4))     # (its roof goes over them, not onto them)
		if quiet:
			push = out * 0.3
		var body := Art.fling(board.court, "grave", [i], global_transform, push, Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 5.0 * hard,
			clampf(float(rows[i].v) * float(c.kg_per_l), 1.0, float(c.kg_most)))
		lumps.append(body)
		if man != null and not quiet:
			goods.spare(body, self, 1.3)
		if dead:
			body.collision_mask &= ~VoxelPart.LAYER_CORPSE   # (he stood among them)
	if dead:
		goods.later(0.9, goods.solid_to_the_dead.bind(lumps.map(func(b: Node) -> int: return b.get_instance_id())))
	goods.open(self, v * 0.45, man, quiet)
	if quiet:
		return
	_noise("world.column_crash", 1.0)
	_noise("world.rubble", 0.4)
	Sfx.play("crunch", to_him, 1.0)
	var fx := Fx.current
	if is_instance_valid(fx) and not fx.headless:
		fx.burst("dust", to_him, 16, way(), 1.1, Color("9a9cab"))
		fx.burst("dust", global_position + Vector3.UP * 0.4, 12, Vector3.UP, 0.7, Color("85879a"))
		fx.burst("debris", to_him, 22, way(), 1.2, Color("7d8296"))
		fx.burst("debris", to_him + Vector3.UP * 0.4, 10, Vector3.UP, 1.0, Color("b4b2b1"))


func bite(at: Vector3, J: float, dir: Vector3) -> void:
	if not drawn or state != READY:
		return
	if not _look.has("cells"):
		_look.cells = Art.bitten("grave")
		add_child(_look.cells)
		_show("cells")
	_look.cells.carve(at, bite_m(J))
	DustFx.specks(at, -dir, 1.5, Color("8a8b9e"), J)


func mend() -> void:
	if _look.has("cells"):
		_look.cells.queue_free()
		_look.erase("cells")
	_show("whole")


## The niche's floor, where a skeleton sits; and where a dead man waits.
func seat_of() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.27, -0.04))


func bed() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))

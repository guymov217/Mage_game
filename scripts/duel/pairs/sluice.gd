extends "res://scripts/duel/pairs/pair_forms.gd"
## Only the soaked contact and ownership of the water are common. A rod
## follows a three-dimensional ray, whereas a broom follows the floor.
const FOAM := [Color("155898"), Color("20a7e1"), Color("62d7ec"), Color("e8ffff")]
var reply := {}
var ponds := []
var posts := []


func viable(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and f != source and home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f)


func hit_water(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, push: float) -> bool:
	if not viable(f) or not is_instance_valid(p) or p.missing or p.severed or k <= 0.0:
		return false
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var id := f.get_instance_id()
	var first := not struck.has(id)
	if not first and spec.form != "beam":
		return false
	var h := blow(f, p, at, d, budget * k, spec.subject, "blunt")
	if h == null:
		return false
	eats(h, float(cfg.bruise_m) * sqrt(k))
	var wet := clampf(float(cfg.wet_k) * clampf(spec.power, 0.35, 1.0), 0.0, 1.0)
	if spec.subject == "arcane":
		wet *= Tuning.f("combo.payload_share")
	# Creature rooms consume the blow synchronously. Apply the same physical
	# wetness to surviving parts, without adding a second elemental impact.
	if is_instance_valid(p) and not p.missing and not p.severed:
		ClothLayer.soak(f, p, at, wet)
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p, wet)
		Matter.douse_part(p)
	note("drenched", id)
	if first:
		var up := spec.subject == "water"
		var dv := minf(float(cfg.recoil_mps), push) * clampf(spec.power, 0.62, 1.0)
		pay_off(f, d, dv, {"kind": "plaster", "colors": FOAM, "fill": 0.16, "size": 0.067,
			"climb_s": 0.094, "burn_s": 0.22, "linger_s": 0.98, "top": 0.94 if up else 0.42}, spec.subject)
		cue("rain_blown" if up else "mud_splat", at)
	return true


func deposit(at: Vector3, radius: float, seconds: float, stock := {}) -> void:
	if not at.is_finite() or retired:
		return
	var patch: Dictionary = home.water_floor.lay(at, radius, seconds, stock)
	if not patch.is_empty():
		ponds.append(patch)
		note("pool", patch.at)


func remove_pool(patch: Dictionary) -> void:
	# take() transfers contents of a patch to another cast. Never delete a
	# new owner's water during retirement just because two pools look alike.
	if is_instance_valid(home) and is_instance_valid(home.water_floor):
		var list: Array = home.water_floor.pools
		for i in list.size():
			if is_same(list[i], patch):
				list.remove_at(i)
				break


func imbue() -> void:
	lasting = true
	set_coat(_skin)
	cue("orb_seat", source.torso.global_position)


func _skin(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	reply = coat_hit(h, p.global_position)
	note("shed")


func _slip() -> void:
	if not is_instance_valid(source.grabbed_by):
		return
	var g := source.grabbed_by as Fighter
	if not is_instance_valid(g) or coat <= 0.0:
		return
	reply = coat_grab(g, source.torso.global_position)
	coat = 0.0
	note("shed")
	if g.holding is Dictionary and g.holding.get("target") is Dictionary and g.holding.target.get("f") == source and g.holding.has("joint") and g.holding.has("limb") and g.holding.has("extra"):
		Social.new(court).let_go(g)
		note("slipped")


func sleeve(_f: Fighter, _p: VoxelPart, _from: Vector3) -> void: pass
func running() -> bool: return false
func advance(_dt: float) -> void: pass
func clean_up() -> void: pass


func _return_once() -> void:
	var state := reply
	reply = {}
	var from: Vector3 = state.at
	for f: Fighter in others():
		if not viable(f) or not coat_from(f, state):
			continue
		var p := brushes(f, from, float(cfg.reach_m)) if f is Creature else f.torso
		if is_instance_valid(p):
			var nearest := p.to_global(p.to_local(from).clamp(-p.half_ext, p.half_ext))
			if from.distance_to(nearest) <= float(cfg.reach_m) and sees(from, nearest):
				sleeve(f, p, from)
		break


func busy() -> bool:
	return not retired and (not posts.is_empty() or not ponds.is_empty() or not reply.is_empty() or running())


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0:
		_slip()
	if not reply.is_empty():
		_return_once()
	if age >= spec.duration_s:
		posts.clear()
	for index in range(ponds.size() - 1, -1, -1):
		if not ponds[index].has("zone") or not home.water_floor.pools.has(ponds[index]):
			ponds.remove_at(index)
	advance(dt)


func _owns_flight(p: SolidPieces.Piece) -> bool:
	# Catcher holds the original body before its caster field changes.
	return p.caster == source and not p.has_meta(&"catcher_hold") and not p.has_meta(&"catcher_return")


func retire() -> void:
	if retired:
		return
	super()
	coat = 0.0
	held = -1.0
	reply.clear()
	trap.clear()
	posts.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_flight(p):
			p.state = SolidPieces.GONE
	for pond: Dictionary in ponds:
		remove_pool(pond)
	ponds.clear()
	if ice != null:
		ice.let_go()
		ice = null
	clean_up()

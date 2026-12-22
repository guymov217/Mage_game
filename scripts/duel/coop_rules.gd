extends "res://scripts/duel/open_arena.gd"
## One party, one persistent battlefield. Each serial belongs to exactly one
## wave. Replicas can validate a gate even if they missed its announcement.
const Storm := preload("res://scripts/duel/coop_storm.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
const Floe := preload("res://scripts/duel/coop_floe.gd")
const WAVES := [
	["alchemy_toad"],
	["mirror_double"],
	["living_bell", "alchemy_toad"],
	["glyph_moth", "mirror_double"],
	["forgotten_lecturer"],
	["mirror_double", "living_bell", "glyph_moth"],
	["alchemy_toad", "mirror_double", "alchemy_toad"],
	["glyph_moth", "living_bell", "mirror_double", "glyph_moth"],
	["mirror_double", "alchemy_toad", "living_bell", "mirror_double"],
	["moth_mother"],
]
const SUPPORT := ["glyph_moth", "alchemy_toad", "mirror_double", "living_bell"]
var wave := 1
var cleared := 0
var stage := "waiting"
var due := 0.0
var _plan: Array[String] = []
var _ends := [0]
var _sent := 0
var _limit := 1
var _settling := false
var _floe: Floe


func begin() -> void:
	var seats := m.score.size()
	var level := int(m.opts.difficulty)
	_limit = clampi(seats + level - 1, 1, 4)
	for i in WAVES.size():
		if i == 9 and m.opts.arena in ["lake", "library"]:
			var finale := Storm.ID if m.opts.arena == "lake" else Tome.ID
			_plan.append(finale)
			# Reject a mismatched roster at the ready barrier, before wave 1.
			m.court.set_meta(&"coop_boss_roster", [WAVES[4][0], finale])
		else:
			_plan.append_array(WAVES[i])
		var extra := seats - 1 + level - 2
		if i < 2 or (i + 1) % 5 == 0:
			extra -= 1
		for j in maxi(0, extra):
			_plan.append(SUPPORT[(i + j) % SUPPORT.size()])
		_ends.append(_plan.size())
	beasts = preload("res://scripts/duel/coop_creatures.gd").new()
	beasts.name = "OpenCreatures"
	m.court.add_child(beasts)
	beasts.setup(m)
	if m.opts.arena == "lake" and not m.opts.get("replica", false):
		_floe = Floe.new()
	for slot in seats:
		m.wizard(slot).f.set_meta(&"open_match", m)
		var input: CasterInput = m.inputs[slot]
		input.stroke_started.connect(_drawing.bind(slot))


func expected(serial: int) -> String:
	return _plan[serial - 1] if serial >= 1 and serial <= _plan.size() else ""


func wave_boss(number: int) -> String:
	return expected(_ends[number - 1] + 1) if number in [5, 10] and number < _ends.size() else ""


func remaining() -> int:
	return _ends[wave] - _sent + beasts.active.size() + int(not beasts.upcoming().is_empty())


func depart(slot: int) -> void:
	leave(slot)


func eliminated(w: Wizard, cause: String) -> void:
	if m.opts.get("replica", false) or m.decided:
		return
	_clear_shield(w.slot)
	if cause == "left":
		_departed[w.slot] = true


func _return_allies() -> void:
	for i in m.score.size():
		if _departed.has(i) or not m.is_out(i) or m.life[i] >= cleared:
			continue
		var point := _destination(i)
		if not point.is_finite() and _floe != null:
			point = _floe.for_return(m)
		if point.is_finite():
			m.respawn(i, point, atan2(-point.x, -point.z))


func tick(dt: float) -> void:
	if m.opts.get("replica", false) or m.decided or m.court.rules.over:
		return
	var live := 0
	for i in m.score.size():
		if m.protected_until[i] > 0.0 and m.clock >= m.protected_until[i]:
			_clear_shield(i)
		if not m.is_out(i):
			live += 1
	if live == 0:
		stage = "lost"
		_finish(-1, "wipe")
		return
	if stage == "waiting":
		stage = "entry"
		due = m.clock + 2.0
	if stage == "rest":
		_return_allies()
		if m.clock < due:
			return
		wave = cleared + 1
	if stage in ["entry", "rest"]:
		if m.clock < due:
			return
		stage = "battle"
		m._log("wave", {"wave": wave, "count": remaining()})
		m._world("duel_final_bell" if wave % 5 == 0 else "duel_bell")
	beasts.advance(dt)
	if _sent < _ends[wave] and beasts.active.size() < _limit and beasts.upcoming().is_empty():
		if beasts.summon(expected(_sent + 1), _sent + 1):
			_sent += 1
	if _floe != null:
		_floe.watch(m, _sent, _ends[wave])
	if remaining() > 0:
		return
	# Resolve simultaneous deaths, severed hands and ring-outs before a
	# last kill can award the wave or bring back an eliminated ally.
	if not _settling:
		_settling = true
		return
	_settling = false
	cleared = wave
	m.score.fill(cleared)
	m._log("cleared", {"wave": wave})
	_award()
	if wave == WAVES.size():
		stage = "won"
		_finish(0, "survived")
		return
	stage = "rest"
	due = m.clock + 5.0
	_return_allies()
	for cs: Caster in m.casters:
		cs.pool.mana = Tuning.f("mana.max")
		cs.pool.focus = Tuning.f("focus.max")


## Local Bestiary only. The room never submits rank or character changes.
func _award() -> void:
	if cleared < 5 or m.headless() or m.opts.get("probe", false) or m.opts.get("dedicated", false):
		return
	var book: Dictionary = Save.get_value("ordan_bestiary", {}).duplicate()
	var changed := false
	for milestone in [5, 10]:
		var id := wave_boss(milestone)
		if milestone <= cleared and not book.get(id, {}).get("core", false):
			book[id] = {"core": true, "chapter": int(CreatureDirector._profiles[id].chapter)}
			changed = true
	if changed:
		Save.set_value("ordan_bestiary", book)


func capture() -> Dictionary:
	return {"wave": wave, "cleared": cleared, "stage": stage, "due": due, "sent": _sent, "level": m.opts.difficulty}


func valid(snap: Dictionary) -> bool:
	var v: Variant = snap.get("coop")
	if not v is Dictionary or not v.get("wave") is int or v.wave < wave or v.wave > WAVES.size() \
			or not v.get("cleared") is int or v.cleared < cleared or v.cleared > v.wave \
			or not v.get("sent") is int or v.sent < _sent or v.sent < _ends[v.wave - 1] or v.sent > _ends[v.wave] \
			or not v.get("stage") is String or v.stage not in ["waiting", "entry", "battle", "rest", "won", "lost"] \
			or not v.get("due") is float or not is_finite(v.due) or v.due < 0.0 or not is_same(v.get("level"), m.opts.difficulty) \
			or not snap.get("score") is Array or snap.score.size() != m.score.size():
		return false
	for value in snap.score:
		if not is_same(value, v.cleared):
			return false
	if v.stage in ["waiting", "entry"] and (v.wave != 1 or v.sent != 0):
		return false
	if v.stage in ["rest", "won"]:
		if v.cleared != v.wave or (v.stage == "won") != (v.wave == WAVES.size()) or v.sent != _ends[v.wave]:
			return false
	elif v.cleared != v.wave - 1 and not (v.stage == "lost" and v.cleared == v.wave and v.wave < WAVES.size()):
		return false
	if snap.has("phase") and ((snap.phase in ["over", "match_over"]) != (v.stage in ["won", "lost"])):
		return false
	if snap.has("winner") and v.stage in ["won", "lost"] and snap.winner != (0 if v.stage == "won" else -1):
		return false
	if v.stage not in ["battle", "lost"] and (not snap.beasts.is_empty() or not snap.arrival.is_empty()):
		return false
	if not snap.arrival.is_empty() and (snap.arrival.serial != v.sent or v.sent <= _ends[v.wave - 1]):
		return false
	if snap.beasts.size() + int(not snap.arrival.is_empty()) > _limit:
		return false
	for row in snap.beasts:
		if row.serial <= _ends[v.wave - 1] or row.serial > v.sent or row.serial == snap.arrival.get("serial", 0):
			return false
	return true


func sync(v: Dictionary) -> void:
	var previous := cleared
	wave = v.wave
	cleared = v.cleared
	stage = v.stage
	due = v.due
	_sent = v.sent
	if cleared > previous:
		_award()

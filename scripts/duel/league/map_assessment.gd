extends RefCounted
## Optional local observer for the isolated evaluation league. Neither the
## rating ledger nor the network reads these reports. Never serialize the
## roster, payloads, input traces, addresses, or a stable player identifier.
const Maps := preload("res://scripts/duel/duel_arenas.gd")
const PENDING_MAX := 256 # Bound the in-memory pairing history of a long-running host.
var _waiting: Array[Dictionary] = []
var _run := Crypto.new().generate_random_bytes(12).hex_encode()
var _index := 0
var _failed := false
var _observed := 0
var _rounds := []
var _end_step := -1


static func eligible(o: Dictionary) -> bool:
	var pairs: bool = o.get("doubles") == true
	return o.get("evaluate_maps") == true and o.get("ranked") == true and o.get("dedicated") == true \
		and o.get("mode") == "net" and not o.get("replica", false) and not o.get("probe", false) \
		and not o.get("cup", false) and not o.get("party", false) and not o.get("coop", false) \
		and not o.get("open_arena", false) and o.get("teams", false) == pairs \
		and o.get("players") == (4 if pairs else 2) and o.get("arena") in Maps.ranked_pool(pairs, true)


## Distance to the projected footprint, measured at build time. All these
## collision shapes are yaw-only with unit scale. This is a geometric proxy,
## not a path length or a guarantee of shelter against any particular spell.
static func _gap(at: Vector3, cs: CollisionShape3D) -> float:
	if cs == null or cs.disabled:
		return INF
	var local := cs.to_local(at)
	var xz := Vector2(local.x, local.z)
	if cs.shape is BoxShape3D:
		var box := (cs.shape as BoxShape3D).size
		return (xz.abs() - Vector2(box.x, box.z) * 0.5).max(Vector2.ZERO).length()
	if cs.shape is CylinderShape3D:
		return maxf(0.0, xz.length() - (cs.shape as CylinderShape3D).radius)
	return INF


static func _opening(c: Courtyard, row: Dictionary) -> void:
	var shapes: Array[CollisionShape3D] = []
	for b: Breakable in c.columns + c.low_walls + c.screens:
		shapes.append(b.whole_shape)
	if c.relics != null:
		for p: Dictionary in c.relics.props:
			if p.kind != "glass":
				shapes.append(p.shape)
	var half := c.spawns.size() >> 1
	for i in c.spawns.size():
		var at: Vector3 = c.spawns[i].global_position
		var obstacle := INF
		var foe := INF
		for cs: CollisionShape3D in shapes:
			obstacle = minf(obstacle, _gap(at, cs))
		for j in c.spawns.size():
			if (i < half) != (j < half):
				foe = minf(foe, at.distance_to(c.spawns[j].global_position))
		row.foe_m.append(snappedf(foe, 0.001))
		row.obstacle_m.append(snappedf(obstacle, 0.001) if is_finite(obstacle) else null)
		row.release_s.append(null)
		row.hit_s.append(null)
		row.hazard_pulses.append(0)


## Called once on every real round build, after the team lane permutation.
func observe(m: DuelMatch) -> void:
	if _failed or not eligible(m.opts) or m.phase != "bow":
		return
	if _observed != m.get_instance_id():
		_observed = m.get_instance_id()
		_rounds = []
		m.round_ended.connect(_end.bind(m))
	if m.round_i != _rounds.size() + 1:
		return
	_end_step = -1
	var row := {"round": m.round_i, "foe_m": [], "obstacle_m": [], "release_s": [], "hit_s": [],
		"hazard_pulses": [], "thaws": 0, "refreezes": 0}
	_opening(m.court, row)
	_rounds.append(row)
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(_release.bind(m, row))
	m.court.hits.landed.connect(_hit.bind(m, row))
	if m.opts.arena == "lake":
		m.court.get_node("LakeIce").connect("changed", _ice.bind(m, row))


func _end(_info: Dictionary, m: DuelMatch) -> void:
	# A lethal contact can end its round inside SpellHits.apply, immediately
	# before the HitQueue emits landed. Admit that same step only.
	_end_step = m.step_n


func _live(m: DuelMatch, row: Dictionary) -> bool:
	return _observed == m.get_instance_id() and m.round_i == row.round \
		and (m.phase in ["fight", "final_test"] or (m.phase == "over" and m.step_n == _end_step))


func _release(ev: CastEvent, effects: Array, m: DuelMatch, row: Dictionary) -> void:
	if not _live(m, row) or effects.is_empty() or ev == null or ev.spec == null or ev.spec.backfire \
			or ev.spec.quality in [RecognitionResult.Quality.BACKFIRE, RecognitionResult.Quality.CRUMBLE]:
		return
	if ev.slot >= 0 and ev.slot < m.score.size() and ev.caster == m.wizard(ev.slot) and row.release_s[ev.slot] == null:
		row.release_s[ev.slot] = snappedf(m.clock, 0.001)


func _hit(ev: HitEvent, f: Fighter, _part: VoxelPart, result: Dictionary, m: DuelMatch, row: Dictionary) -> void:
	if not _live(m, row) or result.is_empty() or ev == null or ev.school.is_empty():
		return
	var src := ev.caster_id
	if src < 0 or src >= m.score.size() or row.hit_s[src] != null:
		return
	for dst in m.score.size():
		if dst != src and not m.same_team(src, dst) and f == m.wizard(dst).f:
			row.hit_s[src] = snappedf(m.clock, 0.001)
			return


func _ice(_cell: Vector2i, frozen: bool, m: DuelMatch, row: Dictionary) -> void:
	if _live(m, row):
		if frozen:
			row.refreezes += 1
		else:
			row.thaws += 1


## Count the same teams on opposite sides once. Keep only a temporary
## in-memory reference to each unmatched roster. In doubles, swapping teams
## does not guarantee that each person also switched to the opposite lane.
func _pair(row: Dictionary, ids: Array, pads: Array) -> void:
	var half := ids.size() >> 1
	var a := ids.slice(0, half)
	var b := ids.slice(half)
	a.sort()
	b.sort()
	for i in _waiting.size():
		var old := _waiting[i]
		if old.arena != row.arena or old.a != b or old.b != a:
			continue
		row.mirror_of = old.number
		row.half_turn = true
		for seat in ids.size():
			var prior: Vector3 = old.at[ids[seat]]
			if not prior.is_equal_approx(-pads[seat]):
				row.half_turn = false
		_waiting.remove_at(i)
		return
	var at := {}
	for i in ids.size():
		at[ids[i]] = pads[i]
	_waiting.append({"arena": row.arena, "number": row.number, "a": a, "b": b, "at": at})
	if _waiting.size() > PENDING_MAX:
		_waiting.pop_front()


static func _side(slot: int, seats: int) -> int:
	return -1 if slot < 0 else int(slot >= (seats >> 1))


## Purely local summary, after settlement. Excluded games carry no gameplay
## samples and never consume the other half of a matched comparison.
func collect(m: DuelMatch, ids: Array, winner: int, leaver: int, saved: bool) -> Dictionary:
	if not eligible(m.opts) or _observed != m.get_instance_id() or ids.size() != m.score.size():
		return {}
	_observed = 0
	_index += 1
	var row := {"v": 1, "run": _run, "number": _index, "arena": m.opts.arena, "seats": ids.size(),
		"status": "incomplete", "winner": null, "mirror_of": null, "half_turn": false, "rounds": []}
	if leaver >= 0:
		row.status = "forfeit"
	elif winner == -2:
		row.status = "cancelled"
	elif not saved:
		row.status = "unsaved"
	elif m.decided and winner == m.winner and not _rounds.is_empty() and _rounds.size() == m.rounds.size() \
			and is_instance_valid(m.court) and m.court.spawns.size() == ids.size():
		for i in _rounds.size():
			var r: Dictionary = m.rounds[i]
			_rounds[i].merge({"winner": _side(r.winner_slot, ids.size()), "cause": r.cause, "time_s": r.time_s})
		for event: Dictionary in m.round_log:
			if event.what == "hazard":
				for slot: int in event.victims:
					_rounds[event.round - 1].hazard_pulses[slot] += 1
		row.rounds = _rounds
		row.status = "played"
		row.winner = _side(winner, ids.size())
		var pads := []
		for marker: Marker3D in m.court.spawns:
			pads.append(marker.position)
		_pair(row, ids, pads)
	_rounds = []
	return row


func finish(m: DuelMatch, ids: Array, winner: int, leaver: int, saved: bool) -> void:
	if _failed or OS.get_environment("ORDAN_MAP_ASSESS") != "1":
		return
	var row := collect(m, ids, winner, leaver, saved)
	if row.is_empty():
		return
	var path := "user://map_assess_%s.jsonl" % _run
	var first := _index == 1
	if first and FileAccess.file_exists(path):
		_failed = true
	else:
		var out := FileAccess.open(path, FileAccess.WRITE if first else FileAccess.READ_WRITE)
		if out != null:
			out.seek_end()
			out.store_line(JSON.stringify(row))
			out.flush()
			_failed = out.get_error() != OK
			out.close()
			if first and not _failed:
				print("MAP TEST local assessment ", ProjectSettings.globalize_path(path))
		else:
			_failed = true
	if _failed:
		push_warning("MAP TEST assessment unavailable. Local reporting disabled for this host.")

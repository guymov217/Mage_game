extends RefCounted
## Optional --floe-proof only. The host stages the flood in the ninth
## intermission. The ordinary referee, ice transport and replica own every
## repair and the entire tenth wave, apart from the probe's scripted KOs.
const Ice := preload("res://scripts/ordan/maps/lake_ice.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
var error := ""
var _ice: Ice
var _host := false
var _exposed: Array[Vector2i] = []
var _thawed := 0
var _repairs := []
var _last := []
var _packets := 0
var _gates := []
var _spawned := []
var _first := 0
var _since := -1.0
var _retry := 0.0
var _retries := 0
var _stalled := false


func bind(m: DuelMatch, net: Variant, host: bool) -> void:
	_host = host
	_ice = m.court.get_node("LakeIce")
	_first = m.coop_rules._ends[9] + 2
	if net.transport != "enet" or _ice._replica == host or (m.coop_rules._floe != null) != host \
			or not _ice.snapshot().is_empty() or m.coop_rules.expected(_first) != "alchemy_toad" \
			or m.coop_rules.expected(_first + 1) != "mirror_double":
		error = "unexpected lake referee, roster or transport"
		return
	for z in _ice._size.y:
		for x in _ice._size.x:
			if _ice.valid_cell(Vector2i(x, z)):
				_exposed.append(Vector2i(x, z))
	_ice.changed.connect(_changed)
	if not host:
		# Connected after LeagueClient. An accepted event must have already
		# changed the real tile and its collision layer exactly once.
		net.message.connect(_packet)


func flood(m: DuelMatch) -> bool:
	if _thawed == _exposed.size():
		return false
	if _thawed == 0:
		print("FLOE_FIXTURE staged exposed cells ", _exposed.size())
	m.coop_rules.due = maxf(m.coop_rules.due, m.clock + 0.25)
	# Never enqueue the entire reliable stream in a single frame.
	for i in range(_thawed, mini(_thawed + 8, _exposed.size())):
		if not _ice.melt(_exposed[i]):
			error = "host could not flood exposed ice"
			break
	return true


func _changed(cell: Vector2i, frozen: bool) -> void:
	_last = [cell, frozen]
	var plate: StaticBody3D = _ice._court.get("plates")[cell]
	if _ice.frozen(cell) != frozen or plate.collision_layer != (VoxelPart.LAYER_WORLD if frozen else 0):
		error = "ice state and collider differ"
	if frozen:
		var pair := [cell.x, cell.y]
		if _thawed != _exposed.size() or pair in _repairs or _repairs.size() >= 8:
			error = "premature or repeated repair"
		_repairs.append(pair)
	elif _thawed >= _exposed.size() or _exposed[_thawed] != cell or not _repairs.is_empty():
		error = "unexpected thaw order"
	else:
		_thawed += 1


func _packet(kind: String, packet: Variant, sender: int) -> void:
	if kind != "duel_out" or not packet is Dictionary or packet.get("op") != "ice":
		return
	_packets += 1
	if sender != 1 or packet.get("round") != 1 or packet.get("session") != 1 \
			or _last != [packet.get("cell"), packet.get("frozen")] or _packets != _thawed + _repairs.size():
		error = "wire ice did not produce one identical tile update"
		return
	# Try the opposite transition on an exposed cell in each direction.
	# Local simulation must be inert even when a change would be legal.
	if (_packets == 1 and _ice.freeze(packet.cell)) or (packet.frozen and _ice.melt(packet.cell)):
		error = "replica changed the lake autonomously"


func observe(m: DuelMatch) -> void:
	var r: Variant = m.coop_rules
	if not error.is_empty() or r.wave != 10 or r.stage != "battle":
		return
	var b: Beasts = r.beasts
	if _host and r._sent == _first - 1 and b.active.is_empty() and b.arrival.is_empty() and b._retry > m.clock:
		if _since < 0.0:
			_since = m.clock
		if b._retry > _retry:
			_retry = b._retry
			_retries += 1
		if not _repairs.is_empty() and not _stalled:
			var waited := m.clock - _since
			if _retries < 3 or waited < Tuning.f("open.creature_warning_s") - 0.05 or _repairs.size() > 4:
				error = "no sustained ground gate stall before repair"
			_stalled = true
			print("FLOE_RETRY serial ", _first, " attempts ", _retries, " wait ", waited)
		if m.clock - _since > 14.0:
			error = "lake support gate stayed blocked"
	if b.arrival.get("serial") == _first + _gates.size():
		var at: Vector3 = b.arrival.at
		if _host and (not _stalled or not is_equal_approx(b.arrival.due, Beasts.GATE_S)):
			error = "ground gate skipped stall or tell"
		# A lossy pose can overtake an ice event. Only count the warning
		# once the local court has a verified dry pad under that gate.
		if not _repairs.is_empty() and b.arrival.due > 0.0 and m.court.safe_return(at):
			_gates.append([b.arrival.serial, roundi(at.x * 100), roundi(at.z * 100)])
	for a: Creature in b.active:
		if a.serial == _first + _spawned.size() and _gates.size() > _spawned.size():
			_spawned.append(a.serial)


func receipt() -> Dictionary:
	if not error.is_empty() or _thawed == 0 or _thawed != _exposed.size() or _repairs.is_empty() \
			or _gates.size() != 2 or _spawned != [_first, _first + 1] \
			or (not _host and _packets != _thawed + _repairs.size()) or (_host and not _stalled):
		print("FLOE_INCOMPLETE ", error, " thawed ", _thawed, " repaired ", _repairs,
			" packets ", _packets, " gates ", _gates, " spawned ", _spawned)
		return {}
	if not _host:
		print("FLOE_WIRE accepted ", _packets, " ice events and rejected local tile changes")
	return {"thawed": _thawed, "refrozen": _repairs, "gates": _gates, "spawned": _spawned}

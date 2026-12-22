extends RefCounted
## One public, read-only overview for an explicitly opted-in friends room.
## A viewer never enters the roster, a build barrier, or any per-seat stream.
const Maps := preload("res://scripts/duel/duel_arenas.gd")
const PERIOD := 0.10
const LIMIT := 2
const Frame := preload("res://scripts/duel/league/gallery_frame.gd")
const SCHOOLS := Frame.SCHOOLS
var enabled := false
var audience := {}
var due := 0
var serial := 0
var sparks := {}


func request(net: Variant, pending: Dictionary, id: int, packet: Dictionary) -> void:
	if not pending.has(id):
		return
	if not enabled or audience.size() >= LIMIT or not is_same(packet.get("v"), Maps.VERSION):
		net.send_to(id, "duel_out", {"op":"error","reason":"Server unavailable"})
		return
	pending.erase(id)
	audience[id] = true
	net.send_to(id, "duel_out", {"op":"gallery_ready"})
	due = 0


func flash(slot: int, school: String) -> void:
	if not audience.is_empty() and school in SCHOOLS:
		sparks[slot] = [school, Time.get_ticks_msec() + 650]


func publish(net: Variant, packet: Dictionary, reliable := false) -> void:
	serial += 1
	packet.seq = serial
	packet.op = "gallery"
	for peer: int in audience:
		net.send_to(peer, "duel_out", packet, reliable)


func update(net: Variant, m: DuelMatch, arena: String, now: int, session := 0) -> void:
	if audience.is_empty() or now < due or not is_instance_valid(m.court):
		return
	due = now + roundi(PERIOD*1000.0)
	var field := m.court.ward
	var area := Rect2(field.x0, field.z0, field.x1-field.x0, field.z1-field.z0)
	var figures := []
	for seat in m.score.size():
		var w := m.wizard(seat)
		if not is_instance_valid(w):
			return
		var fallen := m.court.rules.out.has(w.get_instance_id())
		var center: Vector3 = w.f.torso.global_position if is_instance_valid(w.f.torso) else m.court.spawns[seat].global_position
		var effect: Array = sparks.get(seat, ["", 0])
		var ward := DuelWard.of(w)
		figures.append([Vector2(center.x, center.z).snappedf(0.02), fallen, not fallen and is_instance_valid(ward) and ward.up,
			effect[0] if now < effect[1] and not fallen else ""])
	publish(net, {"session":session,"arena":arena,"area":area,"figures":figures,"round":m.round_i,"scene":Frame.capture(m),
		"clock":clampi(int(m.clock),0,86400),"score":m.score.duplicate(),"teams":m.opts.teams,"coop":m.opts.coop})


func finish(net: Variant, scores: Array, winner: int, session := 0, teams := false, coop := false) -> void:
	sparks.clear()
	if not audience.is_empty():
		publish(net, {"winner":winner,"score":scores.duplicate(),"session":session,"teams":teams,"coop":coop}, true)


static func valid(data: Dictionary, last: int) -> bool:
	if data.get("op") != "gallery" or not data.get("seq") is int or data.seq <= last or not data.get("score") is Array:
		return false
	if not data.get("session") is int or data.session<0 or not data.get("coop") is bool or not data.get("teams") is bool:
		return false
	var n: int = data.score.size()
	if n < 2 or n > 8 or (data.teams and (data.coop or n not in [4,6])) or (data.coop and n>4):
		return false
	for points: Variant in data.score:
		if not points is int or points < 0 or points > 999:
			return false
	if data.has("winner"):
		return data.winner is int and data.winner >= -2 and data.winner < n
	if not Maps.valid(data.get("arena")) or not data.get("area") is Rect2 or not data.area.is_finite() \
			or data.area.size.x < 1 or data.area.size.y < 1 or data.area.size.length() > 500 or data.area.position.length() > 500:
		return false
	if not data.get("clock") is int or data.clock < 0 or data.clock > 86400 or not data.get("round") is int \
			or data.round < 0 or data.round > 99 or not data.get("teams") is bool or not data.get("coop") is bool:
		return false
	if data.has("scene") and not Frame.valid(data.scene,n):
		return false
	if not data.get("figures") is Array or data.figures.size() != n:
		return false
	for fig: Variant in data.figures:
		if not fig is Array or fig.size()!=4 or not fig[0] is Vector2 or not fig[0].is_finite() or fig[0].length()>500 \
				or not fig[1] is bool or not fig[2] is bool or not fig[3] is String or (fig[3]!="" and fig[3] not in SCHOOLS):
			return false
	return true

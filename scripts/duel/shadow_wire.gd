extends Node
## Paid School Lab Bolts only. The sweep owns the blow. A thread spends
## its one control on direct contact OR on entry. Reversing the glyphs
## instead brakes a body at contact, including through a shared cloud.
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Art := preload("res://scripts/duel/shadow_wire_art.gd")
var cfg: Dictionary
var lab
var duel: DuelMatch
var flights := {}
var line := PackedVector3Array()
var weaver: Fighter
var foe: Fighter
var expires := 0.0
var strength := 0.0
var inside := false
var spent := false
var display: Art
var last := {}


static func paid(m: DuelMatch, ev: CastEvent) -> bool:
	return not m.networked and not m.opts.get("ranked", false) and m.opts.players == 2 \
		and m.opts.get("school_lab", false) and ev.slot == 0 and ev.caster == m.wizard(0) \
		and (m.casters[0] as Caster).last_event == ev and ev.mana_before - ev.mana_after + ev.blood_debt > 0.0


static func eligible(m: DuelMatch, ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject in ["lightning", "shadow"] and s.payload in ["lightning", "shadow"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and not s.homing and s.bounces == 0 and not s.backfire and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false) and paid(m, ev)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	cfg = Tuning.value("lab.shadow_wire")
	duel.court.solid.contacted.connect(_counter)
	set_physics_process(false)


func watch(p: SolidPieces.Piece) -> void:
	flights[p.get_instance_id()] = {"p":p, "path":PackedVector3Array([p.pos]), "weaver":p.caster,
		"foe":duel.wizard(1).f, "until":duel.clock + float(cfg.life_s)}
	set_physics_process(true)


func _valid(a: Fighter, b: Fighter) -> bool:
	return lab._active() and lab._live(a) and lab._live(b) and a.slot == 0 and b.slot == 1


func _intact(track: Dictionary) -> bool:
	var p: SolidPieces.Piece = track.p
	return not p.ward_hit and not p.has_meta(&"space_crossed") and duel.clock < float(track.until) \
		and is_instance_valid(p.caster) and p.caster == track.weaver and _valid(track.weaver, track.foe)


func _physics_process(_dt: float) -> void:
	for id in flights.keys():
		var track: Dictionary = flights[id]
		var p: SolidPieces.Piece = track.p
		if not p.in_flight() or p.contacts > 0 or not _intact(track):
			flights.erase(id)
		elif p.school == "lightning":
			var path: PackedVector3Array = track.path
			if path[-1].distance_to(p.pos) >= float(cfg.sample_m):
				path.append(p.pos)
	if not line.is_empty():
		if not _live():
			_clear()
		elif not spent:
			var hit := _crossing()
			if not hit.is_empty() and not inside:
				# A protected crossing grounds this ticket, too. Holding Ward
				# until halfway through cannot delay a jolt until Ward falls.
				_spend()
				_jolt(foe, hit.part, hit.at, hit.axis, strength * float(cfg.jolt_share), "cross")
			inside = not hit.is_empty()
	if line.is_empty() and flights.is_empty():
		set_physics_process(false)


func resolve(p: SolidPieces.Piece, hit: Dictionary, axis: Vector3, k: float) -> void:
	resolve_reserved(p, hit, axis, k, reserve(p))


# Retain the swept route while HitQueue resolves this particular body.
# The spent piece can disappear from live flight before its reply.
func reserve(p: SolidPieces.Piece) -> Dictionary:
	var track: Dictionary = flights.get(p.get_instance_id(), {})
	flights.erase(p.get_instance_id())
	return track


func resolve_reserved(p: SolidPieces.Piece, hit: Dictionary, axis: Vector3, k: float, track: Dictionary) -> void:
	if track.is_empty() or track.get("p") != p or track.get("spent_on_contact", false):
		return
	track["spent_on_contact"] = true
	set_physics_process(true)
	if not _intact(track) or p.contacts != 1 or hit.get("ward", false) \
			or (hit.body and hit.fighter != track.foe):
		return
	var at: Vector3 = hit.at + hit.normal * 0.045
	var target: Fighter = track.foe
	k = clampf(k, 0.0, 1.0)
	if p.school == "shadow":
		if hit.body or _same_cloud(at, target.torso.global_position):
			var place := hit.at as Vector3 if hit.body else target.torso.global_position
			_limp(target, hit.part if hit.body else target.torso, at, place, k, hit.body)
		return
	_clear()
	line = track.path
	if not line[-1].is_equal_approx(at):
		line.append(at)
	if line.size() < 2:
		_clear()
		return
	weaver = p.caster
	foe = target
	strength = k
	expires = duel.clock + float(cfg.life_s)
	inside = not _crossing().is_empty()
	spent = hit.body
	display = Art.thread(duel.court, line, float(cfg.life_s), spent)
	if hit.body:
		_jolt(foe, hit.part, hit.at, axis, k, "direct")


func _live() -> bool:
	return not line.is_empty() and duel.clock < expires and _valid(weaver, foe)


func _clear() -> void:
	if is_instance_valid(display):
		display.queue_free()
	display = null
	line = PackedVector3Array()
	weaver = null
	foe = null


func _spend() -> void:
	spent = true
	if is_instance_valid(display):
		display.spent = true


# Sample the real posed limbs. The line ends on the near face of cover,
# and a raised shin, a gap below the boots or a jump can miss it.
func _crossing() -> Dictionary:
	var best := float(cfg.width_m) * float(cfg.width_m)
	var hit := {}
	for part: VoxelPart in foe.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var pos := part.global_position
		for i in range(1, line.size()):
			var pt := Geometry3D.get_closest_point_to_segment(pos, line[i-1], line[i])
			var d := pt.distance_squared_to(pos)
			if d < best and lab._clear(pt, pos) and lab._clear(pt, foe.torso.global_position):
				var dir := (line[i] - line[i-1]).slide(Vector3.UP).normalized()
				hit = {"part":part, "at":pt, "axis":dir if not dir.is_zero_approx() else Vector3.FORWARD}
				best = d
	return hit


# Only a NEW paid, clean, plain Lightning miss may use a standing
# conductor. Returning true replaces the single's normal nearby check.
func link(p: SolidPieces.Piece, at: Vector3, axis: Vector3, k: float) -> bool:
	if not _live() or p.caster != weaver or p.ward_hit or p.contacts != 1 or p.school != "lightning":
		return false
	var hit := _crossing()
	if hit.is_empty() or at.distance_to(hit.at) > float(lab.cfg.radius_m) or not lab._clear(at, hit.at) \
			or not lab._clear(at, foe.torso.global_position):
		return false
	if GroundArc.stop(duel.court, at, hit.at).is_finite():
		return true
	if _jolt(foe, hit.part, hit.at, axis, minf(k, strength) * float(cfg.link_share), "link"):
		Art.flash(duel.court, at, hit.at, false)
	_clear()
	return true


func _counter(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.school not in ["air", "light", "earth"] or not hit.first or p.ward_hit or hit.get("curtain", false) or not _live():
		return
	var at: Vector3 = hit.at + hit.normal * 0.05
	for i in range(1, line.size()):
		var pt := Geometry3D.get_closest_point_to_segment(at, line[i-1], line[i])
		if at.distance_to(pt) < float(cfg.clear_m) and lab._clear(at, pt):
			_clear()
			return


func _same_cloud(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) > float(lab.cfg.radius_m) or not lab._clear(a, b):
		return false
	# Use one actual volume, including its current rise and dissipation.
	# Two separate plumes, a wet coat or a hidden-trace flag never link.
	for v: Dictionary in duel.court.matter.clouds:
		var r := float(v.radius) * float(v.density)
		if a.distance_to(v.centre) < r and b.distance_to(v.centre) < r:
			return true
	for node in duel.court.get_node("DuelSpells").get_children():
		if node is Mix and node.kind in ["steam_cloud", "steam_lane"]:
			for v in node.active:
				var t := float(node.age) - float(v.born)
				if t >= 0.0 and float(v["until"]) > node.age \
						and Mix.field_obscures(node.kind, v, t, node.cfg, a, a + Vector3.UP * 0.001) \
						and Mix.field_obscures(node.kind, v, t, node.cfg, b, b + Vector3.UP * 0.001):
					return true
	var dome = lab.perception
	return dome != null and dome.kind == "shadow" and dome._active() and dome._inside(a) and dome._inside(b)


func _allowed(f: Fighter) -> bool:
	if lab.contact == null or not lab.contact._allowed(f) or not lab.contact.pending.is_empty() or DuelDodge.passing(f):
		return false
	var pane := DuelWard.of(duel.wizard(f.slot))
	return not (is_instance_valid(pane) and pane.up) and duel.clock >= float(lab.ready_at.get(f.slot, -1.0))


func _jolt(f: Fighter, part: VoxelPart, at: Vector3, axis: Vector3, k: float, via: String) -> bool:
	var elevation := deg_to_rad(float(cfg.launch_deg))
	var kick := (axis * cos(elevation) + Vector3.UP * sin(elevation)) * float(lab.cfg.dv_mps) * k
	if not _allowed(f) or not lab._move(f, kick):
		return false
	# Split the same entry charge across a wet coat. Do not also take
	# _conduct's return impulse or create a secondary HitEvent.
	lab._conduct(f, part, at, k)
	last = {"via":via, "at":at, "strength":k, "impulse":kick}
	if via == "cross":
		Art.flash(duel.court, at, f.torso.global_position, false)
	return true


func _limp(f: Fighter, part: VoxelPart, origin: Vector3, at: Vector3, k: float, direct: bool) -> void:
	if not _allowed(f) or f.slow_timer > 0.0:
		return
	var share := k * Tuning.f("combo.payload_share") * (1.0 if direct else float(cfg.link_share))
	var seconds := float(lab.cfg.echo_s) * minf(1.0, k)
	if not RuneTrap.claim_control(f, seconds):
		return
	lab.ready_at[f.slot] = duel.clock + float(lab.cfg.cooldown_s)
	# A short stumble, never a ragdoll, stun or a second wet-body chain.
	f.slow(seconds, 1.0 - share * float(cfg.brake_k))
	duel.court.matter.add_part(part, "charge", share)
	ClothLayer.scorch(f, part, at, share)
	last = {"via":"limp" if direct else "cloud", "at":at, "strength":share, "seconds":seconds}
	Art.flash(duel.court, origin, at, true)

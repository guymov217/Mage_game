extends Node
## Ice + Alchemy makes a thin piece of cover dangerous on its FAR side.
## Earth + Alchemy locks one boot to the stone supporting it. Both spend
## one normal swept Bolt and replace, never stack with, the mixed response.
const View := preload("res://scripts/duel/reverse_alchemy_art.gd")
const Kiln := preload("res://scripts/duel/alchemy_floor.gd")
const UP := Vector3.UP
const DEPTH := 1.35
const REACH := 2.35
const CRACK_S := 0.72
const HOLD_S := 0.86
const BREAK_M := 0.78

var lab
var duel: DuelMatch
var pane := {}
var cuff := {}
var last := {}


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	if s == null or s.subject not in ["ice","earth"] or s.payload != "alchemy" or not Kiln.single(ev) \
			or s.polarity != RecognitionResult.Polarity.NORMAL or ev.result.glyphs.size() != 2 \
			or Grammar.extras(s).has("payload2") or not is_finite(s.power):
		return false
	for i in 2:
		var g := ev.result.glyphs[i]
		if g.polarity != RecognitionResult.Polarity.NORMAL or g.symbol != Grammar.school(s.subject if i == 0 else s.payload).symbol:
			return false
	return true


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	duel.court.solid.contacted.connect(_counter)
	set_physics_process(false)


func _note(event: String, point: Vector3, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var voice := duel.court.sound.play(event, point, "alchemy", -6.5)
		if is_instance_valid(voice):
			voice.set("pitch_scale", pitch)


func _picture() -> View:
	if duel.headless() or DisplayServer.get_name() == "headless":
		return null
	var art := View.new()
	duel.court.add_child(art)
	art.still = is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion
	return art


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return lab.get_parent().slide._ray(a, b)


func _defended(f: Fighter) -> bool:
	if not lab._live(f) or f.state != "stand" or DuelDodge.passing(f) or Knockback.guarded(f):
		return true
	var ward := DuelWard.of(duel.wizard(f.slot))
	return (is_instance_valid(ward) and ward.up) or Knockback.rune_ward_k(f) < 1.0


func _claim(f: Fighter, seconds: float) -> bool:
	if _defended(f) or not lab.contact.pending.is_empty() or duel.clock < float(lab.ready_at.get(f.slot, -1.0)) \
			or not RuneTrap.claim_control(f, seconds):
		return false
	lab.ready_at[f.slot] = duel.clock + seconds + float(lab.cfg.cooldown_s)
	return true


func land(p: SolidPieces.Piece, hit: Dictionary, cost: Dictionary) -> void:
	last = {"cast":p.cast, "result":"miss", "reserve":cost.reserve, "impulse":Vector3.ZERO, "claims":0}
	# The engine has already delivered the one physical impact. Do not
	# allow a glancing stone or a reflected shard to claim a second anchor.
	p.state = SolidPieces.GONE
	p.fade = 0.0
	if p.ward_hit or not hit.first or hit.get("curtain", false) or p.has_meta(&"space_crossed") \
			or not lab._active() or not lab._live(p.caster) or p.caster != duel.wizard(0).f:
		return
	if p.school == "earth" and hit.body and cuff.is_empty():
		_fossil(hit.fighter, float(cost.power))
	elif p.school == "ice" and not hit.body and pane.is_empty() and float(cost.reserve) > 0.0:
		_glaze(hit)
	set_physics_process(not cuff.is_empty() or not pane.is_empty())


func _stone(at: Vector3) -> Dictionary:
	var found := _ray(at + UP * 0.22, at - UP * 0.29)
	if found.is_empty() or found.normal.y < 0.8:
		return {}
	var block := SolidPieces.breakable_of(found.collider)
	if found.collider == duel.court.floor_body or (is_instance_valid(block) and not block.broken \
			and block.kind in ["stone", "marble", "slate"]):
		return found
	return {}


func _fossil(f: Fighter, power: float) -> void:
	if not lab._live(f) or f.slot != 1 or not f.on_ground or duel.wizard(1).airborne():
		return
	var support := {}
	var boot: VoxelPart
	for leg: VoxelPart in RuneTrap.shins_of(f):
		var toe := leg.global_transform * Vector3(0, -leg.half_ext.y, 0)
		support = _stone(toe)
		if not support.is_empty():
			boot = leg
			break
	if support.is_empty() or not _claim(f, HOLD_S):
		return
	var anchor: Vector3 = support.position
	var pace := 1.0 - 0.76 * power
	f.mods.speed *= pace
	last.result = "anchored"
	last.claims = 1
	cuff = {"body":f, "boot":boot, "anchor":anchor, "rid":support.rid, "pace":pace, "report":last,
		"end":duel.clock + HOLD_S, "art":_picture()}
	if is_instance_valid(cuff.art):
		cuff.art.boot(anchor, boot, 0.0)
	_note("spell.earth.impact", anchor, 0.73)


func _tick_cuff() -> void:
	if not is_instance_valid(cuff.body) or not is_instance_valid(cuff.boot):
		_release("lost")
		return
	var f: Fighter = cuff.body
	var anchor: Vector3 = cuff.anchor
	var boot: VoxelPart = cuff.boot
	if not lab._live(f) or boot.severed or duel.clock >= float(cuff.end):
		_release("expired")
		return
	var toe := boot.global_transform * Vector3(0, -boot.half_ext.y, 0)
	var floor_hit := _stone(anchor)
	if _defended(f) or duel.wizard(1).airborne() or toe.distance_to(anchor) > BREAK_M \
			or floor_hit.is_empty() or floor_hit.rid != cuff.rid or not lab._clear(anchor + UP * 0.15, f.torso.global_position):
		_release("broken")
		return
	if is_instance_valid(cuff.art):
		cuff.art.boot(anchor, boot, 1.0 - (float(cuff.end) - duel.clock) / HOLD_S)


func _release(why: String) -> void:
	if cuff.is_empty():
		return
	if is_instance_valid(cuff.body):
		cuff.body.mods.speed /= float(cuff.pace)
	if is_instance_valid(cuff.art):
		cuff.art.queue_free()
	cuff.report.result = why
	cuff = {}


# The far face must actually belong to this block. A thick wall, floor,
# second obstacle, corner or ray beginning inside solid stone has no exit.
func _back(at: Vector3, axis: Vector3, host: Breakable) -> Dictionary:
	var rear := _ray(at + axis * DEPTH, at - axis * 0.08)
	if rear.is_empty() or rear.collider != host or rear.normal.dot(axis) < 0.78 \
			or (rear.position - at).dot(axis) < 0.045:
		return {}
	return rear


func _glaze(hit: Dictionary) -> void:
	var host := hit.collider as Breakable
	if not is_instance_valid(host) or host.broken or host.kind not in ["stone","marble","slate","wood","ice","glass"] \
			or absf(hit.normal.y) > 0.28 or hit.normal.dot(hit.dir) > -0.45:
		return
	var axis: Vector3 = -hit.normal.normalized()
	var rear := _back(hit.at, axis, host)
	if rear.is_empty():
		return
	last.result = "cracking"
	pane = {"host":host, "front":hit.at, "back":rear.position, "axis":axis, "report":last,
		"end":duel.clock + CRACK_S, "art":_picture()}
	if is_instance_valid(pane.art):
		pane.art.cover(host, pane.front, pane.back, axis)
	_note("cast.spark", hit.at, 1.34)


func _tick_pane() -> void:
	if not is_instance_valid(pane.host) or pane.host.broken or pane.host.is_queued_for_deletion():
		_close("lost")
		return
	if duel.clock < float(pane.end):
		if is_instance_valid(pane.art):
			pane.art.crack(1.0 - (float(pane.end) - duel.clock) / CRACK_S)
		return
	var axis: Vector3 = pane.axis
	var rear := _back(pane.front, axis, pane.host)
	if rear.is_empty() or rear.position.distance_to(pane.back) > 0.04:
		_close("blocked")
		return
	var origin: Vector3 = pane.back + axis * 0.04
	var f := duel.wizard(1).f
	var result := "escaped"
	if lab._live(f):
		var delta := f.torso.global_position - origin
		var along := delta.dot(axis)
		if along > 0.0 and along <= REACH and delta.slide(axis).length() <= 0.43 + 0.33 * along:
			if not lab._clear(origin, f.torso.global_position):
				result = "blocked"
			elif not _claim(f, float(lab.cfg.echo_s)):
				result = "protected"
			else:
				# One capped impulse on the trunk, with no collision ray
				# damage, no additional hit and no generic two-beat effect.
				var impulse := axis * minf(float(pane.report.reserve), f.torso.mass * float(lab.cfg.dv_mps))
				f.torso.apply_central_impulse(impulse)
				pane.report.impulse = impulse
				pane.report.claims = 1
				result = "shards"
	_note("cast.spark", origin, 1.68)
	_close(result, result != "blocked")


func _close(why: String, burst := false) -> void:
	if pane.is_empty():
		return
	if is_instance_valid(pane.art):
		pane.art.finish(burst)
	pane.report.result = why
	pane = {}


func rinse(p: SolidPieces.Piece, hit: Dictionary) -> bool:
	if p.has_meta(&"space_crossed"):
		return false
	if not pane.is_empty() and hit.collider == pane.host:
		_close("rinsed")
		return true
	if not cuff.is_empty() and hit.body and hit.fighter == cuff.body:
		_release("rinsed")
		return true
	return false


func _counter(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if (pane.is_empty() and cuff.is_empty()) or not hit.first or p.ward_hit or p.form != "bolt" \
			or hit.get("curtain", false) or not lab._active() \
			or not lab._live(p.caster) or p.has_meta(&"space_crossed"):
		return
	if not pane.is_empty() and p.school == "fire" and hit.collider == pane.host:
		_close("melted")
	elif not cuff.is_empty() and p.school == "sound" and hit.body and hit.fighter == cuff.body:
		_release("cracked")


func _physics_process(_dt: float) -> void:
	if not lab._active() or not lab._live(duel.wizard(0).f):
		_release("ended")
		_close("ended")
	else:
		if not pane.is_empty():
			_tick_pane()
		if not cuff.is_empty():
			_tick_cuff()
	set_physics_process(not cuff.is_empty() or not pane.is_empty())


func _exit_tree() -> void:
	_release("ended")
	_close("ended")

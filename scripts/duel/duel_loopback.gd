extends Node
## Local rehearsal of the draw and fire split (duel_core.md 9.3). Attach one to a
## host Caster. No transport, RPCs or contract changes. This simulates ordered,
## one-way delay on that caster's physics clock. The camera stays on the host.

const DELAY_S := 0.120

var _host: Caster
var _slot: int
var _serial := -1
var _stroke: Stroke
var _draw_due := -1.0
var _fire_due := -1.0
var _charge: ChargedSpell


func _init(host: Caster) -> void:
	_host = host
	_slot = host.wizard.slot


func _owns(slot: int) -> bool:
	return slot == _slot and is_instance_valid(_host.wizard) and _host.wizard.slot == _slot


## The only client data interpreted as a spell is Stroke.to_net(). Decode a
## bounded snapshot on enqueue so the sender can't alter an in-flight drawing.
func send_stroke(slot: int, serial: int, wire: Dictionary) -> bool:
	if not _owns(slot) or serial <= _serial or _stroke != null or _fire_due >= 0.0 or _host.charge != null:
		return false
	if not _valid(wire) or wire.hand != _host.input.wand_hand() or wire.dom != _host.input.dominant_hand:
		return false
	_serial = serial
	_stroke = Stroke.from_net(wire)
	_draw_due = _host.clock + DELAY_S
	_charge = null
	return true


## A click can follow the drawing while both are in flight. It belongs to
## that drawing alone, even when it fizzles or auto-fires before delivery.
func send_fire(slot: int, serial: int, hand: int) -> bool:
	if not _owns(slot) or serial != _serial or _fire_due >= 0.0 or hand != _host.input.wand_hand():
		return false
	if _stroke == null and (_charge == null or _charge != _host.charge):
		return false
	_fire_due = _host.clock + DELAY_S
	return true


func _physics_process(_dt: float) -> void:
	if _stroke != null and _host.clock >= _draw_due:
		var s := _stroke
		_stroke = null
		_receive_stroke(s)
	if _fire_due >= 0.0 and _host.clock >= _fire_due:
		_fire_due = -1.0
		if _owns(_slot) and _charge != null and _host.charge == _charge and _host.input.holds_wand(_charge.hand):
			_host.fire()
	if _charge != _host.charge:
		_charge = null


func _receive_stroke(s: Stroke) -> void:
	var ci := _host.input
	if not _owns(_slot) or ci.drawing or not ci.can_begin(s.hand) or s.dominant_hand != ci.dominant_hand:
		return
	var hit := _host.aim_at()
	ci.lock_point = hit.point
	ci.lock_normal = hit.normal
	ci.last_trace = null
	ci.stroke_started.emit(s.hand, ci.lock_point)
	ci.last_stroke = s
	ci.stroke_released.emit(s, ci.lock_point)
	# Only a fired form that actually charged can own a later click.
	if _host.charge != null and _host.charge.ev.stroke == s:
		_charge = _host.charge


static func _valid(d: Dictionary) -> bool:
	if not d.get("q") is PackedInt32Array or not d.get("rel") is int:
		return false
	if not d.get("hand") is int or not d.get("dom") is int:
		return false
	if not d.get("w") is float or not is_finite(d.w) or d.w <= 0.0:
		return false
	for p in [d.get("c"), d.get("b")]:
		if not p is Array or p.size() != 2:
			return false
		for v in p:
			if not v is float or not is_finite(v):
				return false
	var q: PackedInt32Array = d.q
	if q.is_empty() or q.size() % 3 != 0 or q.size() > 3 * NetMsg.MAX_STROKE_POINTS:
		return false
	var last := 0
	for i in range(2, q.size(), 3):
		if q[i] < last:
			return false
		last = q[i]
	return d.rel >= last

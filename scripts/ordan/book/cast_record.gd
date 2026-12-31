extends Node
## One observer per real court. The executor reports actual contact or successful placement.
## Never infer a hit from the reticle, a preview, an effect at its travel limit or the last spell.
const Book = preload("res://scripts/ordan/book/grimoire.gd")
const Rival := preload("res://scripts/ordan/book/rival_ink.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const SURFACES := ["body", "ward", "stone", "wood", "wall", "rune", "ground", "weapon"]

signal entry(row: Dictionary)
signal resolved(data: Dictionary)

var pending := {}
var relay_only := false
var study: Rival


static func attach(c: Courtyard, casters: Array, relay := false) -> Node:
	var observer := new()
	observer.relay_only = relay
	observer.name = "CastRecord"
	c.add_child(observer)
	observer.study = Rival.attach(observer, c, relay)
	var spells := c.get_node("DuelSpells") as DuelSpells
	spells.released.connect(observer._start)
	spells.contacted.connect(observer._contact)
	for caster: Caster in casters:
		caster.refused.connect(observer._refused)
	return observer


func _refused(ev: CastEvent) -> void:
	if ev != null and ev.spec != null and not ev.has_meta("banned_school") and not _unwritten(ev.spec):
		_finish(ev, "")


func _start(ev: CastEvent, effects: Array) -> void:
	if study != null:
		study.release(ev, effects)
	# Unique pairs own their effects. An empty effects array is not a miss.
	if (ev.has_meta(&"field_cast") and not relay_only) or _unwritten(ev.spec):
		return
	var s := ev.spec
	if effects.is_empty() or s.backfire or s.quality in [RecognitionResult.Quality.CRUMBLE, RecognitionResult.Quality.BACKFIRE]:
		_finish(ev, "")
		return
	match s.form:
		"wall": _finish(ev, "wall")
		"rune": _finish(ev, "rune" if effects[0].has_meta("carved") else "")
		"raise": _finish(ev, "ground")
		"imbue": _finish(ev, "weapon")
		_:
			pending[ev] = effects
			for fx: SpellFx in effects:
				fx.physical_contact.connect(_from_effect.bind(ev), CONNECT_ONE_SHOT)


func _unwritten(s: SpellSpec) -> bool:
	return Friends.unwritten(get_parent().get_parent() as DuelMatch, s.subject, s.payload)


func _from_effect(surface: String, ev: CastEvent) -> void:
	_contact(ev, surface)


func _contact(ev: CastEvent, surface: String) -> void:
	if pending.has(ev) and surface in SURFACES:
		_finish(ev, surface)


func _physics_process(_dt: float) -> void:
	for ev: CastEvent in pending.keys():
		var flying := false
		for fx in pending[ev]:
			if is_instance_valid(fx) and not fx.done and not fx.is_queued_for_deletion():
				flying = true
				break
		if not flying:
			_finish(ev, "")


func _exit_tree() -> void:
	# A reset or a round change must never turn an unfinished flight into a discovery.
	for ev: CastEvent in pending.keys():
		_finish(ev, "", false)


func _finish(ev: CastEvent, surface: String, notify := true) -> void:
	pending.erase(ev)
	var s := ev.spec
	var data := {"slot": ev.slot, "subject": s.subject, "payload": s.payload, "form": s.form,
		"inverse": s.polarity != RecognitionResult.Polarity.NORMAL, "trace": Book.trace_of(ev.stroke),
		"mixed": s.quality == RecognitionResult.Quality.CLEAN and s.form in SpellPresenter.FORMS_FX,
		"outcome": "known" if surface != "" else "tried", "surface": surface}
	if ev.has_meta("shared_with"):
		# Credit both contributors without overwriting a real two-glyph
		# example in the book with only the second player's drawing.
		data.shared_with = ev.get_meta("shared_with")
		data.trace = PackedVector2Array()
	if relay_only:
		if notify:
			resolved.emit(data)
		return
	var row := _save(data, 0, ev.has_meta(&"field_cast"))
	if not notify or row.is_empty():
		return
	resolved.emit(data)
	if ev.slot == 0:
		entry.emit(row)


## Local Academy trials have their own executor. Do not label a trial
## hit as a duel-only combination reaction or send it over the network.
static func trial(ev: CastEvent, surface: String) -> Dictionary:
	var s := ev.spec
	if s.backfire or s.quality in [RecognitionResult.Quality.CRUMBLE, RecognitionResult.Quality.BACKFIRE]:
		surface = ""
	return _save({"slot":0,"subject":s.subject,"payload":s.payload,"form":s.form,
		"inverse":s.polarity!=RecognitionResult.Polarity.NORMAL,"trace":Book.trace_of(ev.stroke),
		"outcome":"known" if surface!="" else "tried","surface":surface,"mixed":false},0,ev.has_meta(&"field_cast"))


## A guest gets only the authority's result, never a nickname, file data or a client claim.
static func receive(data: Variant, local_slot := 1, players := 2) -> Dictionary:
	if players < 2 or players > 8 or not data is Dictionary or not data.get("slot") is int or data.slot < 0 or data.slot >= players:
		return {}
	if data.has("shared_with"):
		if players not in [4, 6] or not data.shared_with is int or data.shared_with == data.slot \
				or RoundRules.team_leader(data.slot, players) != RoundRules.team_leader(data.shared_with, players):
			return {}
	if not data.get("inverse") is bool or not data.get("trace") is PackedVector2Array or data.trace.size() > Book.MAX_TRACE:
		return {}
	for point: Vector2 in data.trace:
		if not point.is_finite() or point.x < 0.0 or point.x > 1.0 or point.y < 0.0 or point.y > 1.0:
			return {}
	for field in ["subject", "payload", "form", "outcome", "surface"]:
		if not data.get(field) is String:
			return {}
	var schools := VfxData.arr("vfx.bolt_schools")
	if data.get("subject") not in schools or (data.get("payload") != "" and data.get("payload") not in schools):
		return {}
	if not data.get("mixed", true) is bool:
		return {}
	if data.get("form") not in Tuning.arr("duel.forms") or data.get("outcome") not in ["tried", "known"]:
		return {}
	if data.get("surface") != "" and data.get("surface") not in SURFACES:
		return {}
	if (data.outcome == "known") != (data.surface != ""):
		return {}
	return _save(data, local_slot)


static func _save(data: Dictionary, local_slot: int, own_effect := false) -> Dictionary:
	var contributed: bool = data.slot == local_slot or data.get("shared_with", -1) == local_slot
	var attempt := {"subject": data.subject, "payload": data.payload, "form": data.form, "inverse": data.inverse,
		"trace": data.trace, "outcome": data.outcome if contributed else "seen", "surface": data.surface}
	if attempt.outcome == "known" and not own_effect:
		var profile: Dictionary = Tuning.value("combo.duel_profiles").get(data.subject + "+" + data.payload, {})
		if data.surface == "ward":
			attempt.effect = "Ward"
		elif not profile.is_empty() and data.get("mixed", true):
			attempt.effect = String(profile.id).capitalize()
		elif data.form in ["wall", "rune", "raise", "imbue"]:
			attempt.effect = {"wall": "Wall raised", "rune": "Rune carved", "raise": "Ground reshaped",
				"imbue": "Weapon imbued"}[data.form]
		elif data.payload != "":
			attempt.effect = String(Grammar.school(data.subject).get("damage", "")).capitalize()
	var row := Book.record(attempt)
	if not row.is_empty():
		row.outcome = attempt.outcome
		if attempt.outcome != "known":
			row.surface = ""
			row.effect = ""
	return row

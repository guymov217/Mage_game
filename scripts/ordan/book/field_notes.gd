extends Node
## A local player's unique pair can hit immediately, after launch, or
## on several later beats. Follow that cast until it ends. Other seats
## may have the same recipe active, even against the same creature.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Records := preload("res://scripts/ordan/book/cast_record.gd")

var drawing: CastEvent
var story := false
var counted := false
var observed := false


## Called only by UniquePairs.launch after its payment and echo checks.
static func watch(c: Node) -> void:
	var ev: CastEvent = c.ev
	if ev.stroke == null or ev.slot != 0 or ev.spec.payload == "" or ev.has_meta("shared_with") or ev.has_meta(&"field_cast"):
		return
	# The three special observations are optional additions to a learned page.
	# The story director already owns all other story hits and misses.
	var has_note := Book.FIELD_IDS.has(ev.spec.subject + "+" + ev.spec.payload)
	if not has_note and (c.duel == null or ev.spec.form not in Book.FIELD_FORMS):
		return
	var hand: CasterInput = c.court.caster
	if not is_instance_valid(hand) or not hand.human or hand.wizard != ev.caster or hand.wizard.f != c.source:
		return
	var m: DuelMatch = c.duel
	if m != null:
		if m.networked or m.opts.get("probe", false) or m.opts.get("dedicated", false) or m.opts.get("replica", false) \
				or m.opts.get("local_slot", 0) != 0 or m.inputs.is_empty() or m.inputs[0] != hand:
			return
	else:
		var d: CreatureDirector = c.home.room.d
		if not d.has_meta("course_step") or d.finished or d.wizard != ev.caster or d.projectiles.event_for(c.trial_id) != ev:
			return
	var keeper := new()
	keeper.drawing = ev
	keeper.story = m == null
	ev.set_meta(&"field_cast", true)
	c.add_child(keeper)
	if has_note:
		c.home.said.connect(keeper._outcome)
	else:
		c.body_affected.connect(keeper._affected)


## A local duel or School Lab can affect an opponent without cutting through
## the robe. The pair's push and visible response count even if a later
## damage tick never happens. Do not learn from a cue or a queued hit alone.
func _affected(target: Fighter) -> void:
	var c := get_parent()
	if counted or story or c == null or c.retired or c.ev != drawing or target == c.source:
		return
	if not is_instance_valid(target) or not c.home.can_hit(target):
		return
	_learn(c)


func _outcome(c: Node, event: String) -> void:
	if observed or c != get_parent() or c.retired or c.ev != drawing:
		return
	if event == "paid_off":
		# Story already resolves ordinary hits through the director.
		if not story and not counted and _struck(c, c.told[event]):
			_learn(c)
		return
	var id := ""
	match event:
		"charged_step":
			if _struck(c, c.told[event]):
				id = "pulse_step"
		"pinned":
			if c.told[event] is int and c.told[event] > 0:
				id = "icicle_pin"
		"drank":
			if c.told[event] is float and c.told[event] > 0.0:
				id = "leech_flow"
	if id.is_empty():
		return
	var s := drawing.spec
	if Book.FIELD_IDS.get(s.subject + "+" + s.payload) != id:
		return
	if not counted:
		_learn(c)
	if counted:
		observed = true
		Book.observe(s.subject, s.payload, s.form, id)


func _struck(c: Node, target: Variant) -> bool:
	return is_instance_valid(target) and target is Fighter and target != c.source and c.struck.has(target.get_instance_id())


func _learn(c: Node) -> void:
	if story:
		var d: CreatureDirector = c.home.room.d
		if not is_instance_valid(d) or d.finished or d.projectiles.event_for(c.trial_id) != drawing:
			return
		# The director alone settles a story attempt, including a lethal hit.
		counted = c.has_meta(&"field_landed")
		return
	counted = true
	var observer: Node = c.court.get_node_or_null("CastRecord")
	if observer != null and not observer.relay_only:
		observer._finish(drawing, "body")
	else:
		# An offline School Lab has no ordinary duel recorder.
		Records.trial(drawing, "body")


func _exit_tree() -> void:
	# A miss or interrupted flight. CreatureSpells settles its own trials.
	if not counted and not story:
		counted = true
		Records.trial(drawing, "")

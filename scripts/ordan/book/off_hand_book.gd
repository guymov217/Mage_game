extends Node
## The spellbook in a wizard's empty hand (docs/tech/spellbook.md). One on every duellist's body, in every kind of battle.
## The referee's half: whether it is open, and what shuts it. Open, the empty arm holds it up (mark, read by
## Wizard.drive_input) and there is no Ward: the Ward's button stows it in the same step, and lowering the Ward gives the
## same page back. A blow, a throw, a fall, a grip, ice, a lost hand or the end of the round shut it and the page is lost.
## The wand, its strokes and the aim never ask about it. What page he reads is his own screen's business (combat_glance.gd)
## and never leaves it: the others get one fact, open or not (DuelPose "book"), and see covers and scribbles.
## On a guest's machine the same node only draws: his own key shows at once, the host's word settles it (told).
const META := &"ord_book"
const Volume := preload("res://scripts/ordan/book/held_volume.gd")

signal opened
signal stowed_away               ## the Ward took the hand: the page waits
signal shut(why: String)         ## put away: "key" | "cast" | what struck it down. All but the first two lose the page

const KEPT := ["key", "cast", "round"]

var wizard: Wizard
var input: CasterInput
var replica := false             ## a guest's copy: no rules of its own
var open := false
var stowed := false              ## the Ward has the hand, the book comes back after it
var last := ""                   ## why it was shut last (tests)
var volume: Node3D               ## the book itself, built when it is first needed
var _asked_at := -1              ## (guest) when his key asked for what is shown, msec; < 0: the host has answered
var _again := false              ## (guest) and it was asked before the last answer had come: a word that agrees may still be an old one


static func attach(w: Wizard, ci: CasterInput, replica_ := false) -> Node:
	if not is_instance_valid(w) or w.f == null or not is_instance_valid(ci):
		return null
	var b := new()
	b.name = "OffHandBook"
	b.wizard = w
	b.input = ci
	b.replica = replica_
	ci.book_asked.connect(b._asked)
	ci.off_hand.connect(b._off_hand)
	if not replica_:
		w.f.hit_taken.connect(b._blow)
		if is_instance_valid(Knockback.current):
			Knockback.current.pushed.connect(b._pushed)
	w.add_child(b)
	b.set_physics_process(false)
	return b


static func of(w: Wizard) -> Node:
	return w.get_node_or_null(^"OffHandBook") if is_instance_valid(w) else null


static func is_open(w: Wizard) -> bool:
	var b := of(w)
	return b != null and b.open


## The hand that holds it: the one without the wand.
func side() -> String:
	return CastBody.other(wizard.wand_side())


## Why the book cannot be up now ("": it can).
func refusal() -> String:
	if not is_instance_valid(wizard) or not is_instance_valid(wizard.f) or not is_instance_valid(input):
		return "gone"
	var f := wizard.f
	if not f.alive:
		return "dead"
	# (Not f.thrown_t: only the old arena match counts that down.)
	if f.state != "stand" or (is_instance_valid(Knockback.current) and Knockback.current.flights.has(f.get_instance_id())):
		return "fell"
	var s := side()
	if not CastBody.hand_there(wizard, s) or (not replica and (f.arm_broken(s) or f.weapons.get(s) != null)):
		return "hand"
	if replica:
		return ""
	if wizard.hauled.has(s) or (Knockback.current != null and Knockback.current.gripped(f)):
		return "grip"
	if not RuneTrap.takes(f).is_empty():
		return "held"
	if not input.holds.is_empty() or not input.can_cast:
		return "round"
	return ""


## (Guest) what is shown from here on is his own doing, and the host has not heard of it yet.
func _mine() -> void:
	if replica:
		_again = _asked_at >= 0
		_asked_at = Time.get_ticks_msec()


func _asked(on: bool) -> void:
	_mine()
	if on:
		if not open and not input.guarding() and refusal() == "":
			_raise()
	elif open or stowed:
		put_away("key")


func _raise() -> void:
	open = true
	stowed = false
	wizard.f.set_meta(META, self)
	set_physics_process(not replica)
	_body().show_book()
	opened.emit()


func put_away(why: String) -> void:
	if not open and not stowed:
		return
	var was := open
	open = false
	stowed = false
	last = why
	_lower()
	if was:
		_body().put_away(why not in KEPT)
	shut.emit(why)


func _lower() -> void:
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(META):
		wizard.f.remove_meta(META)
	set_physics_process(false)


## The empty hand's button: the Ward needs the hand, now.
func _off_hand(down: bool) -> void:
	if down:
		if open:
			_mine()
			open = false
			stowed = true
			_lower()
			_body().vanish()
			stowed_away.emit()
	elif stowed:
		_mine()
		if refusal() == "":
			_raise()
		else:
			put_away(refusal())


func _blow(_f: Fighter, res: Dictionary) -> void:
	# His own leap or step down stings his shins and shuts nothing. One that throws him over does (refusal: "fell").
	if res.get("fall", false):
		return
	if float(res.get("dmg", 0.0)) > 0.0 or not (res.get("removed", []) as Array).is_empty():
		put_away("blow")


func _pushed(f: Fighter, _info: Dictionary) -> void:
	if is_instance_valid(wizard) and is_same(f, wizard.f):
		put_away("push")


## Only while it is open.
func _physics_process(_dt: float) -> void:
	var why := refusal()
	if why != "":
		put_away(why)


## (Guest) what the host says of this hand, every pose. His own key is believed until the answer can have come back.
func told(on: bool, struck := false) -> void:
	var fresh := _asked_at >= 0 and Time.get_ticks_msec() - _asked_at < 1000.0 * Tuning.f("book.confirm_s")
	if on == open:
		if not (fresh and _again):
			_asked_at = -1
		return
	if fresh:
		return
	_asked_at = -1
	if on:
		_raise()
	elif stowed:
		pass   # (the Ward has it, as he himself asked)
	else:
		put_away("blow" if struck or refusal() != "" else "key")


func _body() -> Node3D:
	if not is_instance_valid(volume):
		volume = Volume.new()
		wizard.get_parent().add_child(volume)
		volume.bind(wizard)
	return volume


## Where the arm is wanted while it holds the book, as Fighter's mark.
func mark() -> Dictionary:
	if not open:
		return {}
	var at: Dictionary = Tuning.value("book.arm_mark")
	return {"x": float(at.x) * (-1.0 if side() == "L" else 1.0), "y": float(at.y), "tuck": float(at.tuck)}


func _exit_tree() -> void:
	if is_instance_valid(volume) and not volume.is_queued_for_deletion():
		volume.queue_free()

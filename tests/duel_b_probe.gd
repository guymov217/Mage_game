extends Node3D
## Package B's check clip (main.gd --probe duel_b_probe; MOVIE=1 for --write-movie): the courtyard's first wizard, seen from
## in front and to the side, raises his Ward by the empty hand's button (CasterInput.press), takes two plain bolts on the
## pane (DuelWard.take through Knockback.ward_take, each with its bolt's push through HitQueue: half through the Ward), a
## great charged one breaks it (the hand recoils), he lowers it, dashes right and back (DuelDodge: 3 m each), and jumps.
## Not gameplay: a look at the pane's cracks and break, the recoil and the dash's motion. Prints LOG lines.

var court: Courtyard
var ci: CasterInput
var w: Wizard
var ward: DuelWard
var dodge: DuelDodge
var eye: Camera3D
var t := 0.0
var done := {}

const END_T := 7.5


func _ready() -> void:
	seed(11)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	court.play()
	ci = court.caster
	ci.frame_clock = true
	ci.capture_mouse = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	w = court.wizards[0]
	ward = DuelWard.attach(w, ci, court.casting.pool)
	dodge = DuelDodge.attach(w, ci)
	eye = Camera3D.new()
	eye.fov = 50.0
	add_child(eye)
	eye.current = true


func _empty() -> int:
	return 1 - ci.wand_hand()


func _bolt(J: float, school: String) -> void:
	var f := w.f
	var dir := -ward.facing()
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = f.torso.global_position - dir * 0.3
	court.hits.push(ev, f, f.torso)


func _at(name_: String, when: float) -> bool:
	if t >= when and not done.has(name_):
		done[name_] = true
		return true
	return false


func _physics_process(dt: float) -> void:
	t += dt
	if w == null or w.f == null or w.f.torso == null:
		return
	var tor := w.f.torso.global_position
	var fwd := ward.facing()
	var right := fwd.cross(Vector3.UP).normalized()
	var want := tor + fwd * 3.6 + right * 2.2 + Vector3.UP * 0.9
	eye.global_position = want if t < 0.1 else eye.global_position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
	eye.look_at(tor + Vector3.UP * 0.25)
	if _at("raise", 0.6):
		ci.press(_empty())
		print("LOG %.2f ward raised" % t)
	var pane := tor + fwd * Tuning.f("defense.ward_pane_front_m") + Vector3.UP * Tuning.f("defense.ward_pane_up_m")
	if _at("bolt1", 1.3):
		_bolt(31.0, "fire")
		print("LOG %.2f fire bolt on the pane: %.0f left" % [t, DuelWard.take(w.f, 32.0, pane + right * 0.15, "fire")])
	if _at("bolt2", 2.1):
		_bolt(31.0, "ice")
		print("LOG %.2f ice bolt on the pane: %.0f left" % [t, DuelWard.take(w.f, 32.0, pane - right * 0.2 + Vector3.UP * 0.1, "ice")])
	if _at("great", 2.9):
		_bolt(60.0, "earth")
		print("LOG %.2f great charged earth bolt: %.0f left (broken %s)" % [t, DuelWard.take(w.f, 100.0, pane, "earth"), not ward.up])
	if _at("lower", 3.9):
		ci.unpress(_empty())
	if _at("dash1", 4.2):
		ci.keys.d = true
	if _at("dash1go", 4.25):
		var p0 := tor
		ci.dodge()
		ci.keys.d = false
		print("LOG %.2f dash right from %s" % [t, p0])
	if _at("dash2", 5.3):
		ci.keys.a = true
	if _at("dash2go", 5.35):
		ci.dodge()
		ci.keys.a = false
		print("LOG %.2f dash left" % t)
	if _at("jump", 6.4):
		ci.jump()
		print("LOG %.2f jump" % t)
	if t >= END_T:
		print("LOG end: ward hp %.0f, charges %d, strikes %d, cues %s" % [ward.hp, dodge.charges, ward.strikes.size(), ward.cues.map(func(q): return q.cue)])
		get_tree().quit(0)

extends "res://scripts/creatures/puzzles/puzzle.gd"
## The missing hour. Kind: heard, seen and played back. Three bells ring four notes and the clock hand steps forward with each, then
## drops back. The same song from its end moves the hand the other way. Time on the pendulum does it in one stroke.
const BELLS := [Vector3(0.2, 1.95, -2.6), Vector3(0.2, 2.1, -1.15), Vector3(0.2, 2.2, 0.3)]
const PENDULUM := Vector3(0.2, 0.85, 2.6)
const CLOCK := Vector3(0.5, 2.75, 2.6)
const PITCH := [1.0, 1.25, 1.5]
const JADE := Color("2a817e")
const MINUTES := 0.62                 # how far the hand steps for a note, in radians
var played := 0                        # right notes of the reversed song
var wrong_t := -1e6
var rung_t: Array[float] = [-1e6, -1e6, -1e6]
var hand_at := 0.0
var _song_t := 0.0                     # when the present round of the song began
var _next := 0
var _quiet_until := -1e6
var _undo_t := -1e6                    # Time took hold of the pendulum
var _bodies: Array[Node3D] = []
var _bob: Node3D
var _hand: Node3D
var _glow: OmniLight3D


func _build() -> void:
	targets.assign(BELLS)
	targets.append(PENDULUM)
	targets.append(CLOCK)
	overview = Vector3(0.4, 1.75, 0)
	for i in 3:
		_area(i, BELLS[i], Vector3(0.9, 1.3, 1.1))
	_area(3, PENDULUM, Vector3(0.7, 1.0, 1.3))
	_area(4, CLOCK, Vector3(0.6, 1.6, 1.8))
	_song_t = d.clock + 1.0


func song() -> Array:
	return row("song")


## The bell that comes next when the song is played from its end.
func wanted() -> int:
	return int(song()[song().size() - 1 - played])


func clues() -> Array[String]:
	return [Loc.t("Watch the bells, and the hand that moves with them."), Loc.t("To undo a song, play it from its end.")]


func answer() -> Dictionary:
	if completed >= 0.0 or d.clock - _undo_t < 5.0:
		return {}
	return {"school": "earth", "form": "bolt", "at": BELLS[wanted()], "goal": Loc.t("Play the song backwards. Strike this bell next with an Earth Bolt.")}


func _toll(i: int) -> void:
	rung_t[i] = d.clock
	ring(BELLS[i], PITCH[i])


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	if slot == 3 and has(spec, ["time"]):
		_undo_t = d.clock           # the pendulum swings back through the song by itself
		_quiet_until = d.clock + 60.0
		played = 0
		progress()
	elif slot >= 3 or d.clock - _undo_t < 5.0:
		miss()
	elif not has(spec, BLOW + EDGE + PUSH + ["lightning", "animation"]):
		miss()                        # a flame or a shadow rings no bell: it only shivers
	else:
		_toll(slot)
		_quiet_until = d.clock + num("quiet_s")
		if slot == wanted():
			played += 1
			progress()
			if played >= song().size():
				finish()
		else:
			wrong_t = d.clock
			played = 1 if slot == int(song()[-1]) else 0
			miss()


func _step(dt: float) -> void:
	var n := song().size()
	if d.clock - _undo_t < 5.0:
		var i := floori((d.clock - _undo_t) / 0.5)
		if i > played and played < n:
			_toll(int(song()[n - 1 - played]))
			played += 1
			if played >= n:
				finish()
		return
	if d.clock < _quiet_until:
		_song_t = _quiet_until + 0.6
		_next = 0
	elif d.clock >= _song_t + num("note_s") * _next and _next < n:
		played = 0                    # the bells begin again, and so does the hand
		_toll(int(song()[_next]))
		_next += 1
	elif d.clock >= _song_t + num("loop_s"):
		_song_t = d.clock
		_next = 0
	var to := MINUTES * _next if d.clock >= _quiet_until and d.clock < _song_t + num("note_s") * n + 1.0 else -MINUTES * played
	hand_at = lerpf(hand_at, to, minf(1.0, dt * 9.0))


func _paint_room() -> void:
	var out := []
	for z: float in [-3.6, 1.2]:
		slab(out, Vector3(0.4, 1.6, z), Vector3(0.3, 3.2, 0.3), 0.15, Color("254561"), BRASS)
	slab(out, Vector3(0.4, 3.0, -1.2), Vector3(0.26, 0.26, 5.0), 0.13, Color("254561"), BRASS)
	stand(out, PENDULUM + X * 0.6, 0.75, 0.4, Color("254561"))
	# The clock beside them, one hand, and the gap where an hour is missing.
	slab(out, CLOCK + Vector3(0.35, -1.35, 0), Vector3(0.4, 2.0, 1.2), 0.16, Color("254561"), BRASS)
	disc(out, CLOCK + X * 0.1, 0.80, 0.14, Color("fff4db"), 0.15, X)
	rim(out, CLOCK, 0.92, 0.16, GOLD, 0.2, X)
	for i in 12:
		if i == 0:
			continue
		v(out, CLOCK + Vector3(-0.02, 0, 0) + Y.rotated(X, i * TAU / 12) * 0.68, 0.12, JADE, 0.2)
	part(out)
	for i in 3:
		var hang := pivot(Vector3(0.2, 2.95, BELLS[i].z))
		var bell := []
		var k := 1.25 - 0.25 * i       # the left bell is the largest, and the lowest
		line(bell, Vector3.ZERO, Y * (BELLS[i].y - 2.95 + 0.45 * k), 0.07, GOLD)
		for h in 9:
			var u := h / 8.0
			rim(bell, Y * (BELLS[i].y - 2.95 + (0.42 - 0.85 * u) * k), (0.14 + 0.16 * u + 0.16 * u * u * u) * k, 0.11 * k, GOLD if h in [0, 6, 8] else JADE.lightened(0.15 + 0.12 * i), 0.2)
		part(bell, Vector3.ZERO, hang)
		_bodies.append(hang)
	_bob = pivot(Vector3(PENDULUM.x, 1.75, PENDULUM.z))
	box(Y * -0.5, Vector3(0.06, 0.9, 0.06), GOLD, _bob)
	var disc_cells := []
	disc(disc_cells, Y * -0.92, 0.22, 0.10, Color("ffe386"), 0.35, X)
	rim(disc_cells, Y * -0.92, 0.30, 0.09, BRASS, 0.1, X)
	part(disc_cells, Vector3.ZERO, _bob)
	_hand = pivot(CLOCK + X * -0.12)
	box(Y * 0.30, Vector3(0.07, 0.66, 0.10), Color("871e42"), _hand, 0.25)
	box(Y * 0.66, Vector3(0.07, 0.16, 0.20), Color("871e42"), _hand, 0.25)
	_glow = lamp(CLOCK + X * -1.0, Color("ffe386"), 0.4, 4.0)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	for i in 3:
		var age := time - rung_t[i]
		var loud := exp(-1.6 * age) if age >= 0.0 else 0.0
		var shudder := 0.12 * sin(time * 38.0) * maxf(0.0, 1.0 - (time - wrong_t) / 0.8)
		_bodies[i].rotation.x = 0.42 * loud * sin(age * 9.0) + shudder + 0.05 * sin(time * 30.0) * maxf(0.0, 0.4 - since(i))
		if age < 1.3:       # seen as well as heard
			for r in 2:
				rim(out, BELLS[i] + X * -0.45, 0.35 + 0.9 * (age + 0.25 * r) / 1.3, 0.09 * (1.0 - age / 1.3) + 0.01, Color("ffe386"), 1.3, X)
			for k in 10:
				v(out, BELLS[i] + Vector3(-0.42 * cos(k * 0.7), -0.38, 0.42 * sin(k * 0.7)), 0.12 * loud + 0.002, Color("ffe386"), 1.3)
	var back := time - _undo_t < 5.0 or done
	_bob.rotation.x = 0.5 * sin(time * (6.5 if back else 2.1))
	if back:
		stream(out, PENDULUM + Vector3(-0.3, 0.0, 0.9), PENDULUM + Vector3(-0.3, 0.0, -0.9), 14, time * 0.9, 0.08, MINT, 1.1, 0.7)
	var angle := hand_at
	if done:
		angle = -MINUTES * song().size() - (time - completed) * 5.0
	elif time - _undo_t < 5.0:
		angle = -MINUTES * played
	_hand.rotation.x = angle if done or time - wrong_t > 0.6 else angle + 0.3 * sin(time * 30.0)
	_glow.light_energy = 0.4 + (1.8 * smoothstep(0.0, 1.0, time - completed) if done else 0.0)
	if not done:       # the hour that is not there: a dark notch, and one light for every note undone
		v(out, CLOCK + Vector3(-0.03, 0.68, 0), 0.17, DARK)
		for i in song().size():
			v(out, CLOCK + Vector3(0.0, -1.08, 0.27 * (i - 1.5)), 0.16, MINT if i < played else Color("3a4866"), 1.2 if i < played else 0.0)
	else:
		var u := smoothstep(1.0, 2.0, time - completed)
		v(out, CLOCK + Vector3(-0.06, 0.68, 0), 0.05 + 0.18 * u, MINT, 1.4)
		for i in 24:
			var a := i * TAU / 24 - time * 1.5
			v(out, CLOCK + Vector3(-0.15, cos(a) * (0.95 + 0.6 * u), sin(a) * (0.95 + 0.6 * u)), 0.08 * u + 0.002, MINT if i % 2 else Color("ffe386"), 1.2)

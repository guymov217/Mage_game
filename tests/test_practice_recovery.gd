extends Node
## Free spell practice shortens the wait on the floor, not the physical fall.
const Kit := preload("res://tests/duel_c_kit.gd")
var t


func _yard() -> Courtyard:
	var c := Courtyard.open(self, true, true)
	await Kit.steps(self, 60)
	return c


func _close(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""
	await Kit.steps(self, 4)


func test_only_practice_player_gets_back_up_early() -> void:
	var c := await _yard()
	var player: Fighter = c.wizards[0].f
	var target: Fighter = c.wizards[1].f
	for f: Fighter in [player, target]:
		f.fall(1.8, true)
	for i in 240:
		await Kit.steps(self, 1)
		if player.state == "stand":
			print("  practice fall to stand %.2f s" % [(i + 1) / 120.0])
			t.check(i + 1 <= 180, "an ordinary fall takes at most 1.5 s")
			break
	t.check(player.state == "stand" and target.state == "down", "only the practice student rises early")
	t.eq(target.help_t, 0.0, "the opponent gets no help")
	await _close(c)
	var ordinary := Courtyard.open(self, true)
	var wizard: Fighter = ordinary.wizards[0].f
	wizard.fall(1.8, true)
	await Kit.steps(self, 180)
	t.check(wizard.state == "down" and wizard.help_t == 0.0, "ordinary courtyard timing unchanged")
	await _close(ordinary)


func test_heavy_blow_lands_then_recovers_without_restarting() -> void:
	var c := await _yard()
	var f: Fighter = c.wizards[0].f
	Knockback.push_only(f, 138.0, Vector3.BACK, f.torso.global_position, "fire")
	t.check(f.state == "down", "a heavy blow starts the real fall")
	var assisted_at := -1
	var stood_at := -1
	var help := 0.0
	var highest := 0.0
	for i in 360:
		await Kit.steps(self, 1)
		highest = maxf(highest, f.torso.global_position.y)
		if f.help_t > help:
			t.eq(assisted_at, -1, "help is given once per landing")
			assisted_at = i
			t.check(f.torso.global_position.y < 0.7, "no help before landing")
		help = f.help_t
		if f.state == "stand":
			stood_at = i
			break
	print("  peak %.2f m, landed %.2f s, stood %.2f s" % [highest, assisted_at / 120.0, stood_at / 120.0])
	t.check(assisted_at > 0 and stood_at > assisted_at and stood_at - assisted_at < 180, "up within 1.5 s of landing")
	await _close(c)


func test_a_concussed_or_dead_wizard_cannot_be_helped_up() -> void:
	var c := await _yard()
	var f: Fighter = c.wizards[0].f
	f.concussion = 1.0
	f.fall(99.0, true)
	await Kit.steps(self, 90)
	t.check(not f.can_stand() and f.state == "down" and f.help_t == 0.0, "wait for the injury")
	f.die("wounds")
	await Kit.steps(self, 160)
	t.check(not f.alive and f.state == "dead" and f.help_t == 0.0, "a fatal injury still ends play")
	await _close(c)

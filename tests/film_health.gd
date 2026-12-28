extends Node
## -- --probe film_health, set HEALTH_OUT to an existing capture directory.
## Staged resource levels on the live practice and duel cameras.
const Kit := preload("res://tests/duel_c_kit.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not DirAccess.dir_exists_absolute(OS.get_environment("HEALTH_OUT")):
		get_tree().quit(2)
		return
	var m := Kit.start(self, {"headless": false, "probe": true, "round_s": 100, "final_test_at_s": 90})
	if not await Kit.fight(self, m):
		get_tree().quit(3)
		return
	await Kit.steps(self, 96)
	await _shot(m.court.hud, "duel_full")
	var f := m.wizard(0).f
	f.blood = 62.0
	m.casters[0].pool.mana = 48.0
	DuelWard.of(m.wizard(0)).hp = 46.0
	await Kit.steps(self, 24)
	await _shot(m.court.hud, "duel_injured")
	f.torso.hp = 18.0
	m.court.hud.set_motion_preference("reduced")
	await _shot(m.court.hud, "duel_critical")
	await Kit.close(self, m)
	var yard := Courtyard.open(self, false, true)
	await Kit.steps(self, 36)
	await _shot(yard.hud, "practice")
	yard.queue_free()
	await Kit.steps(self, 4)
	get_tree().quit(0)


func _shot(h: OrdanHud, id: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var file := OS.get_environment("HEALTH_OUT").path_join(id + ".png")
	var result := get_viewport().get_texture().get_image().save_png(file)
	print("HEART ", id, " ", h.health_fraction(), " ", h.visible_elements(), " ", result)

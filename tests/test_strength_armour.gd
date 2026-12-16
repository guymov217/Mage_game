extends Node
## Strength carries armour (the owner, #138: "make sure STRENGTH trained in the campaign lets the player move more easily with heavier armour"): the same armour weighs on a stronger man less,
## his pace, his breath and how low the weight bears him (Fighter.load_kg, Armory.felt_kg); what the smith's screens say of it is the same rule (Armory.burden with his strength).

var t

const HEAVY := ["goldLorica", "goldHelmet", "greaves", "manica"]

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func test_the_same_armour_weighs_less_on_a_stronger_man() -> void:
	var kg := 24.0
	var weak := Armory.burden(kg, 1.0)
	var strong := Armory.burden(kg, Training.max_mods().get("strength", 1.0))
	t.check(float(strong.pace) > float(weak.pace), "a strong man's pace in it is more (%.2f against %.2f)" % [float(strong.pace), float(weak.pace)])
	t.check(float(strong.breath) < float(weak.breath), "and it costs him less breath (%.2f against %.2f)" % [float(strong.breath), float(weak.breath)])
	t.check(is_equal_approx(Armory.felt_kg(kg, 1.0), kg), "untrained, it is its own weight")
	var trained := Training.mods_of({"vis": 30}).get("strength", 1.0)
	t.check(Armory.felt_kg(kg, trained) < kg * 0.75, "Vis at its limit takes a quarter off it at the least (%.1f kg of %.1f)" % [Armory.felt_kg(kg, trained), kg])

## The walk: two men in the same heavy armour, one as strong as the trainer makes a man, walk on for three seconds.
func _walk(strength: float) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 4})
	m.me.f.teleport(Vector3(30, 0, 30))
	var e = m.spawn_fighter({"kind": "bot", "name": "W", "loadout": {"main": "", "off": "", "armor": HEAVY}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "mods": {"strength": strength}})
	e.erase("bot")
	var f: Fighter = e.f
	e.drive = func(_e): return {}
	await _steps(90)
	var kg := f.carried_kg()
	var felt := f.load_kg()
	var at := f.torso.global_position
	var st0 := f.stamina
	e.drive = func(_e): return {"mz": 1.0, "sprint": true}
	await _steps(360)
	var walked := Vector2(f.torso.global_position.x - at.x, f.torso.global_position.z - at.z).length()
	var out := [kg, felt, walked, st0 - f.stamina]
	m.queue_free()
	await _steps(2)
	return out

func test_a_stronger_man_goes_faster_and_tires_less_in_heavy_armour() -> void:
	var weak: Array = await _walk(1.0)
	var strong: Array = await _walk(float(Training.mods_of({"vis": 30}).get("strength", 1.0)))
	t.check(float(weak[0]) > 15.0, "the armour is heavy (%.1f kg)" % float(weak[0]))
	t.check(float(strong[1]) < float(weak[1]) * 0.8, "it weighs on the strong man less (%.1f kg felt against %.1f)" % [float(strong[1]), float(weak[1])])
	t.check(float(strong[2]) > float(weak[2]) * 1.02, "he runs further in it in three seconds (%.2f m against %.2f m)" % [float(strong[2]), float(weak[2])])
	t.check(float(strong[3]) < float(weak[3]), "for less breath (%.1f against %.1f)" % [float(strong[3]), float(weak[3])])

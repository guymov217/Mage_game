extends Node
## Two real glyphs, one payment, a swept primary Bolt and one dry side discharge.
const Guide := preload("res://tests/test_school_picker.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
var t
var hops := []
var blows := []


func _open() -> CreatureDirector:
	hops.clear()
	blows.clear()
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.active[0].stagger = 30.0
	d.projectiles.chained.connect(func(id: int, a: Creature, b: Creature, pulse: HitEvent):
		hops.append({"id":id, "from":a, "to":b, "pulse":pulse}))
	Knockback.current.pushed.connect(func(a: Fighter, info: Dictionary):
		if a is Creature and info.school == "lightning":
			blows.append(info))
	await Kit.steps(self, 30)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _other(d: CreatureDirector, offset: float) -> Creature:
	var leech := d.spawn("mana_leech", d.active[0].pos() + Vector3.BACK * offset)
	leech.stagger = 30.0
	return leech


func _draw(d: CreatureDirector, symbols: Array, dots := 0) -> bool:
	var ci := d.yard.caster
	var pen := Guide.GuidePen.new(12)
	pen.direction = Guide.Picker.flick(symbols[-1])
	var st := pen.draw({"symbols":symbols, "ending":"bolt", "events":true, "dots":dots,
		"speed":1.2, "comma_s":0.55, "noise":0.0, "size":0.23, "hz":120,
		"screen":get_viewport().get_visible_rect().size})
	ci.press(ci.wand_hand())
	var cursor := 1
	while ci.drawing and ci.stroke_time() < st.released_at:
		await get_tree().physics_frame
		while ci.drawing and cursor < st.size() and ci.stroke_time() + 0.000001 >= st.times[cursor]:
			ci.look(st.points[cursor] - st.points[cursor-1])
			cursor += 1
	ci.unpress(ci.wand_hand())
	if not t.check(ci.charged(), "the guide's drawing charges a Bolt"):
		return false
	var event := d.caster.charge.ev
	t.check(event.spec.form == "bolt" and event.spec.subject == "lightning" and event.mana_after < event.mana_before,
		"ordinary cost and Lightning recognition")
	if symbols.size() == 2:
		t.check(event.spec.payload == "lightning" and event.result.glyphs.size() == 2, "the payload was drawn")
	return true


func _fire(d: CreatureDirector) -> bool:
	await Kit.steps(self, 6)
	var cam := d.yard.magister
	for i in 6:
		var v := d.active[0].pos() - cam.global_position
		cam.yaw = atan2(v.x, v.z)
		cam.pitch = atan2(v.y, Vector2(v.x,v.z).length())
		cam.place(0.0)
	var ci := d.yard.caster
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2)
	t.eq(hops.size(), 0, "no jump before the real projectile arrives")
	return t.check(not d.projectiles._shots.is_empty(), "a paid Bolt is in flight")


func test_visible_dry_hop_has_one_budget_and_cannot_pop_a_leech() -> void:
	var d := await _open()
	if await _draw(d, ["Z","Z"]):
		var first := d.active[0]
		var second := _other(d, 1.4)
		var third := _other(d, -2.35)
		var intact: int = second.visual.cell_count()
		if await _fire(d):
			var s: Dictionary = d.projectiles._shots.front()
			var spec: SpellSpec = s.spec
			var original := spec.to_dict()
			await Kit.steps(self, 96)
			if t.eq(hops.size(), 1, "one real hop even when dry"):
				var pulse: HitEvent = hops[0].pulse
				t.check(hops[0].from == first and hops[0].to == second and hops[0].id == s.id,
					"the nearest live body owns the hop")
				t.check(second.alive and second.memory.get("died", "") != "lightning",
					"a discharge cannot count as a killing Lightning answer")
				t.check(second.visual.cell_count() >= intact - 1 and third.last_knock.is_empty(), "bounded chip, no recursion")
				var incoming := spec.mass_kg * Vector3(s.v).length()
				t.check(pulse.momentum() > 0.0 and pulse.momentum() <= minf(5.0, incoming * 0.25) + 0.001,
					"the spinoff draws at most a quarter, capped at 5 N s")
				t.check(pulse.charge_e > 0.0 and pulse.charge_e <= spec.charge_e * 0.25 + 0.001,
					"the same share carries the charge")
				if t.eq(blows.size(), 2, "one push on each body"):
					var main_push := Knockback.hit_P(incoming - pulse.momentum(), KnockbackModel.school_k("lightning"))
					t.check(absf(main_push * float(blows[0].take) - float(blows[0].P)) < 0.05, "real split at contact")
					t.check(blows[1].f == second and blows[1].P > 0.0, "a physical side nudge")
			t.eq(spec.to_dict(), original, "no mutation of the paid cast")
			t.eq(d.caster.events.size(), 1, "the branch is not another cast")
	await _close(d)


func test_cover_and_range_keep_the_whole_primary() -> void:
	var d := await _open()
	if await _draw(d, ["Z","Z"]):
		_other(d, 2.0)
		_other(d, -4.5)
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(3, 3, 0.2)
		wall.add_child(shape)
		d.yard.add_child(wall)
		wall.global_position = d.active[0].pos() + Vector3.BACK
		if await _fire(d):
			var s: Dictionary = d.projectiles._shots.front()
			await Kit.steps(self, 96)
			t.eq(hops.size(), 0, "no jump through masonry or beyond 3 m")
			if t.eq(blows.size(), 1, "one primary hit"):
				var j := float(s.spec.mass_kg) * Vector3(s.v).length()
				var full := Knockback.hit_P(j, KnockbackModel.school_k("lightning"))
				t.check(absf(full * float(blows[0].take) - float(blows[0].P)) < 0.05, "full impulse retained")
			t.check(s.has("hop") and s.hop.is_empty(), "contact consumes the opportunity even behind cover")
	await _close(d)


func test_single_and_hostile_replay_never_chain() -> void:
	for symbols: Array in [["Z"], ["Z", "Z"]]:
		var d := await _open()
		if await _draw(d, symbols):
			_other(d, 1.75)
			if await _fire(d):
				var player: Dictionary = d.projectiles._shots.front()
				t.eq(player.has("hop"), symbols.size() == 2, "double only")
				d.projectiles.replay(d.active[0], d.last_cast, d.player())
				var copy: Dictionary = d.projectiles._shots.back()
				t.check(copy.enemy and not copy.has("hop"), "an enemy repeating the player's cast has no hop")
		await _close(d)


func test_dots_share_first_contact() -> void:
	var d := await _open()
	if await _draw(d, ["Z","Z"], 1):
		_other(d, 1.65)
		if await _fire(d) and t.eq(d.projectiles._shots.size(), 2, "a real dot creates two Bolts"):
			var first: Dictionary = d.projectiles._shots[0]
			var second: Dictionary = d.projectiles._shots[1]
			t.check(first.has("hop") and second.has("hop") and is_same(first.hop, second.hop),
				"one shared opportunity")
			await Kit.steps(self, 96)
			t.check(hops.size() <= 1 and first.hop.is_empty() and second.hop.is_empty(), "cannot chain per copy")
	await _close(d)

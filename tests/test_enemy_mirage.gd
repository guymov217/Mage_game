extends Node
## Production courtyard, real second-seat DuelBot, no target injection.
## Only the human seat has a scripted hand. Its pen, click and charges
## are identical to the earlier controlled match in test_mirage_choice.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pen := preload("res://tests/test_mirage_choice.gd")
const Tutor := preload("res://scripts/duel/enemy_mirage.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const LAB := {"mode":"bot","foe":"bot","bot_tier":2,"arena":"courtyard","party":true,
	"school_lab":true,"seed":7,"headless":true,"probe":true,"round_s":120.0,"final_test_at_s":110.0}
var t


func test_readable_lesson_result_yields_to_normal_captions_and_priority_alerts() -> void:
	var m := Kit.start(self, {"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true})
	if not t.check(await Kit.fight(self,m), "local lab open"):
		await Kit.close(self,m)
		return
	var hud := m.court.hud
	hud.set_process(false)
	var before := hud.caption.get_theme_font_size("font_size")
	hud._pending_caption = {"text":"Light","at":hud.t+0.3}
	hud.lesson_notice("Lesson complete",1.8,true)
	hud.tick(0.4)
	t.eq(hud.caption_text(), "Lesson complete", "a delayed name cannot hide success")
	t.check(hud.caption.get_theme_font_size("font_size")>before, "exercise uses the large central caption")
	hud._show_caption("Countdown","final_test",2.0)
	hud.lesson_notice("Try again",1.8,false)
	t.eq(hud.caption_text(),"Countdown","final test keeps priority")
	t.eq(hud.caption.get_theme_font_size("font_size"),before,"normal font restored")
	await Kit.close(self,m)


func test_f2_offer_is_voluntary_and_only_in_a_fresh_local_bot_lab() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.wait_phase(self,m,"bow",240),"fresh bow")
	var desk := m.court.get_node("SchoolPicker") as Picker
	var magic := m.court.get_node("PartyMagic")
	var before := m.bot.brain
	var here := m.wizard(0).f.torso.global_position
	var there := m.wizard(1).f.torso.global_position
	for key in ["ranked","cup","replica","training","dedicated","coop","ghost","playback","scroll_trial"]:
		var previous: Variant = m.opts.get(key)
		m.opts[key] = true
		t.check(not Tutor.offered(m) and not Tutor.begin(m), "excluded " + key)
		if previous == null:
			m.opts.erase(key)
		else:
			m.opts[key] = previous
	m.networked = true
	t.check(not Tutor.offered(m), "offline only")
	m.networked = false
	desk.open()
	if t.check(desk._offer!=null and desk._offer.visible, "lesson in F2"):
		desk._offer.pressed.emit()
		t.check(desk._lesson and desk._choices==["plus","M"] and magic.lab.mirage_lesson==null \
				and m.bot.brain==before and m.casters[0].symbols==["wave"], "preview touches neither seat")
		t.check(desk._single.disabled and desk._swap.disabled and desk._tiles["plus"].disabled, "use Free practice to leave the lesson")
		desk._tiles["plus"].pressed.emit()
		desk._single.pressed.emit()
		desk._swap.pressed.emit()
		desk._tiles["square"].pressed.emit()
		t.check(desk._lesson and desk._choices==["plus","M"], "changing combination controls does not cancel the lesson")
		desk._offer.pressed.emit()
		t.check(not desk._lesson and desk._choices==["wave"] and not desk._tiles["square"].disabled, "return to free practice")
	desk.close()
	t.check(magic.lab.mirage_lesson==null and m.bot.brain==before and m.casters[0].symbols==["wave"] \
			and m.wizard(0).f.torso.global_position==here and m.wizard(1).f.torso.global_position==there,
			"free practice keeps the original room, brain and vocabulary")
	await Kit.close(self,m)
	var opts := LAB.duplicate()
	opts.foe = "dummy"
	m = Kit.start(self,opts)
	t.check(not Tutor.offered(m) and not Tutor.begin(m), "never give a scripted dummy an experimental cast")
	await Kit.close(self,m)


func test_reopening_f2_keeps_the_original_pair_until_an_explicit_edit() -> void:
	var opts := LAB.duplicate()
	opts.school_symbols = ["triangle","wave"]
	var m := Kit.start(self,opts)
	for n in 2:
		if not t.check(await Kit.wait_phase(self,m,"bow",240),"next fresh bow"):
			break
		var desk := m.court.get_node("SchoolPicker") as Picker
		desk.open()
		t.eq(desk._choices,["triangle","wave"],"original order, not the temporary pair")
		if not t.check(desk._offer!=null and desk._offer.visible,"offer returns at the new bow"):
			desk.close()
			break
		desk._offer.pressed.emit()
		desk.close()
		desk.open()
		t.check(not desk._offer.visible and desk._choices==["plus","M"],"same live pair, no second enrollment")
		desk.close()
		t.eq(m.opts.school_symbols,["triangle","wave"],"closing again does not persist the tutor pair")
		if n==0:
			await m._next_round()
		else:
			desk.open()
			desk._tiles["square"].pressed.emit()
			desk.close()
			t.eq(m.opts.school_symbols,["square","M"],"an intentional edit does persist")
	await Kit.close(self,m)


func _screen(m: DuelMatch) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.15,3.8,5.8)
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = Vector3(2.09,1.35,-5.0)


func _play(m: DuelMatch, pen: Pen, row: Dictionary) -> void:
	if not t.check(await Kit.wait_phase(self,m,"bow",240), "laboratory entered"):
		return
	var ci := m.court.caster
	ci.human = false
	ci.frame_clock = true
	ci.cam.frame_clock = true
	var desk := m.court.get_node("SchoolPicker") as Picker
	var old := m.bot.brain
	var symbols := m.bot.caster.symbols.duplicate()
	var synth := m.bot.hand.synth
	var bot_ink := []
	var charged := []
	var casts := []
	m.bot.input.stroke_released.connect(func(st: Stroke, _p: Vector3): bot_ink.append(st))
	m.bot.caster.charged.connect(func(ev: CastEvent): charged.append(ev))
	(m.court.get_node("DuelSpells") as DuelSpells).released.connect(func(ev: CastEvent, _fx: Array): casts.append(ev))
	desk.open()
	if not t.check(desk._offer!=null and desk._offer.visible,"opt in before either bow"):
		desk.close()
		return
	desk._offer.pressed.emit()
	desk.close()
	var lab = m.court.get_node("PartyMagic").lab
	var lesson := lab.mirage_lesson as Tutor
	if not t.check(is_instance_valid(lesson) and not Tutor.offered(m) and not Tutor.begin(m) \
			and ci.caster.symbols==["plus","M"] and m.opts.school_symbols==["wave"] \
			and bot_ink.is_empty() and casts.is_empty(),"one round, no free stroke or permanent choice"):
		return
	var before: int = lab.serial
	pen._tap(ci) # the opponent must bow using its own controller
	if not t.check(await Kit.wait_phase(self,m,"fight",250),"both wizards bowed"):
		return
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	var arrivals := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if hit.first and p.school=="illusion" and p.caster==b:
			var at: Vector3 = hit.at + hit.normal*0.06
			arrivals.append(p)
			row.floor = not hit.body and hit.normal.y>0.9 and absf(hit.at.y)<0.05 and not p.ward_hit
			row.at = str(at)
			row.clear = lab._clear(at,a.torso.global_position)
			row.margin_m = snappedf(float(lab.cfg.radius_m)-at.distance_to(a.torso.global_position),0.001))
	row.range_m = snappedf(a.torso.global_position.distance_to(b.torso.global_position),0.001)
	t.check(absf(row.range_m-6.0)<0.12 and not Tutor.offered(m), "six metres and no mid-fight enrollment")
	for i in 6*120:
		if lesson.state not in ["waiting","flight"]:
			break
		await get_tree().physics_frame
	row.state = lesson.state
	row.ink = bot_ink.size()
	row.charges = charged.size()
	row.releases = casts.size()
	if not casts.is_empty():
		row.first = casts[0].spec.subject
		row.auto = casts[0].auto_fired
		row.tip = str(casts[0].tip)
		row.target = str(casts[0].lock_point)
	if not t.check(lesson.state=="visible" and lesson.attack!=null and bot_ink.size()==1 \
			and charged.size()==1 and casts.size()==1,"bot drew and placed the active decoy"):
		return
	var trick := casts[0] as CastEvent
	row.bot_mana = snappedf(trick.mana_before-trick.mana_after,0.0001)
	row.copy_s = snappedf(lesson.deadline-lesson.born,0.001)
	row.copy = str(lesson.anchor)
	t.check(trick==charged[0] and trick.stroke==bot_ink[0] and trick.slot==1 and trick.caster==m.wizard(1) \
			and trick.result.glyphs[0].symbol=="question" and trick.spec.subject=="illusion" and not trick.auto_fired \
			and row.bot_mana>0.0 and absf(row.bot_mana-trick.spec.mana_cost)<0.001, "paid question mark by the real opponent")
	t.check(lesson.attack.school=="illusion" and lesson.attack.caster==b and lesson.attack.cast==before+1 \
			and lesson.attack.has_meta(&"school_trial"), "one identified enemy school sweep")
	t.check(arrivals==[lesson.attack] and row.floor and row.clear and row.margin_m>=0.20 \
			and is_equal_approx(float(lab.cfg.radius_m),3.0), "physical floor arrival with a clear margin in the unchanged radius")
	t.check(lab.mirrors.is_empty() and lab.trick_after<0.0, "player still owns their independent trick")
	# The display decimal 1.4 snapped to 0.001 can be 1.4000000000000001.
	# Compare the actual expiry to the exact allowed lab deadline.
	t.check(lesson.deadline>lesson.born and lesson.deadline<=lesson.born+float(lab.cfg.max_s) \
			and is_equal_approx(float(lab.cfg.max_s),1.4), "bounded school duration")
	t.check(m.bot.brain==old and m.bot.hand.synth==synth and m.bot.caster.symbols==symbols,
		"ordinary bot restored after its one opening")
	t.check(lab.launch(trick) and lab.serial==before+1, "replaying the bot event cannot spawn another piece")
	if row.mode=="wall":
		_screen(m)
	if row.mode=="late":
		await Kit.steps(self,ceili((lesson.deadline-m.clock)*120)+2)
		t.eq(lesson.state,"expired","natural expiry before drawing")
	var light: bool = row.mode!="fire"
	var aim := lesson.anchor + Vector3.LEFT * 0.8
	if row.mode=="wall":
		aim = Vector3(1.3,0.0,-5.0)
	aim.y = 0.0
	# A mouse release and another press can arrive in the same input
	# batch. Pre-aim to exercise that legal case with no intervening tick.
	if row.mode=="quick":
		pen._aim(ci.cam,aim)
	var ev := await pen._charge(ci, ["plus"] if light else ["M"], "light" if light else "fire")
	if ev==null:
		return
	if row.mode!="quick":
		await Kit.steps(self,3)
		pen._aim(ci.cam,aim)
	pen._tap(ci)
	if row.mode=="quick":
		t.check(ev.charged_at>=0.0 and ev.fired_at==ev.charged_at,"same tick for the paid release and manual click")
	row.player_mana = snappedf(ev.mana_before-ev.mana_after,0.0001)
	t.check(casts.has(ev) and ev.slot==0 and not ev.auto_fired and row.player_mana>0.0 \
			and ev.lock_point.distance_to(aim)<0.15,"player drew, paid, aimed and clicked")
	if light:
		var piece: SolidPieces.Piece = lab.last_body
		if not t.check(piece.caster==a and piece.school=="light" and piece.cast==before+2, "real Light shot"):
			return
		var land := []
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
			if piece==p and hit.first:
				land.append(hit))
		for i in 90:
			if not land.is_empty():
				break
			await get_tree().physics_frame
		if not t.check(land.size()==1 and not land[0].body and not piece.ward_hit, "Light actually arrived"):
			return
		var at: Vector3 = land[0].at + land[0].normal * 0.06
		row.light_m = snappedf(at.distance_to(lesson.anchor),0.001)
		row.window_s = snappedf(lesson.deadline-m.clock,0.001)
		t.check(row.light_m<float(lab.cfg.radius_m),"inside the measured reveal radius")
		if row.mode=="wall":
			t.check(not lab._clear(at,lesson.anchor) and not lab._clear(at,b.torso.global_position) \
					and row.window_s>0.0,"both lines blocked despite reaching the radius in time")
	for i in 190:
		if lesson.state!="visible":
			break
		await get_tree().physics_frame
	row.result = lesson.state
	var success: bool = row.mode in ["light","quick"]
	t.eq(lesson.state, "revealed" if success else "expired", "only timely unobstructed Light succeeds")
	t.check((lesson.resolved<lesson.deadline)==success and not lesson.is_physics_processing() \
			and lab.mirrors.is_empty() and lab.trick_after<0.0,"ended without modifying the player's trick cooldown")


func _case(mode: String, seed_value := 7) -> void:
	var opts := LAB.duplicate()
	opts.seed = seed_value
	var m := Kit.start(self,opts)
	var pen := Pen.new()
	pen.t = t
	add_child(pen)
	var row := {"mode":mode,"seed":seed_value}
	await _play(m,pen,row)
	print("ORDAN_ENEMY_MIRAGE ",JSON.stringify(row))
	pen.free()
	await Kit.close(self,m)


func test_bot_draws_one_real_illusion_and_the_player_dispels_it_with_paid_light() -> void:
	await _case("light")


func test_paid_light_can_be_released_and_clicked_on_the_same_tick() -> void:
	await _case("quick")


func test_fire_and_late_light_do_not_win_the_lesson() -> void:
	await _case("fire")
	await _case("late")


func test_a_real_wall_denies_light_inside_the_radius() -> void:
	await _case("wall")


func test_downward_scatter_still_lands_near_a_stationary_pupil() -> void:
	# The steepest sampled opening used to fall just outside the 3 m
	# radius. The reply still needs a paid shot with a clear path.
	await _case("light",189)
	await _case("wall",189)

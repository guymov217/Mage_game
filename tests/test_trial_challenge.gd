extends Node
## Headless challenge checks use the real courtyard and ward. The probe
## below moves only the sample point to test each escape path independently
## from player acceleration, monster steering and physics interpolation.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Challenge := preload("res://scripts/creatures/trial_challenge.gd")
const Coach := preload("res://scripts/creatures/trial_view.gd")
const DT := 1.0 / 120.0
var t


class Probe:
	var wizard: Wizard
	var active: Array[Creature]
	var finished := false
	var pen := false
	var rooted := false
	var sample: Vector3
	var contacts := 0

	func _init(d: CreatureDirector) -> void:
		wizard = d.wizard
		active = d.active
		sample = d.player()

	func player() -> Vector3:
		return sample

	func aim() -> Vector3:
		return Vector3.RIGHT

	func has_effect(key: String) -> bool:
		return key == "root" and rooted

	func drawing() -> bool:
		return pen

	func strike_at(_p: Vector3, _school: String, _power: float) -> void:
		contacts += 1

	func flash(_at: Vector3, _color: Color, _size: float) -> void:
		pass


func _steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _room(kind := "expert") -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true, false, {}, kind)
	for a in d.active:
		a.stagger = 60.0
	return d


## One large M with the coach's clockwise ring, no aim or movement.
## Release about 1.25 seconds into the actual library encounter.
func _early_nova(step: int) -> CreatureDirector:
	var room := CreatureDirector.index_of("ink_drops" if step == 0 else "foldling_crane")
	var d := CreatureDirector.open(self,room,true,step == 2,LookData.default_look(),"expert")
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	await _steps(50)
	var line := GlyphShapes.build(d.glyph("fire"))
	var box := Rect2(line[0],Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	for i in line.size():
		line[i] = (line[i]-box.get_center())*42.0/maxf(box.size.x,box.size.y)
	var ring := Coach.nova_ring(line[-1])
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var unit := get_viewport().get_visible_rect().size.y*0.38/42.0
	for i in range(1,101):
		await _steps(1)
		if not pen.drawing:
			break
		var at := 1.4*minf(1.0,i/36.0)
		if i > 48:
			at = lerpf(Coach.NOVA_TURN,Coach.NOVA_RELEASE,(i-48)/52.0)
		pen.pen_to(start+(Coach.nova_nib(line,ring,at)-line[0])*unit)
	pen.release()
	await _steps(3)
	t.check(d.last_cast != null and d.last_cast.spec.subject == "fire" and d.last_cast.spec.form == "nova" \
			and d.last_cast.spec.size_class == RecognitionResult.Size.LARGE and not pen.charged(),"real Great Fire Nova in opener %d"%step)
	return d


func test_master_rear_rank_banks_then_rejoins_after_a_stationary_nova() -> void:
	for step in 3:
		var d := await _early_nova(step)
		await _steps(150)
		var wings := 0
		for a: Creature in d.active:
			if not a.memory.has("master_post"):
				continue
			wings += 1
			t.check(absf(a.pos().z-a.home.z)>0.5 and d.Chapter.banking(a),"visible lateral movement during the Nova")
		t.eq(wings,2 if step == 0 else 1,"two split drops, one banking crane or one mixed rear crane")
		await _steps(ceili(Tuning.f("spell.duration_s.nova")/DT)-140)
		var survivors := 0
		for a: Creature in d.active:
			if a.memory.has("master_post") and a.memory.state != "dried":
				survivors += 1
				t.check(not d.Chapter.banking(a),"normal pursuit resumes after the field expires")
		t.check(not d.finished and survivors > 0,"the same stationary opening cannot clear Master room %d"%step)
		d.yard.queue_free()
		await _steps(2)
	Physique.forced = ""


func test_a_moving_nova_reaches_the_split_drops() -> void:
	var d := await _early_nova(0)
	var start := d.player()
	d.yard.caster.keys.w = true
	for i in 270:
		await _steps(1)
		if d.player().x-start.x >= 5.0:
			break
	d.yard.caster.keys.w = false
	await _steps(88)
	t.check(d.player().x-start.x>4.0,"walk the active wave forward")
	var missed := 0
	for a: Creature in d.active:
		if a.memory.has("master_post") and a.memory.state != "dried":
			missed += 1
	t.eq(missed,0,"the same spell can dry both reserves when it reaches them")
	d.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func _rematch(id: String, activity := "expert") -> CreatureDirector:
	return CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,LookData.default_look(),activity)


func test_master_root_miss_exposes_one_real_cut_without_burning() -> void:
	var d := _rematch("root_lurker")
	var a := d.active[0]
	var stalk := a.brain as RootLurkerBrain
	var h := stalk.lesson
	t.check(h != null and h.moving and h.focus().is_finite(),"Master opens with a real moving neck")
	for i in 700:
		if a.moves.cur.get("id","") == "ankle_snare" and a.telegraph > 0.0:
			break
		await _steps(1)
	if t.check(a.telegraph>0.0 and a.moves.cur.get("id","")=="ankle_snare","the root signals its target"):
		var spot := stalk.snare_at
		var wear := a.lost_fraction()
		var frames := ceili(a.telegraph/DT)
		d.wizard.f.teleport(d.player()+Vector3.BACK*1.65)
		d.challenge.left = 0.0
		await _steps(frames+6)
		t.check(stalk.snare_at==spot and not d.has_effect("root"),"the green ridge misses a sidestep")
		t.check(h.glowing() and is_equal_approx(wear,a.lost_fraction()),"no burn required to open the cut")
		t.eq(d.challenge.phase,"rest","the thorn lane waits for the cut")
		d.impact(a,"earth","bolt",0.55,h.focus(),Vector3.RIGHT,"","snare",735)
		await _steps(3)
		t.check(d.finished and d.victory,"a precise shot can finish without a Fire tax")
	d.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_master_root_burn_leaves_a_follow_up() -> void:
	var d := _rematch("root_lurker")
	await _steps(10)
	var a := d.active[0]
	var h := (a.brain as RootLurkerBrain).lesson
	d.impact(a,"fire","nova",0.36,h.focus(),Vector3.RIGHT,"","snare",740)
	await _steps(68)
	t.check(a.alive and h.glowing() and a.lost_fraction()>0.0,"one fire contact ignites the stalk with real wear")
	d.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_master_pot_reserves_the_jar_and_then_takes_turns_with_thorns() -> void:
	var d := _rematch("pot_heart")
	await _steps(8)
	var a := d.active[0]
	var challenge: Challenge = d.challenge
	CreatureDirector.Boss.Green._lift(a,0)
	challenge.left = 0.0
	await _steps(12)
	t.check(a.memory.lifted==0 and challenge.phase=="rest","no fresh trap over the raised root")
	a.memory.thirst_until = a.age
	await _steps(8)
	t.check(challenge.phase=="tell" and challenge.pattern=="thorns","the waiting lane starts once the jar closes")
	a.next_attack = a.age
	await _steps(12)
	t.eq(a.telegraph,0.0,"the pot waits instead of stacking a new windup")
	challenge._fade()
	await _steps(5)
	t.check(a.telegraph>0.0,"the same attack can then start")
	d.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_master_glint_has_a_direction_cover_and_one_victim_clock() -> void:
	var d := _rematch("mirror_shard")
	await _steps(5)
	var a := d.active[0]
	var shard := a.brain as MirrorShardBrain
	var other := d.active[1].brain as MirrorShardBrain
	var lamp := OmniLight3D.new()
	d.add_child(lamp)
	lamp.add_to_group("lights")
	lamp.global_position = a.pos()+Vector3.UP
	shard.target = d.wizard.f
	if t.check(shard.paired and other.paired and shard.start("glint_flash"),"paired flash winds up"):
		var at := shard.mark
		t.check(d.challenge._facet_lines().size()==24 and shard._can_flash(at),"one gold path and an open sight line")
		t.check(not shard._can_flash(at+Vector3.BACK*1.5),"sidestepping clears the narrow flash cone")
		d.guard_button = MOUSE_BUTTON_RIGHT
		t.check(not shard._can_flash(at),"Ward blocks a direct flash")
		d.guard_button = 0
		d.yard.magister.yaw += PI
		t.check(not shard._can_flash(at),"looking away works")
		d.yard.magister.yaw -= PI
		t.eq(a.moves.volume_of("glint_flash")[1],0.0,"no melee contact hidden in the glint")
		var wall := StaticBody3D.new()
		var block := CollisionShape3D.new()
		block.shape = BoxShape3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		wall.add_child(block)
		d.add_child(wall)
		wall.global_position = a.part_target("blue").lerp(at,0.5)
		await _steps(3)
		t.check(not shard._can_flash(at),"a solid wall cuts the flash")
		wall.queue_free()
		await _steps(ceili(a.telegraph/DT)+4)
		t.check(d.has_effect("dazzle") and not other._glint_ready(),"the second shard respects the same dazzle")
		t.check(d.challenge.glint_after-d.clock>3.8,"the victim gets immunity after the dazzle")
	d.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_master_shard_locks_the_fan_and_ice_cancels_before_release() -> void:
	for cold: bool in [false,true]:
		var d := _rematch("mirror_shard")
		await _steps(5)
		var a := d.active[0]
		var shard := a.brain as MirrorShardBrain
		shard.target = d.wizard.f
		if t.check(shard.start("splinter_spray"),"fan winds up"):
			var lock := shard.mark
			var frames := ceili(a.telegraph/DT)
			t.eq(d.challenge._facet_lines().size(),36,"three visible paths")
			d.challenge.left = 0.0
			d.wizard.f.teleport(d.player()+Vector3.BACK*1.6)
			await _steps(6)
			t.check(shard.mark==lock and lock.distance_to(d.player())>1.1,"fan stays on the old position")
			t.eq(d.challenge.phase,"rest","the arena waits for the fan")
			if cold:
				d.impact(a,"ice","bolt",0.25,a.part_target("blue"),Vector3.RIGHT,"","blue",749)
			await _steps(frames+5)
			t.eq(shard.ammo,6 if cold else 3,"ice saves the splinters, a normal release spends three")
			t.check(d.challenge._facet_lines().is_empty(),"the preview clears with the windup")
		d.yard.queue_free()
		await _steps(2)
	var ordinary := _rematch("mirror_shard","")
	t.check(not (ordinary.active[0].brain as MirrorShardBrain).paired,"the ordinary Observatory keeps its original moves")
	ordinary.yard.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_every_encounter_has_a_rotation_and_defaults_stay_off() -> void:
	for row in CreatureDirector.encounters():
		var moves: Array = Challenge.SCORE.get(row.id, [])
		t.check(moves.size() >= (3 if row.boss else 2), "%s has a signature and follow-up" % row.id)
		for kind in moves:
			t.check(Challenge.WARN.has(kind) and Challenge.TELL[kind] >= 1.5, "every trap has a readable warning")
	var d := _room("")
	t.check(d.challenge == null and d.difficulty == "trials", "ordinary trials have no challenge hazard")
	for a: Creature in d.active:
		t.check(not a.memory.has("master_post") and not d.Chapter.banking(a),"no flanking posts in ordinary lessons")
	d.yard.queue_free()
	await _steps(2)


func test_complete_master_route_arms_twenty_live_encounters() -> void:
	# Use the real restart, AI, setup and signal paths. Supply a win at the
	# director boundary so the route check doesn't need a combat bot.
	var saved: Variant = Save.get_value(Course.MASTER, "")
	var ordinary: Variant = Save.get_value(Course.KEY, "")
	var book: Variant = Save.get_value("ordan_bestiary", {})
	Save.set_value(Course.MASTER, "")
	var course := Course.new()
	add_child(course)
	var returns := []
	course.returned.connect(func(): returns.append(true))
	course.start(true, false, -1, "expert")
	var route := Course.route()
	var chapters := {}
	var live := 0
	for i in route.size():
		var d := course.trial
		if not t.check(is_instance_valid(d) and not d.active.is_empty() and d.challenge is Challenge, "live Master encounter %s" % route[i]):
			break
		var row: Dictionary = CreatureDirector.encounters()[d.room]
		var c: Challenge = d.challenge
		chapters[int(row.stats.chapter.value)] = true
		t.eq(d.get_meta("course_step"), i + 1, "correct HUD step")
		t.eq("ink_and_paper" if d.mixed else row.id, route[i], "encounter matches route")
		t.check(c.phase == "rest" and d.difficulty == "hard" and not d.finished, "new arena and quiet opening")
		# Exercise real MultiMesh updates on the dummy rendering server too.
		c._art = VoxelShape.new()
		c.add_child(c._art)
		c._art.top_level = true
		c._art.hide()
		await _steps(12)
		c.left = 0.0
		c._deferred = 1.2
		await _steps(8)
		t.check(c.phase == "tell" and c._art.visible and c._art.count > 0 and not c.warning().is_empty(), "visible Master tell in %s" % route[i])
		if row.boss:
			await _steps(235)
		live += 1
		d._finish(true)
		t.check(c.phase == "off" and not c._art.visible, "no hazard survives completion")
		t.eq(Course.checkpoint(Course.MASTER), i + 1, "dedicated Master checkpoint")
		t.eq(Save.get_value(Course.KEY, ""), ordinary, "ordinary progress untouched")
		course.press(KEY_ENTER)
		course.press(KEY_ENTER)
		for j in 9:
			await get_tree().process_frame
	t.eq(live, 20, "all Master encounters open")
	t.eq(chapters.size(), 8, "all chapters included")
	t.eq(returns, [true], "return once after the last boss")
	Save.set_value(Course.MASTER, saved)
	Save.set_value("ordan_bestiary", book)
	course.queue_free()
	await get_tree().process_frame
	Physique.forced = ""


func test_master_warning_and_front_ward() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	t.check(c.phase == "rest" and c.warning() == "" and d.difficulty == "hard", "expert mode waits for an opening")
	c.left = 0
	await _steps(3)
	t.check(c.phase == "tell" and c.warning() == Challenge.WARN.ink, "the ink warning precedes any damage")
	var before := d.ward_strength
	d.guard_button = MOUSE_BUTTON_RIGHT
	await _steps(165)
	t.check(is_equal_approx(before, d.ward_strength), "no early contact during the preview")
	await _steps(140)
	t.check(d.ward_strength < before and c.warning() == "", "one real directional Ward payment disarms the trail")
	t.check(c.phase == "rest" and c.left > 3.0, "a quiet window lets the player draw again")
	d._finish(false)
	t.check(c.phase == "off" and c.lanes.is_empty(), "ending a trial disarms every pending lane")
	d.yard.queue_free()
	await _steps(2)


func test_all_four_motions_have_an_escape_and_one_contact_maximum() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	var probe := Probe.new(d)
	c._d = probe
	for kind in Challenge.WARN:
		for moving in [false, true]:
			probe.contacts = 0
			probe.sample = d.player()
			c._begin(kind)
			var old := c.mark
			var preview := c._draw_lanes()
			t.check(preview.size() > 30 and preview == c._draw_lanes(), "deterministic preview for " + kind)
			if moving:
				match kind:
					"ink": probe.sample += c.side * 1.40
					"cross": probe.sample += (c.forward + c.side) * 1.25
					"volley": probe.sample += c.forward * 1.75
					"thorns": probe.sample = c.gap + Vector3.UP
			var seen := false
			for i in 461:
				c.tick(DT)
				if c.phase == "fire" and not seen and c.left < c._duration - 0.1:
					seen = true
					t.check(not c._draw_lanes().is_empty(), "live front visible for " + kind)
			t.check(seen and c.mark == old, "the warning never chases the wizard")
			t.eq(probe.contacts, 0 if moving else 1, "%s motion=%s" % [kind, moving])
	c._d = d
	d.yard.queue_free()
	await _steps(2)


func test_drawing_grace_root_cancel_and_new_wall() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	var probe := Probe.new(d)
	c._d = probe
	probe.pen = true
	c.left = 0
	for i in 85:
		c.tick(DT)
	t.eq(c.phase, "rest", "a stroke underway gets time to finish")
	for i in 75:
		c.tick(DT)
	t.eq(c.phase, "tell", "holding forever does not bypass the trial")
	probe.rooted = true
	c.tick(DT)
	t.check(c.phase == "fade" and c.warning() == "", "a monster root cancels the pending trap")
	probe.rooted = false
	probe.pen = false
	c._begin("thorns")
	# Build the same spell curtain the trial executor uses, AFTER the tell.
	var curtain := Area3D.new()
	curtain.collision_layer = SpellLayers.LAYER_SPELL
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 2.0, 10.0)
	shape.shape = box
	curtain.add_child(shape)
	d.add_child(curtain)
	curtain.global_position = c.mark + Vector3(1.5, 1, 0)
	await _steps(4)
	for i in 460:
		c.tick(DT)
	t.eq(probe.contacts, 0, "the moving front is stopped by a late wall")
	c._d = d
	d.yard.queue_free()
	await _steps(2)

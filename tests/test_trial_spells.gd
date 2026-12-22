extends Node
## The real CasterInput -> Caster -> CreatureDirector path, in a Jolt trial.
## Hold the toad's hopping AI still so tests measure the wand and the scene.

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	d.active.front().stagger = 12.0
	return d


func _draw(d: CreatureDirector, glyph: String, ending: String, aim: Vector3, size := 0.25) -> void:
	var input := d.yard.caster
	var synth := StrokeSynth.new(hash(glyph + ending) & 0xffff)
	var drawn := synth.draw({"symbol": glyph, "ending": ending, "noise": 0.2, "size": size,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var count := d.caster.events.size()
	input.begin(input.wand_hand())
	# Fix only the point on which the crosshair locked. The spell, velocity,
	# cost, flight and contact are produced by the same systems as in play.
	input.lock_point = aim
	d.wizard.aim_point = aim
	for i in range(1, drawn.size()):
		while input.stroke_time() < drawn.times[i]:
			await _steps(1)
		input.pen_to(input.stroke.crosshair + drawn.points[i] - drawn.points[0])
	while input.stroke_time() < drawn.released_at:
		await _steps(1)
	input.release()
	t.eq(d.caster.events.size(), count + 1, "one cast on release")
	if d.caster.events.size() > count:
		var spec: SpellSpec = d.caster.events.back().spec
		t.eq(spec.form, ending, "recognizer read the drawn ending")
		t.check(not spec.backfire, "clean release")
		t.check(spec.quality != RecognitionResult.Quality.CRUMBLE, "the release survived recognition")


# The toad swallows only with its mouth open. Count contacts on this creature even when the bolt strikes its hide.
func _blows_on(toad: Creature) -> Array:
	var blows := []
	Knockback.current.pushed.connect(func(f: Fighter, info: Dictionary) -> void:
		if f == toad:
			blows.append(info))
	return blows


func test_course_credits_only_resolved_personal_spells() -> void:
	const Book := preload("res://scripts/ordan/book/grimoire.gd")
	var before: Variant = Save.get_value(Book.SAVE_KEY,[])
	Save.set_value(Book.SAVE_KEY,[])
	var d := _room()
	d.set_meta("course_step",3)
	await _steps(30)
	var a := d.active[0]
	await _draw(d,"M","beam",a.pos())
	await _steps(44)
	var rows := Book.entries()
	if t.eq(rows.size(),1,"one note for repeated beam contacts"):
		t.check(rows[0].key=="fire||beam" and rows[0].state=="known","live trial hit enters the book")
		t.check(rows[0].hits==1 and rows[0].attempts==1 and not rows[0].trace.is_empty(),"one hit, one drawn example")
	d.yard.queue_free()
	await _steps(2)
	var next := _room()
	next.set_meta("course_step",4)
	await _steps(30)
	await _draw(next,"M","bolt",next.active[0].pos())
	await _steps(2)
	t.eq(Book.entries().size(),1,"no early credit to a flying shot")
	next.projectiles.clear()
	rows=Book.entries()
	if t.eq(rows.size(),2,"the interrupted bolt is still an attempt"):
		t.check(rows[0].key=="fire||bolt" and rows[0].state=="tried" and rows[0].hits==0,"no discovery from leaving")
	next.yard.queue_free()
	await _steps(2)
	Save.set_value(Book.SAVE_KEY,before)
	Physique.forced=""


func test_drawn_bolt_travels_before_one_contact() -> void:
	var d := _room()
	await _steps(45)
	var toad := d.active[0]
	var blows := _blows_on(toad)
	await _draw(d, "M", "bolt", toad.pos())
	await _steps(2)
	t.eq(blows.size(), 0, "the bolt has not hit the toad at release")
	t.eq(toad.lost_fraction(), 0.0, "the target is still intact at release")
	t.eq(d.history, ["fire"], "the cast was seen by the encounter")
	await _steps(95)
	if t.eq(blows.size(), 1, "a single swept bolt reached the creature once"):
		t.check(blows[0].school == "fire" and blows[0].P > 0.0, "the contact was the fire bolt")
	t.check(toad.lost_fraction() > 0.0, "the impact removed voxels from the struck body")
	d.yard.queue_free()
	Physique.forced = ""


func test_stone_wall_intercepts_spells_both_ways() -> void:
	var d := _room()
	await _steps(45)
	var toad := d.active[0]
	var at := d.player().lerp(toad.pos(), 0.5)
	at.y = 0.0
	await _draw(d, "square", "wall", at)
	await _steps(4)
	var panels := []
	for part in Breakable.all:
		if is_instance_valid(part) and part.model == "sp_wall_stone" and d.projectiles.is_ancestor_of(part):
			panels.append(part)
	t.check(not panels.is_empty(), "the drawing erected breakable stone panels")
	d.shoot(toad, "fire", d.player())
	await _steps(72)
	t.check(panels.any(func(b): return not is_instance_valid(b) or b.hp < b.hp_max), "the return shot chipped the wall")
	var blows := _blows_on(toad)
	await _draw(d, "M", "bolt", toad.pos())
	await _steps(95)
	t.eq(blows.size(), 0, "outbound fire cannot pass the wall")
	d.projectiles.clear()
	await _steps(3)
	t.check(panels.all(func(b): return not is_instance_valid(b)), "clearing a trial removes all spell cover")
	d.yard.queue_free()
	Physique.forced = ""


func test_pixel_contact_holes_and_moving_parts() -> void:
	var d := _room()
	await _steps(3)
	var a := d.active[0]
	# Translate and rotate the living flask independently of the compound
	# locomotion proxy. Aim directly through a real cell at its new pose.
	var i: int = a.visual._names.find("jar")
	var mesh: MeshInstance3D = a.visual._parts[i]
	var old := mesh.global_transform
	mesh.global_transform = Transform3D(Basis(Vector3.UP, 0.7), old.origin + Vector3.UP*3.0)
	var target := a.part_target("jar")
	var start := target + Vector3.BACK*1.0
	var finish := target + Vector3.FORWARD*1.0
	var ray: Dictionary = d.projectiles.raycast(start,finish)
	if not t.check(ray.get("part","") == "jar", "rotated flask intercepts the crosshair above its original position"):
		return
	t.check(ray.collider == a.body_for("jar"), "the actual articulated body takes the impact")
	t.check(a.visual.cells.has(ray.cell), "the intersection is on a surviving voxel")
	var missile: Dictionary = d.projectiles._sweep(start, finish-start, 0.02, [], false)
	t.eq(missile.get("part",""),"jar","a swept bolt catches the same moving flask")
	t.check(missile.fraction < ray.fraction, "the sphere makes contact before its centre")
	# Bore a tunnel in the actual cell dictionary and physics body.
	var tunnel := []
	for cell: Vector3i in a.visual.cells:
		if a.visual.part_name_at(cell) != "jar":
			continue
		var point := a.torso.to_global(a.visual.posed_point(cell))
		if Vector2(point.x-target.x,point.y-target.y).length() < 0.085:
			tunnel.append(cell)
	a.erase_cells(tunnel)
	t.check(d.projectiles.raycast(start,finish).is_empty(), "a ray passes through the open tunnel")
	t.check(d.projectiles._sweep(start,finish-start,0.02,[],false).is_empty(), "a small bolt fits through the opening")
	mesh.global_transform = old
	d.yard.queue_free()


func test_fallen_parts_still_take_drawn_spells() -> void:
	var d := _room()
	await _steps(24)
	var toad := d.active[0]
	d.defeat(toad)
	await _steps(85)
	t.check(d.victory and d.fallen.has(toad), "the cleared room retains breakable remains")
	var before: int = toad.visual.cell_count()
	await _draw(d, "M", "bolt", toad.part_target("jar"))
	await _steps(96)
	t.check(toad.visual.cell_count() < before, "a real bolt contacts the settled remains")
	t.check(d.active.is_empty() and d.victory, "shooting the remains never restarts combat")
	d.yard.queue_free()


func test_echoed_wall_and_flying_bolt_keep_the_cast() -> void:
	var d := _room()
	await _steps(15)
	var toad := d.active[0]
	await _draw(d, "M", "bolt", toad.pos())
	await _steps(4)
	d.projectiles.replay(toad, d.last_cast, d.player())
	var flight: Dictionary = d.projectiles._shots.back()
	t.check(flight.enemy and flight.spec == d.last_cast.spec, "mirror replay preserves the original composed spell")
	var expected := toad.pos().direction_to(d.player()) * d.last_cast.spec.speed_mps
	expected.y += 0.5 * flight.gravity * toad.pos().distance_to(d.player()) / d.last_cast.spec.speed_mps
	t.check(expected.is_equal_approx(flight.v), "a reflected bolt retains stroke velocity and arc")
	d.projectiles.clear()
	await _draw(d, "square", "wall", toad.pos().lerp(d.player(),0.5))
	await _steps(2)
	d.projectiles.replay(toad,d.last_cast,d.player().lerp(toad.pos(),0.7))
	if not t.check(not d.projectiles._fields.is_empty(), "replayed wall is still present"):
		return
	var reflected: Dictionary = d.projectiles._fields.back()
	t.check(reflected.enemy and reflected.spec.form == "wall", "the reflected wall is a field owned by the creature")
	d.yard.queue_free()


func test_folded_sheet_and_independent_knot_are_traceable() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a := d.active[0]
	a.stagger = 12.0
	await _steps(3)
	var v = a.visual
	a.memory.fold_target = "foldling_frog"
	a.memory.fold_start = a.age
	a.memory.fold_steps = 2
	v.animate(a, 1.0/120)
	var sheet = v._paper
	t.check(not sheet.positions.is_empty(), "the moving cells replace the resting mesh")
	var cell: Vector3i = v.paper_key(920)
	var paper: Vector3 = a.torso.to_global(v.posed_point(cell))
	var point: Vector3 = sheet._rune.to_global(sheet._knot_point(127))
	var ray := Vector3.UP*0.005
	var page: Dictionary = d.projectiles.raycast(paper-ray,paper+ray)
	t.check(page.get("actor") == a and page.get("part") != "knot", "the moving sheet catches a ray")
	var knot: Dictionary = d.projectiles.raycast(point-ray,point+ray)
	t.eq(knot.get("part",""), "knot", "the six-cubed knot catches a shot separately")
	v.damage_knot(v.knot_center(), 1.0)
	knot = d.projectiles.raycast(point-ray,point+ray)
	t.check(knot.get("part") != "knot", "the punched-out knot no longer blocks spells")
	d.yard.queue_free()


## The same medium stone aimed through the jar can end the trial. Victory clears the projectiles, including their mass.
func test_drawn_stone_breaks_the_jar_and_clears_its_load() -> void:
	var d := _room()
	await _steps(30)
	var toad := d.active[0]
	await _draw(d, "square", "bolt", toad.pos())
	await _steps(92)
	t.eq(d.history, ["earth"], "the jar took the drawn earth bolt")
	t.eq(d.last_cast.spec.size_class, RecognitionResult.Size.MEDIUM, "a medium earth bolt")
	t.check(d.victory and d.fallen.has(toad) and toad.memory.get("died") == "jar", "breaking the jar killed the toad")
	t.check(d.projectiles._debris.is_empty() and float(toad.memory.get("load_kg", 0.0)) == 0.0, "the trial released its fragments")
	d.yard.queue_free()


## Hit the haunch so the jar survives and the creature carries the stone until that cell comes off.
func test_cast_stone_lodges_and_releases_with_the_cell() -> void:
	var d := _room()
	await _steps(30)
	var toad := d.active[0]
	await _draw(d, "square", "bolt", toad.part_target("haunch_left"))
	await _steps(92)
	t.eq(d.history, ["earth"], "the glyph was an earth bolt")
	t.eq(d.last_cast.spec.size_class, RecognitionResult.Size.MEDIUM, "a medium earth bolt")
	t.check(toad.alive, "the toad survived the hit to its haunch")
	var kg := float(toad.memory.get("load_kg", 0.0))
	if not t.check(kg > 0.0 and not d.projectiles._debris.is_empty(), "earth adds its carried mass"):
		d.yard.queue_free()
		return
	var piece: Dictionary = d.projectiles._debris.front()
	t.check(piece.body.mass > piece.body.material_kg, "weight is on the struck joint")
	t.check(toad.visual.cells.has(piece.cell), "the fragment is bound to a surviving cell")
	t.check(d.projectiles.event_for(toad.last_spell_id) == d.last_cast, "the impact keeps the actual cast")
	toad.erase_cells([piece.cell])
	await _steps(2)
	t.check(float(toad.memory.load_kg) < kg, "a cut frees the attached weight")
	t.check(is_equal_approx(piece.body.mass, piece.body.material_kg), "the original body loses the stone")
	d.yard.queue_free()


func test_box_reflects_a_drawn_chunk() -> void:
	var d := _room()
	var a := d.spawn("foldling_crane", d.player()+Vector3.RIGHT*3.0, "foldling_box")
	a.stagger = 12.0
	await _steps(30)
	await _draw(d, "square", "bolt", a.pos(), 0.39)
	await _steps(2)
	t.eq(d.history, ["earth"], "the glyph was a stone")
	t.eq(d.last_cast.spec.size_class, RecognitionResult.Size.LARGE, "large enough to rebound")
	var reflected := false
	for i in 75:
		if d.projectiles._shots.is_empty():
			break
		var flight: Dictionary = d.projectiles._shots.front()
		if flight.enemy:
			t.check(flight.spec == d.last_cast.spec, "the same stone survived impact")
			t.check(flight.v.dot(d.last_cast.aim_dir) < 0.0, "it is now flying back from the face")
			reflected = true
			break
		await _steps(1)
	t.check(reflected, "a folded box reflects the stone")
	d.yard.queue_free()


func test_drop_carries_stone_through_split_and_resize() -> void:
	var d := _room()
	var a := d.spawn("ink_drops", d.player()+Vector3.RIGHT*3.0, "great_ink_drop")
	a.stagger = 12.0
	a.torso.freeze = true
	await _steps(30)
	await _draw(d, "square", "bolt", a.pos(), 0.39)
	await _steps(66)
	t.check(a.memory.units < a.memory.spec.body.max_units, "the drop split around the chunk")
	var load_kg := float(a.memory.get("load_kg",0.0))
	t.check(load_kg > 0.0, "the largest survivor holds the chunk")
	var stones: Array = d.projectiles._debris.filter(func(p): return p.get("actor") == a and p.earth)
	if not t.eq(stones.size(), 1, "one stone stayed on the survivor"):
		d.yard.queue_free()
		return
	var stone: Dictionary = stones.front()
	CreatureDirector.Chapter._ink_size(a,1)
	await _steps(3)
	var ink := a.torso as Creature.Core
	t.check(is_equal_approx(ink.mass, ink.material_kg + load_kg), "a smaller shape still carries that mass")
	t.check(stone.body == ink and stone.model == a.model_id and a.visual.cells.has(stone.cell),
			"the stone rebound to a living cell of the small drop")
	CreatureDirector.Chapter._ink_size(a,3)
	# Put the stone on the physical rim. The director follows it before
	# animate() runs. At full mesh scale it would bind one cell too far in.
	var rim := ink.fx.find(ink.grid.x - 1)
	if t.check(rim >= 0 and is_instance_valid(stone.node), "the new rim and stone exist"):
		stone.node.global_position = ink.world_of(rim)
		t.check(d.projectiles._follow_shard(stone), "the stone rebinds before animation")
		t.eq(stone.cell, ink.grid_key(rim), "the stone finds the scaled rim cell")
	await _steps(3)
	t.check(is_equal_approx(ink.mass, ink.material_kg + load_kg), "a larger shape carries it exactly once")
	t.check(stone.body == a.torso and stone.model == a.model_id and a.visual.cells.has(stone.cell),
			"the stone stays on the larger drop")
	d.projectiles.clear()
	t.check(is_zero_approx(float(a.memory.load_kg)) and is_equal_approx(ink.mass, ink.material_kg),
			"clearing the stone restores dry mass")
	d.yard.queue_free()


func test_drawn_beam_stops_at_the_first_visible_part() -> void:
	var d := _room()
	await _steps(30)
	var a := d.active[0]
	await _draw(d, "M", "beam", a.pos())
	await _steps(2)
	if not t.check(not d.projectiles._fields.is_empty(), "the held spell has a beam"):
		return
	var field: Dictionary = d.projectiles._fields.front()
	t.eq(a.last_spell_id, field.id, "the first beam pulse reaches the aimed body")
	t.check(a.visual._names.has(a.last_part), "the beam selected an actual GLB part")
	t.check(field.visual.scale.z < d.hand().distance_to(a.pos()), "the visible beam ends at the front surface")
	var before: float = d.caster.pool.mana
	await _steps(6)
	t.check(d.caster.pool.mana < before, "a sustained beam spends mana continuously")
	d.yard.queue_free()


## A creature answers a drawn spell as a wizard does (CLAUDE.md "CREATURES REACT TO EVERY SPELL"; integration critic: the
## toad lost voxels but neither moved nor flinched, and the stone fell out of it after 3 s while a wizard keeps his): a drawn
## earth Bolt pushes the toad along the shot by the knockback model's push (CreatureDirector.react), leans it away from the
## blow (memory.recoil) and holds its attack (stagger); its stone stays in it past the trial's old fragment_s, as stone does
## in a wizard (lodge.stay "knock": until a hard knock), and a hard knock shakes it out.
func test_a_drawn_stone_pushes_the_toad_and_stays_in_it() -> void:
	var d := _room()
	await _steps(30)
	var toad := d.active[0]
	var p0 := toad.pos()
	await _draw(d, "square", "bolt", toad.part_target("haunch_left"))
	var bolt: CastEvent = d.caster.events.back()
	var shot := bolt.aim_dir.slide(Vector3.UP).normalized()
	var peak := 0.0
	var struck := false
	for i in 120:
		await _steps(1)
		if not struck and toad.memory.has("recoil"):
			struck = true
			p0 = toad.pos()
		if struck:
			var v: Vector3 = toad.torso.linear_velocity
			peak = maxf(peak, Vector3(v.x, 0.0, v.z).dot(shot))
	if not t.check(struck, "the drawn stone struck the toad"):
		d.yard.queue_free()
		return
	t.eq(d.last_cast.spec.size_class, RecognitionResult.Size.MEDIUM, "a medium earth bolt")
	t.check(toad.alive, "the toad survived the hit to its haunch")
	var rc: Dictionary = toad.memory.recoil
	t.check(float(rc.dv) > 0.0 and peak >= 0.6 * float(rc.dv), "the knockback model's push moved it along the shot (dv %.2f m/s, measured %.2f m/s, tier %s)" % [float(rc.dv), peak, KnockbackModel.TIER_NAMES[int(rc.tier)]])
	t.check(Vector3(toad.pos().x - p0.x, 0.0, toad.pos().z - p0.z).dot(shot) > 0.02, "it moved away from the caster (%.3f m)" % Vector3(toad.pos().x - p0.x, 0.0, toad.pos().z - p0.z).dot(shot))
	# (the AI was held for the draw: the flinch is asked of the same blow again, on a free toad, its attack due now)
	toad.stagger = 0.0
	toad.telegraph = 0.0
	toad.next_attack = toad.age
	var ev := HitEvent.new()
	ev.school = "earth"
	ev.mass_kg = 0.5
	ev.velocity = shot * 20.0
	ev.normal = -shot
	var tier := d.react(toad, ev, "earth", shot, ev.momentum())
	t.check(tier >= 0 and toad.next_attack > toad.age and toad.stagger == 0.0, "a blow delays its next attack a moment, its AI still running (tier %d, by %.2f s)" % [tier, toad.next_attack - toad.age])
	t.check((rc.dir as Vector3).dot(shot) > 0.7, "it leans away from the blow")
	var lodged: Array = d.projectiles._debris.filter(func(e: Dictionary) -> bool: return e.get("actor") == toad)
	t.check(not lodged.is_empty() and String(lodged[0].get("mat", "")) != "", "the stone lodged in it by a solid-matter rule (%s)" % (String(lodged[0].get("mat", "")) if not lodged.is_empty() else "none"))
	toad.stagger = 30.0   # (held still now: only time passes)
	await _steps(int(4.0 * Engine.physics_ticks_per_second))
	lodged = d.projectiles._debris.filter(func(e: Dictionary) -> bool: return e.get("actor") == toad)
	t.check(not lodged.is_empty(), "4 s on (past the old 3 s fragment_s) the stone is still in it")
	if not lodged.is_empty():
		toad.kick(Vector3.UP * 4.0 * toad.total_mass())   # (a hard knock: 4 m/s in one step, past its hold_dv)
		await _steps(3)
		lodged = d.projectiles._debris.filter(func(e: Dictionary) -> bool: return e.get("actor") == toad)
		t.check(lodged.is_empty(), "a hard knock shakes it out")
	d.yard.queue_free()
	Physique.forced = ""

extends "res://tests/pair_beast_kit.gd"
## Two real target states. A missed grounded crest stays a miss.
## The setup never changes the target, its position, clock, HP or hit handlers.
const TideGrowth := preload("res://scripts/duel/pairs/growth.gd")
const TideTrace := preload("res://scripts/creatures/creature_trace.gd")


func test_washdown_passes_beneath_a_suspended_bell() -> void:
	await _trial("living_bell",false)


func test_washdown_reaches_the_landed_bell_after_the_mount_breaks() -> void:
	await _trial("living_bell",true)


func test_mother_can_lift_clear_of_the_crest() -> void:
	await _trial("moth_mother",false)


func test_gravity_brings_the_mother_within_reach_of_a_real_washdown() -> void:
	await _trial("moth_mother",true)


static func _point_on_mount(suite: Node,d: CreatureDirector, a: Creature) -> Vector3:
	var pivot := a.part_target("corbel")
	var pick := pivot
	var frames := a._frames()
	var eye: Vector3 = d.wizard.tip()
	var radius: float = 0.01
	var seen := 0
	var best := INF
	var nearest := ""
	var lock := Vector3.INF
	for cell: Vector3i in a.visual.cells:
		var id := a._section(cell)
		if id not in ["corbel","yoke"]:
			continue
		seen += 1
		if seen%(17 if id=="yoke" else 53)!=1:
			continue
		var at := a.cell_world(cell,frames)
		suite.look(d,at)
		var mark: Vector3 = d.yard.magister.aim_hit().point
		if mark.distance_to(at)>0.4:
			continue
		var trace := TideTrace.actor(a,eye,mark-eye,radius)
		if trace.is_empty() or trace.part not in ["corbel","yoke"]:
			continue
		var cost: float = -0.7*mark.y+0.3*mark.distance_to(pivot)-(3.0 if trace.part=="yoke" else 0.0)
		if cost<best:
			best = cost
			pick = at
			lock = mark
			nearest = trace.part
	print("MOUNT_SCOPE candidates=",seen," arm=",eye," sweep=",radius," target=",pick," lock=",lock," section=",nearest)
	return pick


## Aim and break the real support with an ordinary Earth Ray. A damaged mount
## prompts the bell's own creak, fall and landing. No fall flag is written here.
static func _land_bell(suite: Node, d: CreatureDirector, a: Creature) -> bool:
	var hits := []
	d.impact_landed.connect(func(h: HitEvent, who: Creature, _p: VoxelPart, result: Dictionary, trial: int):
		if who==a and trial>0 and h.school=="earth":
			hits.append({"trial":trial,"part":h.part,"at":h.point,"loss":result.get("dmg",0.0)}))
	var brain := a.brain
	var original := a.part_left("corbel")
	if original<=0 or brain.get("fallen") or float(brain.call("_mount_lost"))>=0.5:
		return false
	for attempt in 9:
		if not is_instance_valid(a) or not a.alive or d.finished:
			return false
		if float(brain.call("_mount_lost"))>=0.5:
			break
		if d.caster.pool.mana<52.0:
			await suite.until(5*HZ,func():return d.caster.pool.mana>=52.0 or d.finished)
		var ci: CasterInput = d.yard.caster
		var symbols := ["square"]
		var pen := StrokeSynth.new(12)
		var path := practised(d.caster,symbols,"beam",{"symbols":symbols,"ending":"beam","noise":0.0,
			"size":0.19,"speed":1.2,"comma_s":0.55,"events":true,"hz":HZ,
			"screen":suite.get_viewport().get_visible_rect().size},pen)
		var previous: CastEvent = d.caster.last_event
		suite.look(d,a.part_target("corbel"))
		var prior := hits.size()
		await suite.draw(d.yard,path,ci.wand_hand())
		if not ci.charged():
			print("MOUNT_UNREADY ",attempt," mana=",d.caster.pool.mana)
			await Kit.steps(suite,40)
			continue
		# A room may be entered on either side of its first physics tick.
		# Line up the actual trigger with the same phase of the swinging yoke.
		var aim_ticks := clampi(roundi(1.7 * HZ) + 4 - roundi(d.caster.charge.ev.charged_at * HZ), 1, 4)
		await Kit.steps(suite,aim_ticks)
		suite.look(d,_point_on_mount(suite,d,a))
		ci.press(ci.wand_hand())
		await suite.until(22,func():return hits.size()>prior or not a.alive)
		ci.unpress(ci.wand_hand())
		await Kit.steps(suite,2)
		var ev: CastEvent = d.caster.last_event
		if ev==null or ev==previous or ev.stroke==null or ev.spec.subject!="earth" or ev.spec.form!="beam" \
				or ev.auto_fired or ev.fired_at<=ev.charged_at or not suite.pairs_in(d).room.spent(ev):
			print("MOUNT_NO_RELEASE ",attempt," last=",ev," charged=",ci.charged()," over=",d.finished)
			continue
		await Kit.steps(suite,24)
		if not is_instance_valid(a) or not a.alive:
			print("MOUNT_DIED ",attempt," reason=",a.memory.get("died","?") if is_instance_valid(a) else "freed"," impact=",hits.slice(prior))
			return false
		print("MOUNT_CORBEL ",attempt," corbel=",a.part_left("corbel"),"/",original,
			" lost=",brain.call("_mount_lost")," paid=",ev.charged_at," lock=",ev.lock_point," impact=",hits.slice(prior))
		if hits.size()>prior and d.projectiles.event_for(int(hits[prior].trial))!=ev:
			print("MOUNT_UNTRACKED ",attempt)
			return false
	if hits.is_empty() or float(brain.call("_mount_lost"))<0.5:
		return false
	var down: bool = await suite.until(5*HZ,func():return is_instance_valid(a) and a.alive and bool(brain.get("fallen")))
	if not down:
		print("MOUNT_UNLANDED alive=",is_instance_valid(a) and a.alive," finished=",d.finished,
			" state=",a.memory.get("state","") if is_instance_valid(a) else "gone",
			" reason=",a.memory.get("died","") if is_instance_valid(a) else "freed")
		return false
	await Kit.steps(suite,20)
	return is_instance_valid(a) and a.alive and float(brain.call("_mount_lost"))>=0.5 and bool(brain.get("fallen"))


## The old trial room's regular motion is cos(2*age). Observe a full cycle,
## then start the drawing so its crest arrives near the next chosen extremum.
static func _time_mother(suite: Node, d: CreatureDirector, a: Creature, low: bool) -> bool:
	if a.memory.has("mother"):
		print("TIDE_UNEXPECTED_CAMPAIGN_ROOM")
		return false
	var at_low := 0.0
	var at_high := 0.0
	var high := -INF
	var bottom := INF
	for k in ceili(PI*HZ):
		await suite.get_tree().physics_frame
		if not is_instance_valid(a) or not a.alive:
			return false
		var y := a.pos().y-a.torso.half_ext.y
		if y<bottom:
			bottom=y
			at_low=a.age
		if y>high:
			high=y
			at_high=a.age
	var data: Dictionary = Tuning.value("lab.washdown")
	var symbols: Array = BOOK.washdown
	var pen := Guide.GuidePen.new(12)
	pen.direction=Picker.flick(symbols[-1])
	var st := practised(d.caster,symbols,"bolt",{"symbols":symbols,"ending":"bolt","noise":0.0,"size":0.23,
		"speed":1.2,"comma_s":0.55,"events":true,"hz":HZ,"screen":suite.get_viewport().get_visible_rect().size},pen)
	var charge := (ceilf(maxf(st.released_at,st.times[st.size()-1])*HZ)+5.0)/HZ
	var range_m: float = (a.pos()-d.wizard.f.torso.global_position).slide(UP).length()
	var lead := charge+float(data.mouth_s)+range_m/float(data.glide_mps)
	var wait := fposmod((at_low if low else at_high)-lead-a.age,PI)
	print("TIDE_SWAY low=",bottom," high=",high," start=",a.age," wait=",wait," lead=",lead)
	await Kit.steps(suite,roundi(wait*HZ))
	return is_instance_valid(a) and a.alive and high>bottom and not d.finished


static func prepare(suite: Node, d: CreatureDirector, a: Creature, key: String, low: bool) -> bool:
	if key=="moth_mother" and low:
		if not a.memory.has("mother"):
			print("NOT_MOTH_ROOM")
			return false
		var first: Node = await suite.cast_at(d,a,BOOK.plummet_bulk)
		if not is_instance_valid(first):
			print("NO_GRAVITY")
			return false
		var shot: CastEvent = first.ev
		if first.trial_id<=0 or d.projectiles.event_for(first.trial_id)!=shot or not first.home.room.spent(shot) or shot.spec.subject!="gravity" \
				or shot.spec.payload!="size" or shot.spec.form!="bolt" or shot.stroke==null or shot.auto_fired or shot.fired_at<=shot.charged_at \
				or first.source!=d.wizard.f or shot!=d.caster.last_event:
			print("NO_GRAVITY_PAID ",shot.spec.subject)
			return false
		var lowered: bool = await suite.until(2*HZ,func():return float(a.memory.get("low_until",0.0))>a.age)
		print("TIDE_MOTH_LOWERED ",lowered," pos=",a.pos()," time left=",float(a.memory.get("low_until",0.0))-a.age)
		return lowered
	if key=="living_bell":
		if low:
			return await _land_bell(suite,d,a)
		return not bool(a.brain.get("fallen"))
	return await _time_mother(suite,d,a,low)


static func mother_hall(suite: Node) -> CreatureDirector:
	var d:=CreatureDirector.open(suite,CreatureDirector.index_of("moth_mother"),true,false,AcademySession.saved_look())
	d.yard.caster.frame_clock=true
	d.yard.magister.frame_clock=true
	d.yard.caster.human=false
	d.caster.show_placeholder=false
	d.wizard.f.untouchable=true
	await Kit.steps(suite,60)
	for i in 400:
		if not d.guide.calm():
			break
		d.guide.go()
		await Kit.steps(suite,1)
	return d


func _trial(key: String, low: bool) -> void:
	var d: CreatureDirector
	if key=="moth_mother" and low:
		d=await mother_hall(self)
	else:
		d=await room(key)
	d.caster.draw_then_aim = true
	var a: Creature = d.active[0]
	if not t.check(await prepare(self,d,a,key,low),"the real posture is reached before measuring a fresh Washdown"):
		await shut(d)
		return
	var start := a.pos()
	var initial: int = a.visual.cell_count()
	var hits := []
	var who := a.get_instance_id()
	d.impact_landed.connect(func(h: HitEvent, f: Creature, part: VoxelPart, result: Dictionary, trial: int):
		if f.get_instance_id()==who and trial>0:
			hits.append({"trial":trial,"at":h.point,"part":h.part,"body":part.get_instance_id() if is_instance_valid(part) else 0,
				"loss":result.get("dmg",0.0),"dv":f.last_knock.get("dv",0.0),"height":f.pos().y}))
	var cast: Node = await cast_at(d,a,BOOK.washdown)
	if not t.check(is_instance_valid(cast),"the paid drawing launched its own actor"):
		await shut(d)
		return
	var ev: CastEvent = cast.ev
	var trial: int = cast.trial_id
	var verified: bool = trial>0 and d.projectiles.event_for(trial)==ev and ev==d.caster.last_event and cast.source==d.wizard.f \
		and ev.stroke!=null and ev.spec.subject=="arcane" and ev.spec.payload=="water" and ev.spec.form=="bolt" \
		and not ev.auto_fired and ev.charged_at>=0.0 and ev.fired_at>ev.charged_at and cast.home.room.spent(ev)
	t.check(verified,"one recognized manual release belongs to this caster and this room")
	var notes: Dictionary = cast.told
	var strikes: Dictionary = cast.struck
	var crest := float(cast.cfg.crest_m)
	var crossing := false
	var gap := INF
	var foot := INF
	var fast := 0.0
	var base := float((notes.spilled as Vector3).y) if notes.has("spilled") else INF
	for frame in roundi(2.5*HZ):
		await get_tree().physics_frame
		if not is_instance_valid(a) or not a.alive:
			break
		if not is_instance_valid(cast) or cast.waves.is_empty():
			continue
		var wave: Dictionary = cast.waves[0]
		var offset: Vector3 = a.pos()-wave.pos
		if absf(offset.dot(wave.dir))<=float(cast.cfg.depth_m)+0.34 and absf(offset.dot((wave.dir as Vector3).cross(UP)))<=float(wave.wide):
			crossing=true
			gap=minf(gap,a.pos().y-a.torso.half_ext.y-(wave.pos as Vector3).y)
			for pt: Vector3 in TideGrowth.feet(a):
				foot=minf(foot,pt.y-(wave.pos as Vector3).y)
		if strikes.has(who):
			fast=maxf(fast,float(a.last_knock.get("dv",0.0)))
	var rows := hits.filter(func(q):return q.trial==trial)
	var left: int = a.visual.cell_count() if is_instance_valid(a) and a.alive else 0
	print("TIDE_RESULT ",key," low=",low," start=",start," min_gap=",gap," old_feet=",foot," crest=",crest,
		" cross=",crossing," lost=",initial-left," speed=",fast," notes=",notes.keys()," receipts=",rows)
	t.check(crossing and notes.has("spilled"),"the real wave crossed the target lane")
	if low:
		t.check(rows.size()==1 and strikes.has(who) and notes.get("swept",-1)==who,"one real contact identifies the intended target")
		if rows.size()==1:
			var hit: Dictionary=rows[0]
			t.check(hit.body>0 and (hit.at as Vector3).y-base<=crest+0.001 and (hit.at as Vector3).y>=base-0.001,
				"the struck section lies within the physical crest")
			t.check(float(hit.loss)>0.0 and initial>left and (float(hit.dv)>0 or fast>0 or left==0),
				"the wave itself takes cells and contributes movement after setup")
	else:
		t.check(rows.is_empty() and not strikes.has(who) and not notes.has("swept") and initial==left,
			"the water runs underneath with no body impact, voxel loss or invented contact")
		t.check(gap>crest and notes.has("pool"),"the original body cleared the crest and the water settled on the ground")
	await shut(d)

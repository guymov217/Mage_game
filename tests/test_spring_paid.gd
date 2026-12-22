extends Node
## Real S/omega release vs a real opposing Earth
## release. Only the size of the opponent's square changes. No test
## projectile, manual debit, chosen collision or artificial target lock.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pilot := preload("res://tests/test_spring_pair.gd")
const Route := preload("res://tests/spell_route.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const HZ := 120
var t


func _aim(ci: CasterInput, target: Vector3) -> void:
	for i in 7:
		var d := target-ci.cam.global_position
		ci.cam.yaw = atan2(d.x,d.z)
		ci.cam.pitch = atan2(d.y,Vector2(d.x,d.z).length())
		ci.cam.place(0.0)


func _square(m: DuelMatch, row: Dictionary) -> CastEvent:
	var ci: CasterInput = m.inputs[1]
	var hand := BotHand.new(7)
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick("square")
	hand.synth = pen
	var recipe := {"symbols":["square"],"ending":"bolt","noise":0.0,"speed":0.67,
		"size":0.11 if row.small else 0.23,"echo":false,"feint":false}
	_aim(ci,m.wizard(0).f.torso.global_position)
	if not t.check(hand.start(ci,recipe,get_viewport().get_visible_rect().size,0.5),"opponent begins drawing"):
		return null
	var result := ""
	for i in 2*HZ:
		await Kit.steps(self,1)
		result = hand.advance(ci)
		if result!="":
			break
	if not t.check(result=="release" and ci.charged(),"opponent actually charged a square"):
		return null
	var ev := ci.caster.charge.ev as CastEvent
	row.size = ev.spec.size_class
	row.speed_class = ev.result.speed_class
	row.symbol = str(ev.result.glyphs[0].symbol)
	row.earth_mana = snappedf(ev.mana_before-ev.mana_after,0.0001)
	if not t.check(ev.result.glyphs.size()==1 and row.symbol=="square" and ev.spec.subject=="earth" \
			and ev.spec.form=="bolt" and ev.spec.payload=="" and ev.spec.copies==1 and not ev.spec.backfire \
			and not ev.spec.homing and not ev.result.echo and ev.spec.bounces==0 \
			and ev.spec.quality==RecognitionResult.Quality.CLEAN and ev.spec.polarity==RecognitionResult.Polarity.NORMAL \
			and ev.stroke==ci.last_stroke and ev.slot==1 and ev.caster==ci.wizard,"one clean opponent Earth Bolt"):
		return null
	t.eq(row.size,RecognitionResult.Size.SMALL if row.small else RecognitionResult.Size.MEDIUM,"chosen square size")
	t.eq(row.speed_class,RecognitionResult.Speed.SLOW,"same slow stroke in both trials")
	t.check(row.earth_mana>0.0 and absf(row.earth_mana-ev.spec.mana_cost)<0.001 and ev.blood_debt==0.0,
		"the opponent paid the full quoted price separately")
	await Kit.steps(self,12)
	var target := m.wizard(0).f.torso.global_position
	_aim(ci,target)
	var h := ci.wand_hand()
	ci.press(h)
	ci.unpress(h)
	row.lock_error_m = snappedf(ev.lock_point.distance_to(target),0.001)
	row.total_ns = snappedf(float(Grammar.extras(ev.spec).momentum),0.001)
	t.check(ci.caster.last_event==ev and ev.fired_at>ev.charged_at and not ev.auto_fired and row.lock_error_m<0.45,
		"opposing hand manually fires at the caster's body")
	return ev


func _exchange(m: DuelMatch, rig: Pilot, row: Dictionary) -> void:
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	var c := m.court
	var a := (c.spawns[0] as Marker3D).global_position
	var b := (c.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(a.lerp(b,0.5))
	if not t.check(await Kit.fight(self,m),"real six metre court"):
		return
	await Kit.steps(self,48)
	var w := Route.Witness.new()
	w.watch(m)
	if not await rig._plant(m,w,row):
		return
	var d: Spring = w.lab.kiln.fields[0].device
	var last := d.last
	var axis := d.axis
	var at := d.centre
	var until := d.expires
	var payments := []
	var hits := []
	c.hits.landed.connect(func(ev: HitEvent, who: Fighter, part: VoxelPart, _res: Dictionary):
		if ev.school=="earth":
			hits.append([ev.caster_id,who.slot,str(part.part_name)]))
	(m.casters[1] as Caster).cast.connect(func(ev: CastEvent): payments.append(ev))
	row.budget_ns = snappedf(float(last.budget),0.001)
	var shot := await _square(m,row)
	if shot==null:
		return
	row.time_left_s = snappedf(until-m.clock,0.001)
	if not t.check(payments==[shot] and w.releases==[w.casts[0],shot] and w.effects.size()==1 \
			and last.result=="armed" and row.time_left_s>0.25,"both releases and a live spring"):
		return
	var fx := w.effects[0] as SpellFx
	# Route's witness retains the first lab missile. Here the second shot
	# is standard and belongs to SpellFx. Follow its actual stone core.
	for i in 20:
		if fx.piece!=null:
			break
		await Kit.steps(self,1)
	var p := fx.piece as SolidPieces.Piece
	if not t.check(p!=null and p.caster==m.wizard(1).f and p.school=="earth" and p.form=="bolt" \
			and p.cast==fx.id and p.owner_id==fx.id and not p.has_meta("school_trial") and p.contacts==0,
			"physical stone core belonging to the opponent's actual release"):
		return
	var incoming := p.vel
	var core := incoming.length()*p.mass_kg
	var serial := p.cast
	row.stone_cast = serial
	row.core_ns = snappedf(core,0.001)
	var finite_radius := maxf(p.half.length(),p.radius)
	var off := INF
	var crossed := false
	var turned := false
	var crossing_s := -1.0
	for i in HZ:
		var v := p.pos-at
		if absf(v.dot(axis))<=0.35:
			off = minf(off,v.slide(axis).length()+finite_radius)
		if p.contacts!=0:
			break
		if v.dot(axis)<0.0 and not crossed:
			crossed = true
			crossing_s = m.clock
		if p.has_meta(&"spring_return") and not turned:
			turned = true
			crossing_s = m.clock
			row.out_ns = snappedf(p.vel.length()*p.mass_kg,0.001)
			t.check(last.returned==p.get_instance_id() and p.get_meta(&"spring_return")==row.cast \
				and p.vel.is_equal_approx(-incoming) and p.age>0.0,"identity, speed and age survive reversal")
		await Kit.steps(self,1)
	row.result = last.result
	row.turned = turned
	row.crossed = crossed
	row.clearance_m = snappedf(Spring.RADIUS-off,0.001) if is_finite(off) else null
	row.remaining_at_plane_s = snappedf(until-crossing_s,0.001) if crossing_s>=0.0 else null
	row.contacts = p.contacts
	t.check(p.cast==serial and p.owner_id==serial and p.caster==shot.caster.f and w.lab.serial==row.cast,
		"no new cast, ownership change or second spring")
	t.check(crossing_s>=0.0 and crossing_s<until and off<Spring.RADIUS,"core actually inside the shared plane in time")
	t.check((core<=float(last.budget))==row.small,"the paid sizes straddle the return budget")
	if row.hanging and row.small:
		t.check(turned and not crossed and last.result=="return","small paid stone returned once")
	else:
		t.check(crossed and not turned and last.result=="armed","deck or heavy core permits the shot")
	await Kit.steps(self,16)
	row.landed = hits
	if not turned:
		t.check(hits.any(func(h): return h[1]==0),"unreturned paid shot reaches the target")
	else:
		t.check(not hits.any(func(h): return h[1]==0),"the returned paid core missed the intended victim")


func _compare(small: bool) -> void:
	var rig := Pilot.new()
	rig.t = t
	add_child(rig)
	for hanging: bool in [false,true]:
		var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,
			"school_symbols":["S","omega"],"clear_lane":true,"arena":"courtyard",
			"foe":"dummy","seed":7,"headless":true,"round_s":120.0,"final_test_at_s":110.0})
		var row := {"mode":"paid_stone","hanging":hanging,"small":small}
		await _exchange(m,rig,row)
		print("ORDAN_PAID_STONE ",JSON.stringify(row))
		await Kit.close(self,m)
	rig.queue_free()


func test_small_paid_stone_against_both_orders() -> void:
	await _compare(true)


func test_medium_paid_stone_against_both_orders() -> void:
	await _compare(false)

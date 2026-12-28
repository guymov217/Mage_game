extends "res://tests/measure_kit.gd"
## Two wizard controllers in one room. Match the enemy's Earth release
## to its solid body and exact queued blow, then the spent robe's separate
## reply to the original cast and target. No synthetic contact or timers.


func test_steel_seam_cuts_the_attacking_wrist() -> void:
	await _wizard_vs_coat("steel_seam")


func test_bristle_pays_for_one_tooth_on_the_attacker() -> void:
	await _wizard_vs_coat("bristle")


func test_fuelwood_returns_its_burning_bulk_to_the_attacker() -> void:
	await _wizard_vs_coat("fuelwood")


func test_bonfire_full_mantle_burns_without_resizing() -> void:
	await _wizard_vs_coat("bonfire")


func test_waterline_remeasures_the_attacker_in_water() -> void:
	await _wizard_vs_coat("waterline")


func test_engulf_full_mantle_wraps_the_attacker() -> void:
	await _wizard_vs_coat("engulf")


func test_bonfire_immediate_attack_gets_only_a_spark() -> void:
	await _wizard_vs_coat("bonfire", true)


func test_engulf_immediate_attack_gets_only_a_splash() -> void:
	await _wizard_vs_coat("engulf", true)


func test_a_paid_distant_bolt_spends_the_coat_without_homing() -> void:
	for id: String in ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]:
		await _wizard_vs_coat(id, false, true)


func test_a_late_refusal_cannot_spend_or_trigger_the_paid_coat() -> void:
	for id: String in ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]:
		await _wizard_vs_coat(id, true, false, true)


func _wizard_vs_coat(id: String, early := false, far := false, denied := false) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still", "pairs_both_seats":true})
	await lane(m, 6.37 if far else 1.61, 5.0)
	var owner := m.wizard(0).f
	var enemy := m.wizard(1).f
	enemy.set_armor_pieces([])
	var witness := _watch_sweep(pairs_of(m), m.casters[0], enemy, id, "imbue")
	var c := await cast_pair(m, BOOK[id], "imbue", enemy.torso.global_position, 0.16)
	if t.check(not witness.is_empty() and _story_receipt(c, id, "imbue") and c.source==owner
			and c.lasting and c.coat>0.0 and c.ev==m.casters[0].events.back(), id+" active paid coat") \
			and _paid_sweep(witness, m.casters[0], c, id+" Imbue"):
		_check_wearer(c, owner, enemy, id)
		await _attack_wearer(m, c, id, witness, early, far, denied)
	await Kit.close(self, m)


func _check_wearer(c: Node, owner: Fighter, enemy: Fighter, id: String) -> void:
	if id=="steel_seam":
		t.check(c.stitches.size()==2 and c.stitches.all(func(q):
			return q.f==owner and q.guard and q.kg>0.0 and q.p.get_meta(&"ord_steel_stitch",null)==c) \
			and owner.arm.L.fore.has_meta(&"ord_steel_stitch") and owner.arm.R.fore.has_meta(&"ord_steel_stitch"),
			"Steel Seam starts on both real sleeves")
	elif id=="bristle":
		t.check(c.spurs.is_empty() and c.rails.is_empty() and c.pricked.is_empty()
				and not owner.arm.R.fore.has_meta(&"ord_steel_stitch"), "Bristle starts with no free cut, sleeve or rail")
	else:
		var who := owner.get_instance_id()
		if id in ["fuelwood","waterline"]:
			t.check(c.changes.has(who) and c.changes[who].f==owner and c.changes[who].p==owner.torso
					and owner.get_meta(&"measure_owner",0)==c.get_instance_id()
					and owner.torso.get_meta(&"measure_bulk",0.0)>1.0, id+" initial scale belongs to the wearer")
		else:
			t.check(c.distance_body and not c.reverse and c.mantle_k<1.0 and c.changes.is_empty()
					and not owner.has_meta(&"measure_owner"), id+" starts with a small field and no body lease")
		if id in ["waterline","engulf"]:
			t.check(c.told.get("soaked")==owner.torso, id+" initial wetness is the wearer's, never credit it as a return")
		t.check(not enemy.has_meta(&"measure_owner") and not enemy.has_meta(&"measure_globe"), id+" attacker starts clear")


func _attack_wearer(m: DuelMatch, c: Node, id: String, witness: Dictionary, early: bool, far: bool, denied: bool) -> void:
	var ci: CasterInput = m.inputs[1]
	var rival: Caster = m.casters[1]
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var previous := rival.events.size()
	var order := GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	var notes: Dictionary = c.told
	var debits: Dictionary = c._given
	var cap: float = c.budget
	var tag := c.get_instance_id()
	var serial: int = c.cast_id
	var target := enemy.get_instance_id()
	var calls := (m.casters[0] as Caster).events.size()
	var label := id+(" far" if far else (" early" if early else ""))
	var charged := id in ["bonfire","engulf"]
	var incoming := []
	var replies := []
	var taps := []
	var path := {"casts":[], "touches":[], "shed":[], "returns":[], "mass":Knockback.body_mass(enemy)}
	_watch_counter(m, c, id, order, path, incoming, replies, taps)
	if charged and not early:
		await Kit.steps(self, roundi(2.07*HZ))
		if not t.check(is_instance_valid(c) and c.coat>0.0 and is_equal_approx(c.mantle_k,Tuning.f("size.max_scale")),
				label+" real elapsed time grows the mantle while waiting"):
			return
	# Fire a manually released Bolt, one physical point at a time.
	rival.symbols = ["square"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick("square")
	var how := {"symbols":["square"], "ending":"bolt", "noise":0.0, "size":0.16,
		"speed":1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size}
	var st := practised(rival, ["square"], "bolt", how, pen)
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	var point := 1
	var ticks := 0
	while true:
		ticks += 1
		var elapsed := float(ticks) / HZ
		while point < st.size() and st.times[point] <= elapsed:
			ci.look(st.points[point] - st.points[point - 1])
			point += 1
		await frames(1)
		if elapsed >= maxf(st.released_at, st.times[-1]) and point == st.size():
			break
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 6)
	if not t.check(ci.charged() and is_instance_valid(c) and c.coat>0.0 and path.shed.is_empty()
			and incoming.is_empty() and replies.is_empty() and taps.is_empty() and not notes.has("returned"),
			label+" drawing alone does not trigger retaliation"):
		return
	var ev: CastEvent = rival.charge.ev
	if denied:
		# Change immunity only AFTER the actual second hand has thrown
		# its paid Earth Bolt and that body has reached this wearer.
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
			if p.caster == enemy and p.school == "earth" and p.form == "bolt" and info.get("fighter") == wearer and info.body:
				wearer.untouchable = true)
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	var shed := await until(HZ,func(): return not incoming.is_empty() if denied else not path.shed.is_empty())
	t.check(rival.events.size()==previous+1 and rival.events.back()==ev and ev.caster==m.wizard(1)
			and ev.stroke!=null and ev.slot==enemy.slot and ev.mana_before>ev.mana_after
			and not ev.auto_fired and ev.spec.subject=="earth" and ev.spec.payload==""
			and ev.spec.form=="bolt" and ev.spec.quality==RecognitionResult.Quality.CLEAN,
			label+" opposing hand paid for its own clean Earth Bolt")
	if denied:
		var rejected: bool = wearer.untouchable and shed and incoming.size()==1 and not incoming[0].accepted
		wearer.untouchable = false
		t.check(rejected and path.casts.size()==1 and path.casts[0].release==ev
				and incoming[0].serial>=0 and path.casts[0].serial==incoming[0].serial
				and not path.touches.is_empty() and path.touches[0].serial==incoming[0].serial
				and path.touches[0].p==incoming[0].p and path.touches[0].J>0.0,
				label+" denied the exact physical contact at the body queue")
		await Kit.steps(self, 30)
		print("AN_REFUSAL ", id, " rejected=", rejected, " sheds=", path.shed.size(), " replies=", replies.size(),
				" affected=", taps.size(), " live=", is_instance_valid(c) and c.coat>0.0)
		t.check(is_instance_valid(c) and c.coat>0.0 and path.shed.is_empty() and not notes.has("shed")
				and not notes.has("returned") and path.returns.is_empty() and replies.is_empty() and taps.is_empty()
				and not witness.landed and not witness.affected and not witness.struck.has(target)
				and not debits.has(target), label+" refused blow cannot spend the coat or strike back later")
		return
	if not t.check(shed and _incoming_paid(ev,path,incoming,enemy), label+" that paid piece landed and spent the robe"):
		return
	if far:
		await Kit.steps(self, HZ)
		t.check(path.shed.size()==1 and path.shed[0].gap>4.0 and replies.is_empty() and taps.is_empty()
				and not notes.has("returned") and not witness.landed and not witness.affected and not witness.struck.has(target)
				and not debits.has(target), label+" actual distant contact, no remote return")
	else:
		var responded := await until(HZ,func(): return not taps.is_empty())
		if not t.check(responded and taps==[target] and replies.size()==1 and path.returns==[target]
				and witness.landed and witness.affected and witness.struck.has(target) and notes.get("paid_off")==enemy
				and notes.get("pressure")==target, label+" the real attacker alone received a single reply"):
			return
		var hit: Dictionary = replies[0]
		var h: HitEvent = hit.h
		var p: VoxelPart = hit.p
		var debit := float(debits.get(target,0.0))
		if not t.check(hit.f==enemy and is_instance_valid(p) and p.fighter==enemy and hit.frame>path.shed[0].frame
				and hit.accepted and hit.serial==serial and h.caster_id==wearer.slot and h.get_meta(&"pair","")==order
				and debit>0.0 and debit<=cap+0.001 and is_equal_approx(debit,h.momentum()),
				label+" same original owner and serial, queued and accepted after the trigger within the one budget"):
			return
		print("AN_HAND ",label," limb=",p.part_name," paid=",serial," attack=",hit.frame-path.shed[0].frame,
				" J=",debit," k=",notes.get("scale_hit",0.0))
		await _check_counter(id,early,enemy,wearer,tag,notes,hit,path)
		await Kit.steps(self, 29)
		t.check(path.shed.size()==1 and replies.size()==1 and taps==[target] and path.returns==[target]
				and is_equal_approx(float(debits.get(target,0.0)),debit), label+" no repeat or additional debit")
	t.check((m.casters[0] as Caster).events.size()==calls and rival.events.size()==previous+1
			and path.casts.size()==1, label+" neither hand released a second spell")


func _watch_counter(m: DuelMatch, c: Node, id: String, order: String, path: Dictionary,
		incoming: Array, replies: Array, taps: Array) -> void:
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var tag := c.get_instance_id()
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(func(ev: CastEvent, effects: Array):
		if ev.slot==enemy.slot:
			var single: bool = effects.size()==1 and is_instance_valid(effects[0])
			path.casts.append({"release":ev,"serial":effects[0].id if single else -1}))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
		if p.caster==enemy and p.school=="earth" and p.form=="bolt" and info.get("fighter")==wearer and info.body:
			path.touches.append({"serial":p.cast,"p":info.part,"J":info.J}))
	c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
	c.home.said.connect(func(who: Node, what: String):
		if who.get_instance_id()==tag:
			_read_reply(who,id,what,enemy,path))
	# The original coat can expire before a far-away rock lands.
	# Resolve the owner by id only for actual return hits.
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary):
		var out: bool = h.get_meta(&"pair","")==order
		var earth: bool = f==wearer and h.caster_id==enemy.slot and h.school=="earth" and h.momentum()>0.0
		if not out and not earth:
			return
		var hit := {"h":h,"p":p,"f":f,"frame":Engine.get_physics_frames(),"serial":-1,
			"accepted":not res.is_empty() and not res.get("blocked",false) and not res.get("stone",false)
				and not res.get("stopped",false) and not res.get("clot",false) and not res.get("cocoon",false)}
		for q: Dictionary in m.court.hits._q:
			if q.ev==h and q.f==f and q.part==p:
				hit.serial = q.cast
				break
		if earth:
			incoming.append(hit)
		if out:
			# This callback is connected after the actor, before its next
			# tick consumes the receipt. Capture the actual ticket object.
			var owner := instance_from_id(tag) as Node
			if is_instance_valid(owner):
				if id=="steel_seam":
					hit["receipt"] = owner._cuts.waiting.get(h,{})
				elif id!="bristle":
					hit["receipt"] = owner._measure_hits.waiting.get(h,{})
			replies.append(hit))


func _incoming_paid(ev: CastEvent, path: Dictionary, incoming: Array, enemy: Fighter) -> bool:
	if path.casts.size()!=1 or path.casts[0].release!=ev or path.shed.size()!=1 or incoming.is_empty():
		return false
	var first: Dictionary = incoming[0]
	var spent: Dictionary = path.shed[0]
	if not first.accepted or first.serial<0 or first.serial!=path.casts[0].serial or first.frame!=spent.frame \
			or not spent.spent or spent.slot!=enemy.slot or not is_instance_valid(first.p):
		return false
	for point: Dictionary in path.touches:
		if point.serial==first.serial and point.p==first.p and point.J>0.0:
			return true
	return false


func _read_reply(c: Node, id: String, what: String, enemy: Fighter, path: Dictionary) -> void:
	var v: Variant = c.told[what]
	var who := enemy.get_instance_id()
	var tag := c.get_instance_id()
	if what=="shed":
		var pending: Dictionary = c._razor_reply if id=="steel_seam" else c._reply
		path.shed.append({"frame":Engine.get_physics_frames(),"slot":pending.get("slot",-1),"spent":c.coat<=0.0,
			"gap":enemy.torso.global_position.distance_to(c.source.torso.global_position)})
		if id in ["bonfire","engulf"]:
			path.mantle = c.mantle_k
	if what=="returned":
		path.returns.append(v)
		if id=="bristle":
			for q: Dictionary in c.stamps:
				if q.f==enemy and q.has("tooth") and q.ready and q.paid and not q.denied:
					path.tooth = q
	if what=="sewn" and id=="steel_seam":
		for q: Dictionary in c.stitches:
			if q.f==enemy and q.p==v and not q.guard:
				path.stitch = q.p.get_meta(&"ord_steel_stitch",null)==c and q.kg>0.0 and c.iron_wet(enemy)
				path.seam = q
	if what=="scale_hit":
		if c.distance_body:
			path.field = c.changes.is_empty() and not enemy.has_meta(&"measure_owner") and is_equal_approx(float(v),float(path.mantle))
		elif c.changes.has(who):
			var step: Dictionary = c.changes[who]
			var up := Tuning.f("size.payload_step_up")
			path.bulk = step.f==enemy and step.p==enemy.torso and is_equal_approx(float(v),up) and not c.changes.has(c.source.get_instance_id()) \
				and enemy.get_meta(&"measure_owner",0)==tag and enemy.torso.get_meta(&"measure_limb_owner",0)==tag \
				and is_equal_approx(float(enemy.torso.get_meta(&"measure_bulk",0.0)),up) and Knockback.body_mass(enemy)>path.mass
	if what=="fuel" and c.embers.has(who):
		var mark: Dictionary = c.embers[who]
		var k: float = c.told.scale_hit
		var expected: float = c.cfg.heat*(Tuning.f("combo.payload_share")*float(c.load_k(k)) if c.distance_body else k*k)
		path.burn = mark.p==enemy.torso and mark.f==enemy and is_equal_approx(float(v),minf(0.78,expected)) \
			and is_equal_approx(float(mark.end)-float(c.age),Tuning.f("matter.burn_spot_s")*float(v))
	if what=="soaked" and v==enemy.torso:
		path.soak = is_instance_valid(Matter.current) and float(Matter.current.read(v).wet)>0.0
	if what=="pool" and path.has("soak"):
		path.pool = c.home.water_floor.wet_at(v) and c.flat_gap(enemy,v)<0.65
	if what=="engulfed" and v==enemy and c.shells.has(who):
		var shell: Dictionary = c.shells[who]
		path.bubble = shell.f==enemy and shell.p==enemy.torso and not shell.foot and shell.end>c.age \
			and enemy.get_meta(&"measure_globe",0)==tag
	if what=="popped" and v==who:
		path.freed = not c.shells.has(who) and not enemy.has_meta(&"measure_globe")


func _check_counter(id: String, early: bool, enemy: Fighter, wearer: Fighter, tag: int,
		notes: Dictionary, hit: Dictionary, path: Dictionary) -> void:
	var h: HitEvent = hit.h
	var p: VoxelPart = hit.p
	var who := enemy.get_instance_id()
	if id=="bristle":
		var paid: Dictionary = path.get("tooth",{})
		t.check(h.kind=="cut" and h.school=="blades" and h.has_meta(&"bristled") and h.has_meta(&"bone_safe")
				and not h.can_sever and paid.get("ticket")==h and paid.p==p and paid.f==enemy
				and notes.get("contact")==p and notes.get("pricked")==who and notes.get("depth",0.0)>0.0
				and not notes.has("spurred") and not notes.has("sewn") and not p.has_meta(&"ord_steel_stitch"),
				"Bristle pays for one tooth at the real contact, with no hidden sleeve, ridge or sever")
		return
	var q: Dictionary = hit.get("receipt",{})
	if not t.check(q.get("h")==h and q.f==enemy and q.p==p and q.landed,
			id+" the exact landed receipt left the pending queue"):
		return
	if id=="steel_seam":
		t.check(h.kind=="cut" and h.school=="blades" and h.get_meta(&"sew_owner",0)==tag
				and h.get_meta(&"razor",-1)==hit.serial and not h.can_sever and h.get_meta(&"bone_safe",false)
				and p.part_name in ["forearmL","forearmR"] and notes.get("caught")==p.part_name
				and notes.get("sewn")==p and path.get("stitch",false) and path.seam.p==p
				and not wearer.arm.L.fore.has_meta(&"ord_steel_stitch") and not wearer.arm.R.fore.has_meta(&"ord_steel_stitch"),
				"the attacking wrist now carries the conductive strip and the wearer lost both guards")
		if path.has("seam"):
			var before := p.mass
			var extra := float(path.seam.kg)
			t.check(await until(4*HZ,func(): return not p.has_meta(&"ord_steel_stitch"))
					and is_equal_approx(before-p.mass,extra),"expiry removes exactly the load added by that cut")
		return
	var variable := id in ["bonfire","engulf"]
	t.check(p==enemy.torso and h.get_meta(&"measured_cast",0)==tag and h.kind=="blunt" and h.get_meta(&"bone_safe",false)
			and notes.has("scale_hit") and not wearer.has_meta(&"measure_owner"), id+" the spent wearer cannot own the new effect")
	if variable:
		var threshold := 1.53 if id=="bonfire" else Tuning.f("combo.engulf.min_scale")
		t.check(h.school=="size" and path.get("field",false) and not notes.has("measured")
				and (float(path.mantle)<threshold if early else float(path.mantle)>threshold),
				id+" actual mantle size at contact, no body transformation")
	else:
		t.check(h.school==("fire" if id=="fuelwood" else "water") and path.get("bulk",false)
				and enemy.get_meta(&"measure_owner",0)==tag and not wearer.torso.has_meta(&"measure_bulk"),
				id+" the attacker alone has the new scale and mass lease")
	if id in ["fuelwood","bonfire"]:
		if early:
			t.check(notes.has("spark") and not notes.has("fuel") and not path.has("burn")
					and not Fire.is_burning(enemy) and not ClothLayer.burning(enemy),
					"the small return has impact without a full burn")
		else:
			t.check(path.get("burn",false) and (Fire.is_burning(enemy) or ClothLayer.burning(enemy)),
					id+" the paid torso burns for the corresponding scale")
			if id=="fuelwood":
				t.check(enemy.slow_timer>0.0 and enemy.slow_factor<1.0, "an enlarged attacker also carries a movement cost")
	else:
		t.check(notes.get("soaked")==enemy.torso and path.get("soak",false), id+" wetness belongs to the second wizard")
		if id=="waterline":
			t.check(path.get("pool",false) and not enemy.has_meta(&"measure_globe") and not notes.has("engulfed"),
					"the new body stands in a real pool with no enclosing shell")
		elif early:
			t.check(notes.has("splash") and not notes.has("engulfed") and not enemy.has_meta(&"measure_globe"),
					"an early splash cannot borrow the later shell")
		else:
			t.check(path.get("bubble",false) and enemy.get_meta(&"measure_globe",0)==tag,
					"the charged globe surrounds the actual attacker's upper body")
			t.check(await until(2*HZ,func(): return path.has("freed")) and path.freed and path.get("pool",false)
					and not enemy.has_meta(&"measure_globe"),"that shell opens into water and gives the wearer no second reply")
	if not variable:
		t.check(await until(3*HZ,func(): return notes.get("restored")==who)
				and not enemy.has_meta(&"measure_owner") and not enemy.torso.has_meta(&"measure_bulk")
				and is_equal_approx(Knockback.body_mass(enemy),float(path.mass)), id+" ordinary body mass restored after the paid lease")

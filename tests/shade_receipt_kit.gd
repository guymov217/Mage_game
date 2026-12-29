extends "res://tests/pair_robe_kit.gd"
## Same shot through a real queue in either state. Story witnesses watch
## the real impact first, then change allegiance during the gap before
## the optional effect. A later receiver must never inherit the wound.
const ShadowQueue := preload("res://tests/test_pairs_at_provenance.gd")
const ShadowMark := preload("res://scripts/duel/pairs/payoff.gd")


func _listen(home: Node,uid: int) -> Array:
	var marks := []
	home.child_entered_tree.connect(func(child: Node):
		var effect := child as ShadowMark
		if effect != null and is_instance_valid(effect.f) and effect.f.get_instance_id()==uid:
			marks.append({"part":effect.origin_part.get_instance_id() if is_instance_valid(effect.origin_part) else 0,
				"at":effect.impact_at()}))
	return marks


func _same_mark(marks: Array,part: int,point: Vector3) -> bool:
	return marks.size()==1 and marks[0].part==part and point.is_finite() and marks[0].at.distance_to(point)<0.001


func _no_shadow_rider(id: String,notes: Dictionary,f: Fighter) -> void:
	for key: String in ["pressure","paid_off","returned","reaching","ankle","nick","sown","brim","night_skin","darkened","band"]:
		t.check(not notes.has(key),id+" no denied "+key)
	t.check(not f.has_meta(&"pair_blind") and not f.has_meta(&"blind_ribbon") and not f.has_meta(&"ord_dark_bleed"),
		id+" refused body carries no timed penalty")


func _shadow_duel(id: String,refuse: bool) -> void:
	var m := await duel({"foe":"still"})
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	var uid := f.get_instance_id()
	var me := m.wizard(0).f
	var home := pairs_of(m)
	var probe := ShadowQueue.ATRefusal.new()
	probe.hits=m.court.hits
	probe.target=f
	probe.caster_slot=me.slot
	probe.order=GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	probe.refuse=refuse
	probe.process_physics_priority=probe.hits.process_physics_priority-1
	m.court.add_child(probe)
	probe.hits.landed.connect(probe.read)
	var marks := _listen(home,uid)
	var w := _watch_sweep(home,m.casters[0],f,id,"bolt")
	var trace := {}
	probe.hits.landed.connect(func(h: HitEvent,victim: Fighter,p: VoxelPart,result: Dictionary):
		if h==probe.wound and victim==f and p==probe.section:
			trace["part"]=p.get_instance_id()
			trace["at"]=result.get("contact_point",h.point)
			trace["early"]=w.affected or not marks.is_empty()
			trace["damage"]=result.get("dmg",0.0))
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if not _paid_sweep(w,m.casters[0],c,id) or not t.check(_story_receipt(c,id,"bolt") and not c.ev.auto_fired,id+" one paid Bolt"):
		f.untouchable=false
		await Kit.close(self,m)
		return
	var serial: int=c.cast_id
	var notes: Dictionary=c.told
	var replies := []
	c.body_affected.connect(func(who: Fighter):replies.append(who.get_instance_id()))
	var ready := await until(3*HZ,func():return not trace.is_empty())
	f.untouchable=false
	if t.check(ready and probe.landed==1 and probe.blocked==refuse and probe.serial==serial and w.struck.has(uid)
			and not trace.early,id+" registered physical wound, no premature effect"):
		await Kit.steps(self,HZ)
		if refuse:
			t.check(replies.is_empty() and marks.is_empty() and not w.affected and float(trace.damage)==0.0,
				id+" immune body declined this wound")
			_no_shadow_rider(id,notes,f)
			t.check(not m.wizard(1).has_meta(&"dark_wand"),id+" immunity preserves wand light")
		else:
			t.check(replies==[uid] and w.affected and w.landed and notes.get("pressure")==uid and notes.get("paid_off")==f
					and _same_mark(marks,trace.part,trace.at),id+" exact accepted part and point, one response")
		t.eq(probe.landed,1,id+" the same reserve cannot settle twice")
	await Kit.close(self,m)


func _shadow_story(id: String,switch_side: bool) -> void:
	var d := await room("alchemy_toad")
	d.caster.draw_then_aim=true
	var a: Creature=d.active[0]
	var uid := a.get_instance_id()
	var home := pairs_in(d)
	var w := _watch_sweep(home,d.caster,a,id,"bolt")
	var marks := _listen(home,uid)
	var hits := []
	var strikes := []
	var replies := []
	var me := d.wizard.f
	d.impact_landed.connect(func(h: HitEvent,who: Creature,p: VoxelPart,answer: Dictionary,trial: int):
		if who==a and trial>0 and trial==w.trial and is_instance_valid(p) and p.fighter==a:
			hits.append({"part":p.get_instance_id(),"at":h.point,"loss":answer.get("dmg",0.0),
				"early":not replies.is_empty() or w.affected or not marks.is_empty()})
			if switch_side:
				who.memory["summoner"]=me.slot)
	var c := await cast_at(d,a,BOOK[id])
	if not _paid_sweep(w,d.caster,c,id) or not t.check(_story_receipt(c,id,"bolt") and not c.ev.auto_fired
			and w.trial>0 and d.projectiles.event_for(w.trial)==c.ev,id+" paid story launch"):
		await shut(d)
		return
	var notes: Dictionary=c.told
	var serial: int=c.cast_id
	var owner := c.get_instance_id()
	c.body_affected.connect(func(who: Fighter):replies.append(who.get_instance_id()))
	d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece,hit: Dictionary):
		if piece.cast!=serial or piece.caster!=me or not hit.get("first",false):
			return
		var shot := instance_from_id(owner) as Node
		var limb: VoxelPart=hit.get("part")
		if not is_instance_valid(shot) or piece.get_meta(&"unique_pair",null)!=shot or hit.get("fighter")!=a or not is_instance_valid(limb) or limb.fighter!=a:
			return
		var pending: Dictionary=shot._measure_hits.waiting if id=="dusk_moss" else shot._wisp_hits.waiting
		for event: HitEvent in pending.keys():
			var q: Dictionary=pending[event]
			if q.f==a and q.p==limb and event.caster_id==me.slot and event.point.is_equal_approx(hit.at) and event.has_meta(&"forge_arrival"):
				strikes.append({"stamp":event.get_meta(&"forge_arrival"),"at":hit.at}))
	var arrived := await until(2*HZ,func():return not hits.is_empty())
	await Kit.steps(self,HZ/2)
	if t.check(arrived and hits.size()==1 and strikes.size()==1 and is_instance_valid(a) and a.alive
			and w.struck.has(uid) and not hits[0].early and float(hits[0].loss)>0.0 and a.visual.cell_count()<w.before,
			id+" actual paid wound first, with no secondary effect in the queue"):
		var stamp: Dictionary=strikes[0].stamp
		var impact: Dictionary=hits[0]
		t.check(stamp.target==uid and stamp.trial==w.trial and stamp.status==1 and is_instance_valid(stamp.get("receiver"))
				and stamp.receiver.get_instance_id()==impact.part and impact.at.is_equal_approx(strikes[0].at),id+" one swept surface, same campaign receiver")
		if switch_side:
			t.check(a.memory.get("summoner",-1)==me.slot and not w.affected and marks.is_empty() and replies.is_empty(),
				id+" an ally at settlement must not receive a hostile rider")
			_no_shadow_rider(id,notes,a)
		else:
			t.check(replies==[uid] and _sweep_loss(w,a) and notes.get("pressure")==uid and notes.get("paid_off")==a
					and _same_mark(marks,impact.part,impact.at),id+" one accepted body response tied to actual damage")
			if id=="dusk_moss":
				t.eq(notes.get("sown"),uid,"only the struck target carries the seed")
			elif id in ["dark_wand","blind_ribbon"]:
				t.eq(notes.get("night_skin"),uid,"the night band followed this receiver")
	if switch_side and is_instance_valid(a):
		a.memory.erase("summoner")
	await shut(d)

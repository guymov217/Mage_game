extends "res://scripts/duel/pairs/prism_fire.gd"
## Fuel is never bent in flight. An actual soak stops even the body.
## The trap stores its tariff, not an actor, until a foot crosses.
var ash_trap := {}
var lit_at := -1.0
var grabs := 0
var last_holder := 0
var full_budget := 0.0
var next_grab := 0.0
var scorch_from := 0.0


func start() -> void:
	_setup()
	if ticket.is_empty():
		retire()
		return
	if spec.form=="rune":
		var at := ground(ev.lock_point+UP*0.16)
		if not at.is_finite() or home.soaked(at):
			retire()
			return
		ash_trap = {"at":at,"arm":age+float(cfg.arm_s),"r":spec.radius_m}
		set_meta(&"banked_fuel",ash_trap)
		note("banked",at)
		end_at = age+spec.duration_s
		return
	if spec.form=="imbue":
		full_budget = minf(float(home.room.limits().max_J),budget*boost)
		budget = full_budget/(boost*int(cfg.grabs))
	super()
	if spec.form=="imbue" and full_budget>0.0:
		budget = full_budget


func _trigger(f: Fighter) -> void:
	var card := FireDie.draw(ticket.band,cfg,ticket.serial,ticket.roll_seed,true,1)
	if card.is_empty():
		retire()
		return
	ticket.tickets = [card]
	card_id = card.id
	hint = card.hint
	lit_at = age+float(cfg.warning_s)
	scorch_from = age
	note("tell",hint)
	note("stepped",f)
	cue("prism_split",ash_trap.at)


func _light() -> void:
	var at: Vector3 = ash_trap.at
	ash_trap.clear()
	super.start()
	if not retired and not trap.is_empty():
		trap.arm = actor.age
		# Never follow the stepper. A quick retreat leaves a live trap.
		note("charred",at)


func _refresh() -> bool:
	var allowed := []
	for id: String in FireDie.available(home,source,spec.form,true):
		if float(FireDie.tariff(FireDie.order(id,true),true).total)<=float(ticket.price.total):
			allowed.append(id)
	if allowed.size()>1:
		allowed.erase(card_id)
	var card := FireDie.draw(allowed,cfg,ticket.serial,ticket.roll_seed,true,grabs+1)
	if card.is_empty():
		return false
	for child: Node in _live_plays():
		_erase_shot(child)
		child.retire()
	plays.clear()
	roll_ids.clear()
	fixed = false
	card_id = card.id
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	if card_id=="fire":
		boost = maxf(boost,Tuning.f("combo.double_power"))
	hint = card.hint
	ticket.tickets = [card]
	scorch_from = age
	note("tell",hint)
	# Remaining grips spend the original fixed share. Never compound
	# a second Chaos boost or change the price after the first contact.
	budget = full_budget/float(cfg.grabs)
	_play(card,0,1)
	budget = full_budget
	if not is_instance_valid(actor) or actor.retired:
		return false
	settled = card.order
	note("rolled",settled)
	note("reveal",actor.spec.name)
	spec.name = "Chaos: "+actor.spec.name
	_keep_identity()
	return true


func _grip() -> void:
	if age>=spec.duration_s or grabs>=int(cfg.grabs):
		return
	var f := source.grabbed_by as Fighter
	if not is_instance_valid(f):
		last_holder = 0
		return
	if f.get_instance_id()==last_holder or age<next_grab or not home.can_hit(f) or not is_instance_valid(f.torso):
		return
	last_holder = f.get_instance_id()
	if f==source or (not f is Creature and friend(f)) or FireDie.soaked(f):
		return
	if grabs==0 and is_instance_valid(actor) and not actor.retired and coat>0.0:
		# The dry coat was paid at release. Its first grip spends that
		# same card, not an extra charge on top of its ordinary reply.
		scorch_from = age
	else:
		if grabs==0:
			grabs = 1
		if grabs>=int(cfg.grabs) or not _refresh():
			return
	grabs += 1
	next_grab = age+float(cfg.cool_s)
	note("grabs",grabs)
	# Feed the native coat a real grip direction. This is a contact
	# notification only. It never enters the damage queue as a blow.
	var h := HitEvent.new()
	h.caster_id = f.slot
	h.point = source.torso.global_position
	h.velocity = f.torso.global_position.direction_to(h.point)
	h.school = "chaos"
	if f is Creature:
		h.set_meta(&"attacking_creature",f)
	if actor.has_meta(&"fuel_coat"):
		var react: Callable = actor.get_meta(&"fuel_coat")
		if react.is_valid():
			react.call(h,source.torso)
	elif actor.has_method(&"_coat_struck"):
		actor._coat_struck(h,source,source.torso,{})
		if actor.coat is Dictionary and not actor.coat.is_empty():
			actor.coat.left = 0


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not ash_trap.is_empty():
		if age>=spec.duration_s or home.soaked(ash_trap.at):
			retire()
			return
		if lit_at>=0.0:
			if age>=lit_at:
				_light()
		elif age>=float(ash_trap.arm):
			for f: Fighter in others():
				if f.in_air() or DuelDodge.passing(f) or flat_gap(f,ash_trap.at)>float(ash_trap.r) or (not f is Creature and friend(f)):
					continue
				if sees(ash_trap.at+UP*0.15,f.torso.global_position):
					_trigger(f)
					break
	elif spec.form=="imbue":
		_grip()


func over() -> bool:
	if not retired and not ash_trap.is_empty():
		return false
	if not retired and spec.form=="imbue" and age<spec.duration_s and grabs<int(cfg.grabs):
		return false
	return super()


func _waiting(at: Vector3,r: float) -> bool:
	return not ash_trap.is_empty() and at.distance_to(ash_trap.at)<=r+float(ash_trap.r)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="time" and _waiting(at,r):
		note("rewound",at)
		retire()
		return
	super(school,at,r,energy,from_)


func water(at: Vector3,r: float) -> void:
	if retired:
		return
	if _waiting(at,r) or (spec.form=="imbue" and is_instance_valid(source) and brushes(source,at,r)!=null):
		note("smothered",at)
		retire()
		return
	for child: Node in _live_plays():
		if _hit_roll(child,at,r):
			note("smothered",at)
			cue("steam_hiss",at)
			retire()
			return
	super(at,r)


func retire() -> void:
	ash_trap.clear()
	end_at = age+float(cfg.fade_s)
	super()


func _cinder(out: Array,from: Vector3,to: Vector3,tint: Color,k: float) -> void:
	var side := flat_aim().cross(UP)
	var previous := from
	for i in range(1,17):
		var u := i/16.0
		var at := from.lerp(to,u)+side*sin(u*PI*3.0)*0.049
		var front := clampf((k-u)*12.0,0.0,1.0)
		var glow := 1.0-absf(front*2.0-1.0)
		Etch.line(out,previous,at,0.046+(i%3)*0.012,PINK.lerp(tint,front).lerp(AMBER,glow),0.73)
		if absf(k-u)<0.094:
			Etch.line(out,at,at+UP*(0.098+0.035*(i%3)),0.049,WICK,1.14)
		previous = at


func _marks(out: Array) -> void:
	if retired:
		return
	var tint := Die.color(card_id if fixed else hint) if not hint.is_empty() else PINK
	var k := smoothstep(0.0,float(cfg.char_s),age-scorch_from)
	if not ash_trap.is_empty():
		for j in 5:
			var v := flat_aim().rotated(UP,j*TAU/5.0)
			var base: Vector3 = ash_trap.at+UP*0.061
			_cinder(out,base+v*0.53,base+v.rotated(UP,0.79)*0.16,tint,k)
		return
	super(out)
	if age-scorch_from<float(cfg.mark_s):
		_cinder(out,ev.tip,ev.tip+ev.aim_dir*1.37,tint,k)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.caster==source and p.cast==cast_id:
			_cinder(out,p.pos-p.vel.normalized()*0.86,p.pos,tint,k)

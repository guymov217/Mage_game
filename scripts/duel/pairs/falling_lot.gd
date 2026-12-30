extends "res://scripts/duel/pairs/last_colour.gd"
## The ending places the warnings. Each accepted column releases one
## native body from its true ceiling. The timer never calls blow().
const Timing := preload("res://scripts/duel/pairs/lot_clock.gd")
var watch: Timing
var site := {}
var ceiling := Vector3.INF
var divisor := 1
var paid_indices := {}


func start() -> void:
	_setup()
	if not _valid_ticket():
		note("invalid_ticket")
		retire()
		return
	budget = minf(float(home.room.limits().max_J),budget*boost)
	awake = true
	settled = ticket.tickets[0].order
	note("pool_size",ticket.count)
	note("paid_orders",1)
	note("rolled",settled)
	var focus := SpellSpec.new()
	for field: String in spec.to_dict():
		focus.set(field,spec.get(field))
	focus.subject = "gravity"
	focus.payload = "chaos"
	watch = Timing.new()
	watch.host_roll = self
	watch.home = home
	watch.source = source
	watch.court = court
	watch.duel = duel
	watch.spec = focus
	watch.ev = super._event(focus,0,1)
	watch.cfg = cfg
	watch.budget = budget
	watch.trial_id = trial_id
	watch.cast_id = cast_id
	watch.rng = VfxSeed.rng(cast_id,"gravity.clock",home.room.seed_of())
	watch.blocked = blocked
	watch.struck = struck
	watch.told = told
	actor = watch
	add_child(watch)
	watch.start()


func warnings() -> Array:
	var out := []
	if not is_instance_valid(watch) or watch.retired:
		return out
	for q: Dictionary in watch.marks:
		if q.lifted or watch.age>=float(q.due):
			continue
		var left := float(q.due)-watch.age
		var spent := watch.age-float(q.born)
		out.append({"at":q.at,"r":float(q.r),"left":left,"spent":spent,"u":clampf(spent/maxf(0.01,spent+left),0.0,1.0)})
	return out


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.form = "bolt"
	rolled.copies = 1
	rolled.power /= float(divisor)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var draw := super(rolled,index,total)
	draw.tip = ceiling
	draw.lock_point = site.at+UP*0.61
	draw.aim_dir = ceiling.direction_to(draw.lock_point)
	draw.aim_fn = Callable()
	draw.set_meta(&"ord_drop_anchor",site.at)
	return draw


func deliver(q: Dictionary,high: Vector3,total: int,prey: int) -> void:
	if retired or not is_instance_valid(watch) or watch.retired or paid_indices.has(q.order_index) or not is_instance_valid(source) or not source.alive or not home.live():
		return
	var card: Dictionary = ticket.tickets[0]
	paid_indices[q.order_index] = true
	if card.id=="beasts" and not Cards.RoomSeats.summon_space(home,source):
		note("full")
		return
	if not high.is_finite() or not sees(high,q.at+UP*0.07):
		return
	var old := plays.size()
	divisor = maxi(1,total)
	site = q
	ceiling = high
	_play(card,int(q.order_index),divisor)
	if plays.size()==old:
		return
	var child: Node = plays.back()
	if "birds" in child:
		for bird: Variant in child.birds:
			if is_instance_valid(bird):
				bird.prey = prey if prey!=0 else -1
	if "thrown" in child:
		for p: SolidPieces.Piece in child.thrown:
			if p.caster==source and p.cast==cast_id:
				p.set_meta(&"ord_lot_body",card.id)
	_keep_identity()
	note("orders",roll_ids.duplicate())
	note("ceiling",high)
	note("landed",q.at)


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in warnings():
		if not shown and q.spent>=Tuning.f("combo.chaos.gravity_reveal_s"):
			shown = true
			note("true_colour",ticket.tickets[0].id)
			note("warning_left",q.left)
			cue("charge_hum_rise",q.at)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or energy<=0.0:
		return
	if is_instance_valid(watch) and not watch.retired:
		if school=="levitation":
			watch.felt(school,at,r,energy,from_)
		elif school=="time":
			for q: Dictionary in watch.marks.duplicate():
				var near_ := Geometry3D.get_closest_point_to_segment(at,q.at+UP*0.06,q.at+UP*float(cfg.drop_m))
				if near_.distance_to(at)<=r+float(q.r) and sees(near_,at):
					watch.marks.erase(q)
					marker = q.at
					note("rewound",q.at)
					cue("bubble_pop",at)
			if watch.marks.is_empty() and told.has("rewound") and plays.is_empty():
				retire()
				return
	super(school,at,r,energy,from_)


func unmake(_at: Vector3,_r: float) -> void:
	# A Chaos body cannot be deflected as an ordinary alchemy shot.
	pass


func hazard(at: Vector3) -> Vector3:
	if is_instance_valid(watch) and not watch.retired:
		var point := watch.hazard(at)
		if point.is_finite():
			return point
	return super(at)


func over() -> bool:
	if is_instance_valid(watch) and not watch.is_queued_for_deletion() and not watch.retired:
		return false
	return super()


func retire() -> void:
	if is_instance_valid(watch) and not watch.retired:
		watch.retire()
	super()


func paint(out: Array) -> void:
	if is_instance_valid(watch) and not watch.retired:
		watch.paint(out)
	super(out)


func _marks(out: Array) -> void:
	super(out)
	if retired or ticket.is_empty():
		return
	for q: Dictionary in warnings():
		var high: Vector3 = q.at+UP*float(cfg.drop_m)
		var tint := Die.color(ticket.tickets[0].id if shown else hint)
		for i in 8:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/8.0)
			var outer := high+d*(0.61-0.22*float(q.u))
			Etch.line(out,outer,outer-d*0.23-UP*0.17,0.086,tint,0.93)
			out.append(VoxelShape.cube(outer,0.111,PINK,0.66))

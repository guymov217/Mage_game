extends "res://scripts/duel/pairs/night_draw.gd"
## Paid Chaos drawing. The native ordered actors own the physical
## spell, the ward checks and the same source/trial. No second cast.
const Lots := preload("res://scripts/duel/pairs/grave_lots.gd")
const Bone := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var plays := []
var roll_ids := []
var cleared := {}


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Lots.TICKET,{})
	if ticket.is_empty():
		ticket = Lots.deal(home,spec,source,ev.lock_point,cast_id)
	if ticket.is_empty():
		return
	hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var color := PINK if hint.is_empty() else Die.color(hint)
	return {"chunks":[Bone.Hands.IVORY,color,PINK],"sparks":[color,PINK],"light":color,"n":13}


func start() -> void:
	_setup()
	if ticket.is_empty():
		retire()
		return
	budget = minf(float(home.room.limits().max_J),budget*boost)
	var cards: Array = ticket.tickets
	note("stock",ticket.stock)
	note("pool_size",ticket.count)
	note("paid_orders",cards.size())
	for i: int in cards.size():
		_play(cards[i],i,cards.size())
	if plays.is_empty():
		retire()
		return
	awake = true
	settled = roll_ids[0]
	note("rolled",settled)
	note("orders",roll_ids.duplicate())
	_keep_identity()


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	if total==1:
		return ev
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	if spec.form=="raise":
		# Two independently armed sites instead of overlapping both
		# frames on one spot. The guards still need real stock there.
		var side := flat_aim().cross(UP)
		var at := ground(ev.lock_point+side*float(cfg.split_m)*(index-0.5)+UP*0.24)
		if at.is_finite() and sees(ev.tip,at+UP*0.58):
			draw.lock_point = at
	return draw


func _play(card: Dictionary,index: int,total: int) -> void:
	var id: String = card.id
	if retired or id=="chaos" or not is_instance_valid(source) or not source.alive:
		return
	var rolled := _actual(id)
	var key := rolled.subject+"+"+rolled.payload
	var row: Dictionary = home.table().get(key,{})
	if key=="sound+sound" and row.is_empty() and spec.subject+"+"+spec.payload in ["chaos+sound","sound+chaos"]:
		var tone_die: Variant = load("res://scripts/duel/pairs/tone_lots.gd")
		row = tone_die.row(home.table(),key)
	if key=="psychic+psychic" and row.is_empty() and spec.subject+"+"+spec.payload in ["chaos+psychic","psychic+chaos"]:
		var mind_die: Variant = load("res://scripts/duel/pairs/mind_lots.gd")
		row = mind_die.row(home.table(),key)
	if key=="nature+nature" and row.is_empty() and spec.subject=="chaos" and spec.payload=="nature":
		var meadow: Variant = load("res://scripts/duel/pairs/soil_lots.gd")
		row = meadow.row(home.table(),key)
	if key=="illusion+illusion" and row.is_empty() and spec.subject+"+"+spec.payload in ["chaos+illusion","illusion+chaos"]:
		var mirror_die: Variant = load("res://scripts/duel/pairs/mirror_lots.gd")
		row = mirror_die.row(home.table(),key)
	if key=="blades+blades" and row.is_empty() and spec.subject+"+"+spec.payload in ["blades+chaos","chaos+blades"]:
		var blade_die: Variant = load("res://scripts/duel/pairs/blades_lots.gd")
		row = blade_die.row(home.table(),key)
	if key=="earth+earth" and row.is_empty() and spec.subject+"+"+spec.payload in ["earth+chaos","chaos+earth"]:
		var rock_die: Variant = load("res://scripts/duel/pairs/earth_lots.gd")
		row = rock_die.row(home.table(),key)
	if key=="fire+fire" and row.is_empty() and spec.subject+"+"+spec.payload in ["fire+chaos","chaos+fire"]:
		var fire_die: Variant = load("res://scripts/duel/pairs/fire_lots.gd")
		row = fire_die.row(home.table(),key)
	if row.is_empty() or key!=card.order or spec.form not in row.forms:
		return
	var child: Node = load(row.script).new()
	child.home = home
	child.ev = _event(rolled,index,total)
	child.spec = rolled
	child.source = source
	child.court = court
	child.duel = duel
	child.cfg = Tuning.value(row.tuning).duplicate(true)
	child.budget = budget/total
	child.share = Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id = trial_id
	child.cast_id = cast_id
	child.rng = VfxSeed.rng(cast_id,"grave.outcome."+str(index),home.room.seed_of())
	child.struck = struck
	child.blocked = blocked
	child.set_meta(&"rolled_receipt",spec.subject+"+"+spec.payload)
	child.set_meta(&"grave_index",index)
	if spec.subject=="chaos" and spec.payload=="beasts" and ticket.stock==0:
		child.set_meta(&"direct_fang",{})
	child.body_affected.connect(_landed)
	if plays.is_empty():
		actor = child
		child.told = told
		child.tree_exiting.connect(_finished)
	plays.append(child)
	roll_ids.append(key)
	add_child(child)
	child.start()


func _live_plays() -> Array:
	return plays.filter(func(c):return is_instance_valid(c) and not c.retired and not c.is_queued_for_deletion())


func _keep_identity() -> void:
	if not caster_first:
		return
	for child: Node in _live_plays():
		if not ("thrown" in child):
			continue
		for p: SolidPieces.Piece in child.thrown:
			if p.in_flight() and p.cast==cast_id and p.caster==source and not p.has_meta(&"grave_body"):
				p.set_meta(&"grave_body",p.school)
				p.school = "chaos"


func step(_dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	_keep_identity()
	for child: Node in _live_plays():
		if child.has_meta(&"field_landed"):
			set_meta(&"field_landed",true)
		if child.told.has("ward") and not told.has("ward"):
			note("ward")
		if not is_instance_valid(actor) or actor.retired:
			actor = child


func _owned(c: Node) -> Array:
	var found := []
	for item: Node in court.get_children():
		if item.is_queued_for_deletion() or not item is Node3D or item.get_meta(&"raised_by",0)!=source.get_instance_id():
			continue
		for link: String in ["pair","cast","owner_cast","caster"]:
			if link in item and item.get(link)==c:
				found.append(item)
				break
	return found


func _hit_roll(c: Node,at: Vector3,r: float) -> bool:
	for body: Node3D in _owned(c):
		if body.global_position.distance_to(at)<=r+0.62 or (body.global_position+UP*1.1).distance_to(at)<=r+0.61:
			return true
	if c==actor and _matches(at,r):
		return true
	if "thrown" in c:
		for p: SolidPieces.Piece in c.thrown:
			if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
				return true
	for key: String in ["fields","marks","posts","pops"]:
		if key in c and c.get(key) is Array:
			for q: Variant in c.get(key):
				if q is Vector3 and q.distance_to(at)<=r+0.38:
					return true
				if q is Dictionary and q.get("at") is Vector3 and q.at.distance_to(at)<=r+float(q.get("r",0.39)):
					return true
	return age<float(cfg.settle_s) and c.ev.tip.distance_to(at)<=r+0.27


func _erase_shot(c: Node) -> void:
	if not ("thrown" in c):
		return
	for p: SolidPieces.Piece in c.thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			p.state = SolidPieces.GONE


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or not is_instance_valid(source):
		return
	for child: Node in _live_plays():
		if school=="time" and _hit_roll(child,at,r):
			marker = at
			end_at = age+float(cfg.fade_s)
			cleared[child.get_instance_id()] = true
			_erase_shot(child)
			child.retire()
			cue("bubble_pop",at)
			note("rewound",at)
		else:
			child.felt(school,at,r,energy,from_)
	if school=="time" and not cleared.is_empty() and _live_plays().is_empty():
		retire()


func _forward(method: StringName,args: Array) -> void:
	if not retired:
		for c: Node in _live_plays():
			if c.has_method(method):
				c.callv(method,args)


func water(at: Vector3,r: float) -> void: _forward(&"water",[at,r])
func cold(at: Vector3,r: float) -> void: _forward(&"cold",[at,r])
func flame(at: Vector3,r: float) -> void: _forward(&"flame",[at,r])
func blade(a: Vector3,b: Vector3,r: float) -> void: _forward(&"blade",[a,b,r])
func arcane(at: Vector3,r: float) -> void: _forward(&"arcane",[at,r])
func shade(at: Vector3,r: float) -> void: _forward(&"shade",[at,r])
func gust(at: Vector3,r: float) -> void: _forward(&"gust",[at,r])
func shatter(at: Vector3,r: float) -> void: _forward(&"shatter",[at,r])
func spark(at: Vector3,r: float) -> void: _forward(&"spark",[at,r])
func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void: _forward(&"lit_segment",[a,b,width,skin])
func bloom_cut(a: Vector3,b: Vector3,r: float,seat: int) -> void: _forward(&"bloom_cut",[a,b,r,seat])
func bone_blow(at: Vector3,r: float,power: float) -> void: _forward(&"bone_blow",[at,r,power])
func unmake(at: Vector3,r: float) -> void: _forward(&"unmake",[at,r])


func retire() -> void:
	if retired:
		return
	for child: Node in _live_plays():
		_erase_shot(child)
		if child!=actor:
			child.retire()
	super()


func over() -> bool:
	for child: Variant in plays:
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			return false
	return age>end_at


func paint(out: Array) -> void:
	for c: Node in _live_plays():
		if c.has_method("paint"):
			c.paint(out)
	_marks(out)


func _marks(out: Array) -> void:
	if ticket.is_empty() or not is_instance_valid(source):
		return
	var t := 0.0 if quiet else age
	var scene := clampf(age/float(cfg.settle_s),0.0,1.0)
	var side := flat_aim().cross(UP)
	for c: Node in _live_plays():
		var index := int(c.get_meta(&"grave_index",0))
		var card: Dictionary = ticket.tickets[index]
		var ink := Die.color(card.hint)
		var settled_ink := Die.color(card.id)
		var center: Vector3 = ev.tip+side*0.31*(index-0.5*(ticket.tickets.size()-1))
		if age<float(cfg.mark_s):
			for i in 15:
				var k := i/14.0
				var tint := ink.lerp(settled_ink,scene)
				var radial := side*cos(t*7+TAU*k)+UP*sin(t*7+TAU*k)
				var piece := center+ev.aim_dir*(0.19+scene*1.43+k*0.48)+radial*(0.07+k*0.13)
				piece += Vector3.DOWN*scene*scene*k*(0.72 if caster_first else 0.19)
				out.append(VoxelShape.cube(piece,0.071,tint if i%3 else PINK,0.91))
		for body: Node3D in _owned(c):
			if not ("face" in body):
				continue
			var d: Vector3 = body.face
			var k := float(body.get("growth")) if "growth" in body else 1.0
			if k<0.001:
				continue
			var right := d.cross(UP)
			for sign_: float in [-1.0,1.0]:
				for j in 3:
					var joint := body.global_position+k*(right*sign_*(0.18+0.113*j)+UP*(0.46+0.39*j))
					var spin := 7.7*t+sign_*j
					var offset := right*cos(spin)*0.089+UP*sin(spin)*0.086
					out.append(VoxelShape.cube(joint,0.109*k,settled_ink,1.09))
					out.append(VoxelShape.cube(joint+offset,0.059*k,PINK,0.94))

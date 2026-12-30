extends "res://scripts/duel/pairs/lucky_prop.gd"
## Re-roll the furniture, not the caller. The cheap part of a shift is
## reserved before the initial native launch. It never buys another hand.
const Hand := preload("res://scripts/duel/pairs/shift_hand.gd")
var hand: Hand
var requested := false


func _play(card: Dictionary,index: int,total: int) -> void:
	var gross := budget
	budget *= 1.0-float(cfg.reserve)
	super(card,index,total)
	budget = gross


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.power *= 1.0-float(cfg.reserve)
	return rolled


func start() -> void:
	court.hits.landed.connect(_shift_receipt)
	super()
	if retired or not is_instance_valid(actor) or actor.retired:
		return
	hand = Hand.new()
	hand.home = home
	hand.ev = ev
	hand.spec = spec
	hand.source = source
	hand.court = court
	hand.duel = duel
	hand.cfg = cfg
	hand.budget = budget*float(cfg.reserve)
	hand.share = share
	hand.cast_id = cast_id
	hand.trial_id = trial_id
	hand.struck = struck
	hand.blocked = blocked
	hand.told = told
	hand.rng = VfxSeed.rng(cast_id,"prop.hand",home.room.seed_of())
	hand.set_meta(&"rolled_arrival",true)
	hand.set_meta(&"rolled_receipt","chaos+animation")
	add_child(hand)
	hand.bind(self)
	_watch()


func _watch() -> void:
	if not is_instance_valid(hand) or hand.retired:
		return
	for c: Node in _live_plays():
		for b: Node3D in _owned(c):
			hand.track(b)
	if requested and hand.sealed.is_empty():
		requested = false
		if not told.has("ward") and not told.has("seized") and not told.has("woke") and not told.has("lifted"):
			hand.pending = true


func _landed(f: Fighter) -> void:
	super(f)
	# Creatures settle immediately through their own trial path. Player
	# impact feedback precedes the armour resolver and cannot buy a spare.
	if not retired and f is Creature and Garden.opponent(self,f) and trial_id>0 and f.last_spell_id==trial_id and not f.reactor().guarded() and home.room.yields(f)>0.0:
		requested = true


func _shift_receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not home.live() or not is_instance_valid(source) or h.caster_id!=source.slot or h.get_meta(&"ord_shift_cast",-1)!=cast_id:
		return
	if not is_instance_valid(p) or p.fighter!=f or f is Creature or not Garden.opponent(self,f):
		return
	if res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false) or res.get("stone",false):
		return
	requested = true


func step(dt: float) -> void:
	super(dt)
	if not retired:
		_watch()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if is_instance_valid(hand) and not hand.retired:
		hand.felt(school,at,r,energy,from)
	super(school,at,r,energy,from)


func over() -> bool:
	return super() and (not is_instance_valid(hand) or hand.retired)


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_shift_receipt):
		court.hits.landed.disconnect(_shift_receipt)
	if is_instance_valid(hand) and not hand.retired:
		hand.retire()
	super()


func _marks(out: Array) -> void:
	if not retired and spec.form=="beam":
		for gleam_play: Node in _live_plays():
			if not "held" in gleam_play or float(gleam_play.get("held"))<0.0:
				continue
			for gleam_key: String in ["jet","strand","ray"]:
				if not gleam_key in gleam_play:
					continue
				var gleam_path: Variant = gleam_play.get(gleam_key)
				if not gleam_path is Dictionary or not gleam_path.get("from") is Vector3 or not gleam_path.get("to") is Vector3 or not gleam_path.get("hit",{}) is Dictionary or gleam_path.has("turn"):
					continue
				var gleam_from: Vector3 = gleam_path.from
				var gleam_to: Vector3 = gleam_path.to
				var gleam_axis := gleam_from.direction_to(gleam_to)
				var gleam_span := gleam_from.distance_to(gleam_to)
				var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
				var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
				var gleam_phase := 0.0 if quiet else age*2.81
				for facet_ix: int in gleam_steps:
					var facet_u := (facet_ix+0.5)/float(gleam_steps)
					var facet_lit := fposmod(facet_u*6.0-gleam_phase,1.0)<0.21
					var facet_p := gleam_from.lerp(gleam_to,facet_u)
					out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("ffddbb") if facet_lit else Color("b376ee"),1.39 if facet_lit else 0.81))
				# A stopped ray folds back against the pane. Open air gets no impact burst.
				var gleam_hit: Dictionary = gleam_path.get("hit",{})
				if gleam_hit.get("ward",false) and gleam_span>0.24:
					for fold_side: int in [-1,1]:
						for fold_ix: int in 4:
							var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
							out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
				break
	if is_instance_valid(hand) and not hand.retired:
		for spin_clock: Dictionary in hand.clocks.values():
			if not is_instance_valid(spin_clock.b) or not hand._ours(spin_clock.b):
				continue
			var spin_at: Vector3 = spin_clock.b.global_position
			var spin_tint := Die.color(spin_clock.school)
			var spin_time := 0.0 if quiet else age*2.27
			for spin_arm: int in 3:
				for spin_ix: int in 6:
					var spin_angle := TAU*spin_arm/3.0+spin_time-spin_ix*0.23
					var spin_tip := spin_at+Vector3.RIGHT.rotated(UP,spin_angle)*(0.441-0.012*spin_ix)
					out.append(VoxelShape.cube(spin_tip+UP*(0.19+spin_ix*0.081),0.118-0.009*spin_ix,PINK if spin_ix==0 else spin_tint,1.07))
	if retired or choice.is_empty():
		return
	if age<float(cfg.mark_s):
		var tint := Die.color(hint).lerp(Die.color(choice),smoothstep(0.0,float(cfg.settle_s),age))
		var side := flat_aim().cross(UP)
		for sign_: float in [-1.0,1.0]:
			var a := ev.tip+side*0.17*sign_
			Etch.line(out,a-UP*0.12,a+UP*0.12,0.087,tint,1.22)
			Etch.line(out,a+UP*0.12,ev.tip+UP*0.27,0.091,PINK,0.82)

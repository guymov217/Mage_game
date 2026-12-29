extends "res://scripts/duel/pairs/gust_deck.gd"
## A wall behind a victim favours a short heavy shove. A gap
## favours a long throw. A rune reads the stepper at the crossing.
var vault := {}


func start() -> void:
	_setup()
	if retired or ticket.is_empty():
		retire()
		return
	if spec.form=="rune":
		var at := ground(ev.lock_point+UP*0.16)
		if not at.is_finite() or not sees(ev.tip,at+UP*0.129):
			retire()
			return
		vault = {"at":at,"r":float(cfg.rune_m),"arm":age+float(cfg.arm_s)}
		set_meta(&"banked_gust",vault)
		note("waiting",at)
		return
	super()
	if not retired:
		note("backstop",ticket.tickets[0].wall)


func _wake(f: Fighter) -> void:
	var at := f.torso.global_position
	var shot := Gust.behind(home,ev.tip,at)
	var weights := Gust.choices(home.table(),"rune",true,shot.wall)
	# The band is locked on release. A changed step may favour any
	# member of that band, without a second debit or free upgrade.
	for id: String in weights.keys():
		var price := Gust.Price.tariff(Gust.key(id,true))
		if not is_equal_approx(price.total,ticket.price.total):
			weights.erase(id)
	var pick := Gust.draw(weights,ticket.serial,ticket.roll_seed,true,"rune",1)
	if pick.is_empty():
		retire()
		return
	var card: Dictionary = pick.tickets[0]
	card.merge(shot)
	ticket = ticket.duplicate(true)
	ticket.tickets = [card]
	truth = card.id
	hint = card.hint
	note("tell",hint)
	note("stepped",f.get_instance_id())
	note("backstop",card.wall)
	note("read_from",shot.at)
	note("read_to",shot.tip)
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	vault.clear()
	super.start()
	if not retired and not trap.is_empty():
		trap.arm = actor.age


func step(dt: float) -> void:
	super(dt)
	if retired or vault.is_empty():
		return
	if age>=spec.duration_s:
		retire()
		return
	if age<float(vault.arm):
		return
	for f: Fighter in others():
		if not Gust.hostile(home,f,source) or f.in_air() or DuelDodge.passing(f) or flat_gap(f,vault.at)>float(vault.r):
			continue
		if sees(vault.at+UP*0.15,f.torso.global_position):
			_wake(f)
			break


func over() -> bool:
	return vault.is_empty() and super()


func retire() -> void:
	vault.clear()
	super()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if not vault.is_empty() and school=="time" and at.distance_to(vault.at)<=r+float(vault.r):
		note("rewound",at)
		retire()
		return
	super(school,at,r,energy,from_)


func _forward(method: StringName,args: Array) -> void:
	# Preserve the gust's on-contact counters. The Chaos body
	# itself cannot be bent by the counter of the school drawn.
	var movement := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			movement.append({"p":p,"v":p.vel,"basis":p.basis})
	super(method,args)
	for row_: Dictionary in movement:
		if row_.p.in_flight() and row_.p.caster==source:
			row_.p.vel = row_.v
			row_.p.basis = row_.basis


func _marks(out: Array) -> void:
	if retired or ticket.is_empty():
		return
	var t := 0.0 if quiet else age
	if not vault.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP,i*PI/3.0+t*0.27)
			var a: Vector3 = vault.at+UP*0.071+d*0.18
			var b: Vector3 = vault.at+UP*0.115+d*float(vault.r)*0.81
			Etch.line(out,a,b,0.079,MINT,1.18)
			Etch.line(out,b,b-d*0.194+d.cross(UP)*0.159,0.063,PINK,1.25)
		return
	if age>float(cfg.mark_s) and (spec.form!="rune" or not is_instance_valid(actor) or actor.age>float(cfg.mark_s)):
		return
	for card: Dictionary in ticket.tickets:
		if not card.has("tip"):
			continue
		var d: Vector3 = card.at.direction_to(card.tip)
		if d.is_zero_approx():
			continue
		var hue := Die.color(card.id if told.has("pressure") else card.hint)
		var side := d.cross(UP)
		for i in 11:
			var u := fposmod(t*1.69+i/11.0,1.0)
			var a: Vector3 = card.at.lerp(card.tip,u)
			var span := 0.19+0.22*sin(PI*u)
			for edge: float in [-1.0,1.0]:
				var at := a+side*edge*span+UP*(0.21*sin(u*TAU+edge))
				Etch.line(out,at-d*0.149,at,0.047,hue if i%3 else PINK,1.31)
		if card.wall:
			var stop: Vector3 = card.tip-d*0.053
			for j in 3:
				var across := side.rotated(d,j*PI/3.0)
				Etch.line(out,stop-across*0.32,stop+across*0.32,0.054,hue,1.17)

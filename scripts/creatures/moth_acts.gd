extends RefCounted
## The Moth Mother's fight has four parts (docs/tech/boss_fights.md; numbers in living_bosses.json moth_mother.acts).
##   GLASS    her shutters are closed. The glare heats the panes; only just after it, while the lamp cools, does stone crack them.
##   FLAME    the glass is gone. She burns twice in a row, so he needs two screens, and then water reaches the wick.
##   CANDLES  an ember. She cannot glare. Her moths carry fire to her from the candles they have let down: he puts those out.
##   LAST     she burns up everything she has left, and flies round the one great screen meanwhile: its shadow turns with her.
## moth_boss.gd keeps the body, the moths and the wick; this file says what may hurt her now and what comes next.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
enum {GLASS,FLAME,CANDLES,LAST}
const UP := Vector3.UP


static func cfg() -> Dictionary:
	return Ground.cfg("moth_mother").acts


static func act(a: Creature) -> int:
	return int(a.memory.get("act",GLASS))


## How many glares she burns before her lamp has to cool.
static func burns(a: Creature) -> int:
	return int((cfg().burns as Array)[act(a)])


## Whether a stone cracks the glass now: hot panes give, cooling ones break. One crack for one glare.
static func brittle(a: Creature) -> bool:
	return act(a) == GLASS


static func cracked(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack):
		return
	m.gutter_until = -INF
	Life.of(a).slump_until = -INF
	m.guard_until = maxf(float(m.guard_until),a.age+float(cfg().crack_s))
	a.next_attack = maxf(a.next_attack,m.guard_until)
	if int(m.pane) >= 2:
		m.act = FLAME
		m.beat = 0
		m.beat_at = m.guard_until+0.4
		a.director.cue(a,"hit")


## The wick took water. Returns true while there is more of the fight to come.
static func doused(a: Creature) -> void:
	var m := a.memory
	m.rekindle_at = INF   # (what lights her again are the candles, not two moths from nowhere)
	if act(a) == FLAME and int(m.stage) >= 2:
		m.act = CANDLES
		m.beat = 0
		for screen in m.screens:
			if is_instance_valid(screen):
				_burn(screen)
		m.screens.clear()
		_let_down(a)


## The first water of the last part leaves a spark: she burns up once more, and flies faster.
static func clings(a: Creature, at: Vector3) -> bool:
	var m := a.memory
	if act(a) != LAST or int(m.rounds) >= int(cfg().last_times):
		return false
	m.half = true
	m.gutter_until = -INF
	m.open_until = 0.0
	Life.of(a).slump_until = -INF
	m.last_douse = a.age
	m.guard_until = a.age+float(cfg().crack_s)
	m.beat = 0
	m.beat_at = m.guard_until
	a.next_attack = m.guard_until+0.3
	a.director.flash(at,Color("93d9ef"),1.0)
	a.director.cue(a,"hit")
	return true


static func _burn(screen: Breakable) -> void:
	screen.burst_now(screen.global_position+UP,Vector3.UP,40.0)
	if SoundDirector.current != null:
		SoundDirector.current.play("world.wood_burn",screen.global_position)


# ---------------------------------------------------------------------------------------------------------- the candles

static func _let_down(a: Creature) -> void:
	var m := a.memory
	m.candles = []
	m.fuel = 0
	m.feed_at = a.age+float(cfg().feed_first_s)
	m.fetcher = ""
	m.relight = null
	m.relit = 0
	for i in (cfg().candles as Array).size():
		var at := Vector3(cfg().candles[i][0],0.0,cfg().candles[i][1])
		var c := Area3D.new()
		c.name = "Candle%d" % i
		c.collision_layer = SpellLayers.LAYER_SPELL
		c.collision_mask = 0
		c.monitoring = false
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = Vector3(0.75,1.0,0.75)
		c.add_child(box)
		box.position = UP*0.15
		a.director.add_child(c)
		c.global_position = at+UP*float(cfg().candle_m)
		c.set_meta("spell_mark",func(spec: SpellSpec, p: Vector3) -> void: _candle_hit(a,c,spec,p))
		c.set_meta("lit",true)
		m.candles.append(c)
		if not a.director.yard.headless:
			var art := VoxelShape.new()
			c.add_child(art)
			var glow := OmniLight3D.new()
			glow.light_color = Color("ffb060")
			glow.light_energy = 1.6
			glow.omni_range = 5.0
			c.add_child(glow)
			c.set_meta("art",art)
			c.set_meta("glow",glow)
			_paint(a,c)
			a.director.flash(c.global_position,Color("ffcc85"),0.8)


static func _paint(a: Creature, c: Area3D) -> void:
	if not c.has_meta("art"):
		return
	var lit: bool = c.get_meta("lit")
	var out := []
	# It hangs from three threads of her silk that meet high above it.
	for i in 8:
		var way := Vector3(sin(TAU*i/8.0),0,cos(TAU*i/8.0))
		out.append([way*0.24+UP*-0.12,0.14,Color("98745f"),0.0,0.6])
		out.append([way*0.12+UP*-0.17,0.13,Color("7a5a48"),0.0,0.6])
	for i in 14:
		var way := Vector3(sin(TAU*(i%3)/3.0),0,cos(TAU*(i%3)/3.0))*0.24
		out.append([way*(1.0-float(i)/14.0)+UP*(-0.05+0.085*i),Vector3(0.022,0.13,0.022),Color("e6d6c0"),0.25,0.0])
	for i in 12:
		out.append([UP*(1.2+0.3*i),Vector3(0.022,0.31,0.022),Color("e6d6c0"),0.25,0.0])
	for j in 3:
		var foot := Vector3(0.13*cos(TAU*j/3.0),-0.05,0.13*sin(TAU*j/3.0))
		for i in [4,6,3][j]:
			out.append([foot+UP*0.07*i,0.1,Color("dac29c"),0.0,0.4])
		var top: Vector3 = foot+UP*(0.07*float([4,6,3][j])+0.03)
		if lit:
			for i in 4:
				var sway := Vector3(sin(a.age*7.0+j+i),0,cos(a.age*6.0+j*2+i))*0.012*i
				out.append([top+sway+UP*0.05*i,0.075-0.013*i,Color("ffe7a8") if i < 2 else Color("ff9a4a"),1.6,0.0])
		else:
			out.append([top,0.04,Color("2a2028"),0.0,0.0])
			for i in 3:
				out.append([top+UP*(0.08+fmod(a.age*0.25+0.13*i,0.45))+Vector3(sin(a.age*2.0+i+j)*0.03,0,0),0.035,Color("8a8090"),0.0,0.0])
	(c.get_meta("art") as VoxelShape).set_cubes(out)


static func lit(a: Creature) -> Array:
	return a.memory.get("candles",[]).filter(func(c) -> bool: return is_instance_valid(c) and c.get_meta("lit"))


## Whatever wets, chills, buries or blows puts a candle out; fire lights it again.
static func _candle_hit(a: Creature, c: Area3D, spec: SpellSpec, p: Vector3) -> void:
	if not is_instance_valid(a) or not a.alive or act(a) != CANDLES:
		return
	var hot: bool = "fire" in [spec.subject,spec.payload]
	if hot or not c.get_meta("lit"):
		a.director.flash(p,Color("ffb060"),0.5)
		if hot:
			_light(a,c,true)
		return
	_light(a,c,false)
	a.director.flash(p,Color("93d9ef"),0.8)
	a.director.cue(a,"hit")
	if SoundDirector.current != null:
		SoundDirector.current.play("spell.water.impact",p)
	Life.of(a).lash((a.pos()-p).slide(UP).normalized(),0.5)
	if lit(a).is_empty():
		_last(a)


static func _light(a: Creature, c: Area3D, on: bool) -> void:
	c.set_meta("lit",on)
	if c.has_meta("glow"):
		c.get_meta("glow").visible = on
	_paint(a,c)


## A moth flies to the nearest burning candle and carries its fire to the lamp. When enough has come, she burns again once.
static func _feed(a: Creature) -> void:
	var m := a.memory
	var flames := lit(a)
	if String(m.fetcher) != "":
		var bug: Dictionary = m.moths[m.fetcher]
		if bug.role == "fetch":
			if bug.body.global_position.distance_to(bug.waypoint) < 0.7 and m.relight != null and is_instance_valid(m.relight):
				# It has the fire: it takes it to a candle he put out, twice in the whole fight, else to the lamp.
				if bug.waypoint.distance_to(m.relight.global_position+UP*0.45) < 0.1:
					m.relit = int(m.relit)+1
					_light(a,m.relight,true)
					m.relight = null
					bug.role = "hunter"
					a.director.flash(bug.waypoint,Color("ffcc85"),0.8)
				else:
					bug.waypoint = m.relight.global_position+UP*0.45
			elif bug.body.global_position.distance_to(bug.waypoint) < 0.7:
				bug.role = "return"
				bug.start = a.age
				bug.from = bug.body.global_position
		elif bug.role != "return":
			m.fetcher = ""
			m.feed_at = a.age+float(cfg().feed_s)
		return
	var dark: Array = m.candles.filter(func(c) -> bool: return is_instance_valid(c) and not c.get_meta("lit"))
	if a.age < float(m.feed_at) or flames.is_empty() or a.age < float(m.guard_until):
		return
	var from: Area3D = flames[0]
	for c: Area3D in flames:
		if c.global_position.distance_to(a.pos()) < from.global_position.distance_to(a.pos()):
			from = c
	for bug: Dictionary in m.moths.values():
		if bug.role in ["fled","hunter"] and bug.id != m.diver and bug.id != m.biter and bug.id != m.sipper and a.age >= float(bug.stun):
			bug.role = "fetch"
			bug.start = a.age
			bug.from = bug.body.global_position
			bug.waypoint = from.global_position+UP*0.45
			m.relight = dark[0] if not dark.is_empty() and int(m.relit) < int(cfg().relights) else null
			m.fetcher = bug.id
			return


## One moth's fire has reached the lamp (moth_boss.gd calls it as the moth arrives).
static func fed(a: Creature) -> void:
	var m := a.memory
	m.fetcher = ""
	m.fuel = int(m.fuel)+1
	m.feed_at = a.age+float(cfg().feed_s)
	m.fed_until = a.age+1.2
	a.director.flash(a.pos(),Color("ffcc85"),0.9)
	if int(m.fuel) >= int(cfg().fuel_full):
		m.fuel = 0
		m.blaze_at = a.age


# --------------------------------------------------------------------------------------------------------- the last glare

static func _last(a: Creature) -> void:
	var m := a.memory
	m.act = LAST
	m.rounds = 0
	m.beat = 0
	m.beat_at = a.age+float(cfg().last_pause_s)
	m.guard_until = maxf(float(m.guard_until),a.age+0.8)
	if String(m.fetcher) != "":
		m.moths[m.fetcher].role = "hunter"
		m.fetcher = ""


## The one great screen stands in the middle, and she begins. The glare lasts, and her lamp flies round it: whoever wants to
## stay in the shade walks with the shade. She turns back twice.
static func burn_all(a: Creature) -> void:
	var m := a.memory
	var c := cfg()
	for screen in m.screens:
		if is_instance_valid(screen):
			_burn(screen)
	m.screens.clear()
	# Never on top of him: the first of its places that leaves him room to walk round it.
	var him: Vector3 = Ground._flat(a.director.player())
	var mid := Vector3.ZERO
	for row_: Array in c.great_at:
		mid = Vector3(row_[0],0.0,row_[1])
		if mid.distance_to(him) >= float(c.great_off_m):
			break
	a.director.Boss.Mother.spin_great(a,mid)
	var row: Dictionary = c.last
	var h: Dictionary = Ground.of(a).open(row,{"cue":"windup"})
	var spot: Vector3 = a.director.Boss.Mother.shade_spot(a,h,m.screens[0])
	h.tell = maxf(float(h.tell),Ground.walk_s(a.director,spot.distance_to(Ground._flat(a.director.player()))+0.8)+float(c.last_slack_s))
	m.orbit = {"h":h,"mid":mid,"ang":atan2(a.pos().x-mid.x,a.pos().z-mid.z),"way":1.0 if m.beat%2 == 0 else -1.0,"turned":0,"spin":0.0}
	m.rounds = int(m.rounds)+1
	a.next_attack = maxf(a.next_attack,a.age+float(h.tell)+float(row.active)+float(row.stay)+0.5)
	m.beat_at = a.age+float(h.tell)+float(row.active)+float(row.stay)+0.3
	Life.of(a).now("long_glare",float(h.tell)+float(row.active)+float(row.stay))
	a.director.warn(a,float(h.tell))


## Where the lamp flies while it burns (INF: she is not burning).
static func path(a: Creature, dt: float) -> Vector3:
	var o: Dictionary = a.memory.get("orbit",{})
	if o.is_empty():
		return Vector3.INF
	var h: Dictionary = o.h
	var c := cfg()
	if h.phase == "gone" or h.phase == "over":
		_spent(a)
		return Vector3.INF
	h.at = Ground._flat(a.pos())
	if h.phase == "live":
		var u: float = float(h.age)/row_s(h)
		# She brakes before she turns back: that is his warning.
		var pace := minf(1.0,u*8.0)
		var way := float(o.way)
		var past := 0
		for turn: float in c.turns:
			pace = minf(pace,absf(u-turn)*row_s(h))
			if u >= turn:
				way = -way
				past += 1
		if past > int(o.turned):
			o.turned = past
			a.director.cue(a,"windup")
			Life.of(a).lash(Vector3.UP,0.4)
		o.spin = move_toward(float(o.spin),float(c.spin)*(1.0+float(c.faster)*(int(a.memory.rounds)-1))*Ground.legs(a.director)*way*pace,dt*1.6)
		o.ang += float(o.spin)*dt
	var at: Vector3 = o.mid+Vector3(sin(o.ang),0.0,cos(o.ang))*float(c.radius_m)
	at.x = clampf(at.x,-9.4,9.4)
	at.z = clampf(at.z,-7.6,7.6)
	return at


## The seconds it burns.
static func row_s(h: Dictionary) -> float:
	return float(h.active)+float(h.stay)


static func _spent(a: Creature) -> void:
	var m := a.memory
	var h: Dictionary = m.orbit.h
	m.orbit = {}
	var clean: bool = int(h.landed) < int(cfg().caught)
	var low_s := float(cfg().last_gutter_s if clean else Ground.cfg("moth_mother").caught_s)
	m.gutter_until = a.age+low_s
	m.open_until = maxf(float(m.open_until),float(m.gutter_until))
	m.hang_until = m.gutter_until
	m.beat_at = maxf(float(m.beat_at),float(m.gutter_until)+0.4)
	a.next_attack = maxf(a.next_attack,float(m.gutter_until)+0.4)
	Life.of(a).hang(low_s,0.5)
	a.director.cue(a,"weakness")
	for screen in m.screens:
		if is_instance_valid(screen):
			_burn(screen)
	m.screens.clear()


static func step(a: Creature) -> void:
	var m := a.memory
	if act(a) == CANDLES:
		_feed(a)
		if a.age >= float(m.get("paint_at",0.0)):
			m.paint_at = a.age+0.06
			for c in m.candles:
				if is_instance_valid(c):
					_paint(a,c)


static func cleanup(a: Creature) -> void:
	for c in a.memory.get("candles",[]):
		if is_instance_valid(c):
			c.queue_free()

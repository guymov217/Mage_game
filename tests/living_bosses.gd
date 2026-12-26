extends "res://tests/campaign_hand.gd"
## A boss of the story played by the scripted hand with real key and mouse events, and measured (docs/bestiary/living_bosses.md).
##   BOSS      which boss (one id, or several with commas), default pot_heart
##   PLAYER    still: he draws every answer the boss asks for and never takes a step
##             moves: the same hand on a body that walks and dashes, with a man's reaction time
##             learns: he knows the fight, but sees each kind of danger LATE s after it opens (first, second, later meetings), forgets one dash in four, takes a breath
##             between two spells and sends a MISS share of them wide (SEED rolls his dice)
##             naive: he does not know the trick. He aims at the brightest thing (the ring of light) or the body, with whatever
##             spell comes to his mind, follows a thread of light, and steps out of what he sees coming
##             idle: he neither draws nor steps (what the boss does by itself)
##   SECONDS   when to give up, default 100
##   PLAIN     1: an ordinary fight without its course (docs/bestiary/living_fights.md), to compare
##   FROM, TO  movie frames: the world is drawn only between them (a film in short pieces; the fight itself is the same one)
##   EVERY     n: only every nth of those (stills of a whole fight, to look it through)
##   PIECES    "100-200,350-400": only these movie frames, instead of FROM and TO (one short film out of a whole fight)
##   FILM      1: draw every frame (for --write-movie), and stay AFTER seconds past the end
## Run: --headless --single-threaded-scene --path . --fixed-fps 120 -- --probe living_bosses
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const Legs := preload("res://tests/living_legs.gd")
const Eyes := preload("res://tests/living_eyes.gd")
const BEAT := {"pot_heart":6,"devouring_cloud":10,"open_tome":15,"ink_whale":20,"moth_mother":24,"mirror_double":29,"forgotten_lecturer":33,
	"foldling_crane":2,"root_lurker":5,"mirror_shard":8,"mana_leech":17,"glyph_moth":22,"wandering_echo":26,"alchemy_toad":28,"living_bell":31}
const MISS := 0.35
const LATE := [0.5,0.4,0.3]
const REST_MPS := 0.2   # (slower than this, with no attack under way, a boss does nothing)
var legs := Legs.new()
var eyes := Eyes.new()
var _seen := {}
var luck := 0


func env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return fallback if v.is_empty() else v


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(env("SCALE_3D","1"))
	if env("FROM","") != "" or env("PIECES","") != "":
		get_viewport().disable_3d = true
		get_tree().process_frame.connect(_shutter)
	for id in env("BOSS","pot_heart").split(","):
		for how in env("PLAYER","still").split(","):
			for n in env("SEED","0").split(","):
				luck = int(n)
				await play(id,how,float(env("SECONDS","100")))
	get_tree().quit()


func _shutter() -> void:
	var n := Engine.get_process_frames()
	if env("PIECES","") != "":
		var pieces := Array(env("PIECES","").split(",")).map(func(piece: String) -> PackedStringArray: return piece.split("-"))
		get_viewport().disable_3d = not pieces.any(func(piece: PackedStringArray) -> bool: return n >= int(piece[0]) and n <= int(piece[1]))
		if n > int(pieces[-1][1]):
			get_tree().quit()
		return
	get_viewport().disable_3d = n < int(env("FROM","0")) or n > int(env("TO","999999")) or n%int(env("EVERY","1")) != 0
	if n > int(env("TO","999999")):
		get_tree().quit()


func play(id: String, how: String, limit: float) -> Dictionary:
	var beat: int = BEAT[id]
	var chapter := Course.STARTS.bsearch(beat,false)-1
	Save.set_value(Course.BOOK[chapter],beat-int(Course.STARTS[chapter]))
	var course := Course.new()
	add_child(course)
	course.start(DisplayServer.get_name()=="headless",false,-1,Course.PATHS[chapter])
	var d := course.trial
	current_beat = beat
	if env("PLAIN","") != "":
		d.set_meta("plain",true)   # (an ordinary fight as it was before it had a course)
	casts = 0
	attach(d)
	d.yard.caster.capture_mouse = false
	stopped = false
	_seen = {"t":0.0,"idle":0.0,"worst":0.0,"gap":0.0,"moves":0,"was":"","walked":0.0,"stood":0.0,"stood_worst":0.0,
		"stood_now":0.0,"news":0.0,"quiet":0.0,"stage":0,"stages":[],"whole":1.0,"cuts":[],"open":0,"at":d.player(),"boss_at":Vector3.ZERO,"kinds":{},"why":{},"limit":limit}
	var walks: bool = how in ["moves","learns","naive"]
	legs.dice.seed = hash([id,luck])
	legs.naive = how=="naive"
	legs.late = LATE if how in ["learns","naive"] else []
	legs.sure = 0.75 if how in ["learns","naive"] else 1.0
	legs.begin(self,d,walks)
	eyes.begin(self,d)
	await read_opening(d)
	print("LIVING_BEGIN frame ",Engine.get_process_frames())
	if luck > 0:
		await _rest(d,legs.dice.randf_range(0.0,1.6))
	_watch(d)
	var early := Early.new()
	var late := Late.new()
	var n := 0
	var s_wide := 0
	while not stopped and not d.finished:
		if how=="idle" or d.active.is_empty():
			await _rest(d,0.2)
			continue
		if legs.busy():
			await _rest(d,0.02)
			continue
		var plan: Dictionary = legs.plan(d) if walks else {}
		if plan.is_empty():
			plan = early.next(beat,d,n,d.clock) if beat<16 else late.next(beat,d,n,d.clock)
		if how=="still":
			# He answers from where he stands: whatever step the plan asked for is not taken.
			plan.erase("move")
			if plan.has("toward"):
				plan = {"wait":0.12}
		elif legs.on and (plan.has("move") or plan.has("toward")):
			plan = {"wait":0.08}
		if plan.has("error"):
			break
		if how in ["learns","naive"] and plan.has("aim") and plan.has("school"):
			plan.delay = float(plan.get("delay",0.42))+legs.dice.randf_range(0.2,0.9)
			if legs.dice.randf() < MISS:
				s_wide += 1
				var right := d.yard.magister.flat_right()*legs.dice.randf_range(2.2,3.4)*(1.0 if legs.dice.randf() < 0.5 else -1.0)
				var aim: Callable = plan.aim
				plan.aim = func() -> Vector3: return (aim.call() as Vector3)+right
		await act(d,plan)
		n += 1
	var f := d.wizard.f
	var s := _seen
	var out := {"boss":id,"player":how,"seed":luck,"wide":s_wide,"stages":s.stages,"quiet_longest":snappedf(s.quiet,0.1),"cuts":s.cuts,"warned":eyes.report(),"end":"won" if d.finished and d.victory else ("lost" if d.finished else "timeout"),
		"t":snappedf(s.t,0.1),"casts":casts,"hits":d.tally.hits,"blood":snappedf(f.blood,1),"body":snappedf(vigour(f),0.01),
		"idle":"%d%%" % roundi(100.0*s.idle/maxf(s.t,0.1)),"idle_longest":snappedf(s.worst,0.1),
		"moves_per_10s":snappedf(10.0*s.moves/maxf(s.t,0.1),0.1),"kinds":s.kinds,"why":s.why,
		"walk_per_10s":snappedf(10.0*s.walked/maxf(s.t,0.1),0.1),"stood":"%d%%" % roundi(100.0*s.stood/maxf(s.t,0.1)),
		"stood_longest":snappedf(s.stood_worst,0.1),"dashes":legs.dashes,"no_way":legs.no_way,"lumps":Legs.Ground.of(d.active[0]).lumps.fetched if not d.active.is_empty() and is_instance_valid(Legs.Ground.of(d.active[0]).lumps) else -1,"worst_need":snappedf(legs.worst_need,0.01),"threads":d.clue.threads,"refused":d.clue.refusals,"guesses":legs.guesses}
	print("LIVING ",JSON.stringify(out)," frame ",Engine.get_process_frames())
	if env("FILM","") != "" and d.finished:
		await get_tree().create_timer(float(env("AFTER","6")),true,false,true).timeout
	stopped = true
	legs.end()
	eyes.end()
	release_controls()
	course.queue_free()
	for i in 4:
		await get_tree().process_frame
	return out


## Every danger on the floor, whoever opened it.
func _floor() -> Array:
	var out := []
	for g in legs.grounds():
		out.append_array(g.list)
	return out


## A blow of any ground of the fight reached him or passed him (living_legs.gd meets each ground as it appears).
func _struck(h: Dictionary, landed: bool) -> void:
	var d := legs.d
	eyes.struck(h,landed)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(d):
		print("LIVING_BLOW ",h.name," landed ",landed," frame ",Engine.get_process_frames()," at ",snappedf(d.clock,0.1)," vigour ",snappedf(vigour(d.wizard.f),0.01)," blood ",roundi(d.wizard.f.blood)," torso ",roundi(d.wizard.f.torso.hp)," state ",d.wizard.f.state)


## His legs belong to `legs` while they move: the plan's own steps (and the stop after each) are not theirs.
func _move(axis: Vector2) -> void:
	if not legs.on:
		super(axis)


## He draws with his eyes on the fight and looks at his mark only to send the spell.
func _ready_aim(_d: CreatureDirector, _plan: Dictionary) -> void:
	pass


func _wait_look(_ci: CasterInput, _plan: Dictionary) -> void:
	pass


func _align(d: CreatureDirector, raw: Variant, _limit: int) -> void:
	eyes.aiming = true
	await super(d,raw,72)
	eyes.until = d.clock+0.12   # (he sees it leave his hand, then looks back)
	eyes.aiming = false


func _point(ci: CasterInput, at: Vector3) -> bool:
	return eyes.turn(ci,at,320.0) if at.is_finite() else false


func stride(axis: Vector2) -> void:
	super._move(axis)


## How whole he is, 0..1: his blood and the worst of his trunk and head.
static func vigour(f: Fighter) -> float:
	return 0.0 if not f.alive else clampf(minf(f.blood/100.0,minf(f.torso.hp,f.head.hp)/100.0),0.0,1.0)


static func attack(a: Creature) -> String:
	if a.moves != null and a.moves.busy():
		return String(a.moves.cur.id)
	for key in ["move","phase_move","storm_move"]:
		if String(a.memory.get(key,"")) != "":
			return String(a.memory[key])
	return "blow" if a.telegraph > 0.0 else ""


func _watch(d: CreatureDirector) -> void:
	var s := _seen
	var dt := 1.0/Engine.physics_ticks_per_second
	while not stopped and is_instance_valid(d) and not d.finished:
		await get_tree().physics_frame
		if stopped or not is_instance_valid(d) or d.finished or d.active.is_empty():
			break
		if d.guide.calm() or not d.active[0].alive:
			continue
		s.t += dt
		if s.t > s.limit:
			stopped = true
			break
		if env("TRACE","") != "" and Engine.get_physics_frames()%120 == 0:
			for c: Creature in d.active:
				print("BODY ",snappedf(d.clock,0.1)," part ",d.course.part if d.course else -1," ",c.name," ",c.model_id," ",c.pos().snappedf(0.1)," left ",c.visual.cell_count()," mode ",c.memory.get("mode","")," ",c.memory.get("state","")," tele ",snappedf(c.telegraph,0.1)," does ",attack(c)," stagger ",snappedf(c.stagger,0.1))
		var told := "%s %s refused %d" % [d.clue.step.get("id",""),d.clue.step.get("done",[]),d.clue.refusals]
		if told != s.get("told",""):
			s.told = told
			if env("TRACE","") != "":
				print("CLUE ",snappedf(d.clock,0.1)," ",told," ",d.active[0].last_part)
		var a: Creature = d.active[0]
		var what := attack(a)
		var life = a.memory.get("life")
		if life != null:
			what = life.doing()
		if what == "":
			for h: Dictionary in _floor():
				if h.phase == "live" and float(h.J) > 0.0:
					what = h.name   # (what lasts, a wall of hail, a ruler that goes on striking)
		var marks: int = _floor().filter(func(h: Dictionary) -> bool: return h.phase == "tell").size()
		var at_stage: int = maxi(int(a.memory.get("stage",0)),int(a.memory.get("hits",0)))+int(a.memory.get("act",0))*10
		at_stage += int(a.memory.get("burnt",0))*1000+int(a.memory.get("wedges",0))*10000
		at_stage += int((a.memory.get("orbit",{}) as Dictionary).get("turned",0))*100   # (the last glare turns back: he must too)
		at_stage += (a.memory.get("panes",[]) as Array).size()*100
		if (what != "" and what != s.was) or marks > s.open or at_stage != s.stage:
			s.news = s.t
		s.open = marks
		s.quiet = maxf(s.quiet,s.t-s.news)
		if at_stage != s.stage:
			s.stage = at_stage
			s.stages.append([at_stage,roundi(s.t)])
		var whole := vigour(d.wizard.f)
		if whole < s.whole-0.03:
			s.cuts.append(snappedf(s.whole-whole,0.01))
		s.whole = whole
		if what != "" and what != s.was:
			s.moves += 1
			s.kinds[what] = int(s.kinds.get(what,0))+1
		s.was = what
		var v := a.pos().distance_to(s.boss_at)/dt
		s.boss_at = a.pos()
		if what == "" and v < REST_MPS:
			s.idle += dt
			var why := "fallen" if Legs.Ground.fallen(d) else ("room" if d.challenge and d.challenge.phase in ["tell","fire"] else ("rest" if a.age < float(a.memory.get("beat_at",0.0)) else ("stagger" if a.stagger > 0.0 else "other")))
			s.why[why] = snappedf(float(s.why.get(why,0.0))+dt,0.001)
			s.gap += dt
			s.worst = maxf(s.worst,s.gap)
		else:
			s.gap = 0.0
		var step: float = ((d.player()-s.at) as Vector3).slide(Vector3.UP).length()
		s.at = d.player()
		if step/dt > 0.5:
			s.walked += step
			s.stood_now = 0.0
		else:
			s.stood += dt
			s.stood_now += dt
			s.stood_worst = maxf(s.stood_worst,s.stood_now)

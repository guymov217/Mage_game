extends RefCounted
## The order of a boss's blows on the ground (docs/bestiary/living_bosses.md, "The ground"). Each boss's row in
## living_bosses.json has a `score`: for every phase the names of its blows, one after another. This file aims them, leaves a
## rest between them and keeps quiet when a boss may not press him: while he lies on the floor, while its own blow is on its
## way, while the room itself is firing. What is special to one boss (when, and what it opens) stays in its own script.
##   aim   half   the half of the hall he stands in
##         at     where he stands (it follows him until `lock`)
##         lane   from the boss's foot through him; `count` of them, `deg` apart, make a fan
##         self   round the boss's own foot
##         across a strip square to the line between them, through him
##         walk   `count` places in a row through him, one after another, `gap_s` apart
##         hail   `count` places scattered within `wide_m` of him, the first on him, one after another
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")


static func start(a: Creature) -> void:
	var row: Dictionary = Ground.cfg(a.cid)
	a.memory.beat = 0
	a.memory.beat_at = a.age+float(row.first_s)
	Life.of(a)
	Ground.of(a)


## Whether it may press him now.
static func ready(a: Creature) -> bool:
	var m := a.memory
	var d = a.director
	if not is_finite(a.next_attack) or not m.has("beat"):
		return false
	if Ground.fallen(d):
		m.beat_at = maxf(float(m.beat_at),a.age+float(Ground.cfg("rules").rise_s))
		return false
	if d.wizard.f.torso.linear_velocity.slide(Vector3.UP).length() > float(Ground.cfg("rules").flung_mps):
		return false   # (a blow or his own dash still carries him: what is judged by his place waits until he has one)
	return a.age >= float(m.beat_at) and a.telegraph <= 0.0 and not (d.challenge and d.challenge.phase in ["tell","fire"])


## The next blow of the score. `phase` picks the row, `skip` names what may not come now; returns the blow's name or "".
static func press(a: Creature, phase: int, open := false, skip := [], base := Vector3.INF) -> String:
	if not ready(a):
		return ""
	var m := a.memory
	var cfg: Dictionary = Ground.cfg(a.cid)
	var ground = Ground.of(a)
	var live: String = ground.live()
	if live != "" and not live in cfg.get("together",[]):
		return ""
	var score: Array = cfg.score[clampi(phase,0,(cfg.score as Array).size()-1)]
	var id := ""
	for i in score.size():
		id = score[int(m.beat)%score.size()]
		m.beat += 1
		if not id in skip and id != live:
			break
		id = ""
	if id == "":
		return ""
	var row: Dictionary = cfg[id]
	var slow: Array = cfg.get("tell_k",[])
	var story: Dictionary = Ground.gentle(a)
	if not slow.is_empty() or story.has("warn_s"):
		row = row.duplicate()
		var longer := float(row.tell)*(float(slow[clampi(phase,0,slow.size()-1)])-1.0) if not slow.is_empty() else 0.0
		if story.has("warn_s") and row.has("lock"):
			# The aim does not follow him the longer for it: whoever steps off as soon as he sees it is off.
			longer += float(story.warn_s)
			row.lock = float(row.lock)+longer
			row.half = float(row.half)*float(story.get("slim",1.0))
		row.tell = float(row.tell)+longer
	if live != "" and String(row.shape) == "arm":
		return ""
	var last := strike(a,row,base)
	var rests: Array = cfg.rest_s
	var rest := float(cfg.open_rest_s) if open else float(rests[clampi(phase,0,rests.size()-1)])
	m.beat_at = a.age+last+float(row.get("busy_s",row.active))+rest*float(Ground.tier(a).rest_k)+float(Ground.gentle(a).get("rest_s",0.0))
	return id


## One blow, every shape of it. Returns how long until its last part strikes.
static func strike(a: Creature, row: Dictionary, base := Vector3.INF) -> float:
	var d = a.director
	var ground = Ground.of(a)
	var foot: Vector3 = Ground._flat(base if base.is_finite() else a.pos())
	var him: Vector3 = Ground._flat(d.player())
	var to := (him-foot).normalized() if him.distance_to(foot) > 0.05 else Vector3.LEFT
	var n := int(row.get("count",1))
	var last := 0.0
	var aim := String(row.get("aim","at"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.cid,a.serial,int(a.memory.get("beat",0)),"beat"])
	for i in n:
		var where := {"at":foot,"dir":to,"cue":"windup" if i == 0 else "","sound":row.get("sound","") if i == 0 or aim in ["walk","hail"] else ""}
		var turned := deg_to_rad(float(row.get("deg",0.0)))*(i-(n-1)*0.5)
		match aim:
			"at":
				where.at = him
				where.track = func(h: Dictionary) -> void: h.at = Ground._flat(d.player())
			"lane":
				where.dir = to.rotated(Vector3.UP,turned)
				where.track = func(h: Dictionary) -> void:
					var now: Vector3 = Ground._flat(d.player())-foot
					if now.length() > 0.3:
						h.dir = now.normalized().rotated(Vector3.UP,turned)
			"self":
				if String(row.shape) == "arm":
					where.dir = to.rotated(Vector3.UP,deg_to_rad(float(row.get("from_deg",90.0)))+TAU*i/n)
					where.spin = float(row.spin)*(1.0 if int(a.memory.get("beat",0))%2 == 0 else -1.0)
				elif String(row.shape) == "wedge":
					where.dir = to.rotated(Vector3.UP,TAU*i/n+deg_to_rad(float(row.get("from_deg",0.0))))
			"across":
				var side := to.cross(Vector3.UP)
				where.dir = side
				where.at = him-side*float(row.r1)*0.5+to*float(row.get("gap_m",0.0))*(i-(n-1)*0.5)
			"half":
				# The half of the hall he stands in (across the boss's own line). The farther in he is, the longer it tells.
				var side := 1.0 if him.z >= foot.z else -1.0
				where.dir = Vector3.RIGHT
				where.at = Vector3(-float(row.r1)*0.5,0.0,foot.z+side*(float(row.half)-0.35))
				where.wait = maxf(0.0,Ground.walk_s(a.director,absf(him.z-foot.z)+0.6)+0.2-float(row.tell))
			"walk":
				where.at = him+to*float(row.gap_m)*(i-1)
				where.wait = float(row.gap_s)*i
			"hail":
				where.wait = float(row.gap_s)*i
				if i > 0:
					where.at = him+Vector3.FORWARD.rotated(Vector3.UP,TAU*(i*0.382+rng.randf()*0.12))*float(row.wide_m)*rng.randf_range(0.45,1.0)
				else:
					where.at = him
		var h: Dictionary = ground.open(row,where)
		last = maxf(last,float(h.tell))
	Life.of(a).lash(-to,float(row.get("lash",0.35)))
	return last

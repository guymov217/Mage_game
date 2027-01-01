extends "res://tests/heart_person.gd"
## Any boss of the story, played by the same hands (heart_person.gd) by its answer page alone: he holds Tab, does what stands
## there, and asks again when that has had its effect or when it has not worked. What it asked and what came of it is printed
## for each page he read (BOSS_ASK, BOSS_DID). For finding pages that do not lead on, not for measuring how hard a fight is.
##   BOSS=open_tome SEED=1 SECONDS=180 --fixed-fps 120 -- --probe boss_person
##   IMMORTAL=1: he does not lose, so that the late parts are seen too
const PAGES := {"pot_heart":[6,"garden"],"devouring_cloud":[10,"sky"],"open_tome":[15,"atlas"],"ink_whale":[20,"ink"],
	"moth_mother":[24,"moth"],"mirror_double":[29,"mirror"],"forgotten_lecturer":[33,"lecture"]}
var immortal := false
var told := {}
var told_at := -INF
var told_done: Variant = null
var asks := []
var flung_at := -INF
var round_until := -INF


func _ready() -> void:
	var id := OS.get_environment("BOSS")
	page = int(PAGES[id][0])
	chapter = PAGES[id][1]
	immortal = OS.get_environment("IMMORTAL") == "1"
	super()


func _watch(d: CreatureDirector) -> void:
	super(d)
	if not stopped and is_instance_valid(d) and not d.finished:
		var v: Vector3 = d.wizard.f.torso.linear_velocity
		if v.length() > 7.0 and _seconds() > flung_at+0.5:
			flung_at = _seconds()
			_say("PERSON_FLUNG",{"t":_seconds(),"v":_xyz(v),"feet":_xyz(d.player()),"state":str(d.wizard.f.state),
				"shots":d.projectiles._shots.map(func(x: Dictionary) -> String: return "%s %s" % [x.school,"foe" if x.enemy else "his"]),
				"ground":(d.active[0].memory.ground.list as Array).map(func(h: Dictionary) -> String: return "%s %s" % [h.name,h.phase]) if not d.active.is_empty() and is_instance_valid(d.active[0].memory.get("ground")) else []})
	if immortal and not stopped and is_instance_valid(d) and not d.finished:
		var f = d.wizard.f
		f.blood = 100.0
		var g = d.active[0].memory.get("ground") if not d.active.is_empty() else null
		if is_instance_valid(g):
			for h: Dictionary in g.list:
				h.J = minf(h.J,0.5)   # (it is felt and counted, and takes nothing off him)
		for part: VoxelPart in [f.torso,f.head]:
			if is_instance_valid(part):
				part.hp = 100.0


## What he has achieved, as the game itself keeps it.
func _progress(d: CreatureDirector) -> Array:
	if not is_instance_valid(d) or d.active.is_empty():
		return ["over"]
	var m: Dictionary = d.active[0].memory
	var out := [str(view._rounds()),d.clue.step.get("done",[]).duplicate(true)]
	for key: String in ["stage","correct","act","claimed","cracks","candles","half","answered","seal","shards","pane","rounds","fuel","half","worn","cut","sealed","fed"]:
		if m.has(key):
			out.append(key+"="+str(m[key]).left(80))
	return out


func _walk(d: CreatureDirector, way: Vector3, dash: bool, span: float) -> void:
	if not d.active.is_empty():
		trunk = _flat(d.active[0].pos())
	await super(d,way,dash,span)


func _ask_page(d: CreatureDirector) -> void:
	_key(KEY_TAB,true)
	await frames(4)
	told = {}
	if not stopped and get_tree().paused and d.guide.asking:
		var s: Dictionary = d.clue.step
		told = (view._lesson as Dictionary).duplicate(true)
		told.at = view._focus()
		told.walk = s.get("walk",false)
		told.stand = s.get("stand",Vector3.INF)
		told.via = (s.get("via",[]) as Array).duplicate()
		told.alert = view._alert()
		told_at = _seconds()
		told_done = _progress(d)
		tabs += 1
		var words: String = told.get("goal","")
		var secs := 0.5
		if not read.has(words):
			read[words] = true
			secs = TrialGuide.reading_s(words,told.has("school"))
		_say("BOSS_ASK",{"t":told_at,"id":s.get("id",""),"goal":words,"alert":told.alert,"spell":TrialGuide.label_of(told) if told.has("school") else "",
			"at":_xyz(told.at),"walk":told.walk,"feet":_xyz(d.player()),"on_page":"\n".join(view.on_screen).contains(words)})
		await _rest(d,secs)
	_key(KEY_TAB,false)
	await frames(2)


func _did(d: CreatureDirector, what: String, extra := {}) -> void:
	var now := _progress(d)
	extra.merge({"t":_seconds(),"goal":told.get("goal",""),"did":what,"on":now != told_done,"after_s":snappedf(_seconds()-told_at,0.1),"rounds":now[0],"state":now.slice(2)})
	_say("BOSS_DID",extra)


func _play(d: CreatureDirector) -> void:
	await _ask_page(d)
	if told.is_empty():
		await _rest(d,0.3)
		return
	if told.has("school") and not told.get("release",false):
		for i in 2:
			for j in 12:
				if stopped or d.finished or d.caster.pool.mana >= 30.0:
					break
				await _rest(d,0.25)
			_new_aim()
			asked = told.school
			var before := casts
			var live := func() -> Vector3: return view._focus() if is_instance_valid(d) and not d.active.is_empty() else Vector3.INF
			var plan := {"school":told.school,"form":"bolt" if told.get("bolt",true) else "burst","aim":live,"size":dice.randf_range(0.16,0.28),
				"speed":dice.randf_range(1.0,1.7),"noise":human,"delay":0.1,"seed":dice.randi(),"mana":16.0}
			if told.get("combo",false):
				plan.payload = told.get("payload","")
				plan.comma_s = 0.55
			await act(d,plan)
			var until := _seconds()+1.4
			while not stopped and not d.finished and _seconds() < until and _progress(d) == told_done:
				await _rest(d,0.05)
			_did(d,"cast" if casts > before else "no spell came",{"read_as":d.caster.last_reading.get("school","")})
			if stopped or d.finished or _progress(d) != told_done:
				return
		return
	var goal: Vector3 = told.stand if told.walk and (told.stand as Vector3).is_finite() else (told.at if String(told.get("goal","")).begins_with("Step inside") \
		or String(told.get("goal","")).begins_with("Stay in the shadow") or String(told.get("goal","")).begins_with("Lead its blade") else Vector3.INF)
	if goal.is_finite():
		var until := _seconds()+4.0
		while not stopped and not d.finished and _seconds() < until and _flat(goal-d.player()).length() > 0.45:
			var was := d.player()
			await _walk(d,_flat(goal-d.player()).rotated(Vector3.UP,0.0 if _seconds() > round_until else 1.25*side),false,0.12)
			if _flat(was-d.player()).length() < 0.05 and _seconds() > round_until:
				round_until = _seconds()+0.7   # (something stands in his way: he goes round it, and the other way next time)
				side = -side
		_did(d,"stood there" if _flat(goal-d.player()).length() <= 0.6 else "could not get there",{"left_m":snappedf(_flat(goal-d.player()).length(),0.1)})
		await _rest(d,0.4)
		return
	# A wait or a dodge: he keeps his eyes open and steps off what glows.
	await _rest(d,1.0)
	_did(d,"waited")

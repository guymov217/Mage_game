extends BotBrain
## A syllabus for the duel bot. Choices go to BotHand as stroke recipes;
## only the live recognizer decides their actual school, form and power.
const DATA := "res://data/creatures/bestiary/academy_head.json"
const THEMES := ["foundations","counters","everything"]
const FIRST := ["M","wave","square","spiral","triangle","Z","C","omega"]
const SECOND := ["heart","eye","star","crescent"]
const LEVEL := {"easy":2,"trials":3,"normal":4,"hard":5}
static var _config := {}
var lesson := 1
var difficulty := "trials"
var count := 0
var summons := 0
var bluffed := false
var habits := {}
var last_spell := ""
var walking := 1.0
var block_at := -9
var pressure := false


static func _read(row: Dictionary) -> Dictionary:
	var result := {}
	for k: String in row:
		var child: Variant = row[k]
		if child is Dictionary:
			result[k] = child.value if child.has("value") else _read(child)
	return result


static func data() -> Dictionary:
	if _config.is_empty():
		_config = _read(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	return _config


static func profile(key: String) -> Dictionary:
	if not LEVEL.has(key):
		key = "trials"
	var cfg := data()
	var result := BotBrain.tier(Tuning.value("bot.tiers"),LEVEL[key])
	var row: Dictionary = cfg.ai.difficulty[key]
	result.merge(row,true)
	result.reaction_s = maxf(cfg.ai.reaction_floor_s,row.reaction_s)
	result.speed_k = row.draw_speed_k
	result.noise = (1.0-float(row.accuracy))*4.6
	result.min_draw_s = maxf(cfg.ai.min_draw_floor_s,row.min_draw_s)
	result.counter_draw_s = maxf(cfg.ai.min_draw_floor_s,row.counter_draw_s)
	result.bow_s = 2.88
	result.aim_error_deg = minf(2.8,float(result.aim_error_deg)*0.55)
	result.think_s = maxf(0.56,float(result.think_s)*0.78)
	return result


static func schools(phase: int) -> Array:
	if phase==1:
		return FIRST.duplicate()
	if phase==2:
		return FIRST+SECOND
	return GlyphShapes.all_symbols()


func _init(row: Dictionary, seed_: int, phase: int, key: String) -> void:
	super(row,Tuning.value("bot.tactics"),seed_)
	lesson = clampi(phase,1,3)
	difficulty = key
	walking = 1.0 if rng.randf()>0.5 else -1.0


func footwork(distance: float, covered: bool) -> Vector2:
	if rng.randf()<0.39:
		walking = -walking
	var low := [8.0,6.0,3.8]
	var high := [10.0,9.0,7.8]
	if covered:
		return Vector2(walking,0.32).normalized()
	if distance>float(high[lesson-1]) or (pressure and lesson==3 and distance>4.5):
		return Vector2(walking*0.22,1.0).normalized()
	if distance<float(low[lesson-1]):
		return Vector2(walking*0.34,-1.0).normalized()
	return Vector2(walking*(0.22+0.09*lesson),0.0)


func observe_school(name_: String) -> String:
	habits[name_] = int(habits.get(name_,0))+1
	var answer := str(Grammar.school(name_).get("counter",""))
	var symbol := str(Grammar.school(answer).get("symbol",""))
	return symbol if symbol in schools(lesson) else ""


func most_used_counter() -> String:
	var leading := ""
	var tally := 0
	for key: String in habits:
		if habits[key]>tally:
			leading = key
			tally = habits[key]
	if leading=="":
		return ""
	var answer := str(Grammar.school(leading).get("counter",""))
	var symbol := str(Grammar.school(answer).get("symbol",""))
	return symbol if symbol in schools(lesson) else ""


func _recipe(glyphs: Array, form: String, kind: String, size := 0.24, pause := 0.0) -> Dictionary:
	var speed := float(rules.speed)*float(rank.speed_k)
	var minimum := float(rank.min_draw_s)
	if kind=="opening":
		speed = minf(0.82,speed)
		minimum = maxf(minimum,1.25)
	elif kind=="feint":
		minimum = 0.5
	elif data().moves.signature.has(kind):
		minimum = maxf(minimum,data().moves.signature[kind].telegraph_s)
	last_spell = str(glyphs[0])
	return {"symbols":glyphs,"ending":form,"kind":kind,"size":size,"minimum":minimum,
		"noise":minf(0.17,rank.noise) if kind=="opening" else rank.noise,"speed":speed,"delay":pause,"charge_s":0.0,"comma_s":0.52,
		"feint":kind=="feint","echo":false,"high":false,"arm":lesson>=2 and rng.randf()<0.18}


func _ray(glyph: String) -> Dictionary:
	# A readable, sustained ending. The ordinary hand still draws it,
	# pays for it and aims from the wand the student can see.
	var recipe := _recipe([glyph],"beam","beam",0.24,0.26)
	recipe.noise = minf(0.17,rank.noise)
	recipe.arm = false
	recipe.beam_hold_s = 0.57
	return recipe


func attack(me: Dictionary, foe: Dictionary, _symbols: Array) -> Dictionary:
	if me.down or float(me.mana)<float(rules.reserve):
		return {}
	var gap := (me.pos as Vector3).distance_to(foe.pos)
	var rich := float(me.mana)>43.0
	count += 1
	if count==1 and lesson==1:
		return _recipe(["M"],"bolt","opening",0.22,0.42)
	if lesson==3 and rich and gap>4.0 and summons<2 and (summons==0 or count>=6):
		summons += 1
		return _recipe(["claws"],"bolt","summon",0.26)
	if lesson==3 and rank.feints and not bluffed and count>=3:
		bluffed = true
		return _recipe(["triangle"],"bolt","feint",0.29)
	if lesson==3 and count==5 and rich:
		return _recipe(["square"],"bolt","structure_break",0.36)
	if gap<float(rules.burst_m):
		return _recipe(["spiral"],"burst","disengage",0.23)
	# One predictable chance to repeat the tower exercise. A visible
	# orb would otherwise prompt cover just as the pupil prepares.
	if lesson==1 and count==3 and rich:
		return _ray("wave")
	if rich and not foe.orb.is_empty() and count-block_at>=4:
		block_at = count
		return _recipe(["square"],"wall","cover",0.26)
	if lesson>=2 and rich:
		if count%4==2:
			return _recipe(["triangle"],"rune","rune_line",0.26)
		if lesson==3 and count%4==0:
			return _recipe(["wave","M","spiral"],"bolt","chain",0.20,0.22)
		if count%4==1 or (lesson==2 and count%4==3):
			var first := most_used_counter()
			if first=="":
				first = "wave" if rng.randf()<0.5 else "M"
			return _recipe([first,"Z" if first!="Z" else "triangle"],"bolt","chain",0.21,0.14)
	var pool := schools(lesson)
	# The two deliberate summons above are the only Beast plans.
	pool.erase("claws")
	pool.erase(last_spell)
	var symbol := str(pool[rng.randi_range(0,pool.size()-1)])
	if lesson==3 and rich:
		return _recipe([symbol],"bolt","held_orb",0.29,1.10)
	if rich and count%5==3:
		return _ray("M")
	return _recipe([symbol],"bolt","reading_bolt",0.28 if rich else 0.17)

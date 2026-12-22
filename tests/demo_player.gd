extends "res://tests/campaign_hand.gd"
## -- --probe demo_player. A disposable local preview driven by viewport
## keyboard/mouse events. Reads UI state, positions and live combat clocks.
## Only the input sample and camera timestamps use the physics clock.
const Demo := preload("res://scripts/ordan/hub/local_demo.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Page := preload("res://scripts/ordan/hub/demo_page.gd")
const HZ := 120
const LESSON := [[["M"],"burst"],[["wave"],"bolt"],[["square"],"wall"],[["spiral"],"burst"],
	[],[],[["M","wave"],"bolt"],[["wave","M"],"bolt"]]
var visit: Demo
var lesson_done := 0
var lesson_steps := 0
var lesson_casts := 0
var battle_casts := 0
var bad_inputs := 0
var hits := 0
var struck := 0
var rounds := []
var outcome := {}
var robe := ""
var clicked_again := false
var _stage := "start"


func _isolated() -> bool:
	var args := OS.get_cmdline_user_args()
	var home := OS.get_environment("ORDAN_DEMO_HOME").replace("\\","/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME").replace("\\","/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\","/").simplify_path()
	if args!=PackedStringArray(["--probe","demo_player"]) or home!=config or not home.is_absolute_path() \
			or not user.to_lower().begins_with(home.to_lower()+"/") or Engine.physics_ticks_per_second!=HZ \
			or Save.path!="user://test_save_%d.json"%OS.get_process_id() or not Save._scratch \
			or not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty() or OS.get_environment("ORDAN_QA_CAPTURE")!="script":
		return false
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(Save.PATH+suffix):
			return false
	return AcademySession.is_first_run() and not Save.get_value("first_lesson_done", false)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _isolated():
		printerr("demo_player requires a disposable ORDAN_DEMO_HOME and --probe. Use tools/demo_player.py")
		get_tree().quit(2)
		return
	call_deferred("_play")


func _event(stage: String, details := {}) -> void:
	_stage = stage
	var record := {"stage":stage,"step":Engine.get_physics_frames(),"frame":Engine.get_process_frames()}
	record.merge(details)
	print("DEMO_EVENT ",JSON.stringify(record))


func _end(ok: bool, reason: String) -> void:
	if stopped:
		return
	stopped = true
	release_controls()
	print("DEMO_RESULT ",JSON.stringify({"source":"scripted_controller","passed":ok,"reason":reason,
		"stage":_stage,"robe":robe,"lesson_steps":lesson_steps,"lesson_signals":lesson_done,
		"lesson_casts":lesson_casts,"duel_casts":battle_casts,"invalid_casts":bad_inputs,
		"hits":hits,"incoming":struck,"rounds":rounds,"result":outcome,"rematch":clicked_again,
		"physics_hz":Engine.physics_ticks_per_second,"steps":Engine.get_physics_frames(),
		"frames":Engine.get_process_frames()}))
	call_deferred("_close_visit",ok)


func _close_visit(ok: bool) -> void:
	# At the end of the probe a new duel and its audio are already running.
	# Let the ordinary scene teardown and deferred frees finish before exit.
	if is_instance_valid(visit):
		visit.queue_free()
	get_tree().paused = false
	for i in 8:
		await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


func _delay(seconds: float) -> void:
	for i in ceili(seconds*HZ):
		await get_tree().physics_frame


func _wait_for(state: String) -> bool:
	for i in 15*HZ:
		if visit.state==state and not visit._busy:
			return true
		await get_tree().physics_frame
	return false


func _play() -> void:
	_event("start",{"source":"scripted_controller","headless":DisplayServer.get_name()=="headless","physics_hz":HZ})
	# Main has already installed the opt-in QA recorder and the probe profile.
	await get_parent().call("_academy",DisplayServer.get_name()=="headless","demo")
	visit = get_parent().get_node_or_null("AcademySession") as Demo
	if visit==null or visit.state!="language" or visit.title==null or not visit._league_address.is_empty():
		_end(false,"no language screen")
		return
	_event("language")
	await _delay(1.5)
	for i in 16:
		if visit.title.focused_id()=="en":
			break
		hit_key(KEY_LEFT)
		await _delay(0.05)
	hit_key(KEY_ENTER)
	if not await _wait_for("title") or Loc.code()!="en" or visit.title.focused_id()!="start":
		_end(false,"no Start")
		return
	_event("title")
	await _delay(1.8)
	hit_key(KEY_ENTER)
	if not await _wait_for("maker"):
		_end(false,"maker did not open")
		return
	_event("maker")
	await _delay(0.85)
	var initial := String(visit.maker.look.robe)
	for i in 3:
		hit_key(KEY_E)
		await _delay(0.32)
	hit_key(KEY_RIGHT)
	await _delay(0.85)
	robe = String(visit.maker.look.robe)
	if robe==initial:
		_end(false,"robe did not change")
		return
	_event("robe",{"from":initial,"to":robe})
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.physical_keycode = KEY_ENTER
		ev.ctrl_pressed = true
		ev.pressed = down
		get_viewport().push_input(ev,true)
	if not await _wait_for("lab") or not visit.scene is Lab:
		_end(false,"no first lesson")
		return
	if not await _study(visit.scene as Lab):
		_end(false,"lesson did not complete")
		return
	hit_key(KEY_ENTER)
	if not await _wait_for("duel") or not visit.scene is DuelMatch:
		_end(false,"lesson did not lead to a duel")
		return
	var duel := visit.scene as DuelMatch
	if not await _fight(duel):
		_end(false,"no valid win or loss from the real match")
		return
	if not await _wait_for("demo_end") or visit.ui.menu!="demo" or not visit.ui.paused:
		_end(false,"missing final page")
		return
	var page := visit.ui.pause.get_node_or_null("last_page") as Page
	if page==null or page.spell.is_empty() or page.score_text!="%d  –  %d"%[duel.score[0],duel.score[1]]:
		_end(false,"missing player stroke or wrong score")
		return
	_event("result_page",{"spell":page.spell.key,"score":duel.score,"winner":duel.winner})
	await _delay(2.55)
	# HubInput maps E to Select. Never call a pause callback or a signal.
	if visit.ui.focused_id()!="again":
		_end(false,"Play again did not receive focus")
		return
	hit_key(KEY_E)
	if not await _wait_for("duel") or is_instance_valid(duel) or not visit.scene is DuelMatch:
		_end(false,"selection did not replace the match")
		return
	var next := visit.scene as DuelMatch
	if not _ordinary(next,2) or next.phase!="bow" or next.score!=[0,0] or get_tree().paused:
		_end(false,"invalid rematch")
		return
	_click(next.inputs[0])
	await _delay(1.0)
	clicked_again = next.phase=="fight" and next.bowed[0]
	_event("rematch",{"seed":next.opts.seed,"phase":next.phase})
	_end(clicked_again,"complete" if clicked_again else "no rematch fight")


func _configure(ci: CasterInput, in_lesson: bool) -> void:
	ci.frame_clock = true
	ci.cam.frame_clock = true
	ci.caster.cast.connect(_released.bind(in_lesson))


func _released(ev: CastEvent, in_lesson: bool) -> void:
	if ev.slot!=0 or ev.stroke==null or ev.stroke.size()<3 or ev.spec==null:
		bad_inputs += 1
		return
	if in_lesson:
		lesson_casts += 1
	else:
		battle_casts += 1
	print("DEMO_CAST ",JSON.stringify({"lesson":in_lesson,"round":rounds.size()+1 if not in_lesson else 0,
		"school":ev.spec.subject,"payload":ev.spec.payload,"form":ev.spec.form,"samples":ev.stroke.size(),
		"auto":ev.auto_fired,"backfire":ev.spec.backfire,"aim":_xyz(ev.lock_point),"step":Engine.get_physics_frames()}))


func _wand(ci: CasterInput) -> MouseButton:
	return MOUSE_BUTTON_RIGHT if ci.swap_buttons else MOUSE_BUTTON_LEFT


func _click(ci: CasterInput) -> void:
	_button(_wand(ci),true)
	_button(_wand(ci),false)


func _gesture(ci: CasterInput, symbols: Array, ending: String, duel: DuelMatch=null) -> void:
	var pair := symbols.size()>1
	var opts := {"symbol":symbols[0],"symbols":symbols,"ending":ending,"events":true,"hz":HZ,
		"screen":get_viewport().get_visible_rect().size,"hand":ci.wand_hand(),
		"size":0.34 if duel else 0.23,"noise":0.0 if duel else (0.25 if pair else 0.20)}
	var sample_seed := 5823 if duel else (2 if pair else (hash(symbols[0]+ending)&0xffff))
	if pair:
		opts.merge({"speed":1.2,"comma_s":0.55})
	elif duel:
		opts.speed = 1.9
	var pen := StrokeSynth.new(sample_seed).draw(opts)
	var button := _wand(ci)
	_button(button,true)
	var index := 1
	var finish := maxf(pen.released_at,pen.times[-1])
	# The clock advances once per physics step even when the movie writer
	# draws once per four steps. Do not batch four steps into one event.
	for i in 6*HZ:
		if not ci.drawing or (duel and duel.phase not in ["fight","final_test"]):
			break
		await get_tree().physics_frame
		var elapsed := ci.stroke_time()
		while ci.drawing and index<pen.size() and pen.times[index]<=elapsed+0.000001:
			_motion(pen.points[index]-pen.points[index-1])
			index += 1
		if elapsed>=finish and index>=pen.size():
			break
	_button(button,false)


func _study(lab: Lab) -> bool:
	var ci := lab.court.caster
	if not lab.lesson or lab.lesson_step!=0 or not ci.human or lab.court.wizards[0].look.robe!=robe:
		return false
	_configure(ci,true)
	lab.lesson_finished.connect(func(): lesson_done += 1)
	_event("lesson",{"robe":robe})
	await _delay(0.95)
	for i in LESSON.size():
		if i==4:
			var ward := MOUSE_BUTTON_LEFT if ci.swap_buttons else MOUSE_BUTTON_RIGHT
			_button(ward,true)
			await _delay(0.62)
			var raised := lab.ward.up
			_button(ward,false)
			if not raised:
				return false
		elif i==5:
			_key(KEY_W,true)
			hit_key(KEY_SHIFT)
			await _delay(0.14)
			_key(KEY_W,false)
			if lab.dodge.dashes.is_empty():
				return false
		else:
			var action: Array = LESSON[i]
			await _gesture(ci,action[0],action[1])
			await _delay(0.18)
			if ci.charged():
				_click(ci)
		await _delay(0.67)
		_event("exercise",{"number":i+1,"progress":lab.lesson_step,"input":ci.state(),"casts":lesson_casts})
		if lab.lesson_step!=i+1:
			return false
		lesson_steps += 1
	if lesson_done!=1 or lesson_casts!=6 or not Save.get_value("first_lesson_done",false):
		return false
	_event("lesson_complete")
	await _delay(1.05)
	return true


func _ordinary(m: DuelMatch, seed_no: int) -> bool:
	return m.opts.mode=="bot" and m.opts.foe=="bot" and not m.networked and m.bot!=null \
		and m.opts.seed==seed_no and m.opts.bot_tier==Tuning.i("bot.default_tier") \
		and not m.opts.get("probe",false) and not m.opts.full_replay and m.archive==null \
		and m.round_s()==Tuning.f("duel.round_s") and m.rounds_to_win()==Tuning.i("duel.rounds_to_win") \
		and m.max_rounds()==Tuning.i("duel.max_rounds") and m.inputs[0].human and m.wizard(0).look.robe==robe


func _aim(m: DuelMatch) -> Vector3:
	var body := m.wizard(1).f.torso
	var pos := body.global_position + Vector3.UP*0.32
	var lead := pos.distance_to(m.wizard(0).f.torso.global_position)/32.0
	return pos + body.linear_velocity.slide(Vector3.UP).limit_length(5.0)*lead


func _contact(ev: HitEvent, f: Fighter, _p: VoxelPart, result: Dictionary, m: DuelMatch) -> void:
	if float(result.get("dmg",0.0))<=0.0:
		return
	if ev.caster_id==0 and f==m.wizard(1).f:
		hits += 1
	elif ev.caster_id==1 and f==m.wizard(0).f:
		struck += 1


func _fight(m: DuelMatch) -> bool:
	if not _ordinary(m,1) or m.phase!="bow" or m.round_i!=1:
		return false
	_event("duel",{"tier":m.opts.bot_tier,"seed":m.opts.seed})
	m.round_ended.connect(func(row: Dictionary):
		var receipt := {"round":row.round,"cause":row.cause,"score":row.score,"seconds":row.time_s,
			"winner":row.winner_slot,"casts":battle_casts,"hits":hits,"incoming":struck}
		rounds.append(receipt)
		print("DEMO_ROUND ",JSON.stringify(receipt))
	)
	m.match_ended.connect(func(winner:int,score:Array):
		outcome = {"winner":winner,"score":score,"cause":m.last.cause}
	,CONNECT_ONE_SHOT)
	var seat := 0
	var shots := 0
	var deadline := Engine.get_physics_frames()+HZ*385
	while Engine.get_physics_frames()<deadline and is_instance_valid(m):
		await get_tree().physics_frame
		if m.phase=="match_over":
			release_controls()
			_event("verdict",outcome)
			return m.decided and m.winner in [0,1] and outcome.get("winner",-1)==m.winner \
				and outcome.score==m.score and outcome.cause!="forfeit" and rounds.size()==m.round_i \
				and DuelMatch.match_result(m.score,m.round_i,m.rounds_to_win(),m.max_rounds())==m.winner \
				and battle_casts>0 and hits+struck>0 and bad_inputs==0
		if m._building or not is_instance_valid(m.court):
			continue
		var ci: CasterInput = m.inputs[0]
		if m.phase=="bow" and seat!=m.round_i:
			seat = m.round_i
			shots = 0
			_configure(ci,false)
			m.court.hits.landed.connect(_contact.bind(m))
			_click(ci)
			_event("bow",{"round":seat,"bowed":m.bowed[0]})
		if m.phase not in ["fight","final_test"]:
			continue
		if seat!=m.round_i:
			return false
		_point(ci,_aim(m))
		if ci.wand_hand()<0:
			if ci.swap_t<0.0:
				hit_key(KEY_J)
			continue
		if ci.charged():
			_click(ci)
			continue
		if not ci.can_begin(ci.wand_hand()) or (ci.caster.pool.mana<16 and m.phase=="fight"):
			continue
		# The pilot sees the opponent's live pose and leads the head/torso
		# with relative motion, then releases by clicking the wand button.
		var symbol: String = ["triangle","M","square","wave","M"][shots%5]
		for i in 14:
			if m.phase not in ["fight","final_test"]:
				break
			_point(ci,_aim(m))
			await get_tree().physics_frame
		if m.phase not in ["fight","final_test"] or not ci.can_begin(ci.wand_hand()):
			continue
		await _gesture(ci,[symbol],"bolt",m)
		shots += 1
		for i in 24:
			if m.phase not in ["fight","final_test"]:
				break
			_point(ci,_aim(m))
			await get_tree().physics_frame
		if m.phase in ["fight","final_test"] and ci.charged():
			_click(ci)
		await _delay(0.29)
	return false

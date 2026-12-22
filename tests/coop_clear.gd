extends "res://tests/campaign_hand.gd"
## Optional scripted solo co-op play. Use a new disposable APPDATA (or
## XDG_DATA_HOME), also set ORDAN_COOP_HOME to that same absolute directory.
## --headless --single-threaded-scene --fixed-fps 120 -- --probe coop_clear courtyard 1 904021
## The pilot sees live poses, committed warnings and gate cues. All play
## goes through viewport mouse and keyboard events. Never a soak receipt.

var m: DuelMatch
var ci: CasterInput
var cs: Caster
var _arena := ""
var _level := 0
var _seed := 0
var _pen: Stroke
var _cursor := 0
var _guard_until := -1.0
var _dash_until := -1.0
var _last_cast := -1.0
var _last_hit := -1.0
var _next_note := 0.0
var _last_wave := 0
var _wave_start := 0.0
var _beam_at := -1.0
var _target_serial := -1
var _issued_bow := false
var _origin := Vector3.ZERO
var _walked := false
var _hits := 0
var _struck := 0
var _bosses := {}
var _contacts := {}
var _seen := {}
var _waves := []
var _clears := []
var _log_index := 0
var _verdicts := 0
var _automatic := 0
var _unreadable := 0
var _steps := 0
var _after := 0
var _cast_school := ""

# Visible solid sections to sweep after a beam bores through the middle.
const SIGHTS := {
	"forgotten_lecturer":["head","desk","sleeve_left","sleeve_right","beard","mantle","mortarboard"],
	"moth_mother":["lantern","finial","handle","filigree","moth_00","moth_04"],
	"devouring_cloud":["thunderheads","vortex","bolt"],
	"open_tome":["left_pages","right_pages","spine","left_binding","right_binding"],
	"living_bell":["shell","yoke","clapper","pennant"]
}
var _section_idx := -1
var _section_name := ""
var _section_body: VoxelPart
var _section_point := Vector3.ZERO
var _section_at := -1.0
var _section_hits := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var home := OS.get_environment("ORDAN_COOP_HOME").replace("\\","/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME").replace("\\","/").simplify_path()
	var profile := OS.get_user_data_dir().replace("\\","/").simplify_path()
	if args.size()!=5 or args[0]!="--probe" or args[1]!="coop_clear" or args[2] not in DuelMatch.Arenas.CASUAL \
			or args[3] not in ["1","2","3"] or not args[4].is_valid_int() or int(args[4])<=0 \
			or Engine.physics_ticks_per_second!=120 or not home.is_absolute_path() or home!=config \
			or not profile.to_lower().begins_with(home.to_lower()+"/") \
			or Save.path!="user://test_save_%d.json" % OS.get_process_id() \
			or OS.get_environment("ORDAN_QA_CAPTURE") not in ["","script"] \
			or not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty():
		printerr("Use a disposable ORDAN_COOP_HOME with -- --probe coop_clear <arena> <1|2|3> <seed>")
		get_tree().quit(2)
		return
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(Save.PATH+suffix):
			printerr("Expected a fresh disposable profile")
			get_tree().quit(2)
			return
	_arena = args[2]
	_level = int(args[3])
	_seed = int(args[4])
	call_deferred("_open_expedition")


func _open_expedition() -> void:
	m = DuelMatch.start(self,{"mode":"coop","foe":"coop","coop":true,"players":1,
		"headless":DisplayServer.get_name()=="headless","probe":true,"arena":_arena,"difficulty":_level,"seed":_seed})
	if not m.opts.coop or m.networked or m.opts.players!=1 or m.opts.arena!=_arena or m.opts.difficulty!=_level \
			or m.phase!="bow" or m.coop_rules.wave!=1 or m.coop_rules.cleared!=0 or not m.inputs[0].human:
		printerr("Co-op session not ready at wave 1")
		get_tree().quit(2)
		return
	ci = m.inputs[0]
	cs = m.casters[0]
	ci.frame_clock = true
	ci.cam.frame_clock = true
	_origin = m.wizard(0).f.torso.global_position
	m.court.hits.landed.connect(_contact)
	cs.cast.connect(_released)
	m.match_ended.connect(func(_winner: int,_score: Array): _verdicts += 1)
	print("EXPEDITION_START ",JSON.stringify({"source":"scripted_controller","arena":_arena,
		"difficulty":_level,"players":1,"seed":_seed,"physics_hz":Engine.physics_ticks_per_second}))


func _released(ev: CastEvent) -> void:
	if ev.spec==null or ev.stroke==null or ev.stroke.size()<3 or ev.slot!=0:
		_unreadable += 1
		return
	casts += 1
	_cast_school = ev.spec.subject
	_last_cast = m.clock
	if ev.auto_fired:
		_automatic += 1
	print("EXPEDITION_CAST ",JSON.stringify({"clock":snappedf(m.clock,0.01),"wave":_last_wave,
		"school":ev.spec.subject,"section":_section_name,"form":ev.spec.form,"samples":ev.stroke.size(),"auto":ev.auto_fired,
		"backfire":ev.spec.backfire,"point":_xyz(ev.lock_point),"debt":snappedf(ev.blood_debt,0.01),
		"mana":snappedf(cs.pool.mana,0.01)}))


func _contact(ev: HitEvent, f: Fighter, _part: VoxelPart, result: Dictionary) -> void:
	if f is Creature and ev.caster_id==0 and float(result.get("dmg",0.0))>0.0:
		_hits += 1
		_last_hit = m.clock
		var id := (f as Creature).serial
		_contacts[id] = int(_contacts.get(id,0))+1
		if (f as Creature).boss:
			print("EXPEDITION_BOSS ",JSON.stringify({"clock":snappedf(m.clock,0.01),"serial":id,
				"hits":_contacts[id],"aim":_section_name,"part":(f as Creature).last_part,
				"point":_xyz(ev.point),"damage":snappedf(float(result.dmg),0.01)}))
	elif f==m.wizard(0).f:
		_struck += 1


func _watch_room() -> void:
	while _log_index<m.round_log.size():
		var row: Dictionary = m.round_log[_log_index]
		_log_index += 1
		match row.what:
			"wave":
				_last_wave = int(row.wave)
				_waves.append(_last_wave)
				_wave_start = m.clock
			"cleared":
				_clears.append(int(row.wave))
			"creature":
				_seen[int(row.serial)] = row.cid
				if row.cid in ["forgotten_lecturer","devouring_cloud","moth_mother","open_tome"]:
					_bosses[_last_wave] = row.cid
			"creature_out","creature_attack","boss_phase","boss_reply","tome_binding","storm_charge":
				pass
			_:
				continue
		print("EXPEDITION_EVENT ",JSON.stringify({"clock":snappedf(m.clock,0.01),"event":row,
			"hits":_hits,"damage_events":_struck,"casts":casts,"wave":_last_wave}))


func _end_expedition(reason: String) -> void:
	if stopped:
		return
	stopped = true
	release_controls()
	var finale := "devouring_cloud" if _arena=="lake" else ("open_tome" if _arena=="library" else "moth_mother")
	var win: bool = reason=="verdict" and m.phase=="match_over" and m.decided and m.winner==0 \
		and m.last.get("cause")=="survived" and _verdicts==1 and m.score==[10] and m.coop_rules.cleared==10 \
		and _waves==range(1,11) and _clears==_waves and _bosses=={5:"forgotten_lecturer",10:finale} \
		and casts>0 and _hits>0 and _unreadable==0 and _walked and _issued_bow
	print("EXPEDITION_RESULT ",JSON.stringify({"source":"scripted_controller","passed":win,"reason":reason,
		"winner":m.winner,"cause":m.last.get("cause",""),"seed":_seed,"arena":_arena,"difficulty":_level,
		"waves":_waves,"cleared":_clears,"bosses":_bosses,"opponents":_seen,"contacts":_contacts,
		"casts":casts,"gestures":gestures,"automatic":_automatic,"invalid_casts":_unreadable,
		"hits":_hits,"damage_events":_struck,"blocks":DuelWard.of(m.wizard(0)).strikes.size(),
		"dashes":DuelDodge.of(m.wizard(0)).dashes.size(),"walked":_walked,"score":m.score,
		"seconds":snappedf(m.clock,0.01),"physics_steps":_steps,"frames":Engine.get_process_frames()}))
	get_tree().quit(0 if win else 1)


func _wand() -> MouseButton:
	return MOUSE_BUTTON_RIGHT if ci.swap_buttons else MOUSE_BUTTON_LEFT


func _guard(down: bool) -> void:
	_button(MOUSE_BUTTON_LEFT if ci.swap_buttons else MOUSE_BUTTON_RIGHT,down)


func _begin_stroke(cid: String, target: Creature) -> void:
	var school := "earth"
	if cid=="devouring_cloud":
		school = "ice"
	elif cid=="open_tome" and (not target or (not target.memory.rebinding and target.age>=target.memory.singe_until)):
		school = "fire"
	var symbol := str(Grammar.school(school).symbol)
	_pen = StrokeSynth.new(7181).draw({"symbols":[symbol],"ending":"beam","events":true,
		"noise":0.15,"size":0.31,"hz":120,"beam_hold_s":0.46,"hand":ci.wand_hand(),
		"screen":get_viewport().get_visible_rect().size})
	_cursor = 1
	_button(_wand(),true)
	if ci.drawing:
		gestures += 1
	else:
		_pen = null
		_button(_wand(),false)


func _trace_sample() -> void:
	if ci.drawing:
		var elapsed := ci.stroke_time()
		while _cursor<_pen.size() and _pen.times[_cursor]<=elapsed+1e-6:
			_motion(_pen.points[_cursor]-_pen.points[_cursor-1])
			_cursor += 1
		if elapsed<_pen.duration() or _cursor<_pen.size():
			return
	_button(_wand(),false)
	_pen = null


func _defend(foe: Creature, p: Vector3) -> void:
	if _pen!=null:
		_button(MOUSE_BUTTON_MIDDLE,true)
		_button(MOUSE_BUTTON_MIDDLE,false)
		_pen = null
	_button(_wand(),false)
	var ward := DuelWard.of(m.wizard(0))
	var near := (foe.pos()-p).slide(Vector3.UP).length()
	var risk := not ward.covers_dir(p-foe.pos()) or not ward.can_raise() or ward.hp<12.0 \
			or (foe.cid=="alchemy_toad" and near<2.5)
	if risk and DuelDodge.of(m.wizard(0)).can_dash():
		_guard(false)
		_move(Vector2.LEFT if ci.cam.flat_right().dot(p)>0.0 else Vector2.RIGHT)
		hit_key(KEY_SHIFT)
		_dash_until = m.clock+0.34
	else:
		_move(Vector2.ZERO)
		_guard(true)
		_guard_until = float(foe.memory.warn_until)+0.055


func _track(a: Creature) -> Vector3:
	if _target_serial!=a.serial:
		_target_serial = a.serial
		_last_hit = m.clock
		_section_at = m.clock
		_section_hits = 0
		_section_idx = -1
		_section_name = ""
		_section_body = null
	if not SIGHTS.has(a.cid):
		return a.pos()
	var hits := int(_contacts.get(a.serial,0))
	var worn := hits-_section_hits >= 4
	var missed := ci.fire_held and m.clock-maxf(_section_at,maxf(_last_hit,_beam_at))>=0.34
	var gone := not _section_name.is_empty() and (not is_instance_valid(_section_body) or not a.active_part(_section_name))
	if worn or missed or gone:
		_section_at = m.clock
		_section_hits = hits
		_section_body = null
		_section_name = ""
		var sights: Array = SIGHTS[a.cid]
		for j in sights.size():
			_section_idx = (_section_idx+1)%sights.size()
			var candidate: String = sights[_section_idx]
			if not a.active_part(candidate):
				continue
			var body := a.body_for(candidate)
			if not is_instance_valid(body) or body.severed or body.missing:
				continue
			# Cache a spot on the moving limb, not a fixed world coordinate.
			# Only the ordinary camera input in _point actually moves the aim.
			_section_body = body
			_section_name = candidate
			_section_point = body.to_local(a.part_target(candidate))
			break
	return _section_body.to_global(_section_point) if is_instance_valid(_section_body) else a.pos()


func _play_step() -> void:
	var p := m.wizard(0).f.torso.global_position
	_walked = _walked or (p-_origin).slide(Vector3.UP).length()>0.45
	var foes: Variant = m.coop_rules.beasts
	var gate: Dictionary = foes.upcoming()
	var foe: Creature
	var urgent: Creature
	var closest := INF
	var warning := INF
	for a: Creature in foes.active:
		var gap := p.distance_to(a.pos())
		var left := float(a.memory.warn_until)-m.clock
		if left>0.0 and left<warning:
			warning = left
			urgent = a
		var cost := gap - (3.0 if a.serial==_target_serial else 0.0)
		if cost<closest:
			closest = cost
			foe = a
	if m.clock>=_next_note:
		print("EXPEDITION_STATUS ",JSON.stringify({"clock":snappedf(m.clock,0.01),"wave":_last_wave,
			"position":_xyz(p),"enemy":foe.cid if foe else "","enemy_at":_xyz(foe.pos()) if foe else [],
			"hp":snappedf(foe.memory.hp_ratio,0.01) if foe else 0.0,"stance":m.wizard(0).f.state,
			"input":ci.state(),"mana":snappedf(cs.pool.mana,0.01),"hits":_hits,"casts":casts}))
		_next_note = m.clock+7.0
	if m.clock<_dash_until or m.clock<_guard_until:
		return
	_guard(false)
	_move(Vector2.ZERO)
	if urgent and warning<=0.16:
		_defend(urgent,p)
		return
	if _pen!=null:
		_trace_sample()
		return
	if not foe and gate.is_empty():
		_button(_wand(),false)
		if m.clock<0.85:
			_move(Vector2.LEFT)
		return
	var pending := foe==null
	var at: Vector3 = gate.at+Vector3.UP*1.25 if pending else _track(foe)
	var cid: String = gate.cid if pending else foe.cid
	var aligned := _point(ci,at)
	# A moving foe need not stand perfectly still between two samples.
	if not aligned and not ci.cam.frozen:
		var ray := ci.cam.global_position.direction_to(at)
		aligned = ci.cam.look_dir().dot(ray)>0.9995
	if ci.ward_held() or m.wizard(0).f.state!="stand":
		return
	if not pending:
		# Move out from under a diving creature. If the beam is hitting
		# furniture, change the line of fire instead of burning the pool.
		var gap := (at-p).slide(Vector3.UP).length()
		if gap<2.35 and p.slide(Vector3.UP).length()<7.0:
			_move(Vector2.DOWN)
		elif m.clock-_last_hit>2.25:
			var sign_z := -1.0 if (floori((m.clock-_last_hit)/2.6)%2)==1 else 1.0
			var toward := 1.0 if gap>6.0 else 0.0
			if p.slide(Vector3.UP).length()>7.0:
				sign_z = -1.0 if ci.cam.flat_right().dot(p)>0.0 else 1.0
				toward = 1.0 if ci.cam.flat_forward().dot(p)<0.0 else -1.0
			_move(Vector2(sign_z,toward))
	if ci.fire_held:
		var stop_fire: bool = cid=="open_tome" and _cast_school=="fire" and not pending and foe.memory.singe_until>foe.age
		if not cs.beam_held() or pending or stop_fire or (m.clock-_beam_at>1.1 and m.clock-_last_hit>1.0):
			_button(_wand(),false)
		return
	if not aligned or warning<0.31:
		return
	if ci.charged():
		if not pending:
			_beam_at = m.clock
			_button(_wand(),true)
		return
	if pending and float(gate.due)>0.81:
		return
	if ci.wand_hand()<0:
		if ci.swap_t<0.0:
			hit_key(KEY_J)
		return
	if warning>1.26 and ci.can_begin(ci.wand_hand()) and cs.pool.mana>=23.0 and m.clock-_last_cast>0.32:
		_begin_stroke(cid,foe)


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(m) or stopped or not ci:
		return
	_steps += 1
	_watch_room()
	if m.phase=="match_over":
		_after += 1
		if m.headless() or _after>=120:
			_end_expedition("verdict")
		return
	if _steps>120*1100 or m.clock-_wave_start>170.0:
		_end_expedition("watchdog")
		return
	if m.phase=="bow" and not _issued_bow and m.phase_t>=0.4:
		_button(_wand(),true)
		_button(_wand(),false)
		_issued_bow = true
	elif m.phase=="fight":
		_play_step()

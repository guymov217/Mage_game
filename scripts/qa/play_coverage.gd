extends Node
## Optional local QA observer. Only identifiers from the game catalogue and
## bounded activity counters go to disk. No input events, names or save access.
const Screens := preload("res://scripts/qa/screen_evidence.gd")
const Lab = preload("res://scripts/ordan/book/spell_lab.gd")
const Practice = preload("res://scripts/ordan/spell_practice.gd")
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const Arenas = preload("res://scripts/duel/duel_arenas.gd")
const CHAPTER_MAPS := ["library","greenhouse","observatory","atlas_hall","ink_vault",
	"moth_hall","mirror_hall","lecture_hall"]
const FOLDER := "user://qa_coverage"
var _sink: FileAccess
var _declared := ""
var _automated := false
var _sequence := 0
var _serial := 0
var _started := 0
var _running := {}
var _pen := {} # Instance numbers in memory only. Do not retain strokes.
var _duels := {}
var _lab: WeakRef
var _lesson := false
var _acc := 0.0
var _schools := {}
var _forms := {}
var _screens := false


func _ready() -> void:
	_declared = OS.get_environment("ORDAN_QA_CAPTURE")
	var flags := OS.get_cmdline_user_args()
	if _declared not in ["person","agent","script"] or "--test" in flags:
		set_process(false)
		return
	_automated = _declared=="script" or "--probe" in flags or DisplayServer.get_name()=="headless" \
		or "--write-movie" in OS.get_cmdline_args() or "--fixed-fps" in OS.get_cmdline_args()
	_screens = _declared=="script" and DisplayServer.get_name()=="headless" and "--probe" not in flags \
		and OS.get_environment("ORDAN_QA_SCREEN")=="1"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER)) == OK:
		# Independent of gameplay's seeded RNG. It identifies only this file.
		var id := Crypto.new().generate_random_bytes(12).hex_encode()
		_sink = FileAccess.open(FOLDER.path_join("session-"+id+".jsonl"),FileAccess.WRITE)
		if _sink:
			_started = Time.get_ticks_msec()
			_emit("session",0,{"schema":1,"id":id,"declared":_declared,"automated":_automated})
			_observe()
			return
	push_warning("Local playtest recording is unavailable")
	set_process(false)


func _observe() -> void:
	for item: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools:
		_schools[item.id] = true
	for item: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/endings.json")).endings:
		_forms[item.id] = true
	get_tree().node_added.connect(_added)


func _emit(event: String, attempt: int, details := {}) -> void:
	if _sink == null:
		return
	_sequence += 1
	var record := {"seq":_sequence,"event":event,"attempt":attempt,"ms":Time.get_ticks_msec()-_started}
	record.merge(details)
	_sink.store_line(JSON.stringify(record))
	if event in ["session","screen","result","end"] or _sequence % 32 == 0:
		_sink.flush()


func _exit_tree() -> void:
	if _sink:
		_emit("end",0)
		_sink.close()
		_sink = null


func _added(node: Node) -> void:
	if _screens and node is AcademySession:
		node.ready.connect(_screen_after_ready.bind(weakref(node)),CONNECT_ONE_SHOT)
	elif node is CreatureDirector:
		# The course assigns its chapter metadata just after open().
		node.resolved.connect(_resolved.bind(node))
		_trial.call_deferred(weakref(node))
	elif node is DuelMatch:
		node.phase_changed.connect(_phase.bind(node))
		node.match_ended.connect(_verdict.bind(node))
	elif node is Practice:
		_begin(node.court,"spell_practice","courtyard")
	elif node is Lab:
		_lab = weakref(node)
		_lesson = node.lesson
		node.lesson_finished.connect(_lesson_done.bind(node))
		_begin_lab(node)
	elif node is CasterInput:
		# Connect before Caster.attach to observe even an immediate release.
		node.stroke_started.connect(_drawing.bind(node))
		node.stroke_released.connect(_released.bind(node))
		node.tree_exiting.connect(_forget.bind(node.get_instance_id()),CONNECT_ONE_SHOT)
	elif node is Caster:
		node.cast.connect(_cast.bind(node))
		node.fizzled.connect(_fizzle.bind(node))
		node.refused.connect(_refused.bind(node))
		node.cancelled.connect(_cancelled.bind(node))
	elif node is DuelWard:
		node.raised.connect(_ward.bind(node))
	elif node is DuelDodge:
		node.dodged.connect(_dodge.bind(node))


func _screen_after_ready(ref: WeakRef) -> void:
	# Check the same live screen on two
	# successive idle frames after the layout pass, including a paused book.
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	var proof := Screens.observe(ref.get_ref() as AcademySession)
	if proof.is_empty():
		return
	await tree.process_frame
	if proof==Screens.observe(ref.get_ref() as AcademySession):
		_emit("screen",0,proof)


func _begin(node: Node, mode: String, arena: String, details := {}) -> void:
	var key := node.get_instance_id()
	if _running.has(key):
		return
	_serial += 1
	_running[key] = _serial
	var exit := _left.bind(key)
	if not node.tree_exiting.is_connected(exit):
		node.tree_exiting.connect(exit,CONNECT_ONE_SHOT)
	var info := {"mode":mode,"arena":arena}
	info.merge(details)
	_emit("start",_serial,info)


func _left(key: int) -> void:
	_duels.erase(key)
	_result(key,"left")


func _result(key: int, outcome: String) -> void:
	if _running.has(key):
		_emit("result",_running[key],{"outcome":outcome})
		_running.erase(key)


func _trial(ref: WeakRef) -> void:
	var d := ref.get_ref() as CreatureDirector
	if not is_instance_valid(d) or not d.is_inside_tree() or d.finished:
		return
	var beat := int(d.get_meta("story_beat",-1))
	var mode := "trial"
	if beat >= 0 and beat < Course.ROOMS.size():
		mode = "story"
	elif d.activity in ["expert","visitors","seminar"]:
		mode = d.activity
	var arena := "courtyard"
	var chapter := int(CreatureDirector.encounters()[d.room].stats.chapter.value)
	if d.yard.get_parent() is Course and chapter in range(1,CHAPTER_MAPS.size()+1):
		arena = CHAPTER_MAPS[chapter-1]
	var details := {"beat":beat,"room":d.room}
	if mode=="seminar":
		details.stage = int(d.get_meta("seminar_stage",-1))
	_begin(d,mode,arena,details)


func _resolved(won: bool, director: CreatureDirector) -> void:
	_result(director.get_instance_id(),"won" if won else "lost")


func _begin_lab(lab: Lab) -> void:
	_begin(lab,"lesson" if lab.lesson else "practice","courtyard")


func _lesson_done(lab: Lab) -> void:
	_sync_lab(lab)
	_result(lab.get_instance_id(),"won")


func _sync_lab(lab: Lab) -> void:
	if _lesson != lab.lesson:
		_result(lab.get_instance_id(),"left")
		_lesson = lab.lesson
		_begin_lab(lab)


static func duel_mode(m: DuelMatch) -> String:
	if m.rector:
		return "rector" if m.opts.get("rector_tier","")=="trials" else "rector_rematch"
	for mode in ["coop","cup","school_lab","open_arena","doubles","ranked","teams","party"]:
		if m.opts.get(mode,false):
			return mode
	return "duel"


func _phase(phase: String, _round: int, m: DuelMatch) -> void:
	if phase!="fight" or m.opts.get("dedicated",false) or _duels.has(m.get_instance_id()):
		return
	if m.headless() or m.opts.get("probe",false) or m.opts.get("clear_lane",false):
		_mark_script()
	var arena := str(m.opts.get("arena",""))
	if not Arenas.valid(arena):
		return
	_begin(m,duel_mode(m),"great_hall" if m.rector else arena,{"players":m.score.size(),
		"network":m.networked,"difficulty":int(m.opts.get("difficulty",2)) if m.opts.coop else 0})
	_duels[m.get_instance_id()] = {"match":weakref(m),"wave":0,"cleared":0}


func _waves(m: DuelMatch) -> void:
	var key := m.get_instance_id()
	if not m.coop_rules or not _duels.has(key):
		return
	var data: Dictionary = _duels[key]
	var state: Variant = m.coop_rules
	if state.stage=="battle" and data.wave < state.wave:
		data.wave = state.wave
		_emit("wave",_running[key],{"number":data.wave})
	if data.cleared < state.cleared:
		data.cleared = state.cleared
		_emit("clear",_running[key],{"number":data.cleared})


func _verdict(winner: int, _score: Array, m: DuelMatch) -> void:
	var key := m.get_instance_id()
	if not _duels.has(key):
		return
	_waves(m)
	_duels.erase(key)
	var slot := int(m.opts.get("local_slot",0))
	var outcome := "won" if winner==slot or m.same_team(winner,slot) else "lost"
	if winner < 0 and not m.opts.coop:
		outcome = "draw"
	if m.last.get("cause","")=="forfeit":
		outcome = "forfeit"
	_result(key,outcome)


func _process(dt: float) -> void:
	_acc += dt
	if _acc < 0.2:
		return
	_acc = 0.0
	if _lab and _lab.get_ref():
		_sync_lab(_lab.get_ref())
	for data: Dictionary in _duels.values():
		var match_node: DuelMatch = data["match"].get_ref()
		if is_instance_valid(match_node):
			_waves(match_node)


func _mark_script() -> void:
	if not _automated:
		_automated = true
		_emit("script",0)


## CasterInput belongs to the court. Bots and remote seats cannot contribute
## their glyphs to a local player's tally. Remote result-only replicas may
## therefore have duel evidence without a verified cast.
func _seat(ci: CasterInput) -> int:
	if not is_instance_valid(ci) or not ci.human or not ci.is_inside_tree():
		return -1
	var yard := ci.get_parent()
	var host := yard.get_parent()
	var trial := yard.get_node_or_null("CreatureDirector") as CreatureDirector
	if host is DuelMatch:
		var index := int(host.opts.get("local_slot",0))
		if index < 0 or index >= host.inputs.size() or host.inputs[index] != ci:
			return -1
	if ci.frame_clock:
		_mark_script()
	if trial:
		return int(_running.get(trial.get_instance_id(),0))
	if _running.has(yard.get_instance_id()):
		return int(_running[yard.get_instance_id()])
	if host is Lab:
		_sync_lab(host)
	return int(_running.get(host.get_instance_id(),0)) if host else 0


func _activity(event: String, ci: CasterInput) -> void:
	var id := _seat(ci)
	if id >= 0:
		_emit(event,id)


func _drawing(_hand: int, _at: Vector3, ci: CasterInput) -> void:
	var id := _seat(ci)
	if id >= 0:
		_pen[ci.get_instance_id()] = -1
		_emit("draw",id)


func _released(stroke: Stroke, _at: Vector3, ci: CasterInput) -> void:
	var key := ci.get_instance_id()
	if stroke and _pen.get(key,0)==-1:
		_pen[key] = stroke.get_instance_id()


func _forget(key: int) -> void:
	_pen.erase(key)


func _ward(_wizard: Wizard, ward: DuelWard) -> void:
	_activity("ward",ward.input)


func _dodge(_wizard: Wizard, _dir: Vector3, dodge: DuelDodge) -> void:
	_activity("dodge",dodge.input)


func _fizzle(_s: Stroke, _p: Vector3, _why: String, c: Caster) -> void:
	_activity("fizzle",c.input)


func _refused(_ev: CastEvent, c: Caster) -> void:
	_activity("refused",c.input)


func _cancelled(_s: Stroke, _info: Dictionary, c: Caster) -> void:
	_activity("cancel",c.input)


func _cast(ev: CastEvent, c: Caster) -> void:
	var id := _seat(c.input)
	if id < 0 or ev == null or not ev.spec or not ev.result or ev.stroke==null or ev.stroke.size()<2:
		return
	var key := c.input.get_instance_id()
	if _pen.get(key,0)!=ev.stroke.get_instance_id():
		_emit("unmatched",id)
		return
	_forget(key)
	if not _schools.has(ev.spec.subject) or not _forms.has(ev.spec.form):
		return
	var order := []
	for glyph in ev.result.glyphs:
		if not _schools.has(glyph.school):
			order.clear()
			break
		order.append(glyph.school)
	var result := "release"
	if ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.BACKFIRE:
		result = "backfire"
	elif ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		result = "crumble"
	elif ev.result.echo:
		result = "echo"
	_emit(result,id,{"subject":ev.spec.subject,"order":order,"form":ev.spec.form})

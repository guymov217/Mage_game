extends "res://tests/campaign_hand.gd"
## Run once per fresh process: SEED=1..12, SECONDS=120, --fixed-fps 120 -- --probe pot_input.
## For a single movie add FILM=1, AFTER=3 and --write-movie <outside-project>.avi.
## SHOW_TAB=1 demonstrates the optional first hint on a live HUD build.
## Use the visible clue (Tab on pre-HUD builds) and the gold mark used by
## TrialView._focus. This is a scripted HUD reader, not OCR.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
const Edge := preload("res://scripts/creatures/boss_edge.gd")
const PAGE := 6
const ROUND_TREE := "Go round the tree: its heart hangs behind it."
var dice := RandomNumberGenerator.new()
var start_tick := -1
var stop_tick := -1
var end_tick := -1
var trunk := Vector3.ZERO
var previous := ""
var marked := Vector3.INF
var tried := 0
var side := 1.0
var next_step := 0.0
var steps := 0
var dashes := 0
var _last_log := -10.0
var view: View
var tabs := 0
var paused_ticks := 0
var advice := {}
var recheck := -1.0
var last_ring := Vector3.INF
var active_hud := false
var next_side := -1.0
var edge: CanvasLayer
var warning_since := INF
var evasions := 0
var next_hop := 0.0
var hops := 0


func _number(key: String, fallback: float) -> float:
	var v := OS.get_environment(key)
	return float(v) if v.is_valid_float() else fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var trial_seed := int(_number("SEED",1))
	var limit := clampf(_number("SECONDS",120.0),1.0,600.0)
	seed(trial_seed)
	dice.seed = trial_seed
	side = 1.0 if dice.randf()<0.5 else -1.0
	get_viewport().scaling_3d_scale = clampf(_number("SCALE_3D",1.0),0.25,1.0)
	current_beat = PAGE
	var course := Course.new()
	course.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(course)
	# Select the story room before it opens, without writing a save or
	# changing any encounter settings, attacks, hands, gear or resources.
	course.prepare(DisplayServer.get_name()=="headless",false,-1,"garden")
	course.beat = PAGE
	course.open_prepared()
	var d := course.trial
	attach(d)
	d.yard.caster.capture_mouse = false
	# Same screen on both paths (tests/campaign_calm_kit.gd).
	view = d._view
	if view==null:
		view = View.new()
		view.d = d
		d._view = view
		d.add_child(view)
	active_hud = "pot_tip" in view
	# Fixed greenhouse landmark, ten metres along the entrance lane.
	trunk = _flat(d.player())+Vector3.RIGHT*10.0
	var hz := Engine.physics_ticks_per_second
	stop_tick = Engine.get_physics_frames()+30*hz
	get_tree().physics_frame.connect(_watch.bind(d))
	await read_opening(d)
	if stopped or d.finished:
		push_error("Pot input could not leave the opening card")
		get_tree().quit(2)
		return
	start_tick = Engine.get_physics_frames()
	stop_tick = start_tick+roundi(limit*hz)
	print("POT_START ",JSON.stringify({"seed":trial_seed,"limit":limit,"hz":hz,"page":PAGE,"live_hud":active_hud}))
	await _rest(d,dice.randf_range(0.23,0.62))
	while not stopped and not d.finished:
		await _play(d)
	release_controls()
	if end_tick<0:
		end_tick = Engine.get_physics_frames()
	stopped = true
	var result := "win" if d.finished and d.victory else ("loss" if d.finished else "timeout")
	print("POT_RESULT ",JSON.stringify({"seed":trial_seed,"outcome":result,"elapsed_s":_seconds(),
		"ticks":end_tick-start_tick-paused_ticks,"hz":hz,"limit_s":limit,"gestures":gestures,"casts":casts,
		"tabs":tabs,"tab_s":snappedf(float(paused_ticks)/hz,0.001),"total_s":snappedf(float(end_tick-start_tick)/hz,0.001),
		"steps":steps,"dashes":dashes,"evasions":evasions,"hops":hops,"last_hint":previous}))
	if OS.get_environment("FILM")=="1":
		await get_tree().create_timer(_number("AFTER",3.0),true,false,true).timeout
	get_tree().quit()


func _watch(d: CreatureDirector) -> void:
	if not is_instance_valid(edge):
		# The regular off-screen warning panel is omitted without a display.
		var floor_ui := d.get_node_or_null("BossGround")
		if floor_ui!=null:
			if d.yard.headless and not floor_ui.has_node("BossEdge"):
				Edge.attach(floor_ui)
			edge = floor_ui.get_node_or_null("BossEdge") as CanvasLayer
	elif not get_tree().paused and start_tick>=0:
		warning_since = minf(warning_since,_seconds()) if edge.visible else INF
	if get_tree().paused and start_tick>=0 and not stopped:
		paused_ticks += 1
		stop_tick += 1
	if not stopped and (d.finished or Engine.get_physics_frames()>=stop_tick):
		end_tick = Engine.get_physics_frames()
		stopped = true


func _seconds() -> float:
	var now := end_tick if end_tick>=0 else Engine.get_physics_frames()
	return snappedf(float(now-start_tick-paused_ticks)/Engine.physics_ticks_per_second,0.001)


static func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x,0.0,p.z)


func _walk(d: CreatureDirector, way: Vector3, dash: bool, span: float) -> void:
	var cam := d.yard.magister
	var dir := way.normalized()
	_move(Vector2(dir.dot(cam.flat_right()),dir.dot(cam.flat_forward())))
	steps += 1
	if dash:
		hit_key(KEY_SHIFT)
		dashes += 1
	for i in ceili(span*Engine.physics_ticks_per_second):
		if d.finished or stopped:
			break
		var towards := trunk+Vector3.UP*1.8
		_point(d.yard.caster,towards)
		await get_tree().physics_frame
	_move(Vector2.ZERO)


func _read_tab(d: CreatureDirector, ring: Vector3) -> void:
	_key(KEY_TAB,true)
	await frames(3)
	advice = {}
	if get_tree().paused and d.guide.asking:
		var paused_at := d.clock
		var page := "\n".join(view.on_screen)
		var shown: Dictionary = view._lesson
		var phrase: String = shown.get("goal","")
		var label := TrialGuide.label_of(shown)
		if phrase!="" and label!="" and page.contains(phrase) and page.contains(label):
			advice = {"goal":phrase,"school":shown.school,"bolt":shown.get("bolt",true)}
			tabs += 1
			print("POT_TAB ",JSON.stringify({"at":_seconds(),"read":phrase,"spell":label}))
		await _rest(d,1.45 if tabs==1 else 1.1)
		if d.clock!=paused_at:
			push_error("Trial clock changed while Tab was visible")
	_key(KEY_TAB,false)
	await frames(2)
	last_ring = ring
	recheck = _seconds()+3.0


func _hud() -> Dictionary:
	var tip: Dictionary = view.get("pot_tip")
	var page := "\n".join(view.on_screen)
	if tip.is_empty() or not page.contains(tip.goal):
		return {}
	if tip.has("school") and not page.contains(TrialGuide.label_of(tip)):
		return {}
	return tip


func _play(d: CreatureDirector) -> void:
	var now := _seconds()
	var me := _flat(d.player())
	if now-warning_since>0.24 and now>next_step:
		var sidestep := d.yard.magister.flat_right()*side
		if (me+sidestep*3.4).length()>me.length() and me.length()>6.0:
			sidestep = -sidestep
		next_step = now+2.55
		evasions += 1
		await _walk(d,sidestep,true,0.26)
		return
	var strip := advice
	if active_hud:
		strip = _hud()
		if strip.is_empty():
			await _rest(d,0.08)
			return
		var arrow: Vector2 = strip.get("move",Vector2.ZERO)
		if not arrow.is_zero_approx():
			# The route arrow replaces the targeting pointer while moving.
			var cam := d.yard.magister
			var dir := cam.flat_right()*arrow.x-cam.flat_forward()*arrow.y
			if previous!=strip.goal:
				previous = strip.goal
				print("POT_MOVE ",JSON.stringify({"t":now,"goal":previous,"feet":_xyz(me)}))
			if strip.get("hop",false) and now>=next_hop:
				# The prompt to jump is on screen. Keep the direction held
				# while jumping, slightly favouring the side away from walls.
				var across := Vector3.UP.cross(dir)
				if across.dot(me)>0.0:
					across = -across
				hops += 1
				next_hop = now+1.25
				await _rest(d,0.17)
				if not stopped and not d.finished:
					hit_key(KEY_SPACE)
					print("POT_HOP ",JSON.stringify({"t":_seconds(),"feet":_xyz(me)}))
					await _walk(d,dir+across*0.42,false,0.50)
				return
			await _walk(d,dir,false,0.18)
			return
		if not strip.has("school"):
			await _rest(d,0.08)
			return
	var ring: Vector3 = d.clue.focus()
	if not ring.is_finite():
		await _rest(d,0.06)
		return
	var show_first := active_hud and last_ring==Vector3.INF and OS.get_environment("SHOW_TAB")=="1"
	if show_first or not active_hud and (last_ring.distance_to(ring)>1.6 or _seconds()>=recheck):
		await _read_tab(d,ring)
		return
	if strip.is_empty():
		await _rest(d,0.10)
		return
	var goal: String = strip.goal
	var around := me-trunk
	var toward := _flat(ring)-trunk
	var gap := me.distance_to(_flat(ring))
	var angle := around.signed_angle_to(toward,Vector3.UP)
	if previous!=goal or marked.distance_to(ring)>2.2:
		previous = goal
		marked = ring
		tried = 0
		_last_log = -10.0
	if now-_last_log>3.0:
		_last_log = now
		print("POT_HINT ",JSON.stringify({"t":now,"goal":goal,"glyph":strip.get("school",""),
			"mark":_xyz(ring),"feet":_xyz(me),"tries":tried}))
	# Keep a lane around the trunk when the strip says to go round or
	# the marked root lies on the opposite side. No path/AI queries.
	var out := around.normalized()
	var left := Vector3.UP.cross(out)
	var go_round := goal==Loc.t(ROUND_TREE)
	if not active_hud and (go_round or absf(angle)>1.12):
		var direction := signf(angle) if absf(angle)>0.24 else side
		var steer := left*direction+out*clampf((5.9-around.length())*0.68,-0.85,1.45)
		var dash := absf(angle)>1.38 and now>next_step and around.length()<7.4
		if dash:
			next_step = now+2.5
		await _walk(d,steer,dash,0.20)
		return
	# Wait for the visible mana bar on our feet. Keep moving sideways,
	# close long shots and steer away from the greenhouse walls.
	var reserve := 16.0 if strip.school!="fire" else 12.0
	if d.caster.pool.mana<reserve or gap>7.6:
		if now>next_side:
			side = signf(angle) if absf(angle)>0.46 else -side
			next_side = now+dice.randf_range(0.62,1.10)
		var dir := left*side+out*clampf((5.9-around.length())*0.58,-1.35,1.5)
		if gap>6.2:
			dir += me.direction_to(_flat(ring))*1.2
		if absf(me.x)>8.0:
			dir.x = -signf(me.x)
		if absf(me.z)>8.0:
			dir.z = -signf(me.z)
		await _walk(d,dir,false,0.20)
		return
	if gap<1.9 or tried>=2:
		side *= -1.0
		var away := (me-_flat(ring)).normalized()
		var shift := left*side+away*(1.2 if gap<1.9 else 0.15)
		if around.length()<4.2:
			shift += out
		await _walk(d,shift,false,0.44)
		tried = 0
		return
	# Aim only at the mark. If a different clue takes its place mid-stroke,
	# keep aiming at the old location instead of anticipating the new one.
	var aim := func() -> Vector3:
		if active_hud and _hud().get("goal","")!=goal:
			return ring
		var target: Vector3 = d.clue.focus()
		return target if target.distance_to(ring)<1.7 else ring
	var drawn := gestures
	await act(d,{"school":strip.school,"form":"bolt" if strip.get("bolt",true) else "burst",
		"aim":aim,"size":dice.randf_range(0.125,0.138),"speed":dice.randf_range(1.17,1.44),"noise":0.15,
		"delay":dice.randf_range(0.31,0.47),"seed":dice.randi(),"mana":reserve})
	if gestures>drawn:
		tried += 1

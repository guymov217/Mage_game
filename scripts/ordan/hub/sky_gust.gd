extends Node3D
## One committed lateral gust. Uses the Cloud's existing arena-trap handshake
## so it cannot stack a second windup. No strike damage, no scripts on the boss.
const Art := preload("res://scripts/ordan/hub/sky_music_art.gd")
const TELL := 1.60
const PUSH := 0.42
const HALF_WIDTH := 0.91
const HALF_LENGTH := 2.26
const WIND_SPEED := 2.88
var phase := "off"
var d: CreatureDirector
var left := 0.0
var mark := Vector3.ZERO
var drift := Vector3.BACK
var turn := 0
var blocked := false
var landed := false
var _next := 0.0
var _drawn := -1
var _sheet: VoxelShape
var _kite: VoxelShape
var _last_eye := Vector3.ZERO
var _still := false


func start(trial: CreatureDirector) -> void:
	d = trial
	phase = "rest"
	_next = d.clock+0.44
	_last_eye = d.active[0].pos()
	if d.yard.headless:
		return
	var prefs: Variant = Save.get_value("settings",{})
	_still = prefs is Dictionary and prefs.get("camera_motion","") in ["reduced","off"]
	_sheet = VoxelShape.new()
	add_child(_sheet)
	_sheet.visible = false
	_kite = VoxelShape.new()
	add_child(_kite)
	_kite.set_cubes(Art.kite())
	_kite.visible = false


func stop() -> void:
	phase = "off"
	if _sheet:
		_sheet.visible = false
	if _kite and d.victory:
		_kite.position = _last_eye
		_kite.position.y = clampf(_last_eye.y,1.85,3.16)
		_kite.rotation.y = PI if d.player().x>_last_eye.x else 0.0
		_kite.visible = true
		if not _still:
			var finish := _kite.position
			_kite.position -= Vector3.UP*0.85
			_kite.scale = Vector3.ONE*0.09
			var tween := create_tween().set_parallel(true)
			tween.tween_property(_kite,"scale",Vector3.ONE,0.58).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(_kite,"position",finish,0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func warning() -> String:
	return "Raise your Ward or step out of the wind!" if phase=="tell" else ""


func _safe(time: float) -> bool:
	var f: Fighter = d.wizard.f
	if not f.alive or f.state!="stand" or f.torso.freeze or is_instance_valid(f.grabbed_by) or d.has_effect("root"):
		return false
	for a: Creature in d.active:
		var m := a.memory
		if not m.get("storm",false) or m.hungry or a.age<m.recover_until or a.age<m.inhale_until or a.telegraph>0.0:
			return false
		if a.age+time>=float(m.fed)+float(m.fast_s):
			return false
	return true


func _start_gust() -> void:
	mark = d.player().slide(Vector3.UP)
	# Push inwards if the caster stands near a roof edge.
	drift = Vector3.BACK if turn%2==0 else Vector3.FORWARD
	if absf(mark.z)>1.15:
		drift = Vector3.FORWARD if mark.z>0.0 else Vector3.BACK
	turn += 1
	left = TELL
	phase = "tell"
	_drawn = -1
	landed = false
	blocked = false


func _rest() -> void:
	phase = "rest"
	_next = d.clock+2.2
	if _sheet:
		_sheet.visible = false


func _push() -> void:
	var p := d.player()
	var delta := p-mark
	if absf(delta.x)>HALF_WIDTH or absf(delta.z)>HALF_LENGTH or p.y>1.93 or DuelDodge.passing(d.wizard.f):
		return
	if d.warded():
		blocked = true
		d.flash(p-drift*0.44,Color("a5fff2"),0.42)
		return
	var inlet := mark-drift*HALF_LENGTH+Vector3.RIGHT*delta.x+Vector3.UP*p.y
	if not d.projectiles._ray(inlet,p,d.projectiles.COVER|SpellLayers.LAYER_SPELL).is_empty():
		return
	# A real impulse on the moving body, once. Walls and other cover keep
	# their existing physics. No teleport and no additional actor damage.
	for part: VoxelPart in d.wizard.f.parts:
		if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
			part.apply_central_impulse(drift*WIND_SPEED*part.mass)
	landed = true


func tick(dt: float) -> void:
	if phase=="off" or d.finished or d.active.is_empty():
		return
	_last_eye = d.active[0].pos()
	if phase=="rest":
		if d.clock<_next or d.drawing() or d.yard.caster.charged() or not _safe(TELL+PUSH+0.18):
			return
		_start_gust()
	elif not _safe(0.0):
		_rest()
		return
	else:
		left = maxf(0.0,left-dt)
		if phase=="tell" and left<=0.0:
			phase = "fire"
			left = PUSH
			_drawn = -1
			_push()
		elif phase=="fire" and left<=0.0:
			_rest()
			return
	if _sheet:
		var frame := floori(d.clock*24)
		if _drawn!=frame:
			_drawn = frame
			_sheet.visible = true
			_sheet.set_cubes(Art.squall(mark,drift,HALF_LENGTH,HALF_WIDTH,
				phase=="fire",left/(PUSH if phase=="fire" else TELL),_still))

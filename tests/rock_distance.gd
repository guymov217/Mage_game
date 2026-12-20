extends "res://tests/knockback_film.gd"
## --fixed-fps 60 --write-movie rock.avi -- --probe rock_distance
## The same 12.6 N s hit fixture as the first impact in knockback_film.
## Sample the actual mesh after drawing, normalized to a 960 x 540 picture.
## Project both positions in the same frame to cancel view kick and bob.

const RANGE_M := 12.0
const REQUIRED_PX := 15.0
const HZ := 60.0
var _view: MagisterCam
var _before := Vector3.ZERO
var _at_hit := -1
var _peak := 0.0
var _rock := false
var _elapsed := 0.0
var _step := 0.0


func _panes() -> void:
	which = 0
	_view = MagisterCam.attach(caster)
	cams.append(_view)


func _feel() -> void:
	super._feel()
	feel.set("fps", HZ)


func _process(delta: float) -> void:
	_step = delta / maxf(Engine.time_scale, 0.00001)
	if feel != null:
		feel.call("tick", 1.0 / HZ)


func _sample() -> void:
	if not is_instance_valid(focus) or focus.head.mmi == null:
		return
	var drawn := focus.head.mmi.global_position
	if _at_hit < 0:
		_before = drawn
		return
	var frame := Engine.get_process_frames() - _at_hit
	if frame > 0:
		_elapsed += _step
	if _elapsed > 0.201:
		return
	var size := get_viewport().get_visible_rect().size
	var pos := _view.unproject_position(drawn)
	var offset := pos.distance_to(_view.unproject_position(_before)) * 540.0 / size.y
	if frame >= 0 and _elapsed <= 0.100001 and Rect2(Vector2.ZERO, size).has_point(pos):
		_peak = maxf(_peak, offset)
	print("ROCK frame ", frame, " ms ", snappedf(_elapsed * 1000.0, 0.1), " px ", snappedf(offset, 0.01), " head ", pos, " physical ", focus.head.global_position)


func _run() -> void:
	if court.headless:
		get_tree().quit(2)
		return
	var at := CASTER + Vector3.BACK * RANGE_M
	var f := _wiz(at)
	_follow(f, CASTER)
	RenderingServer.frame_post_draw.connect(_sample)
	court.knock.pushed.connect(func(who: Fighter, info: Dictionary) -> void:
		if who == f and _at_hit < 0:
			_rock = int(info.tier) == Knockback.ROCK
			_at_hit = Engine.get_process_frames())
	await _secs(1.4)
	var range_m := caster.f.torso.global_position.distance_to(f.torso.global_position)
	print("ROCK range ", range_m, " camera ", _view.global_position.distance_to(f.head.global_position), " fov ", _view.fov)
	await _bolt(f, f.torso, 12.6, "fire", 0.07)
	await _secs(2.0)
	var passed := absf(range_m - RANGE_M) < 0.1 and _rock and _peak >= REQUIRED_PX and f.state == "stand"
	print("ROCK peak ", snappedf(_peak, 0.01), " px state ", f.state, " pass ", passed)
	RenderingServer.frame_post_draw.disconnect(_sample)
	set_process(false)
	await _clear()
	court.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if passed else 1)

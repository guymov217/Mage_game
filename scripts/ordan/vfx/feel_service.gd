class_name FeelService
extends Node
## Combat feel (bible 6.1, 6.2; DESIGN "היד מרגישה את הקסם": a strong hit stops both bodies for 40-60 ms).
## HITSTOP, scaled by the impact's energy (its HitEvent's momentum against cover.strong_hit_J), in whole rendered frames
## (frame-exact: counted by tick(), never by a timer, never over the 60 ms cap). Two modes:
##   OFFLINE (practice, the lab, academy tests): Engine.time_scale dips to 0.05 for the stop and comes back over 2 frames.
##   NETWORKED: presentation only. The simulation is never touched (time_scale stays, input is never delayed); `frozen`
##              tells the renderer (VfxDirector, effects) to hold the peak frame, then catch up over 80 ms.
## Stacking: a second hitstop within 150 ms extends the first to its own length, never adds.
## CAMERA: the caster's release kick (pitch up by size, +0.2 deg at full charge; a 4 cm push back for Burst/Nova), the
## victim's kick away from the hit plus a trauma shake (rotation only: trauma^2 x 1.2 deg at 25 Hz, roll <= 0.3 deg), shake
## falling to 0 at 8 m, the total clamped at 2 deg and 2 cm, scaled by the settings (default 70%; reduce motion: kicks 30%,
## no shake), and nothing at all while the camera is frozen for drawing.
## Local presentation only: nothing here is sent over the network or feeds back into physics.

enum Mode { OFFLINE, NETWORKED }

signal hitstop_started(frames: int, klass: int)
signal hitstop_ended()

var mode: int = Mode.OFFLINE
var fps := 60.0                    # the render rate hitstop frames are counted at
var base_time_scale := 1.0         # what time_scale returns to (the lab's slow-mo)
var drive_time_scale := true       # OFFLINE: write Engine.time_scale (tests switch it off)
var hitstop_enabled := true        # network duels switch off the picture stop too
var frames_left := 0               # frames of hitstop still to hold
var recover_left := 0
var frame := 0                     # rendered frames counted by tick()
var last_hit_frame := -100000
var frozen := false                # the peak is held (both modes)
var catchup := 0.0                 # NETWORKED: 1 -> 0 over catchup_ms after a stop (the renderer eases in)
var stops: Array = []              # [{frame, J, klass, frames}] (tests)

# camera
var shake_scale := 0.7
var reduce_motion := false
var camera_frozen := false         # drawing: no kick, no shake
var trauma := 0.0
var kicks: Array = []              # {deg: Vector3 (pitch, yaw, roll), push: Vector3, t, attack, recover}
var _noise_seed := 0
var _t := 0.0
var _cam: Camera3D = null
var _cam_base := Transform3D()
var _cam_set := Transform3D()


func _init() -> void:
	name = "FeelService"
	fps = VfxData.f("vfx.fps_ref")
	shake_scale = VfxData.f("vfx.cam.scale_default")
	_noise_seed = VfxSeed.fnv("feel")


func _ready() -> void:
	add_to_group(&"ordan_motion_preferences")
	var save := get_node_or_null("/root/Save")
	var prefs: Variant = save.get_value("settings",{}) if save else {}
	if prefs is Dictionary and prefs.has("camera_motion"):
		set_motion_preference(str(prefs.camera_motion))


## This is purely a camera preference. It never changes hit timing or aim.
func set_motion_preference(mode: String) -> void:
	reduce_motion = mode in ["reduced","off"]
	shake_scale = 0.0 if mode == "off" else VfxData.f("vfx.cam.scale_default")


# ------------------------------------------------------------------------------------------------ hitstop

## The hitstop class of an impact: 0 graze .. 4 great. `J`: the HitEvent's momentum (N s). flags: bone (a broken bone:
## at least heavy), great (a sever, a Ward break, a charged great spell: great), charge (>= 2.0: +1 class).
static func klass_of(J: float, flags := {}) -> int:
	var strong := Tuning.f("cover.strong_hit_J")
	var bounds: Array = VfxData.arr("vfx.hitstop.class_J_mult")
	var k := 0
	for b in bounds:
		if J >= float(b) * strong:
			k += 1
	if bool(flags.get("bone", false)):
		k = maxi(k, 3)
	if bool(flags.get("great", false)):
		k = 4
	if float(flags.get("charge", 1.0)) >= VfxData.f("vfx.charge.hitstop_class_at") and k > 0:
		k += 1
	return clampi(k, 0, bounds.size())


static func ms_of(klass: int) -> float:
	var ms: Array = VfxData.arr("vfx.hitstop.ms")
	return minf(float(ms[clampi(klass, 0, ms.size() - 1)]), VfxData.f("vfx.hitstop.cap_ms"))


## Whole frames at `fps_` for a class: never longer than its ms (so never over the cap), at least 1 if it stops at all.
static func frames_of(klass: int, fps_ := 60.0) -> int:
	var ms := ms_of(klass)
	if ms <= 0.0:
		return 0
	return maxi(1, int(floorf(ms * fps_ / 1000.0 + 0.0001)))


## An impact of `J` N s happened this frame: start (or extend) the stop. Returns the frames held.
func hit(J: float, flags := {}) -> int:
	if not hitstop_enabled:
		return 0
	var k := klass_of(J, flags)
	var n := frames_of(k, fps)
	stops.append({"frame": frame, "J": J, "klass": k, "frames": n})
	if n <= 0:
		return 0
	var window := int(ceil(VfxData.f("vfx.hitstop.stack_ms") * fps / 1000.0))
	if frames_left > 0 and frame - last_hit_frame <= window:
		frames_left = maxi(frames_left, n)      # extends to its own length, never adds
	else:
		frames_left = n
	last_hit_frame = frame
	if not frozen:
		frozen = true
		hitstop_started.emit(frames_left, k)
	_apply_scale()
	return frames_left


## Once per rendered frame, before the effects advance. Counts the stop down in whole frames.
func tick(dt_real: float) -> void:
	frame += 1
	_t += dt_real
	if frames_left > 0:
		frames_left -= 1
		if frames_left == 0:
			frozen = false
			recover_left = VfxData.i("vfx.hitstop.recover_frames")
			catchup = 1.0
			hitstop_ended.emit()
	elif recover_left > 0:
		recover_left -= 1
	if catchup > 0.0:
		catchup = maxf(0.0, catchup - dt_real / (VfxData.f("vfx.hitstop.catchup_ms") / 1000.0))
	_apply_scale()
	_tick_camera(dt_real)


func _apply_scale() -> void:
	if mode != Mode.OFFLINE or not drive_time_scale:
		return
	var dip := VfxData.f("vfx.hitstop.time_scale")
	if frames_left > 0:
		Engine.time_scale = base_time_scale * dip
	elif recover_left > 0:
		var n := float(VfxData.i("vfx.hitstop.recover_frames"))
		Engine.time_scale = base_time_scale * lerpf(1.0, dip, float(recover_left) / (n + 1.0))
	else:
		Engine.time_scale = base_time_scale


## The time scale the presentation shows (NETWORKED: 0 while frozen, easing back during the catch-up).
func presentation_scale() -> float:
	if frozen:
		return 0.0
	return 1.0


# ------------------------------------------------------------------------------------------------ camera

## The caster's release kick (bible 6.2). size 0..2, charge 1..2.5; burst: a push back instead of pitch.
func release_kick(size: int, charge: float, burst := false, back := Vector3.BACK) -> void:
	if camera_frozen:
		return
	var crange: Array = VfxData.arr("vfx.charge.range")
	var full := clampf((charge - float(crange[0])) / (float(crange[1]) - float(crange[0])), 0.0, 1.0)
	var deg := VfxData.at("vfx.cam.release_kick_deg", size) + VfxData.f("vfx.cam.release_kick_charge_deg") * full
	var k := {"deg": Vector3(deg, 0, 0) if not burst else Vector3.ZERO, "push": back.normalized() * VfxData.f("vfx.cam.burst_push_m") if burst else Vector3.ZERO,
		"t": 0.0, "attack": VfxData.f("vfx.cam.release_kick_frames") / fps, "recover": VfxData.f("vfx.cam.release_recover_ms") / 1000.0}
	kicks.append(k)


## The victim's kick away from the hit (`dir_local`: the hit's direction in the camera's frame) and trauma, by class.
func victim_kick(klass: int, dir_local: Vector3) -> void:
	if camera_frozen:
		return
	if klass >= 2:
		var rng: Array = VfxData.arr("vfx.cam.victim_kick_deg")
		var deg := lerpf(float(rng[0]), float(rng[1]), clampf(float(klass - 2) / 2.0, 0.0, 1.0))
		var d := dir_local.normalized() if dir_local.length() > 0.001 else Vector3.FORWARD
		# away from the hit: a hit from the right turns the view left; from the front, pitches up.
		kicks.append({"deg": Vector3(deg * clampf(-d.z, 0.3, 1.0), -deg * d.x, 0.0), "push": Vector3.ZERO, "t": 0.0,
			"attack": VfxData.f("vfx.cam.victim_kick_frames") / fps, "recover": VfxData.f("vfx.cam.victim_recover_ms") / 1000.0})
	add_trauma(float(VfxData.arr("vfx.cam.trauma_by_class")[clampi(klass, 0, 4)]))


## Trauma from an impact `dist` m from the camera: none beyond 8 m (except a great one or a structure collapse).
func impact_near(klass: int, dist: float, always := false) -> void:
	var rng := VfxData.f("vfx.cam.shake_range_m")
	var k := clampf(1.0 - dist / rng, 0.0, 1.0)
	if always and k <= 0.0:
		k = 0.25
	add_trauma(float(VfxData.arr("vfx.cam.trauma_by_class")[clampi(klass, 0, 4)]) * k)


func add_trauma(a: float) -> void:
	if camera_frozen:
		return
	trauma = clampf(trauma + a, 0.0, 1.0)


func _tick_camera(dt: float) -> void:
	var dec: Array = VfxData.arr("vfx.cam.trauma_decay_s")
	trauma = maxf(0.0, trauma - dt / float(dec[1]))
	var k := 0
	while k < kicks.size():
		var kk: Dictionary = kicks[k]
		kk.t = float(kk.t) + dt
		if float(kk.t) > float(kk.attack) + float(kk.recover):
			kicks.remove_at(k)
			continue
		k += 1
	if _cam != null and is_instance_valid(_cam):
		_apply_camera()


## The camera offset now: [rotation in degrees (pitch, yaw, roll), translation (m, camera frame)], clamped.
func offset() -> Array:
	if camera_frozen:
		return [Vector3.ZERO, Vector3.ZERO]
	var rot := Vector3.ZERO
	var push := Vector3.ZERO
	# (kicks are at their nominal size at the default slider; the slider scales them with the shake)
	var kick_k := (VfxData.f("vfx.cam.reduce_motion_kick") if reduce_motion else 1.0) * shake_scale / VfxData.f("vfx.cam.scale_default")
	for kk: Dictionary in kicks:
		var t := float(kk.t)
		var a := float(kk.attack)
		var env := t / a if t < a and a > 0.0 else (1.0 - ease(clampf((t - a) / float(kk.recover), 0.0, 1.0), 0.4))
		rot += (kk.deg as Vector3) * env * kick_k
		push += (kk.push as Vector3) * env * kick_k
	if not reduce_motion and trauma > 0.0:
		var amp := trauma * trauma * VfxData.f("vfx.cam.shake_deg") * shake_scale
		var hz := VfxData.f("vfx.cam.shake_hz")
		var roll_max := VfxData.f("vfx.cam.shake_roll_max_deg")
		rot += Vector3(_noise(_t * hz, 0) * amp, _noise(_t * hz, 1) * amp, clampf(_noise(_t * hz, 2) * amp, -roll_max, roll_max))
	var clamp_deg := VfxData.f("vfx.cam.clamp_deg")
	if rot.length() > clamp_deg:
		rot = rot.normalized() * clamp_deg
	var tmax := VfxData.f("vfx.cam.translate_max_m")
	if push.length() > tmax:
		push = push.normalized() * tmax
	return [rot, push]


## Value noise in [-1, 1], smooth between integer knots, seeded (deterministic).
func _noise(x: float, ch: int) -> float:
	var i := int(floorf(x))
	var f := x - float(i)
	var a := _hash01(i, ch) * 2.0 - 1.0
	var b := _hash01(i + 1, ch) * 2.0 - 1.0
	return lerpf(a, b, f * f * (3.0 - 2.0 * f))


func _hash01(i: int, ch: int) -> float:
	return float(VfxSeed.fnv("%d|%d|%d" % [_noise_seed, i, ch]) & 0xffff) / 65535.0


## Drive `cam` (a static camera, or one a rig moves every frame: the offset is put on top of whatever it holds).
func attach_camera(cam: Camera3D) -> void:
	if _cam != null and is_instance_valid(_cam) and _cam.transform == _cam_set:
		_cam.transform = _cam_base
	_cam = cam
	if cam != null:
		_cam_base = cam.transform
		_cam_set = cam.transform


func _apply_camera() -> void:
	if _cam.transform != _cam_set:
		_cam_base = _cam.transform      # (a rig moved it this frame: that is the new base)
	var o := offset()
	var r: Vector3 = o[0]
	var b := _cam_base.basis * Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	_cam_set = Transform3D(b, _cam_base.origin + _cam_base.basis * (o[1] as Vector3))
	_cam.transform = _cam_set


func _exit_tree() -> void:
	if mode == Mode.OFFLINE and drive_time_scale:
		Engine.time_scale = base_time_scale

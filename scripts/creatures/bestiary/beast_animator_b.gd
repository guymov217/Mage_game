extends CreatureAnimator
## CreatureAnimator with the design files' pose tracks (docs/bestiary/<id>.md "Attack pose tracks"; beast_kit_b.gd): a key's pose is
## REACHED at its own time (the blend into key i+1 runs over the gap between the keys, eased), a hold is a pair of equal keys, and
## the track's root offsets ([x side, y up, z toward the target], metres) move the drawing over the bodies (small offsets: a coil's
## crouch, a rear, a sway; a leap or a fall is the body's own physics, so offsets past root_max_m are left to it). State loops
## (idle, breathe) use play_state as before; procedural layers and the flinch stay on top.

const ROOT_MAX_M := 0.3   # (impl: past this a root offset is real motion, done by the brain's physics, never drawn)

var _keys: Array = []      # [[t, pose, root]]
var _k0 := 0.0
var _dur := 0.0
var _seg := -1
var root_now := Vector3.ZERO
var extra_root := Vector3.ZERO   # a brain's own drawn offset (a sway, a bob), added to the track's
var extra_turn := Vector3.ZERO   # a brain's own drawn tilt (rad, euler), on top of the bodies


func track(keys: Array, dur: float) -> void:
	_keys = keys
	_k0 = t
	_dur = dur
	_seg = -1
	if keys.is_empty():
		return
	var first: Array = keys[0]
	if float(first[0]) <= 0.0001:
		pose(String(first[1]), 0.04)
		_seg = 0


func tracking() -> bool:
	return not _keys.is_empty() and t - _k0 <= _dur + 0.0001


func step(dt: float) -> void:
	super.step(dt)
	var local := t - _k0
	if not _keys.is_empty():
		var n := _keys.size()
		var i := -1
		for j in n:
			if local >= float(_keys[j][0]) - 0.0001:
				i = j
		# (entering a segment: blend toward the NEXT key so it is reached at its own time)
		if i != _seg:
			_seg = i
			var nxt := mini(i + 1, n - 1)
			var gap := float(_keys[nxt][0]) - local
			pose(String(_keys[nxt][1]), maxf(gap, 0.03))
		root_now = _root_at(local)
		if local > _dur + 0.25:
			_keys = []
	else:
		root_now = root_now.move_toward(Vector3.ZERO, dt * 0.6)
	_draw_root()


func _root_at(local: float) -> Vector3:
	var prev := Vector3.ZERO
	var pt := 0.0
	for k: Array in _keys:
		var r: Vector3 = k[2]
		if not r.is_finite():
			continue
		r = r.limit_length(ROOT_MAX_M)
		var kt := float(k[0])
		if local <= kt:
			var u := clampf((local - pt) / maxf(kt - pt, 0.001), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return prev.lerp(r, u)
		prev = r
		pt = kt
	return prev


func _draw_root() -> void:
	var v := c.visual as Node3D
	if v == null or not is_instance_valid(v):
		return
	var off := root_now + extra_root
	if off.length() < 0.0001 and extra_turn.length() < 0.0001:
		return
	# (the torso faces its target along +Z: the track's z is toward it)
	v.transform = Transform3D(Basis.from_euler(extra_turn), off) * v.transform

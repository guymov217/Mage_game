class_name VoxelEmitter
extends GPUParticles3D
## The one primitive for secondaries (bible 8.2 "vfx_voxels"): a GPU emitter of effect cubes. Cube meshes in three sizes
## (S/M/L by a mix, never uniform), lifetimes varied +-40% with L heroes living twice as long, spin (stepped for earth),
## a stepped-position option, emissive (energy) or lit (matter) draw, and sub-emitters (at death, or along the path).
## Deterministic (bible 1.6): the GPU seed is VfxSeed.of(spell, beat, index), and `plan` is the CPU description of what
## it emits (counts, sizes, colours, seeds), the same for the same inputs on every peer and run.
##   var e := VoxelEmitter.make({"amount": 24, "colors": [a, b, c], ...}, seed)
## Process and draw materials are cached per spec signature (bible 6.11: never a material per spawn).

const SHADER_PROCESS := "res://art/shaders/vfx/voxel_particles.gdshader"
const SHADER_EMISSIVE := "res://art/shaders/vfx/fx_voxel_emissive.gdshader"
const SHADER_MATTER := "res://art/shaders/vfx/fx_voxel_matter.gdshader"

## Spec keys that are not process-material parameters (left out of the cache signature).
const NOT_MATERIAL := ["amount", "one_shot", "explosive", "sub", "local", "emit_s", "matter", "underglow", "underglow_energy", "sheen"]
const CACHE_MAX := 256

static var _shaders := {}
static var _gl_single: Shader
static var _process_cache := {}   # signature -> ShaderMaterial
static var _draw_cache := {}      # signature -> BoxMesh with its material
static var live := 0              # emitters alive (the budget's own count; tests read it)

## What this emitter was asked to do (the CPU plan: deterministic).
var plan: Dictionary = {}
var voxels := 0                   # its voxel count (the clutter budget's unit)
var age := 0.0
var span := 0.0                   # how long until everything it emitted is gone
var dim := 1.0                    # the clutter governor's dimming (applied to energy)
var frozen := false
var emit_for := 0.0                # a stream (not one-shot) emits this long, then stops
var _sub: VoxelEmitter = null
var _base_energy := 1.0


static func _shader(path: String) -> Shader:
	if not _shaders.has(path):
		_shaders[path] = load(path)
	return _shaders[path]


## Defaults of a spec; every key a caller may set.
static func defaults() -> Dictionary:
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var mix: Array = VfxData.arr("vfx.voxel_mix")
	return {
		"amount": 16, "life": 0.6, "one_shot": true, "explosive": 1.0, "matter": false,
		"shape": 0, "extents": Vector3(0.05, 0.05, 0.05), "surface": false,
		"direction": Vector3(0, 0, -1), "spread": 30.0, "speed": Vector2(1.0, 2.0), "radial": 0.0,
		"gravity": Vector3(0, -9.8, 0), "gravity_delay": 0.0, "damping": 0.0,
		"sizes": Vector3(float(vm[0]), float(vm[1]), float(vm[2])), "mix": Vector3(float(mix[0]), float(mix[1]), float(mix[2])),
		"hero": VfxData.f("vfx.hero_life_mult"), "life_var": VfxData.f("vfx.life_var"),
		"colors": [Color.WHITE], "weights": Vector3(1, 0, 0), "energy": 1.0, "fade_start": 0.5,
		"spin": Vector2(0.0, 1.0), "rot_step_deg": 0.0, "rot_step_s": 0.1, "pos_step_s": 0.0, "stretch": 0.0,
		"flicker_hz": 0.0, "flicker_amp": 0.0, "grow_s": 0.05, "shrink": 0.25,
		"floor": false, "floor_y": 0.0, "bounce": 0.25, "friction": 0.6,
		"underglow": Color(0, 0, 0, 0), "underglow_energy": 0.0, "sheen": 0.0,
		"sub": {}, "sub_mode": 0, "sub_rate": 0.0, "local": false, "emit_s": 0.0,
	}


## An emitter for `spec` (merged over defaults) seeded by `seed_`. `voxel_scale` (clutter / low graphics) scales the amount.
static func make(spec: Dictionary, seed_: int, voxel_scale := 1.0) -> VoxelEmitter:
	var sp := defaults()
	sp.merge(spec, true)
	var e := VoxelEmitter.new()
	e.name = "VoxelEmitter"
	e._configure(sp, seed_, voxel_scale)
	return e


## The deterministic plan of a spec: what the emitter will emit (no GPU needed). Tests compare plans.
static func plan_of(spec: Dictionary, seed_: int, voxel_scale := 1.0) -> Dictionary:
	var sp := defaults()
	sp.merge(spec, true)
	var amount := maxi(1, int(round(float(sp.amount) * voxel_scale)))
	var life := float(sp.life)
	var longest := life * (1.0 + float(sp.life_var)) * float(sp.hero)
	# A CPU sample of the first particles' size classes and lives, from the same seed (the GPU draws its own from the
	# same seed; this sample is what tests and the budget see).
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var m: Vector3 = sp.mix
	var counts := [0, 0, 0]
	for k in amount:
		var pick := r.randf() * (m.x + m.y + m.z)
		var cls := 0 if pick < m.x else (1 if pick < m.x + m.y else 2)
		counts[cls] += 1
	var emit_s := float(sp.emit_s) if not bool(sp.one_shot) else 0.0
	return {"amount": amount, "seed": seed_, "life": life, "longest": longest, "classes": counts,
		"span": emit_s + longest, "matter": bool(sp.matter), "colors": (sp.colors as Array).map(func(c: Color) -> String: return c.to_html(false))}


func _configure(sp: Dictionary, seed_: int, voxel_scale: float) -> void:
	plan = plan_of(sp, seed_, voxel_scale)
	voxels = int(plan.amount)
	_base_energy = float(sp.energy)
	amount = voxels
	lifetime = float(plan.longest)
	one_shot = bool(sp.one_shot)
	explosiveness = float(sp.explosive)
	use_fixed_seed = true
	seed = seed_
	local_coords = bool(sp.local)
	fixed_fps = 0
	interpolate = false
	fract_delta = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not bool(sp.matter) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	span = float(plan.span)
	emit_for = float(sp.emit_s)
	process_material = _process_material(sp)
	draw_pass_1 = _draw_mesh(sp)
	emitting = false
	if not (sp.sub as Dictionary).is_empty():
		_sub = VoxelEmitter.make(sp.sub, seed_ ^ 0x5bd1e995, voxel_scale)
		_sub.one_shot = false
		_sub.emitting = true
		_sub.amount_ratio = 1.0
		add_child(_sub)
		sub_emitter = NodePath(_sub.name)
		voxels += _sub.voxels
		span += float(_sub.plan.longest)
	live += 1


func _exit_tree() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		live -= 1


func fire() -> void:
	restart()
	emitting = true


## Per frame from the director: age, the hitstop hold (frozen: the cubes stop where they are), the governor's dimming.
func step(dt: float, hold := false) -> void:
	if hold != frozen:
		frozen = hold
		speed_scale = 0.0 if hold else 1.0
		if _sub != null:
			_sub.speed_scale = speed_scale
	if not frozen:
		age += dt
		if not one_shot and emitting and age >= emit_for:
			emitting = false


func set_dim(k: float) -> void:
	if is_equal_approx(k, dim):
		return
	dim = k
	var pm := process_material as ShaderMaterial
	if pm != null:
		# (The cached material is shared: a dimmed emitter takes its own copy, once.)
		if pm.has_meta("shared"):
			pm = pm.duplicate() as ShaderMaterial
			pm.remove_meta("shared")
			process_material = pm
		pm.set_shader_parameter("energy", _base_energy * dim)


func finished() -> bool:
	return age >= span


static func _sig(sp: Dictionary, keys: Array) -> String:
	var parts := []
	for k: String in keys:
		parts.append(str(sp.get(k)))
	return "|".join(parts)


static func _process_material(sp: Dictionary) -> ShaderMaterial:
	var sig := _sig(sp, sp.keys().filter(func(k: String) -> bool: return not NOT_MATERIAL.has(k)))
	if _process_cache.has(sig):
		return _process_cache[sig]
	if _process_cache.size() >= CACHE_MAX:
		_process_cache.clear()   # (live emitters keep their own reference; the cache never grows without bound)
	var m := ShaderMaterial.new()
	# GLES3 has no emit_subparticle intrinsic, even behind a uniform
	# branch. Specialize only the already inactive mode. Requests for
	# sub-emission still use the full shader, as do all RD renderers.
	var process := _shader(SHADER_PROCESS)
	if int(sp.sub_mode) == 0 and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		if _gl_single == null:
			_gl_single = Shader.new()
			_gl_single.code = "#define ORDAN_NO_SUB_EMISSION\n" + process.code
		process = _gl_single
	m.shader = process
	var cols: Array = sp.colors
	var c0: Color = cols[0]
	var c1: Color = cols[1] if cols.size() > 1 else c0
	var c2: Color = cols[2] if cols.size() > 2 else c1
	var w: Vector3 = sp.weights
	if cols.size() > 1 and is_equal_approx(w.y, 0.0) and is_equal_approx(w.z, 0.0):
		w = Vector3(1, 1, 1 if cols.size() > 2 else 0)
	var params := {
		"emit_shape": int(sp.shape), "emit_extents": sp.extents, "emit_surface": bool(sp.surface), "direction": sp.direction,
		"spread_deg": float(sp.spread), "speed": sp.speed, "radial_speed": float(sp.radial), "gravity": sp.gravity,
		"gravity_delay": float(sp.gravity_delay), "damping": float(sp.damping), "voxel_sizes": sp.sizes, "voxel_mix": sp.mix,
		"hero_life_mult": float(sp.hero), "life_var": float(sp.life_var), "life_base": float(sp.life),
		"color_a": c0, "color_b": c1, "color_c": c2, "color_weights": w, "energy": float(sp.energy), "fade_start": float(sp.fade_start),
		"spin_rps": sp.spin, "rot_step_deg": float(sp.rot_step_deg), "rot_step_s": float(sp.rot_step_s), "pos_step_s": float(sp.pos_step_s),
		"stretch": float(sp.stretch), "flicker_hz": float(sp.flicker_hz), "flicker_amp": float(sp.flicker_amp), "grow_s": float(sp.grow_s),
		"shrink_frac": float(sp.shrink), "collide_floor": bool(sp.floor), "floor_y": float(sp.floor_y), "bounce": float(sp.bounce),
		"friction": float(sp.friction), "sub_mode": int(sp.sub_mode), "sub_rate": float(sp.sub_rate),
	}
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	m.set_meta("shared", true)
	_process_cache[sig] = m
	return m


static func _draw_mesh(sp: Dictionary) -> Mesh:
	var matter := bool(sp.matter)
	var sig := "%s|%s|%s|%s" % [matter, sp.underglow, sp.underglow_energy, sp.sheen]
	if _draw_cache.has(sig):
		return _draw_cache[sig]
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var m := ShaderMaterial.new()
	m.shader = _shader(SHADER_MATTER if matter else SHADER_EMISSIVE)
	if matter:
		m.set_shader_parameter("underglow", sp.underglow)
		m.set_shader_parameter("underglow_energy", float(sp.underglow_energy))
		m.set_shader_parameter("sheen", float(sp.sheen))
	bm.material = m
	_draw_cache[sig] = bm
	return bm


## Drops the caches (tests: a clean slate).
static func clear_caches() -> void:
	_process_cache.clear()
	_draw_cache.clear()

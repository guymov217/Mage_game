extends "res://tests/runes_film.gd"
## INTEGRATION SHOW (CLAUDE.md "INTEGRATE OFTEN"; main.gd -- --probe integration_show): the merged features meeting in one
## scene, for the combined clip of an integration run. Not in the gate. Drawing and measuring only: every blow goes through
## the game's real path (HitQueue -> SpellHits.apply -> Knockback + Fighter.apply_hit + HitChips; SolidPieces for spell
## matter; RuneTrap for the rune), nothing is staged on the body.
##   ACT=lab (default)  ONE wizard on the VFX lab's stage, never respawned between the beats:
##                      1. a frost Snare (the runes film's rune): he walks onto it, his foot trips it, frost roots him and
##                         the crown pushes him (RuneTrap, data/runes.json);
##                      2. a frost-blade cut through his forearm in three blows (stage one, deeper, off): cutting HitEvents
##                         with the blade's edge line (SpellHits.set_edge, as ordan_sever_show and test_ordan_sever_any cut:
##                         the cutting spells' own executors are P3-2), each through HitQueue, so the cut pushes and chips too;
##                      3. a great charged stone Bolt from the caster at his chest: its chunk strikes once (the knockback
##                         throws him), chips voxels where it lands, its flakes lodge in him, the chunk drops;
##                      4. the aftermath, close: the stones still in him, the stump, the chipped robe and flesh.
##   ACT=creature       a trial (TRIAL=alchemy_toad by default) on the game's own camera: the player's wizard draws a stone
##                      Bolt and then a frost Bolt at the creature through the real CasterInput -> Caster -> trial executor
##                      path (as tests/test_trial_spells.gd draws them). Creatures live in the trial's own room and are hit
##                      by the trial executor (scripts/creatures/creature_spells.gd), not by the duel stage's SolidPieces:
##                      they cannot stand on the lab's stage, so the creature is its own shot of the clip.
## Video only (--write-movie), captioned; prints MEASURE_INTEG <beat> {json} for the report and CUT in/out for the edit.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
##     --fixed-fps 30 --write-movie lab.avi -- --probe integration_show
##   ACT=creature ... --write-movie creature.avi -- --probe integration_show

const SEVER_SHOW := preload("res://tests/ordan_sever_show.gd")
const CUT_PART := ["fore", "R", "across"]  # (slot, side, angle: as ordan_sever_show's VIDEO row "A forearm off - a level cut")
const CUT_EVERY_S := 0.7                   # the blows of the cut, this far apart
const CUT_BLOWS_MAX := 4
const BLADE_S := 0.14                      # the drawn blade's sweep across the forearm
const STONE_SIZE := 2                      # a great Bolt ...
const STONE_HOLD_FRAMES := 18              # (the orb held at the wand, effect frames)
const STONE_SLOW := 0.5                    # ... watched at half speed from just before its release
const TITLE_S := 2.6
const AFTERMATH_S := 3.2
const CREATURE_GAP_S := 3.0                # (the creature act: seconds between and after the two casts)

var act := OS.get_environment("ACT") if OS.get_environment("ACT") != "" else "lab"
var _cutter: Node3D = null               # (ordan_sever_show's cut geometry, never in the tree)
var _cut := {}
var _blade: MeshInstance3D = null
var _blade_t := -1.0
var _vox0 := 0
var _top: Label = null
var _rows := {}                          # what each beat measured

# the creature act
var _d: CreatureDirector = null
var _ct := 0.0
var _cstate := 0
var _clabel: Label = null
var _csub: Label = null


func _ready() -> void:
	if act == "creature":
		_creature_ready()
		return
	super._ready()
	_cutter = SEVER_SHOW.new()
	moments = [
		{"name": "title", "kind": "title", "setup": "dummy", "settle_s": 0.0, "cam": "side",
			"title": "Integration 2026-12-19-a", "sub": "the merged branches on the VFX lab's stage: one wizard takes a rune, a cut and a stone"},
		{"name": "rune", "kind": "rune", "setup": "", "settle_s": float(_rl.settle_s), "school": "ice", "cam": "side", "cut_in": "play",
			"title": spell_name("ice", "rune", 1), "sub": "he steps on the snare: " + String(WHAT.ice)},
		{"name": "cut", "kind": "cut", "setup": "", "settle_s": 0.3, "cam": "i_cut",
			"title": "A frost blade through his forearm", "sub": "injected cutting blows (the cutting spells' executors are not in yet): held on first, then off"},
		{"name": "stone", "kind": "stone", "setup": "", "settle_s": 0.2, "cam": "i_stone", "slowmo": STONE_SLOW, "linger_s": 3.0,
			"title": spell_name("earth", "bolt", STONE_SIZE), "sub": "great and fully charged, at his chest (half speed)"},
		{"name": "stone2", "kind": "stone", "setup": "", "settle_s": 0.6, "cam": "i_stone2", "slowmo": STONE_SLOW, "linger_s": 2.4,
			"size": 1, "charge": 1.0, "wait_stand": true,
			"title": spell_name("earth", "bolt", 1), "sub": "once he is up: a plain stone Bolt, a stagger, its flakes stick in him (half speed)"},
		{"name": "after", "kind": "after", "setup": "", "settle_s": 0.0, "cam": "i_after",
			"title": "The aftermath", "sub": ""},
	]
	var only := OS.get_environment("ONLY")
	if only != "":
		moments = moments.filter(func(m: Dictionary) -> bool: return String(m.name) in only.split(","))
	solid.contacted.connect(_on_solid)
	_make_top()
	print("INTEGRATION SHOW act=lab moments=%d" % moments.size())


func _make_top() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_top = Label.new()
	_top.position = Vector2(28, 20)
	_top.add_theme_font_override("font", load(String(_rl.caption.sub_font)) as FontFile)
	_top.add_theme_font_size_override("font_size", 20)
	_top.add_theme_constant_override("outline_size", 6)
	_top.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_top.add_theme_color_override("font_color", Color("#c9c2b0"))
	layer.add_child(_top)
	_top.text = "integration/2026-12-19-a (fix round 1)  ·  knockback  ·  voxel loss  ·  solid matter  ·  sever  ·  runes"


# ------------------------------------------------------------------------------------------------ the beats

func _begin(m: Dictionary) -> void:
	super._begin(m)
	_vox0 = _alive(dummy.f) if dummy != null and is_instance_valid(dummy) else 0
	_cut = {}
	if String(m.get("kind", "")) == "after":
		_cap_sub.text = _after_text()


func _play(m: Dictionary) -> void:
	match String(m.get("kind", "")):
		"rune":
			super._play(m)
		"stone":
			if bool(m.get("wait_stand", false)) and dummy.f.state != "stand" and t - float(ms.t0) < 8.0:
				return
			ms.played = true
			ms["solid0"] = solid.pieces.size() + solid.spent.size()
			ms["struck0"] = _pieces_struck()
			ms["stats0"] = solid.stats.duplicate()
			ms["v0"] = _vcom(dummy.f.parts)
			ms["c0"] = _com(dummy.f)
			ms["vmax"] = 0.0
			var ch := float(m.get("charge", (VfxData.arr("vfx.charge.range"))[1]))
			var sz := int(m.get("size", STONE_SIZE))
			ms["J"] = grammar_momentum("earth", sz, ch)
			ms.fx = [play("earth", "bolt", sz, ch, "", "body",
				{"glyph_at": _glyph_at(), "hold_frames": STONE_HOLD_FRAMES, "J": float(ms.J)})]
			print("CUT in frame %d (%s)" % [_frames, m.name])
		"cut":
			ms.played = true
			ms.fx = []
			_cut = _cutter.call("_setup", dummy.f, String(CUT_PART[0]), String(CUT_PART[1]), String(CUT_PART[2]))
			_cut["next_t"] = t
			_cut["done_t"] = -1.0
			print("CUT in frame %d (%s)" % [_frames, m.name])
		_:
			ms.played = true
			ms.fx = []


func _over() -> bool:
	var m: Dictionary = moments[mi]
	if not bool(ms.played):
		return false
	match String(m.get("kind", "")):
		"rune":
			return super._over()
		"title":
			return t - float(ms.t0) >= TITLE_S
		"after":
			return t - float(ms.t0) >= AFTERMATH_S
		"cut":
			return float(_cut.get("done_t", -1.0)) >= 0.0 and t - float(_cut.done_t) >= 1.6
		"stone":
			var fx := _first_fx()
			if fx == null or fx.done or fx.beats.has("impact"):
				if float(ms.t_end) < 0.0:
					ms.t_end = t
				return t - float(ms.t_end) >= float(m.get("linger_s", 2.0))
	return false


func _process(dt: float) -> void:
	if act == "creature":
		_creature_step(dt)
		return
	super._process(dt)
	if mi < 0 or mi >= moments.size() or not bool(ms.get("played", false)):
		return
	match String(moments[mi].get("kind", "")):
		"cut":
			_cut_step()
			if bool(_cut.get("pending", false)) and t - float(_cut.blow_t) >= BLADE_S * 1.4:
				_cut_after()
		"stone":
			if dummy != null and is_instance_valid(dummy):
				var v := _vcom(dummy.f.parts) - (ms.v0 as Vector3)
				ms.vmax = maxf(float(ms.vmax), Vector2(v.x, v.z).length())
				# (the numbers on screen during the linger, 1 s after the impact: _end_moment's are gone the next frame)
				if float(ms.get("t_end", -1.0)) >= 0.0 and t - float(ms.t_end) >= 1.0 and not ms.has("shown"):
					ms["shown"] = true
					_cap_sub.text = _stone_caption(dummy.f)
	if _blade != null:
		_blade_step()


func _physics_process(dt: float) -> void:
	if act == "creature":
		return
	super._physics_process(dt)


func _end_moment() -> void:
	var m: Dictionary = moments[mi]
	var row := {}
	var f: Fighter = dummy.f if dummy != null and is_instance_valid(dummy) else null
	if f != null:
		row = {"voxels_lost": _vox0 - _alive(f), "state": f.state, "lodged_on_him": solid.lodged_on(f).size(),
			"through": int(solid.stats.get("through", 0)), "severed": _severed(f)}
	match String(m.get("kind", "")):
		"cut":
			row.merge({"blows": int(_cut.get("blows", 0)), "off_at_blow": int(_cut.get("off", -1)), "stages": _cut.get("stages", [])}, true)
		"stone":
			var n := solid.pieces.size() + solid.spent.size()
			var hit := _pieces_struck() - int(ms.get("struck0", 0))   # (this beat's pieces only: the earlier beats' stay in the lists)
			var c1 := _com(f) if f != null else Vector3.ZERO
			var sd := {}
			for k in solid.stats:
				if int(solid.stats[k]) != int((ms.stats0 as Dictionary).get(k, 0)):
					sd[k] = int(solid.stats[k]) - int((ms.stats0 as Dictionary).get(k, 0))
			row["solid_stats"] = sd
			row.merge({"J": snappedf(float(ms.get("J", 0.0)), 0.1), "pieces": n - int(ms.get("solid0", 0)), "pieces_that_struck": hit, "push_peak_mps": snappedf(float(ms.vmax), 0.01),
				"travel_m": snappedf(Vector2(c1.x - (ms.c0 as Vector3).x, c1.z - (ms.c0 as Vector3).z).length(), 0.01)}, true)
			_cap_sub.text = _stone_caption(f)
	_rows[String(m.name)] = row
	print("MEASURE_INTEG %s %s" % [m.name, JSON.stringify(row)])
	super._end_moment()


func _done() -> void:
	print("MEASURE_INTEG all %s" % JSON.stringify(_rows))
	if _cutter != null:
		_cutter.free()
		_cutter = null
	super._done()


## Every contact of spell matter with a body, for the report (what it met, how fast, at what angle, what it did).
func _on_solid(p: SolidPieces.Piece, info: Dictionary) -> void:
	if not bool(info.get("body", false)):
		return
	var part: VoxelPart = info.part
	var ang := rad_to_deg(acos(clampf((info.dir as Vector3).dot(-(info.normal as Vector3)), -1.0, 1.0)))
	print("SOLIDHIT %s %s on %s: %s speed %.1f ang %.0f J %.1f first %s" % [p.mat, "%.3f" % p.size_m, part.name if part != null else "?",
		String(info.kind), float(info.speed), ang, float(info.J), str(p.hits == 1 and float(info.J) > 0.0)])


# ------------------------------------------------------------------------------------------------ the cut

func _cut_step() -> void:
	if _cut.is_empty() or float(_cut.done_t) >= 0.0 or t < float(_cut.next_t):
		return
	var p: VoxelPart = _cut.p
	if p == null or not is_instance_valid(p) or p.severed or int(_cut.blows) >= CUT_BLOWS_MAX:
		_cut.done_t = t
		return
	var f: Fighter = _cut.f
	# (as ordan_sever_show._strike: the cut alone is measured, so the wizard is kept alive through it)
	p.hp = 1000.0
	f.torso.hp = 1000.0
	f.head.hp = 1000.0
	f.blood = 100.0
	var w: Array = _cutter.call("_world", _cut)
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "ice"
	ev.point = w[0]
	ev.velocity = (w[1] as Vector3) * SEVER_SHOW.SPEED
	SpellHits.set_edge(ev, w[2])
	ev.mass_kg = SEVER_SHOW.J / SEVER_SHOW.SPEED
	var el: Dictionary = Grammar.element("ice")
	ev.heat = float(el.heat)
	HitQueue.current.push(ev, f, p, SEVER_SHOW.J, w[0])
	_cut.blows = int(_cut.blows) + 1
	_cut.next_t = t + CUT_EVERY_S
	_cut["pending"] = true
	_cut["blow_t"] = t
	_show_blade(w[0], w[1], w[2])
	print("CUTBLOW %d at frame %d" % [int(_cut.blows), _frames])


## After each blow lands (HitQueue drains on the physics step): what it did, for the caption.
func _cut_after() -> void:
	if _cut.is_empty() or not bool(_cut.get("pending", false)):
		return
	var p: VoxelPart = _cut.p
	if not is_instance_valid(p):
		return
	_cut.pending = false
	var st := "off" if p.severed else ("bone broken, held on" if p.fractured else "deep cut, held on")
	var sts: Array = _cut.get("stages", [])
	sts.append(st)
	_cut["stages"] = sts
	if p.severed and int(_cut.off) < 0:
		_cut.off = int(_cut.blows)
	_cap_sub.text = "blow %d: %s" % [int(_cut.blows), st]


func _show_blade(at: Vector3, v: Vector3, e: Vector3) -> void:
	if headless:
		return
	if _blade == null:
		_blade = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.42, 0.012)
		_blade.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.82, 0.93, 1.0, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blade.material_override = mat
		add_child(_blade)
	var n := e.cross(v).normalized()
	_blade.set_meta("at", at)
	_blade.set_meta("v", v)
	_blade.global_basis = Basis(v, e, n).orthonormalized()
	_blade.visible = true
	_blade_t = t


func _blade_step() -> void:
	if _blade_t < 0.0:
		return
	var k := (t - _blade_t) / BLADE_S
	var at: Vector3 = _blade.get_meta("at")
	var v: Vector3 = _blade.get_meta("v")
	_blade.global_position = at + v * lerpf(-0.35, 0.45, clampf(k, 0.0, 1.0))
	if k > 1.4:
		_blade.visible = false
		_blade_t = -1.0


# ------------------------------------------------------------------------------------------------ cameras

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if not which in ["i_cut", "i_stone", "i_stone2", "i_after"]:
		super._pose(c, which, m)
		return
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	var f: Fighter = dummy.f if dummy != null and is_instance_valid(dummy) else null
	var tor := f.torso.global_position if f != null else Vector3(0, 1.1, 1)
	match which:
		"i_cut":
			var fore: VoxelPart = f.by_name.get("forearm" + String(CUT_PART[1])) if f != null else null
			var at := fore.global_position if fore != null else tor
			var outward := signf(at.x - tor.x) if absf(at.x - tor.x) > 0.02 else 1.0
			eye = at + Vector3(1.5 * outward, 0.45, 1.3)
			look = at.lerp(tor, 0.25)
			fov = 42.0
		"i_stone":
			eye = Vector3(tor.x + 7.6, 1.5, tor.z + 0.2)
			look = Vector3(tor.x, 0.95, tor.z + 0.2)
			fov = 50.0
		"i_stone2":
			eye = Vector3(tor.x + 4.2, 1.45, tor.z + 1.6)
			look = Vector3(tor.x, 1.0, tor.z + 0.9)
			fov = 50.0
		"i_after":
			var side := 1.0 if tor.x <= 0.0 else -1.0
			eye = tor + Vector3(2.1 * side, 1.25, 1.4)
			look = tor + Vector3(0, -0.15, 0)
			fov = 46.0
	if not m.has("pose"):
		m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
	c.transform = m.pose[0]
	c.fov = float(m.pose[1])
	director.feel._apply_camera()


# ------------------------------------------------------------------------------------------------ measures

## The momentum the grammar gives a standing cast's Bolt (Grammar.compose "body physics": matter x v0 x power; matter =
## spell.missile_mass_kg x (spell.mass_floor + the element's mass) x spell.size_mass; v0 the lab's medium stroke; power =
## charge x casting.standing_power), handed to the effect as its "J" as the spell executor will hand SpellSpec.momentum.
## (Without it SpellFx falls back to missile_mass_kg x size_mass x its own speed: no element mass and no charge power, and a
## charge slows the missile, so a great charged stone Bolt would carry less than a medium one: see the integration report.)
static func grammar_momentum(school: String, size: int, charge: float) -> float:
	var el: Dictionary = Grammar.element(school)
	var matter := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(el.get("mass", 0.0))) * float(Tuning.arr("spell.size_mass")[size])
	return matter * float(Tuning.arr("spell.bolt_speed_mps")[1]) * charge * Tuning.f("casting.standing_power")

## A stone beat's numbers so far, measured on his body: the push (peak horizontal speed of his centre of mass), how far
## it threw him, the voxels the beat took, the stones lodged in him, any piece that went through him.
func _stone_caption(f: Fighter) -> String:
	if f == null:
		return ""
	var c1 := _com(f)
	var travel := Vector2(c1.x - (ms.c0 as Vector3).x, c1.z - (ms.c0 as Vector3).z).length()
	return "pushed %.1f m/s, thrown %.1f m  ·  %d voxels knocked off  ·  %d stones lodged in him  ·  %d through him" % [
		float(ms.vmax), travel, _vox0 - _alive(f), solid.lodged_on(f).size(), int(solid.stats.get("through", 0))]


## How many spell pieces so far have struck something.
func _pieces_struck() -> int:
	var hit := 0
	for q: SolidPieces.Piece in solid.pieces + solid.spent:
		hit += int(q.hits > 0)
	return hit


func _alive(f: Fighter) -> int:
	var n := 0
	for q in f.parts:
		if is_instance_valid(q):
			n += (q as VoxelPart).alive_count
	return n


func _severed(f: Fighter) -> Array:
	var out := []
	for q in f.parts:
		if is_instance_valid(q) and (q as VoxelPart).severed:
			out.append(String((q as VoxelPart).name))
	return out


func _after_text() -> String:
	var f: Fighter = dummy.f if dummy != null and is_instance_valid(dummy) else null
	if f == null:
		return ""
	var lost := 0
	for k in _rows:
		lost += int((_rows[k] as Dictionary).get("voxels_lost", 0))
	return "%d stones still in him  ·  %s off  ·  %d voxels knocked off in all  ·  never hollow: flesh, bone and blood at every wound" % [
		solid.lodged_on(f).size(), ", ".join(_severed(f)) if not _severed(f).is_empty() else "nothing", lost]


# ------------------------------------------------------------------------------------------------ the creature act

func _creature_ready() -> void:
	var id := OS.get_environment("TRIAL") if OS.get_environment("TRIAL") != "" else "alchemy_toad"
	var hl := DisplayServer.get_name() == "headless"
	_d = CreatureDirector.open(self, CreatureDirector.index_of(id), hl)
	_d.yard.caster.frame_clock = true
	_d.caster.show_placeholder = false
	if not _d.active.is_empty():
		_d.active.front().stagger = 30.0     # (held still for the shot, as tests/test_trial_spells.gd holds it)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var box := VBoxContainer.new()
	# (under the trial's own top lines: its panel and hint icons end at y 133, the draw/ward line at y 162 + its height;
	# its own notes own the bottom. Fix round 1: at y 92 the probe's caption ran over the trial's draw/ward line.)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_top = 196
	box.offset_bottom = 300
	layer.add_child(box)
	# The victory card fills this area. Give it the whole screen as soon as
	# the trial ends, even if the first cast was already enough.
	_d.resolved.connect(func(_won: bool) -> void: box.hide())
	_clabel = Label.new()
	_csub = Label.new()
	for l: Label in [_clabel, _csub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		box.add_child(l)
	_clabel.add_theme_font_override("font", load("res://art/fonts/Cinzel.ttf") as FontFile)
	_clabel.add_theme_font_size_override("font_size", 36)
	_clabel.add_theme_constant_override("outline_size", 8)
	_clabel.add_theme_color_override("font_color", Color("#f3ead2"))
	_csub.add_theme_font_override("font", load("res://art/fonts/AlegreyaSans-Regular.ttf") as FontFile)
	_csub.add_theme_font_size_override("font_size", 22)
	_csub.add_theme_constant_override("outline_size", 6)
	_csub.add_theme_color_override("font_color", Color("#c9c2b0"))
	_clabel.text = _d.label_for(id)
	_csub.text = "Drawing a stone Bolt"
	print("INTEGRATION SHOW act=creature trial=%s creatures=%d" % [id, _d.active.size()])
	_creature_casts(id)


func _creature_casts(id: String) -> void:
	await _steps(int(PHYS_HZ * 1.2))
	var a: Creature = _d.active.front() if not _d.active.is_empty() else null
	if a == null:
		print("MEASURE_INTEG creature {\"error\": \"no creature\"}")
		await _close_trial(1)
		return
	var lost0 := a.lost_fraction()
	print("CUT in frame %d (creature)" % Engine.get_process_frames())
	var rows := []
	for c: Array in [["square", "bolt", "stone Bolt"], ["triangle", "bolt", "frost Bolt"]]:
		if not is_instance_valid(a) or not a.alive or _d.finished:
			break
		var before := a.lost_fraction()
		var meals := (a.memory.get("meals", []) as Array).size() if is_instance_valid(a) else 0
		var p_before := a.pos() if is_instance_valid(a) else Vector3.ZERO
		if rows.size() > 0:
			_csub.text = "Drawing a %s" % String(c[2])
		await _creature_draw(String(c[0]), String(c[1]), a.pos() if is_instance_valid(a) else Vector3.ZERO)
		_csub.text = String(c[2]).capitalize()
		await _steps(int(PHYS_HZ * CREATURE_GAP_S))
		if not is_instance_valid(a):
			rows.append({"cast": c[2], "creature": "gone"})
			break
		var row := {"cast": c[2], "lost_before": snappedf(before, 0.001), "lost_after": snappedf(a.lost_fraction(), 0.001),
			"swallowed": (a.memory.get("meals", []) as Array).size() - meals, "load_kg": snappedf(float(a.memory.get("load_kg", 0.0)), 0.01),
			"alive": a.alive, "history": _d.history.duplicate(),
			"push_dv": snappedf(float((a.memory.get("recoil", {}) as Dictionary).get("dv", 0.0)), 0.01),
			"tier": KnockbackModel.TIER_NAMES[int((a.memory.get("recoil", {}) as Dictionary).get("tier", 0))],
			"moved_m": snappedf(Vector2(a.pos().x - p_before.x, a.pos().z - p_before.z).length(), 0.001),
			"lodged": _d.projectiles._debris.filter(func(e: Dictionary) -> bool: return e.get("actor") == a).size()}
		rows.append(row)
		print("MEASURE_INTEG creature %s" % JSON.stringify(row))
		_csub.text = "%s    ·    Recoil   %.2f m/s    ·    Total voxel loss   %.1f%%    ·    Fragments lodged   %d" % [
			String(c[2]).capitalize(), float(row.push_dv), (a.lost_fraction() - lost0) * 100.0, int(row.lodged)]
		# Give both results screen time before the next cast changes the label.
		await _steps(int(PHYS_HZ * 1.6))
	print("CUT out frame %d (creature)" % Engine.get_process_frames())
	print("DONE integration_show creature")
	await _close_trial(0)


func _close_trial(status: int) -> void:
	Physique.forced = ""
	# The night bed loops until the room exits. Let the audio mixer
	# release its playback before MovieWriter shuts down.
	set_process(false)
	_d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(status)


func _creature_draw(glyph: String, ending: String, aim: Vector3) -> void:
	var input := _d.yard.caster
	var synth := StrokeSynth.new(hash(glyph + ending) & 0xffff)
	var drawn := synth.draw({"symbol": glyph, "ending": ending, "noise": 0.2, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var count := _d.caster.events.size()
	input.begin(input.wand_hand())
	input.lock_point = aim
	_d.wizard.aim_point = aim
	for i in range(1, drawn.size()):
		while input.stroke_time() < drawn.times[i]:
			await _steps(1)
		input.pen_to(input.stroke.crosshair + drawn.points[i] - drawn.points[0])
	while input.stroke_time() < drawn.released_at:
		await _steps(1)
	input.release()
	var spec: SpellSpec = _d.caster.events.back().spec if _d.caster.events.size() > count else null
	print("CAST %s %s -> %s" % [glyph, ending, ("%s %s size %d" % [spec.subject, spec.form, spec.size_class]) if spec != null else "nothing"])


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _creature_step(dt: float) -> void:
	_ct += dt

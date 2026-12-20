# Appendix D. Uncommitted changes that existed only on Claude's machine (snapshot 20 Dec 2026, 16:24 UTC)

Use this appendix ONLY if the lead's "WIP saved at handover" commit for the branch is missing on origin (check
`00_START.md` §0.6). Each block is `git diff HEAD` output against the named base commit. Apply it with:

```sh
git checkout <branch>            # at the named base commit (or later, if the hunks still apply)
git apply --3way /path/to/block.diff
```

Copy a block (the text between the ```diff fences) into a file first. These changes were in progress and never reviewed;
read them before you build on them. Never commit `hitches.txt` or stray `.import` files.

Pasted here: D.1-D.3 (three small probe diffs, re-checked byte-for-byte against the clones at 16:24 UTC), D.4 (the
form-raise tuning diff) and D.5 (rune-sigils commit `492389c`, a committed but never-pushed film stage).

NOT pasted here, and lost if the lead's checklist (`A_lead_prehandover.md`) did not push them (check `00_START.md` §0.6):
- package C of the duel (`game/duel-core-C`: 24 modified + 12 new files, about 2,400 lines, still being written by a
  running agent at 16:24): rebuild from Part 3B.4 (Package C) and plan sections 4.4/5C;
- the Mark/Tether/Orbit VFX (`vfx/form-new`, 25 files): rebuild from Part 7.3 and `design/new-forms`;
- the sound system (`sound/first-pass` @ `a646889`) and the voices (`sound/voices` @ `a76e943`): whole local branches
  with generated audio, which cannot be pasted as text. Tell Guy; do not rebuild before he decides (Part 7.8).

## D.1 `ui/title-and-maker` on `5f23d40`: `look_maker.gd` fixed_seeds, `test_loc.gd`, `title_shots.gd`

```diff
diff --git a/scripts/ordan/look/look_maker.gd b/scripts/ordan/look/look_maker.gd
index e179562..62e7061 100644
--- a/scripts/ordan/look/look_maker.gd
+++ b/scripts/ordan/look/look_maker.gd
@@ -36,6 +36,8 @@ var session: Node
 var hub: AcademyHub
 var first_run := false
 var headless := true
+## The seeds of Randomise from the count alone, as headless (a film drawn in windows gets the same looks in each).
+var fixed_seeds := false
 var look := {}
 var opened_with := {}
 var undo_stack: Array = []
@@ -189,7 +191,7 @@ func step(key: String, d: int) -> void:
 func randomise() -> void:
 	_push_undo()
 	_rand_n += 1
-	var seed_ := hash([Time.get_ticks_usec(), _rand_n]) if not headless else 7919 * _rand_n + hash(String(look.name))
+	var seed_ := hash([Time.get_ticks_usec(), _rand_n]) if not (headless or fixed_seeds) else 7919 * _rand_n + hash(String(look.name))
 	# (a name the player typed is kept; a generated one is drawn anew with the rest of him)
 	var keep := String(look.name) if (name_typed or not LookData.generated_name(String(look.name))) else ""
 	look = LookData.random(seed_, keep)
diff --git a/tests/data/test_loc.gd b/tests/data/test_loc.gd
index 1182d9e..52d14e9 100644
--- a/tests/data/test_loc.gd
+++ b/tests/data/test_loc.gd
@@ -10,7 +10,7 @@ const HUB_SOURCES := ["res://scripts/ordan/hub", "res://scripts/ordan/maps/acade
 const NOT_LINES := ["A", "B", "E", "F", "Esc", "Moon", "Bedrock", "Lectern", "HallPortal", "ArrivalArch", "WardPlane",
 	"AcademyHub", "AcademySession", "AcademyWard", "PracticeBolt", "HubRepair", "BookCam", "MagisterUI", "Wizard",
 	"TitleScreen", "TitleCam", "TitleLogo", "Theme", "LookMaker", "MakerCam", "Column", "NameEdit", "RobingDais",
-	"RobingProbe", "Aldric", "Venn", "Net", "MenuShade"]
+	"RobingProbe", "Aldric", "Venn", "Aldric Venn", "Net", "MenuShade"]
 ## Scripts that hold no player lines (font family names).
 const NOT_LINE_FILES := ["hub_fonts.gd"]
 ## Steam's 16 most played languages (scripts/autoload/loc.gd LANGS), English first.
diff --git a/tests/title_shots.gd b/tests/title_shots.gd
index 0054256..3c6b77c 100644
--- a/tests/title_shots.gd
+++ b/tests/title_shots.gd
@@ -17,6 +17,15 @@ var t := 0.0
 var done := {}
 var steps: Array = []          # [at_t, Callable] (film, langs)
 var _i := 0
+## FAST=1: the frames between the stills are not drawn (the logic, the physics and the camera still run), so a still
+## costs its own few frames on a software renderer instead of every frame before it. The film never uses it.
+var fast := OS.get_environment("FAST") == "1"
+var shot_ts: Array = []       # the times the stills are taken (FAST: drawing turns on just before each)
+## FILM_FROM / FILM_TO (seconds of a film run's own time): one window of the film. The run plays from its start as
+## always but draws only from FILM_FROM and quits at FILM_TO, so a run killed on a loaded machine costs one window, not
+## the whole film; the windows are cut from the movies' ends and joined after.
+var film_from := float(OS.get_environment("FILM_FROM")) if OS.get_environment("FILM_FROM") != "" else -1.0
+var film_to := float(OS.get_environment("FILM_TO")) if OS.get_environment("FILM_TO") != "" else -1.0
 
 
 func _ready() -> void:
@@ -29,12 +38,14 @@ func _ready() -> void:
 			Save.set_value("settings", {"language": "en"})
 			s = AcademySession.start(self, false, "title")
 			steps = [[7.5, func() -> void: await _shot("title_screen")], [8.0, _quit]]
+			shot_ts = [7.5]
 		"maker":
 			Save.set_value("settings", {"language": "en"})
 			Save.set_value("look", LookData.preset("scholar", "Aldric Venn"))
 			s = AcademySession.start(self, false, "maker")
 			steps = [[0.5, func() -> void: s.maker.set_section(3)],
 				[4.0, func() -> void: await _shot("wizard_maker")], [4.5, _quit]]
+			shot_ts = [4.0]
 		"langs":
 			_langs()
 		"variety":
@@ -48,6 +59,14 @@ func _ready() -> void:
 
 func _process(dt: float) -> void:
 	t += dt
+	if fast:
+		var near := false
+		for st: float in shot_ts:
+			if t >= st - 0.4 and t <= st + 0.3:
+				near = true
+		RenderingServer.render_loop_enabled = near
+	elif film_from > 0.0:
+		RenderingServer.render_loop_enabled = t >= film_from - 0.25
 	while _i < steps.size() and t >= float(steps[_i][0]):
 		var c: Callable = steps[_i][1]
 		_i += 1
@@ -69,6 +88,7 @@ func _have(nm: String) -> bool:
 
 
 func _quit() -> void:
+	RenderingServer.render_loop_enabled = true
 	Physique.forced = ""
 	get_tree().quit(0)
 
@@ -100,6 +120,7 @@ func _langs() -> void:
 			s.title._build()
 			s.title.logo.skip_reveal()])
 		steps.append([at + 0.6, func() -> void: await _shot("lang_title_" + c)])
+		shot_ts.append(at + 0.6)
 		at += 1.0
 	# Then the maker, in each.
 	steps.append([at, func() -> void:
@@ -114,6 +135,7 @@ func _langs() -> void:
 			Loc.apply(c2)
 			s.maker.set_section(3)])
 		steps.append([at + 0.7, func() -> void: await _shot("lang_maker_" + c2)])
+		shot_ts.append(at + 0.7)
 		at += 1.2
 	steps.append([at, _quit])
 
@@ -183,6 +205,7 @@ func _variety() -> void:
 			_cam.look_at(HubKit.at(px, 9.5, 1.1))
 			fill.global_position = HubKit.at(px - 1.2, 7.4, 2.2)])
 		steps.append([at_t + 0.25, func() -> void: await _shot("var_%02d" % k)])
+		shot_ts.append(at_t + 0.25)
 		at_t += 2.7
 	steps.append([at_t, _quit])
 
@@ -232,6 +255,14 @@ func _film() -> void:
 		_:
 			s = AcademySession.start(self, false, "first_run")
 			steps = all
+	if film_to > 0.0:
+		var kept: Array = []
+		for st: Array in steps:
+			if float(st[0]) < film_to:
+				kept.append(st)
+		kept.append([film_to, _quit])
+		kept.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
+		steps = kept
 
 
 func _film_full(a: Callable) -> void:
@@ -260,6 +291,9 @@ func _film_full(a: Callable) -> void:
 	a.call(24.4, func() -> void: _key(KEY_RIGHT))
 	a.call(25.2, func() -> void: _key(KEY_E))                 # Hat
 	a.call(26.0, func() -> void: _key(KEY_RIGHT))
+	a.call(27.0, func() -> void:
+		if s.maker != null:
+			s.maker.fixed_seeds = true)                         # the same two looks in every window of the film
 	a.call(27.4, func() -> void: _key(KEY_R))                 # Randomise twice
 	a.call(29.4, func() -> void: _key(KEY_R))
 	a.call(31.0, func() -> void: _key(KEY_TAB))               # Wand
```

## D.2 `beasts/chapter1` on `1845061`: `tests/creature_shots.gd`

```diff
diff --git a/tests/creature_shots.gd b/tests/creature_shots.gd
index 22a1d7f..db2122e 100644
--- a/tests/creature_shots.gd
+++ b/tests/creature_shots.gd
@@ -536,7 +536,7 @@ func _t2_star_grain() -> void:
 	if a != null:
 		await _cast("infinity", a.pos(), "bolt", 1.2)
 	_say("...and the shot flies true")
-	for i in 2:
+	for i in 4:
 		a = _first_alive()
 		if a != null:
 			await _cast("M", a.pos(), "bolt", 1.0)
@@ -594,7 +594,7 @@ func _t2_glyph_moth() -> void:
 		await get_tree().physics_frame
 	await _wait(0.6)
 	_say("Short glyphs are safe: scatter them with air")
-	for i in 4:
+	for i in 7:
 		var a := _first_alive()
 		if a == null:
 			break
```

## D.3 `beasts/bestiary-small_a` on `6ad8f27`: `tests/bestiary_small_a_shots.gd`

```diff
diff --git a/tests/bestiary_small_a_shots.gd b/tests/bestiary_small_a_shots.gd
index 7eaaa2f..76e6cd2 100644
--- a/tests/bestiary_small_a_shots.gd
+++ b/tests/bestiary_small_a_shots.gd
@@ -19,6 +19,9 @@ var who := ""
 
 func _ready() -> void:
 	sheet = OS.get_environment("SA_SHEET")
+	# The courtyard's dressing (props, plants, ambient life) is left out unless SA_DRESS=1: these clips are about the creature, and
+	# a shared machine's memory cannot always hold the dressed courtyard and a software renderer at once.
+	CourtyardDressing.off = OS.get_environment("SA_DRESS") != "1"
 	var steps := OS.get_environment("SHOT_STEPS")
 	if steps.is_valid_int():
 		Engine.max_physics_steps_per_frame = maxi(Engine.max_physics_steps_per_frame, steps.to_int())
@@ -64,25 +67,37 @@ func still(tag: String) -> void:
 	get_viewport().get_texture().get_image().save_png(sheet.path_join("%s_%02d_%s.png" % [who, beat, tag]))
 
 
-## A free camera on a 3/4 view of the creature and the wizard's near side; `close` frames the creature alone.
+## A free camera on a 3/4 front view of the creature's drawn bounds (with the wizard's when not `close`), between it and him.
 func frame(a: Creature, close := false) -> void:
 	if cam == null:
 		cam = Camera3D.new()
 		cam.fov = 45.0
 		d.yard.add_child(cam)
 	cam.current = true
+	for layer in d.yard.find_children("*", "CanvasLayer", true, false):
+		layer.visible = false
 	if not is_instance_valid(a):
 		return
-	var p := d.player()
-	var c := a.pos()
-	var mid := c.lerp(p, 0.0 if close else 0.45)
-	var across := (p - c)
-	across.y = 0.0
-	across = across.normalized() if across.length() > 0.01 else Vector3.FORWARD
-	var side := across.cross(Vector3.UP).normalized()
-	var span := maxf(a.extent.length() * 3.2, 1.2) if close else maxf(c.distance_to(p) * 1.15, 3.0)
-	cam.global_position = mid + side * span + Vector3.UP * (0.5 + span * 0.3) - across * span * 0.25
-	cam.look_at(Vector3(mid.x, maxf(0.4, c.y * 0.6 + 0.3), mid.z), Vector3.UP)
+	var box := AABB(a.pos() - Vector3.ONE * 0.2, Vector3.ONE * 0.4)
+	for v: VisualInstance3D in a.find_children("*", "VisualInstance3D", true, false):
+		if v.is_visible_in_tree():
+			var b := v.global_transform * v.get_aabb()
+			if b.size.length() > 0.0 and b.size.length() < 20.0:
+				box = box.merge(b)
+	if not close:
+		var p := d.player()
+		box = box.merge(AABB(p - Vector3(0.4, 1.1, 0.4), Vector3(0.8, 2.0, 0.8)))
+	var center := box.get_center()
+	var toward := d.player() - a.pos()
+	toward.y = 0.0
+	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
+	var dir := toward.rotated(Vector3.UP, deg_to_rad(-60.0 if not close else 35.0))
+	dir = (dir * cos(deg_to_rad(18.0)) + Vector3.UP * sin(deg_to_rad(18.0))).normalized()
+	var r := maxf(box.size.length() * 0.5, 0.35) * 1.15
+	var dist := r / sin(deg_to_rad(cam.fov * 0.5))
+	cam.near = 0.05
+	cam.global_position = center + dir * dist
+	cam.look_at(center, Vector3.UP)
 
 
 func place(a: Creature, m: float, y := -1.0) -> void:
@@ -169,11 +184,11 @@ func _creature(cid: String) -> void:
 	hold(a)
 	frame(a, true)
 	say("idle")
-	await wait(1.6)
+	await wait(1.2)
 	await still("idle")
 	say("moving")
 	frame(a)
-	await wait(2.4)
+	await wait(1.8)
 	await still("move")
 	var forms := [""]
 	if cid == "foldling_crane":
@@ -219,6 +234,9 @@ func _creature(cid: String) -> void:
 	if is_instance_valid(a) and a.alive:
 		say("12 m: the duel camera")
 		cam.current = false
+		for layer in d.yard.find_children("*", "CanvasLayer", true, false):
+			layer.visible = true
+		caption.get_parent().visible = true
 		place(a, 12.0, a.pos().y if cid != "star_grain" else 1.65)
 		var ids := brain.allowed()
 		await wait(0.3)
```

## D.4 `vfx/form-raise` on `8297526`: `data/vfx_raise.json`, `tests/vfx_raise.gd`

The branch `vfx/form-raise` was never pushed. If it is missing on origin, `8297526` is lost too, and this diff has nothing
to apply to: rebuild the Raise form from Part 7.2, then use this block as the tuning reference. If the branch exists at
`8297526` without the WIP commit, apply it there. The other 4 dirty paths in that clone (`hitches.txt`,
`tools/dev2_*.gd.uid`) are junk.

```diff
diff --git a/data/vfx_raise.json b/data/vfx_raise.json
index 22c29e9..9563c47 100644
--- a/data/vfx_raise.json
+++ b/data/vfx_raise.json
@@ -54,7 +54,7 @@
     "doc": "bible 6.11: no Raise row yet; held to the Wall's (800 effect voxels, 1 light), the nearest form (a thing standing on the floor for seconds), plus the release beat and the disc it overlaps (the orb row's 60 voxels and the release's secondaries); at most 10 emitters of the 24 a 1v1 allows live (6.10); 2 decals (the disc and the spout's puddle)", "impl": true},
 
   "raise.lab": {"value": {
-      "cap_px": [960, 540], "tile_px": [480, 270], "settle_s": 0.8, "hold_frames": 22,
+      "cap_px": [960, 540], "still_tip": {"x": 0.3, "y": 1.3, "dz": -0.55}, "tile_px": [480, 270], "settle_s": 0.8, "hold_frames": 22,
       "point": {"x": 1.2, "z": -6.0},
       "cams": {
         "matrix": {"side_m": 2.6, "up_m": 1.45, "dist_m": 4.3, "look_up_m": 1.45, "fov": 42.0},
diff --git a/tests/vfx_raise.gd b/tests/vfx_raise.gd
index 3184238..70f3cab 100644
--- a/tests/vfx_raise.gd
+++ b/tests/vfx_raise.gd
@@ -29,12 +29,30 @@ var _hit := false
 var _caption: Label = null
 var _names := {}
 var _costs: Array = []
+var _still_tip: Variant = null
+
+
+func _tip() -> Vector3:
+	return _still_tip if _still_tip is Vector3 else caster.tip()
 
 
 func _ready() -> void:
 	super._ready()
 	process_priority = 60
 	_rl = RaiseData.dict(LAB)
+	# (the Raise needs no stone wall or wood plank: they go, which spares the loaded machine their memory and draws)
+	var drop: Array = [stone, wood]
+	if scene != "reel":
+		# (the stills never see the caster: his wand tip is held where it is, and his body goes too)
+		var tp: Dictionary = _rl.still_tip
+		_still_tip = Vector3(float(tp.x), float(tp.y), float(_st.caster_z) + float(tp.dz))
+		drop.append(caster)
+	for n: Node in drop:
+		if n != null and is_instance_valid(n):
+			if n is Wizard and Combat.current != null:
+				Combat.current.fighters.erase((n as Wizard).f)
+			n.get_parent().remove_child(n)
+			n.queue_free()
 	video = scene == "reel"
 	moments = _moments()
 	var only := OS.get_environment("ONLY")
@@ -73,7 +91,7 @@ func _make_capture() -> void:
 	var px: Array = _rl.cap_px
 	cap_vp.size = Vector2i(int(px[0]), int(px[1]))
 	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
-	cap_vp.msaa_3d = Viewport.MSAA_2X
+	cap_vp.msaa_3d = Viewport.MSAA_DISABLED
 	cap_vp.positional_shadow_atlas_size = 2048
 	add_child(cap_vp)
 	cap_cam = Camera3D.new()
@@ -167,9 +185,10 @@ func _play(m: Dictionary) -> void:
 	ms.played = true
 	ms.t_play = t
 	var to := _point()
-	caster.aim_point = to + Vector3.UP * 0.6
+	if _still_tip == null:
+		caster.aim_point = to + Vector3.UP * 0.6
 	var fl := get_node_or_null("Floor")
-	var opts := {"school": m.school, "size": 1, "charge": 1.0, "from": caster.tip(), "to": to, "tip": caster.tip, "view": "caster",
+	var opts := {"school": m.school, "size": 1, "charge": 1.0, "from": _tip(), "to": to, "tip": _tip, "view": "caster",
 		"hold_frames": int(_rl.hold_frames), "reversed": m.reversed, "floor_nodes": [fl] if fl != null else []}
 	var fx := RaiseFx.play(director, opts)
 	ms.fx = fx
```

## D.5 `vfx/rune-sigils`: commit `492389c` on `270fc9e` (`tests/rune_sigils_film.gd`, the lean film stage)

Committed in Claude's clone but not pushed at 16:24 UTC. Use it only if `origin/vfx/rune-sigils` does not contain
`492389c`. Apply on `270fc9e` (the origin head at 16:24) and commit it with the message "Rune sigils film: a lean stage
(the game's Rune effect on a RuneTrap, the courtyard floor, one wizard) so a take fits the shared machine's memory".

```diff
diff --git a/tests/rune_sigils_film.gd b/tests/rune_sigils_film.gd
index 45e8249..8d47a27 100644
--- a/tests/rune_sigils_film.gd
+++ b/tests/rune_sigils_film.gd
@@ -1,13 +1,14 @@
-extends "res://tests/runes_film.gd"
+extends Node3D
 ## The rune SIGILS film (docs/style/rune_sigils.md; Guy, 20 Dec: "invest more in the visuals of the runes and the spells; the
-## runes' floor mark is too simple"): per school, one take of the carved sigil IN PLAY on the night academy's stage: the
-## caster carves a medium rune (its RuneFx and RuneSigil; the blades: the trap's own sigil), the camera holds close on the
-## carve and ~2 s of its idle, dollies back to a man's eye 12 m and then 25 m away (the read at range: 4.1, 2.4.1), cuts to a
-## 3/4 view, the foe walks onto it, its seal breaks (the crescendo) and its scar stays. Captioned in English with the
-## school's sigil and the beat. Not in the gate.
-##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
-##     --fixed-fps 30 --write-movie D/<school>.avi -- --probe rune_sigils_film      (ONLY=<school>: one school per run)
-## Prints CUT in/out (the take), SHEET <school> <beat> <frame> for the contact sheet (carve, idle, far12, trigger, scar).
+## runes' floor mark is too simple"): one take per school of the carved sigil IN PLAY, by the game's own path (the
+## VfxDirector's Rune effect attached to a RuneTrap; the blades: the trap's own sigil), on the courtyard's floor at night.
+## The camera holds close on the carve and ~2 s of its idle, dollies back to a man's eye 12 m and then 25 m away (the read
+## at range: 4.1, 2.4.1), cuts to a 3/4 view; a wizard walks onto it, its seal breaks (the crescendo) and its scar stays.
+## Captioned in English with the school's sigil and the beat. A lean stage (no lab, no academy set, one wizard): the shared
+## machine's memory killed the lab's 2 GB takes. Not in the gate.
+##   ONLY=<school> VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . \
+##     --resolution 1600x900 --fixed-fps 30 --write-movie D/<school>.avi -- --probe rune_sigils_film
+## Prints CUT in/out (the take), SHEET <school> <beat> <frame> <t> (carve, idle, far12, far25, trigger, scar).
 ## Joined by tools/rune_sigils_edit.py.
 
 const SIGIL_NAME := {
@@ -25,56 +26,164 @@ const T_PULL := 3.0
 const T_12 := 3.7
 const T_12_HOLD := 4.3
 const T_25 := 5.0
-const T_25_HOLD := 5.6
 const T_WALK := 5.6
 const AFTER_SCAR_S := 2.6
-const WAY := Vector3(0.35, 0.0, 1.0)     # (the dolly's way out from the sigil: the caster's side, off his line)
+const WALK_MPS := 0.9
+const WAY := Vector3(0.35, 0.0, -1.0)     # (the dolly's way out from the sigil: the caster's side, over the floor)
 
-var cur := "fire"
-var sheet_done := {}
-var since_s := 0.0
+var school := "fire"
+var cam: Camera3D = null
+var director: VfxDirector = null
+var trap: RuneTrap = null
+var fx: SpellFx = null
+var dummy: Wizard = null
+var o := Vector3.ZERO
+var frames := 0
+var t0 := -1
+var trip_t := -1.0
+var burst_t := -1.0
+var since := 0.0
+var marks := {}
+var cap_name: Label = null
+var cap_sub: Label = null
+var done := false
 
 
 func _ready() -> void:
-	super._ready()
-	# (the dolly to 25 m leaves the lab's stage: the night ground goes on under the camera, below the stage's floor)
-	var g := MeshInstance3D.new()
-	g.name = "FilmGround"
-	var pm := PlaneMesh.new()
-	pm.size = Vector2(160.0, 160.0)
-	g.mesh = pm
-	var gm := StandardMaterial3D.new()
-	gm.albedo_color = Color(0.11, 0.12, 0.17)
-	gm.roughness = 1.0
-	g.material_override = gm
-	g.position = Vector3(0.0, -0.03, 0.0)
-	add_child(g)
+	school = OS.get_environment("ONLY") if OS.get_environment("ONLY") != "" else "fire"
+	Breakable.quiet = true
+	Wizard.stage(self, false)
+	Matter.attach(self)
+	HitQueue.attach(self)
+	Knockback.attach(self)
+	var zmax := _stage()
+	o = Vector3(0.0, 0.0, zmax - 4.0)
+	cam = Camera3D.new()
+	cam.fov = 50.0
+	add_child(cam)
+	cam.current = true
+	director = VfxDirector.attach(self, false)
+	director.camera = cam
+	director.floor_y = 0.0
+	director.feel.attach_camera(cam)
+	_captions()
+	cap_name.text = String(SIGIL_NAME[school])
+	_pose()
+	var R := RuneSigil.radius(school, 1)
+	var at := o + Vector3(0.0, 0.0, R + 0.8)
+	dummy = Wizard.spawn(self, at, o + Vector3(0.0, 0.0, -6.0), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
+	var key := OmniLight3D.new()
+	key.light_color = Color(1.0, 0.86, 0.68)
+	key.light_energy = 1.6
+	key.omni_range = 7.0
+	add_child(key)
+	key.position = o + Vector3(2.2, 2.6, -1.4)
+	print("SIGIL FILM %s at %s (floor end z %.2f)" % [school, o, zmax])
 
 
-func _rreel() -> Array:
-	var out := []
-	for sc: String in FILM:
-		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "side", "cut_in": "play",
-			"title": String(SIGIL_NAME[sc]), "sub": ""})
-	return out
+## The courtyard's floor (its art, and a body for the ledge rule and the feet), the lab's night light; returns the floor's
+## +Z end.
+func _stage() -> float:
+	var lt := VfxData.dict("vfx.lab.light")
+	var env_node := WorldEnvironment.new()
+	var e := Environment.new()
+	e.background_mode = Environment.BG_COLOR
+	e.background_color = Color(0.012, 0.016, 0.03)
+	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
+	e.ambient_light_color = Color(0.3, 0.36, 0.58)
+	e.ambient_light_energy = float(lt.ambient)
+	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
+	e.tonemap_exposure = float(lt.exposure)
+	e.glow_enabled = true
+	e.glow_intensity = float(lt.glow)
+	e.glow_hdr_threshold = float(lt.glow_threshold)
+	env_node.environment = e
+	add_child(env_node)
+	var moon := DirectionalLight3D.new()
+	moon.light_color = Color(0.62, 0.7, 1.0)
+	moon.light_energy = float(lt.moon)
+	moon.shadow_enabled = true
+	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
+	add_child(moon)
+	var zmax := 8.0
+	var v := VoxelArt.make("ac_floor")
+	if v != null:
+		add_child(v)
+		var box := AABB()
+		var first := true
+		for n: Node in v.find_children("*", "VisualInstance3D", true, false):
+			var vi := n as VisualInstance3D
+			var b := vi.global_transform * vi.get_aabb()
+			box = b if first else box.merge(b)
+			first = false
+		if not first:
+			zmax = box.end.z
+	var fl := StaticBody3D.new()
+	fl.collision_layer = VoxelPart.LAYER_WORLD
+	fl.collision_mask = 0
+	var cs := CollisionShape3D.new()
+	var bs := BoxShape3D.new()
+	bs.size = Vector3(120.0, 1.0, 120.0)
+	cs.shape = bs
+	fl.add_child(cs)
+	add_child(fl)
+	fl.position = Vector3(0.0, -0.5, 0.0)
+	var mi := MeshInstance3D.new()
+	var pm := PlaneMesh.new()
+	pm.size = Vector2(400, 400)
+	var m := StandardMaterial3D.new()
+	m.albedo_color = Color(0.05, 0.06, 0.08)
+	pm.material = m
+	mi.mesh = pm
+	mi.position = Vector3(0, -0.12, 0)
+	add_child(mi)
+	return zmax
 
 
-## The foe waits 0.8 m outside this school's circle (earth's and ice's are wider), so he walks onto it in under a second.
-func foe_at() -> Vector3:
-	return rune_at() - Vector3(0.0, 0.0, RuneSigil.radius(cur, 1) + 0.8)
+func _captions() -> void:
+	var cp: Dictionary = RuneFx.dict("rune.lab").caption
+	var layer := CanvasLayer.new()
+	add_child(layer)
+	var box := VBoxContainer.new()
+	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
+	box.offset_top = -float(cp.bottom_px) - float(cp.size) - float(cp.sub_size) - 12.0
+	box.offset_bottom = -float(cp.bottom_px) + float(cp.sub_size)
+	layer.add_child(box)
+	cap_name = Label.new()
+	cap_sub = Label.new()
+	for l: Label in [cap_name, cap_sub]:
+		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
+		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
+		box.add_child(l)
+	cap_name.add_theme_font_override("font", load(String(cp.font)) as FontFile)
+	cap_name.add_theme_font_size_override("font_size", int(cp.size))
+	cap_name.add_theme_constant_override("outline_size", 8)
+	cap_name.add_theme_color_override("font_color", Color("#e8e2d0"))
+	cap_sub.add_theme_font_override("font", load(String(cp.sub_font)) as FontFile)
+	cap_sub.add_theme_font_size_override("font_size", int(cp.sub_size))
+	cap_sub.add_theme_constant_override("outline_size", 6)
+	cap_sub.add_theme_color_override("font_color", Color("#c9c2b0"))
 
 
-func _begin(m: Dictionary) -> void:
-	cur = String(m.get("school", "fire"))
-	sheet_done = {}
-	since_s = 0.0
-	super._begin(m)
+## The cast: the Rune effect dives from where the caster would stand (the dolly's side), the trap is carved under it.
+func _cast() -> void:
+	if school in RuneFx.SCHOOLS:
+		fx = director.play({"school": school, "form": "rune", "size": 1, "charge": 1.0, "from": o + Vector3(0.0, 1.4, -5.0), "to": o,
+			"surface": "stone", "hold_frames": 12, "id": 77})
+		fx.set_meta("rune_auto", false)
+	trap = RuneTrap.carve(self, school, o, 1, 1.0, null, Vector3(0.0, 0.0, 1.0))
+	trap.keep = true
+	var d := dummy
+	trap.foes_fn = func() -> Array: return [d.f]
+	if fx != null:
+		trap.attach_fx(fx)
+	trap.tripped.connect(func(_t, _f): trip_t = since)
+	trap.burst.connect(func(_t, _i): burst_t = since)
 
 
 func _sig() -> RuneSigil:
-	var r: RuneFx = ms.get("rune")
-	if r != null and is_instance_valid(r) and r.sigil != null and is_instance_valid(r.sigil):
-		return r.sigil
+	if fx != null and is_instance_valid(fx) and fx.rune != null and fx.rune.sigil != null and is_instance_valid(fx.rune.sigil):
+		return fx.rune.sigil
 	if trap != null and is_instance_valid(trap) and trap._sigil != null and is_instance_valid(trap._sigil):
 		return trap._sigil
 	return null
@@ -85,15 +194,9 @@ static func _ease(u: float) -> float:
 	return u * u * (3.0 - 2.0 * u)
 
 
-## The take's camera: close 3/4 over the carve and the idle; a dolly back along WAY to a man's eye at 12 m and 25 m; then the
-## 3/4 view the foe walks into.
-func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
-	if c != cam or not bool(ms.get("played", false)):
-		super._pose(c, which, m)
-		return
-	var o := rune_at()
+func _pose() -> void:
 	var way := WAY.normalized()
-	var t := since_s
+	var t := since
 	var eye := Vector3.ZERO
 	var look := o
 	if t < T_WALK:
@@ -103,73 +206,65 @@ func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
 			var u1 := _ease((t - T_PULL) / (T_12 - T_PULL))
 			var u2 := _ease((t - T_12_HOLD) / (T_25 - T_12_HOLD))
 			dist = lerpf(lerpf(3.2, 12.0, u1), 25.0, u2)
-			up = lerpf(lerpf(2.1, 1.7, u1), 1.7, u2)
+			up = lerpf(2.1, 1.7, u1)
 		eye = o + way * dist + Vector3.UP * up
 		look = o + Vector3.UP * lerpf(0.0, 0.25, clampf((dist - 3.2) / 8.8, 0.0, 1.0))
 	else:
-		eye = o + Vector3(2.9, 2.2, 3.1)
-		look = o + Vector3(0.0, 0.55, -0.4)
-	c.transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
-	c.fov = 50.0
+		eye = o + Vector3(2.9, 2.2, -3.1)
+		look = o + Vector3(0.0, 0.55, 0.4)
+	cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
+	cam.fov = 50.0
 
 
-## The foe walks on only after the range shots; the old film's range clip and glyph probe are off here.
-func _walk() -> void:
-	if dummy == null or not is_instance_valid(dummy) or trap == null:
+func _process(_dt: float) -> void:
+	frames += 1
+	if done:
 		return
-	var go := since_s >= T_WALK and trap.state == "wait"
-	dummy.move_world = (Vector3(0.0, 0.0, 1.0) * float(_rl.walk)) if go else Vector3.ZERO
-
-
-func _process(dt: float) -> void:
-	if bool(ms.get("played", false)) and int(fm.get("play_pf", -1)) >= 0:
-		since_s = float(Engine.get_physics_frames() - int(fm.play_pf)) / PHYS_HZ
-	super._process(dt)
-	if not bool(ms.get("played", false)) or trap == null:
+	if frames == 20:
+		# (the wizard has settled on his feet: the take begins with the cast)
+		t0 = Engine.get_physics_frames()
+		_cast()
+		print("CUT in frame %d (%s)" % [frames, school])
+	if t0 < 0:
+		_pose()
 		return
-	var sg := _sig()
-	var beat := ""
-	var t := since_s
-	var bt := -1.0
-	if int(fm.burst_pf) >= 0:
-		bt = float(Engine.get_physics_frames() - int(fm.burst_pf)) / PHYS_HZ
+	since = float(Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second)
+	_pose()
+	if dummy != null and is_instance_valid(dummy):
+		var go := since >= T_WALK and trap != null and is_instance_valid(trap) and trap.state == "wait"
+		dummy.move_world = Vector3(0.0, 0.0, -WALK_MPS) if go else Vector3.ZERO
+	var bt := since - burst_t if burst_t >= 0.0 else -1.0
+	var beat := "carved into the floor"
 	if bt >= 0.0:
 		beat = "the seal breaks" if bt < 0.6 else "its scar: what the rune left in the stone"
-	elif int(fm.trip_pf) >= 0:
+	elif trip_t >= 0.0:
 		beat = "a foot inside: it gathers toward the step"
-	elif t >= T_WALK:
-		beat = "the foe walks onto it"
-	elif t >= T_12:
-		beat = "seen from %.0f m away" % (12.0 if t < T_12_HOLD + 0.3 else 25.0)
-	elif t >= T_IDLE:
+	elif since >= T_WALK:
+		beat = "a wizard walks onto it"
+	elif since >= T_12:
+		beat = "seen from %.0f m away" % (12.0 if since < T_12_HOLD + 0.3 else 25.0)
+	elif since >= T_IDLE:
 		beat = "waiting: the carved sigil breathes"
-	else:
-		beat = "carved into the floor"
-	if _cap_sub != null:
-		_cap_sub.text = beat
-	# the contact sheet's frames
-	if not sheet_done.has("carve") and sg != null and sg.phase == "carve" and sg.carve_f >= 9.0:
+	cap_sub.text = beat
+	var sg := _sig()
+	if not marks.has("carve") and sg != null and sg.phase == "carve" and sg.carve_f >= 9.0:
 		_mark("carve")
-	if not sheet_done.has("idle") and t >= T_IDLE + 1.6:
+	if not marks.has("idle") and since >= T_IDLE + 1.6:
 		_mark("idle")
-	if not sheet_done.has("far12") and t >= T_12 + 0.3:
+	if not marks.has("far12") and since >= T_12 + 0.3:
 		_mark("far12")
-	if not sheet_done.has("far25") and t >= T_25 + 0.3:
+	if not marks.has("far25") and since >= T_25 + 0.3:
 		_mark("far25")
-	if not sheet_done.has("trigger") and bt >= 0.07:
+	if not marks.has("trigger") and bt >= 0.07:
 		_mark("trigger")
-	if not sheet_done.has("scar") and bt >= AFTER_SCAR_S - 0.2:
+	if not marks.has("scar") and bt >= AFTER_SCAR_S - 0.2:
 		_mark("scar")
+	if bt >= AFTER_SCAR_S or since > 16.0:
+		done = true
+		print("CUT out frame %d (%s)" % [frames, school])
+		get_tree().quit()
 
 
 func _mark(beat: String) -> void:
-	sheet_done[beat] = true
-	print("SHEET %s %s %d %.3f" % [cur, beat, _frames, since_s])
-
-
-func _over() -> bool:
-	if not bool(ms.played) or trap == null:
-		return false
-	if int(fm.burst_pf) < 0:
-		return since_s > 16.0
-	return float(Engine.get_physics_frames() - int(fm.burst_pf)) / PHYS_HZ >= AFTER_SCAR_S
+	marks[beat] = true
+	print("SHEET %s %s %d %.3f" % [school, beat, frames, since])
```

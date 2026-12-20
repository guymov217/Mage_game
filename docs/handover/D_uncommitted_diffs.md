# Appendix D. Uncommitted changes that existed only on Claude's machine (snapshot 20 Dec 2026, 16:20 UTC)

Use this appendix ONLY if the lead's "WIP saved at handover" commit for the branch is missing on origin (check
`00_START.md` §0.6). Each block is `git diff HEAD` output against the named base commit. Apply it with:

```sh
git checkout <branch>            # at the named base commit (or later, if the hunks still apply)
git apply --3way /path/to/block.diff
```

Copy a block (the text between the ```diff fences) into a file first. These changes were in progress and never reviewed;
read them before you build on them. Never commit `hitches.txt` or stray `.import` files.

Two larger uncommitted sets are NOT pasted here, because they were being written by running agents and are too large:
package C of the duel (`game/duel-core-C`, 36 files) and the Mark/Tether/Orbit VFX (`vfx/form-new`, 25 files). If the
lead's WIP commits for them are missing, rebuild them from Part 3B.4 (Package C) and Part 7.3.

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

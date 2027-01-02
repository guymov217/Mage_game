extends Node
## Every hand-over between threads the game has, worked as hard as it goes: a loop for the rare native crash (docs/tech/engine_crash.md).
##   godot --headless --fixed-fps 120 --path . -- --probe loop_threads --part files|mixer|halls [--for SECONDS] [--old]
## files: PartySmash._read_in over every file of pieces while the main thread makes and frees meshes (read_ahead beside a hall being built).
## mixer: many voices whose loudness changes every frame while the sound's thread mixes them.
## halls: a duel in each social hall, built, stood in for a moment and torn down, over and over.
## --voices N: how many voices (more: the mixing takes longer and is cut into by others more often).
## --time: what Sfx.settle_mixer costs a frame.
## --old works without the mends (Sfx.settle_mixer, PartySmash.threaded), to see the fault itself. It quits 0 when it is through; a fault is the
## process's own death (or its hanging). Best on one busy core: taskset -c 0.

const DuelArenas := preload("res://scripts/duel/duel_arenas.gd")
var part := "halls"
var span := 20.0
var old := false
var voices_n := 60


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--part"):
		part = a[a.find("--part") + 1]
	if a.has("--for"):
		span = float(a[a.find("--for") + 1])
	old = a.has("--old")
	if a.has("--voices"):
		voices_n = int(a[a.find("--voices") + 1])
	Sfx.settles = not old
	preload("res://scripts/duel/party_smash.gd").thread_anyway = old
	var n: int = await call(part)
	print("LOOP %s%s: %d turns in %.0f s, nothing fell" % [part, " (old)" if old else "", n, span])
	get_tree().quit(0)


func _until() -> int:
	return Time.get_ticks_msec() + int(span * 1000.0)


## The game's own reader (PartySmash._read_in) over every file of pieces, each forgotten again once it is read, and 200 meshes made here
## beside it every frame. So it is the game's line that is tried, not one written here: were PartySmash.threaded() to say yes without a
## screen again, this would die, or the engine would say that two threads took one place in its tables (tools/loop_threads.sh looks for that).
func files() -> int:
	const Smash := preload("res://scripts/duel/party_smash.gd")
	var models := []
	for f in DirAccess.get_files_at("res://art/voxel"):
		var nm := f.trim_suffix(".import")
		if nm.ends_with("_chunks.glb") and not models.has(nm.trim_suffix("_chunks.glb")):
			models.append(nm.trim_suffix("_chunks.glb"))
	models.sort()
	var end := _until()
	var n := 0
	var held := []
	while Time.get_ticks_msec() < end:
		var model: String = models[n % models.size()]
		if Smash._read_in(model):
			assert(VoxelArt.has_read(model + "_chunks"))
			(VoxelArt._templates[model + "_chunks"] as Node).free()
			VoxelArt._templates.erase(model + "_chunks")
			Breakable._tpl.erase(model)
			n += 1
		for i in 200:
			var b := BoxMesh.new()
			b.get_rid()
			held.append(b)
		if held.size() > 3000:
			held.clear()
		await get_tree().process_frame
	return n


func mixer() -> int:
	var tone := AudioStreamWAV.new()
	var bytes := PackedByteArray()
	bytes.resize(44100)
	tone.data = bytes
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 22050
	var voices := []
	for i in voices_n:
		var p := AudioStreamPlayer.new()
		p.stream = tone
		add_child(p)
		p.play()
		voices.append(p)
	var end := _until()
	var n := 0
	var waits := PackedInt32Array()
	var timed := OS.get_cmdline_user_args().has("--time")
	if timed:
		get_tree().process_frame.disconnect(Sfx.settle_mixer)   # (its one turn a frame is taken here, by the clock)
	while Time.get_ticks_msec() < end:
		n += 1
		for p: AudioStreamPlayer in voices:
			p.volume_db = -20.0 - float(n % 7)
		await get_tree().process_frame
		if timed:
			var t0 := Time.get_ticks_usec()
			Sfx.settle_mixer()
			waits.append(Time.get_ticks_usec() - t0)
	if not waits.is_empty():
		waits.sort()
		print("the mixer waited for: median %d us, one in a hundred %d us, worst %d us" % [waits[waits.size() / 2], waits[waits.size() * 99 / 100], waits[-1]])
	return n


func halls() -> int:
	const Kit := preload("res://tests/duel_c_kit.gd")
	var end := _until()
	var n := 0
	while Time.get_ticks_msec() < end:
		var arena: String = DuelArenas.SOCIAL[n % DuelArenas.SOCIAL.size()]
		var m := Kit.start(self, {"mode": "bot", "party": true, "arena": arena, "players": 2, "round_s": 90.0})
		await Kit.steps(self, 20 + 17 * (n % 5))   # (torn down in the middle of what it still reads, each time at another place)
		await Kit.close(self, m)
		n += 1
		print("  hall %d %s" % [n, arena])
	return n

class_name ChunkSound
extends Node
## The voxel chunk layer of breaking things (docs/style/sound_style.md section 3, docs/tech/destruction.md section 13):
## many small tuned chunk clicks by material. The grain bank (art/audio/sfx/chunk_<material>_<s|m|l>_<take>.wav) is
## mixed offline into bursts by event size (tools/gen_chunk_bursts.py, data/sound_chunks.json's rules: N = k F^0.6
## grains, crunch then trickle, L grains first, the choke): an event plays ONE file (the nearest baked F, its take by a
## hash of the place), so mixing 24 grains never costs a frame. Settle knocks are single grains (one per landing chunk
## above settle_knock.min_speed_mps, at most per_second_max a second game-wide). Groans are the creak's accelerating
## grains. Events within sum_ms and 1.5 m of each other merge (their F added). Silent headless and when Breakable.quiet.

const F_LEVELS := [4, 12, 40, 120, 400]
const GROAN_MS := [250, 500]
const MATS := ["stone", "marble", "wood", "ice", "ward"]

static var current: ChunkSound = null
static var _cfg := {}
static var _streams := {}          # file name -> AudioStream

var _players: Array = []
var _next := 0
var _pending: Array = []           # {mat, F, at, gain, t}
var _knocks_t: Array = []          # when the knocks of the last second played
var played := 0                    # events played (tests, the probe)


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var txt := FileAccess.get_file_as_string("res://data/sound_chunks.json")
		var d = JSON.parse_string(txt)
		_cfg = d if d is Dictionary else {"materials": {}}
	return _cfg


static func _ensure() -> ChunkSound:
	if current != null and is_instance_valid(current):
		return current
	if Breakable.quiet or DisplayServer.get_name() == "headless":
		return null
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return null
	var cs := ChunkSound.new()
	cs.name = "ChunkSound"
	(ml as SceneTree).root.add_child(cs)
	return cs


func _ready() -> void:
	current = self
	var bus := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	for i in int(cfg().get("voices", {}).get("global", 24)) / 2:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 45.0
		p.unit_size = 6.0
		p.bus = bus
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	if current == self:
		current = null


static func _stream(file: String) -> AudioStream:
	if _streams.has(file):
		return _streams[file]
	var path := "res://art/audio/sfx/%s.wav" % file
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_streams[file] = s
	return s


## The chunk burst of an event that freed `F` voxels of `material` at `at` (gain 0..1). Merged with others close by.
static func burst(material: String, F: int, at: Vector3, gain := 1.0) -> void:
	var cs := _ensure()
	if cs == null or F <= 0:
		return
	var mat := material if MATS.has(material) else "stone"
	var now := Time.get_ticks_msec()
	var sum_ms := int(cfg().get("n", {}).get("sum_ms", 50))
	for e: Dictionary in cs._pending:
		if e.mat == mat and (e.at as Vector3).distance_to(at) < 1.5 and now - int(e.t) < sum_ms:
			e.F = int(e.F) + F
			e.gain = maxf(float(e.gain), gain)
			return
	cs._pending.append({"mat": mat, "F": F, "at": at, "gain": gain, "t": now})


## The creak's groan (accelerating S and M grains) for a creak of `seconds`.
static func groan(material: String, at: Vector3, seconds: float, gain := 0.8) -> void:
	var cs := _ensure()
	if cs == null:
		return
	var mat := material if MATS.has(material) else "stone"
	var ms: int = GROAN_MS[0] if seconds * 1000.0 < (GROAN_MS[0] + GROAN_MS[1]) * 0.5 else GROAN_MS[1]
	cs._play(_stream("chunk_groan_%s_%d" % [mat, ms]), at, gain, 1.0)


## One grain: a release tick (S) or a settle knock (size by litres).
static func grain(material: String, size: String, at: Vector3, gain := 0.7, take := 1) -> void:
	var cs := _ensure()
	if cs == null:
		return
	var mat := material if MATS.has(material) else "stone"
	cs._play(_stream("chunk_%s_%s_%d" % [mat, size, clampi(take, 1, 4)]), at, gain, 1.0)


## A piece knocks when it lands (settle knocks): one grain per contact above settle_knock.min_speed_mps, at most one per
## per_chunk_min_ms from that piece, per_second_max a second game-wide; quiet once the piece sleeps.
static func knocker(piece: RigidBody3D, material: String, litres: float) -> void:
	if _ensure() == null:
		return
	piece.contact_monitor = true
	piece.max_contacts_reported = 2
	var size := "l" if litres >= 120.0 else ("m" if litres >= 30.0 else "s")
	var last := [-99999]
	piece.body_entered.connect(func(_b: Node) -> void:
		var cs := current
		if cs == null or not is_instance_valid(piece) or piece.freeze:
			return
		var sk: Dictionary = cfg().get("settle_knock", {})
		var v := piece.linear_velocity.length()
		var now := Time.get_ticks_msec()
		if v < float(sk.get("min_speed_mps", 1.5)) or now - int(last[0]) < int(sk.get("per_chunk_min_ms", 120)):
			return
		cs._knocks_t = cs._knocks_t.filter(func(t): return now - int(t) < 1000)
		if cs._knocks_t.size() >= int(sk.get("per_second_max", 20)):
			return
		cs._knocks_t.append(now)
		last[0] = now
		var db := float(sk.get("base_db", -8.0)) + float(sk.get("db_per_speed_doubling", 6.0)) * log(v / 1.5) / log(2.0)
		db = minf(db, float(sk.get("max_db", 0.0)))
		var take := 1 + (piece.get_instance_id() + now / 7) % 4
		ChunkSound.grain(material, size, piece.global_position, db_to_linear(db), take))


func _process(_dt: float) -> void:
	if _pending.is_empty():
		return
	var now := Time.get_ticks_msec()
	var sum_ms := int(cfg().get("n", {}).get("sum_ms", 50))
	var keep := []
	for e: Dictionary in _pending:
		if now - int(e.t) < sum_ms:
			keep.append(e)
			continue
		var F := int(e.F)
		var best: int = F_LEVELS[0]
		for f in F_LEVELS:
			if absf(log(float(f)) - log(float(F))) < absf(log(float(best)) - log(float(F))):
				best = f
		var at: Vector3 = e.at
		var take := 1 + absi(int(at.x * 7.0) + int(at.z * 13.0) + F) % 2
		# The baked level differs from the event's F: the gain follows (a smaller event is quieter, never pitched).
		var g := float(e.gain) * clampf(pow(float(F) / float(best), 0.3), 0.6, 1.3)
		_play(_stream("chunk_burst_%s_%d_%d" % [e.mat, best, take]), at, g, 1.0)
	_pending = keep


func _play(s: AudioStream, at: Vector3, gain: float, pitch: float) -> void:
	if s == null or _players.is_empty() or gain < 0.03:
		return
	var vol := 0.8
	if Sfx != null:
		vol = Sfx.volume * Sfx.backdrop_mul
	# The oldest voice is stolen (voices.steal "oldest"): round robin over the pool.
	var p: AudioStreamPlayer3D = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stop()
	p.stream = s
	p.global_position = at
	p.volume_db = linear_to_db(clampf(gain * vol, 0.01, 1.0))
	p.pitch_scale = pitch
	preload("res://scripts/duel/pairs/acoustic_lens.gd").once(p)
	p.play()
	played += 1

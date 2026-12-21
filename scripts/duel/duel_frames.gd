extends RefCounted
## The transport may drop a pose. It may never apply half a fighter.
## Use equal-size unreliable chunks below the ENet MTU. Phase changes bypass
## this cache and travel reliably in a single message.
const CHUNK := 1024
const LIMIT := 24 # include eight traces, wound pages, rods and return metadata
const MAX_RAW := CHUNK * LIMIT
var newest := -1
var parts := []
var missing := 0
var _raw := 0
var _round := -1


static func split(frame: Dictionary) -> Array:
	var data := var_to_bytes(frame)
	var raw := 0
	# Repeated fighter fields compress well. Keep the same datagram size
	# even with eight wound pages and eight live traces.
	# The ordinary duel keeps its original, uncompressed representation.
	if data.size() > MAX_RAW:
		return []
	if frame.get("fighters") is Array and frame.fighters.size() > 2:
		var packed := data.compress(FileAccess.COMPRESSION_FASTLZ)
		if not packed.is_empty() and packed.size() < data.size():
			raw = data.size()
			data = packed
	var count := ceili(float(data.size()) / CHUNK)
	var packets := []
	if count > LIMIT:
		return packets
	for n in count:
		var part := {"op": "part", "seq": frame.seq, "round": frame.round, "i": n, "total": count,
			"bytes": data.slice(n * CHUNK, (n + 1) * CHUNK)}
		if raw > 0:
			part.raw = raw
		packets.append(part)
	return packets


func accept(p: Dictionary) -> Dictionary:
	if not p.get("seq") is int or not p.get("i") is int or not p.get("total") is int or not p.get("round") is int \
			or not p.get("raw", 0) is int or p.get("raw", 0) < 0 or p.get("raw", 0) > MAX_RAW \
			or not p.get("bytes") is PackedByteArray or p.seq < newest or p.total < 1 or p.total > LIMIT \
			or p.i < 0 or p.i >= p.total or p.bytes.is_empty() or p.bytes.size() > CHUNK:
		return {}
	if p.seq > newest:
		newest = p.seq
		_raw = p.get("raw", 0)
		_round = p.round
		missing = p.total
		parts.clear()
		parts.resize(missing)
	if parts.size() != p.total or parts[p.i] != null or p.round != _round or p.get("raw", 0) != _raw:
		return {}
	parts[p.i] = p.bytes
	missing -= 1
	if missing > 0:
		return {}
	var data := PackedByteArray()
	for part: PackedByteArray in parts:
		data.append_array(part)
	parts.clear()
	if _raw > 0:
		if _raw <= data.size():
			return {}
		data = data.decompress(_raw, FileAccess.COMPRESSION_FASTLZ)
		if data.size() != _raw:
			return {}
	var d: Variant = bytes_to_var(data)
	if d is Dictionary and d.get("seq") == newest and d.get("round") == p.get("round"):
		return d
	return {}

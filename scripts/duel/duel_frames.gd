extends RefCounted
## The transport may drop a pose. It may never apply half a fighter.
## Use equal-size unreliable chunks below the ENet MTU. Phase changes bypass
## this cache and travel reliably in a single message.
const CHUNK := 1024
const LIMIT := 12
var newest := -1
var parts := []
var missing := 0


static func split(frame: Dictionary) -> Array:
	var data := var_to_bytes(frame)
	var count := ceili(float(data.size()) / CHUNK)
	var packets := []
	if count > LIMIT:
		return packets
	for n in count:
		packets.append({"op": "part", "seq": frame.seq, "round": frame.round, "i": n, "total": count,
			"bytes": data.slice(n * CHUNK, (n + 1) * CHUNK)})
	return packets


func accept(p: Dictionary) -> Dictionary:
	if not p.get("seq") is int or not p.get("i") is int or not p.get("total") is int \
			or not p.get("bytes") is PackedByteArray or p.seq < newest or p.total < 1 or p.total > LIMIT \
			or p.i < 0 or p.i >= p.total or p.bytes.is_empty() or p.bytes.size() > CHUNK:
		return {}
	if p.seq > newest:
		newest = p.seq
		missing = p.total
		parts.clear()
		parts.resize(missing)
	if parts.size() != p.total or parts[p.i] != null:
		return {}
	parts[p.i] = p.bytes
	missing -= 1
	if missing > 0:
		return {}
	var data := PackedByteArray()
	for part: PackedByteArray in parts:
		data.append_array(part)
	parts.clear()
	var d: Variant = bytes_to_var(data)
	if d is Dictionary and d.get("seq") == newest and d.get("round") == p.get("round"):
		return d
	return {}

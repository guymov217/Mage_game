class_name LookNet
extends RefCounted
## The look on the wire (docs/style/title_and_maker.md 7.3; NetMsg.LOOK). The message is {t: "look", w: slot, look: {...}}:
## ids only, about 700 bytes, sent reliably once. Whatever arrives is cleaned (LookData.clean) before anything draws it:
## a bad message gives the default look, never an error and never a number in a fight.

const MAX_SLOT := 15


## The message for `slot` wearing `look` (cleaned on the way out too).
static func pack(slot: int, look: Dictionary) -> Dictionary:
	return {"t": NetMsg.LOOK, "w": clampi(slot, 0, MAX_SLOT), "look": LookData.to_wire(look)}


## [slot, look] from a message, or [] when it is not a look message at all. The look is always a clean one.
static func unpack(v: Variant) -> Array:
	if not (v is Dictionary):
		return []
	var d: Dictionary = v
	if String(d.get("t", "")) != NetMsg.LOOK:
		return []
	var w: Variant = d.get("w", 0)
	var slot := clampi(int(w), 0, MAX_SLOT) if (w is int or w is float) else 0
	return [slot, LookData.from_wire(d.get("look", null))]


## Ours to the host (on joining and on every Apply). Nothing when no room is open.
static func send_mine(slot: int, look: Dictionary) -> void:
	var net: Node = Engine.get_main_loop().root.get_node_or_null("Net") if Engine.get_main_loop() is SceneTree else null
	if net == null or not net.has_method("send_host"):
		return
	if net.get("multiplayer") == null or (net.get("multiplayer") as MultiplayerAPI).multiplayer_peer == null:
		return
	if (net.get("multiplayer") as MultiplayerAPI).multiplayer_peer is OfflineMultiplayerPeer:
		return
	net.call("send_host", NetMsg.LOOK, pack(slot, look))

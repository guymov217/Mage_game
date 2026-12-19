class_name HubFonts
extends RefCounted
## The faces the hub's screen text uses (docs/style/hud_hub.md A6): Alegreya Sans (art/fonts, OFL) for Latin, Cyrillic
## and Turkish; what it lacks from the system's CJK and Thai faces, the player's own language's face first (Japanese
## reads in a Japanese face, not a Chinese one), then the engine's own system fallback. Shipping bundles Noto Sans CJK and
## Noto Sans Thai Looped here (the doc's plan). The same order as phase 2's OrdanFonts (spell names); they merge into one
## when both are on main.

const MEDIUM := "res://art/fonts/AlegreyaSans-Medium.ttf"
const BOLD := "res://art/fonts/AlegreyaSans-Bold.ttf"
const SC := ["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "Droid Sans Fallback"]
const TC := ["Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC", "Source Han Sans TC", "WenQuanYi Zen Hei", "Droid Sans Fallback"]
const JP := ["Yu Gothic", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "Source Han Sans JP", "IPAGothic", "TakaoGothic", "WenQuanYi Zen Hei"]
const KR := ["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Source Han Sans KR", "NanumGothic", "UnDotum", "WenQuanYi Zen Hei"]
const TH := ["Leelawadee UI", "Leelawadee", "Tahoma", "Thonburi", "Noto Sans Thai Looped", "Noto Sans Thai", "Loma", "Garuda", "Tlwg Typo", "FreeSerif"]

static var _cache := {}


## The face for language `code` ("" = the player's), bold or not.
static func face(bold := false, code := "") -> Font:
	var c := code if code != "" else Loc.code()
	var key := "%s:%s" % [c, bold]
	if _cache.has(key):
		return _cache[key]
	var path := BOLD if bold else MEDIUM
	var base: Font = load(path) as Font if ResourceLoader.exists(path) else null
	if base == null:
		var ff := FontFile.new()
		if ff.load_dynamic_font(ProjectSettings.globalize_path(path)) == OK:
			base = ff
	var v := FontVariation.new()
	v.base_font = base if base != null else ThemeDB.fallback_font
	var order: Array = [SC, TC, JP, KR]
	match c:
		"zh_TW":
			order = [TC, SC, JP, KR]
		"ja":
			order = [JP, SC, TC, KR]
		"ko":
			order = [KR, SC, TC, JP]
	var fb: Array[Font] = []
	for names: Array in order:
		fb.append(_system(names, bold))
	fb.append(_system(TH, bold))
	v.fallbacks = fb
	_cache[key] = v
	return v


## Thai and CJK are set a little larger (docs/style/hud_hub.md A6: +2 px at 1080) and Thai a little taller.
static func size_for(px: float, code := "") -> int:
	var c := code if code != "" else Loc.code()
	if c in ["zh_CN", "zh_TW", "ja", "ko", "th"]:
		return int(round(px + 2.0))
	return int(round(px))


static func line_k(code := "") -> float:
	var c := code if code != "" else Loc.code()
	return 1.2 if c == "th" else 1.0


## One SystemFont per list and weight, shared by every language's face (each loads the system's font files: a CJK
## file is tens of MB, and a face per language each with its own copies grew past 2 GB with the maker's 16 languages).
static var _sys := {}

static func _system(names: Array, bold: bool) -> SystemFont:
	var key := "%s:%s" % [",".join(PackedStringArray(names)), bold]
	if _sys.has(key):
		return _sys[key]
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(names)
	sf.font_weight = 700 if bold else 500
	sf.allow_system_fallback = true
	_sys[key] = sf
	return sf


## Whether `font` (with its fallbacks) has a glyph for every character of `text` (spaces apart).
static func covers(font: Font, text: String) -> bool:
	for i in text.length():
		var ch := text.unicode_at(i)
		if ch == 0x20:
			continue
		if not _has(font, ch):
			return false
	return true


static func _has(font: Font, ch: int) -> bool:
	if font is FontVariation and (font as FontVariation).base_font != null and (font as FontVariation).base_font.has_char(ch):
		return true
	if font.has_char(ch):
		return true
	for sub: Font in font.fallbacks:
		if _has(sub, ch):
			return true
	return false

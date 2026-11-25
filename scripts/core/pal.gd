class_name Pal
extends RefCounted
## Floodrunner colour tokens (from the blueprint) and the shades derived from them.

const SLATE := Color("324B67")
const AQUA := Color("49B3E8")
const GOLD := Color("FFCB6E")
const CREAM := Color("FBF4E6")
## Derived.
const INK := Color("16212F")
const SURFACE := Color("3C5777")
const SURFACE_ALT := Color("4A6A90")
const OUTLINE := Color("7190B8")
const TEXT_DIM := Color("C5D3E2")
const DANGER := Color("F2664F")
const MINT := Color("8FD9A8")
const WATER_DEEP := Color("2B86C4")
const WOOD := Color("B9804F")


static func ui() -> Dictionary:
	return {
		"bg": SLATE, "surface": SURFACE, "surface_alt": SURFACE_ALT,
		"primary": GOLD, "on_primary": Color("3A2600"),
		"accent": AQUA, "on_accent": Color("05263A"),
		"text": CREAM, "text_dim": TEXT_DIM,
		"danger": DANGER, "success": MINT, "outline": OUTLINE,
	}


static func hex(value: Variant) -> Color:
	return Color(str(value))

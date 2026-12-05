extends RefCounted
## The prologue demo (Lily's rulings of 2026-11-30: demo_end_point, demo_end_card,
## demo_after_end). Only an export made with the "Windows Demo" preset carries
## the "demo" feature; the full game never takes these paths.
##
## The demo runs the prologue, S01 and the first lead's slip, and ends at the
## first fare: the first JUMP is refused before any money or calendar moves,
## the end card shows the title and "End of the prologue", and the title then
## offers a fresh BEGIN THE NIGHT. A save marked ended never continues.

const FEATURE := "demo"
const END_TITLE := "PLEASE STAY ON THE LINE"
const END_LINE := "End of the prologue"
const CASE_HANDOFF := "THE CASE IS YOURS. TYPE LEADS TO READ YOUR FIRST CLUE."
const FIRST_FARE_GUIDE := "TYPE JUMP 1 WHEN YOU ARE READY. THE DEMO ENDS AT THE FIRST FARE."

## Tests force the demo on without an export.
static var forced := false


static func active() -> bool:
	return forced or OS.has_feature(FEATURE)


## True when this campaign document has reached the demo's end.
static func ended(document: Dictionary) -> bool:
	var mark: Variant = document.get("demo")
	return mark is Dictionary and bool((mark as Dictionary).get("ended", false))


## Mark the end in the campaign document. The caller commits it.
static func mark_ended(document: Dictionary, at: String) -> void:
	document["demo"] = {"ended": true, "at": at}


## The saved mark's shape, for the save validator.
static func valid(value: Variant) -> bool:
	if value is not Dictionary or (value as Dictionary).size() != 2:
		return false
	return value.get("ended") is bool and value.get("at") is String

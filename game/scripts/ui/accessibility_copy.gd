class_name AccessibilityCopy
extends RefCounted
## Shared plain-language copy for one setting rendered on multiple surfaces.
## Safety/accessibility semantics must not drift because two menus own widgets.

const SOUND_CAPTIONS_LABEL := "CAPTION GAMEPLAY AND DREAM SOUND CUES"
const SOUND_CAPTIONS_HELP := \
		"Names semantic cues and their direction without revealing distance or hidden ownership."
const SLEEP_WARNING_LABEL := "ALWAYS USE GRADUAL SLEEP WARNING"
const SLEEP_WARNING_HELP := \
		"Shows the gradual warning before every sleep onset."
const REDUCE_FLASHING_LABEL := "REDUCE FLASHING"
const REDUCE_FLASHING_HELP := \
		"Lightning no longer flashes the sky or street, and flickering lamps, fittings and screens dim slowly instead. Weather stays truthful."
# Renamed from REDUCE CAMERA ROLL (Lily, access_camera_comfort_20261205); the
# setting key stays reduce_camera_roll so saved settings carry over.
const REDUCE_ROLL_LABEL := "REDUCE CAMERA MOTION"
const REDUCE_ROLL_HELP := \
		"Keeps traffic impacts and altered gravity physical without rolling the view, and holds the prologue's camera moves still."
const MOUSE_INVERT_LABEL := "INVERT MOUSE LOOK Y"
const RUN_TOGGLE_LABEL := "TAP TO RUN (TOGGLE)"
const RUN_TOGGLE_HELP := \
		"One press starts running and another stops it; standing still also stops it. Off, hold to run."
const DREAM_ASSIST_LABEL := "DREAM ASSIST"
const DREAM_ASSIST_HELP := \
		"In dreams: the pursuer is slower, the floor gives you longer, and hazards warn you sooner."
const CALL_TIMER_LABEL := "STOP THE CALL TIMER"
const CALL_TIMER_HELP := \
		"A call waits for your answer. Saying nothing stays an answer: choose SAY NOTHING."
const TEXT_SIZE_LABEL := "TEXT SIZE"
const TEXT_SIZE_HELP := 		"Makes menus, papers, prompts and notes larger, up to twice the size."
const SUBTITLE_SIZE_LABEL := "SUBTITLE SIZE"
const SUBTITLE_SIZE_HELP := 		"Makes dialogue, call subtitles, sound captions and overheard lines larger, up to twice the size, separately from text size."
const SUBTITLE_BACKGROUND_LABEL := "SUBTITLE BACKGROUND"
const SUBTITLE_BACKGROUND_HELP := 		"Puts a dark band behind dialogue, call lines, Vantry's words and captions, from none to solid."
const SUBTITLE_POSITION_LABEL := "SUBTITLE POSITION"
const SUBTITLE_POSITION_HELP := 		"Shows captions, call lines and Vantry's words at the bottom or the top of the screen. Conversations stay where they are."
const SUBTITLE_POSITIONS := {"bottom": "BOTTOM", "top": "TOP"}

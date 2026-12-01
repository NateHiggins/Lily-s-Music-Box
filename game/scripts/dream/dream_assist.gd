extends RefCounted
## DREAM ASSIST, one accessibility switch (Lily's ruling access_dream_assist_20261201: "Yes, as one switch").
## On, a dream is easier to read and to survive in three ways, and in no other:
##   - the Tenant pursues more slowly (lit and dark speed alike);
##   - the floor-is-lava grace lasts longer before the floor wakes the body;
##   - hazards tell sooner: their tell begins farther off, their guaranteed warning is longer, and the boiler
##     sweep's steam builds earlier before each live window.
## Off (the default), every factor is exactly 1.0 and a dream is unchanged. The setting is read when a dream builds
## its hazards and on every pursuer and floor step, so it is never baked into a plan, a seed or a room layout.

const SETTING_KEY := "dream_assist"
const PURSUER_SPEED := 0.7
const FLOOR_GRACE := 2.0
const TELL_REACH := 1.35
const TELL_LEAD := 1.6


static func on() -> bool:
	return bool(GameBoot.settings.get(SETTING_KEY, false))


## Multiplies the pursuer's speed.
static func pursuer_speed() -> float:
	return PURSUER_SPEED if on() else 1.0


## Multiplies the parkour floor's grace.
static func floor_grace() -> float:
	return FLOOR_GRACE if on() else 1.0


## Multiplies the distance at which a hazard's tell begins.
static func tell_reach() -> float:
	return TELL_REACH if on() else 1.0


## Multiplies a hazard's guaranteed warning and the boiler sweep's steam lead.
static func tell_lead() -> float:
	return TELL_LEAD if on() else 1.0

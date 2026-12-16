extends "v4_songpost.gd"


## Use role replay with the buyer profile. Visit the stage immediately,
## before either a cabinet or 4B has revealed this household's private card.
func play_again():
	verify(not desk.fitted(), "club card not cached on login")
	await stage_play(score)
	await super()


func stage_play(expected):
	var p = Vector3(49., desk.stage.shell.deck_y + .08, -139.)
	await place(block, p, Vector3(57., 1., -139.))
	var ok = await until(func(): return desk.stage.stage and desk.hint != "", 4.)
	verify(
		ok and "last card" in desk.hint and "court" in desk.hint,
		"stage identifies public card playback before first contact"
	)
	verify(not jam.post.artist and not desk.stage.tune, "returning player has not yet opted in")
	await shot("offer")
	await super(expected)

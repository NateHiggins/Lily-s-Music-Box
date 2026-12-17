extends "v4_ride_profile.gd"
## Run against the integrated client. Keep the fixture's prompts off the live save.

func frame(which, sec):
	await super(which, sec)
	verify(root.disable_3d == (which != "roof"), "city visibility for " + which)


func ride():
	await super()
	var b = load("res://showcase/v4/playbill.gd").new()
	var session = load("res://showcase/v4/evening.gd").new()
	b.demo = demo
	b.table = session
	session.save_path = ""
	session.mode = session.SOLO
	session.connected = true
	session.players[0] = ["shop", Vector3.ZERO, 0., false, false, 0]
	session.anchors = {"bottle": Vector3.ZERO, "till": Vector3.ZERO}
	b.zone = "shop"
	for prompt in ["Take the milk", "Give the milk"]:
		verify(prompt in b._objective(), prompt)
		session.play(0)
		session.age += 1.
	b.zone = "street"
	verify("1¢" in b._objective() and "two" not in b._objective(), "solo relay price")
	b.zone = "arcade"
	session.players[0][0] = b.zone
	for i in 6:
		verify(("Start the relay" if not i else "next dot") in b._objective(), "relay cue " + str(i))
		session.play(0)
		session.age += 1.
	verify(session.state.purse == 4 and session.state.chapter == 4, "one charge")
	session.players[0][0] = "overlook"
	b.zone = "overlook"
	verify("Check in" in b._objective(), "solo station")
	session.play(0)
	session.age += 1.
	verify("5 keys" in b._objective(), "solo keys")
	session.players[0][4] = true
	session.play(0)
	session.age += 1.
	b.zone = "bar"
	session.players[0][0] = "bar"
	verify("Start dancing" in b._objective(), "solo dance")
	session.play(0)
	session.age += 1.
	verify("Stay together" not in b._objective(), "no partner implied")
	session.state.time = 16.
	for i in 8:
		verify("next dot" in b._objective(), "dance cue " + str(i))
		session.play(0)
		session.age += 1.
	verify(session.state.chapter == 8 and session.state.purse == 7, "earned seven")
	session.mode = session.HOST
	session.state.chapter = 3
	session.state.duo = true
	b.zone = "street"
	verify("signal" in b._objective(), "stale peer takes precedence")
	session.last_frame = session.age
	verify("for two" in b._objective(), "pair price")
	session.state.chapter = 4
	b.zone = "overlook"
	verify("Meet your partner" in b._objective(), "pair rendezvous")
	# Detached playbills never get _ready, so the label is not parented yet.
	b.cues.free()
	b.free()

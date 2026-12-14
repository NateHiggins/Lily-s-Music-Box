extends SceneTree
var a
func _initialize():
	run.call_deferred()
func shot(tag):
	a.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("ORISON_SHOWCASE_QA")+"/"+tag+".jpg",.95)
func run():
	var script=load("res://showcase/akane_games.gd")
	if not script.can_instantiate():quit(2);return
	a=script.new()
	root.add_child(a)
	a.setup(null,null)
	# setup() starts dormant. Enable the same clock as the in-room interaction.
	a.held=true
	a.set_process(true)
	a.panel.show()
	a._start()
	await process_frame
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=a.hud.size*.5
	a.handle_overlay_input(click)
	var move=InputEventMouseMotion.new()
	for i in [0,3,6,1,4,2,5]:
		move.position=a.hud.size*.5+(a._spot(i)-Vector2(640,360))*a._scale()
		a.handle_overlay_input(move)
		await shot("hold"+str(i))
		if not a.carried or a.choice!=i:quit(4);return
	click.position=move.position
	click.pressed=false
	a.handle_overlay_input(click)
	await create_timer(.073).timeout
	await shot("release")
	if not a.board.has(5) or a.carried:quit(5);return
	# A misplaced release must not consume a second penny.
	a._turn(true)
	for miss in [a._spot(5),Vector2(83,50)]:
		click.position=a.hud.size*.5+(miss-Vector2(640,360))*a._scale()
		click.pressed=true
		a.handle_overlay_input(click)
		click.pressed=false
		a.handle_overlay_input(click)
		if a.carried or a.board.size()!=1 or a.phase!=a.Phase.PLAYER:quit(6);return
	a._turn(false)
	await shot("reply")
	a._turn(true)
	a.pad=true
	a.carried=true
	a.choice=2
	await shot("pad")
	# Arrange a guaranteed tipping load and walk the full splash to replay.
	a.total=a._dir(2)*1.9
	if a._load(2)<1.:quit(7);return
	a._drop()
	await create_timer(.54).timeout
	await shot("splash")
	if not a.spill or a.carried or a.winner:quit(8);return
	await create_timer(.48).timeout
	await shot("result")
	if a.phase!=a.Phase.OVER:quit(9);return
	click.pressed=true
	a.handle_overlay_input(click)
	await shot("replay")
	if a.carried or a.board.size()>0 or a.phase==a.Phase.OVER:quit(10);return
	print("PASS all seven targets, release, occupied and empty misses, response, staged pad, splash and replay")
	quit(0)

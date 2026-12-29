extends SceneTree
const Main=preload("res://main.tscn")
var game
func _initialize():
	call_deferred("run")
func key(k: Key,down: bool):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
func frames(n: int):
	for i in n:
		await physics_frame
func tap(k: Key):
	key(k,true)
	await frames(2)
	key(k,false)
	await frames(2)
func check(ok: bool,msg: String):
	if not ok:
		printerr("FAILED: "+msg)
		quit(1)
		assert(false,msg)
	else:
		print("PASS: "+msg)
func run():
	game=Main.instantiate()
	root.add_child(game)
	await frames(5)
	await tap(KEY_ENTER)
	check(game.state=="play","start")
	await frames(15)
	var warp=InputEventMouseMotion.new()
	warp.relative=Vector2(576,324)
	game._input(warp)
	check(absf(game.player.rotation.y)<.01 and absf(game.pitch)<.01,"ignore first artificial recenter motion")
	var look=InputEventMouseMotion.new()
	look.relative=Vector2(30,-15)
	game._input(look)
	check(absf(game.player.rotation.y)>.05 and absf(game.pitch)>.02,"small relative motion turns view")
	game.player.rotation=Vector3.ZERO
	game.camera.rotation=Vector3.ZERO
	game.pitch=0.0
	await tap(KEY_F)
	await frames(195)
	check(game.player_steps_played==0 and game.enemy_steps_played>0 and game.noise_serial==0,"idle emits no steps or noise, actual patrol produces steps")
	game.reset_level()
	await tap(KEY_F)
	game.enemy.position=game.at(Vector2i(5,7))
	game.enemy.rotation=Vector3.ZERO
	game.player.rotation=Vector3.ZERO
	game.camera.rotation=Vector3.ZERO
	await frames(1)
	check(game.visible_to(game.enemy.position+Vector3(0,1.52,0),game.player.position+Vector3(0,1.15,0)),"clear hallway LOS")
	check(not game.flashlight_hits() and not game.beam.visible and not game.fill.visible,"lamp off shuts down hotspot and flood and excludes light exposure")
	check(game.heard_noise_at(game.player.position,game.RUN_HEARING) and not game.heard_noise_at(game.player.position,game.WALK_HEARING) and not game.heard_noise_at(game.player.position,game.CROUCH_HEARING),"6m hallway: hears sprint, not walk or crouch")
	await tap(KEY_F)
	check(game.flashlight_hits(),"lamp aimed down clear hallway actually exposes enemy")
	await frames(24)
	check(game.mode=="chase","light exposure at 6m escalates to chase")
	game.reset_level()
	await tap(KEY_F)
	game.enemy.position=game.at(Vector2i(5,7))
	game.enemy.rotation=Vector3.ZERO
	await frames(25)
	check(game.mode!="chase","flashlight off, motionless behind enemy at 6m undetected")
	# Isolated wall/occlusion and sound origin fixtures.
	game.reset_level()
	await tap(KEY_F)
	game.player.position=Vector3(4.10,0,15)
	game.enemy.position=Vector3(7.92,0,15)
	game.player.rotation.y=PI/2
	await frames(2)
	check(not game.acoustic_path(),"wall blocks direct acoustic path")
	check(game.heard_noise_at(game.player.position,game.RUN_HEARING) and not game.heard_noise_at(game.player.position,game.WALK_HEARING),"wall attenuation: nearby loud run heard, quieter walk not heard")
	game.creature_voice("search","拖擦声")
	check(game.last_cue_muffled and game.last_cue_distance<4.5 and game.last_caption.contains("近处") and game.last_caption.contains("隔墙"),"actual near blocked sound produces approximate muffled caption")
	var quiet_db=game.enemy_voice.volume_db
	var quiet_cutoff=game.enemy_voice.attenuation_filter_cutoff_hz
	game.player.position=game.at(Vector2i(5,9))
	game.player.rotation=Vector3.ZERO
	game.enemy.position=game.at(Vector2i(5,5))
	await frames(2)
	# This fixture is obscured; distant sound cannot create a tracking caption.
	game.caption_time=0
	game.creature_voice("search","拖擦声")
	check(game.caption_time==0,"far blocked event outside audible radius emits no caption")
	game.player.position=game.at(Vector2i(5,9))
	game.player.rotation=Vector3.ZERO
	game.enemy.position=game.at(Vector2i(5,7))
	await frames(2)
	game.creature_voice("search","拖擦声")
	check(game.caption_time>0 and not game.last_cue_muffled and game.last_caption.contains("前方") and not game.last_caption.contains("近处"),"clear midrange actual event gives broad directional caption")
	check(game.enemy_voice.volume_db>quiet_db and game.enemy_voice.attenuation_filter_cutoff_hz>quiet_cutoff,"clear emitter gain/high frequencies exceed muffled emitter")
	game.reset_level()
	await tap(KEY_F)
	game.player.position=Vector3(4.10,0,15)
	game.enemy.position=Vector3(7.92,0,15)
	await frames(2)
	var origin=game.cell_at(game.player.position)
	game.emit_noise(game.RUN_HEARING)
	await frames(2)
	check(game.mode=="listen" and game.target_cell==origin and game.enemy_speed==0,"heard event stops enemy to listen toward actual origin")
	game.player.position=game.at(Vector2i(1,9))
	await frames(12)
	check(game.target_cell==origin,"silent hidden relocation does not magically update noise target")
	game.reset_level()
	await tap(KEY_F)
	key(KEY_S,true)
	await frames(75)
	key(KEY_S,false)
	await frames(1)
	check(game.player.position.z<28.3 and game.player.position.z>27.8,"solid perimeter blocks walking")
	game.reset_level()
	await tap(KEY_F)
	key(KEY_A,true)
	key(KEY_SHIFT,true)
	await frames(45)
	key(KEY_A,false)
	key(KEY_SHIFT,false)
	check(game.stamina<.95 and game.player_steps_played>=3 and game.noise_serial==game.player_steps_played,"sprint spends stamina and emits exactly one hearing pulse per step")
	await frames(30)
	check(game.stamina>.90,"stamina recovers")
	game.queue_free()
	await process_frame
	quit(0)

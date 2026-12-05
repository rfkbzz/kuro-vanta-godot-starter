extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://addons/kuro_vanta_music/demo.tscn")
	if ps == null:
		print("FAIL load demo")
		quit(1)
		return
	var demo = ps.instantiate()
	root.add_child(demo)
	await process_frame
	var ml: MusicLoop = MusicLoop.new()
	root.add_child(ml)
	var s = load("res://addons/kuro_vanta_music/audio/03-midnight-touge.ogg")
	print("stream loaded: ", s != null, " len=", s.get_length() if s else -1, " loop=", s.loop if s else null)
	ml.add_track("a", s)
	ml.add_track("b", s)
	print("tracks: ", ml.get_track_names())
	print("play a: ", ml.play_track("a", 0.1))
	for i in 20:
		await process_frame
	print("playing: ", ml.is_playing(), " current=", ml.current_track)
	print("play b: ", ml.play_track("b", 0.2))
	await create_timer(0.5).timeout
	print("current after crossfade: ", ml.current_track)
	print("play unknown: ", ml.play_track("zzz"))
	ml.stop_music(0.1)
	await create_timer(0.4).timeout
	print("playing after stop: ", ml.is_playing())
	print("DONE")
	quit(0)

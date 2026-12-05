extends Control
## Demo for MusicLoop.
## Keys: 1 / 2 = switch track (crossfade), S = stop (fade out), P = pause the game.
##
## The starter ships one OGG only, so "midnight_touge_b" points to the same file:
## switching A <-> B restarts the track from the top with an audible crossfade.
## Put your own second track there to hear a real track-to-track crossfade.

const TRACK_A := "midnight_touge"
const TRACK_B := "midnight_touge_b"

@onready var music: MusicLoop = $MusicLoop
@onready var status: Label = $Panel/VBox/Status


func _ready() -> void:
	# The demo UI must keep working while the game is paused (P key).
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Panel/VBox/TrackA.pressed.connect(_on_track_pressed.bind(TRACK_A))
	$Panel/VBox/TrackB.pressed.connect(_on_track_pressed.bind(TRACK_B))
	$Panel/VBox/Stop.pressed.connect(_on_stop_pressed)
	$Panel/VBox/Pause.pressed.connect(_on_pause_pressed)
	music.track_started.connect(_on_track_started)
	music.music_stopped.connect(_on_music_stopped)
	# MusicLoop._ready() (autoplay) runs before this one, so read its state directly.
	if music.current_track != "":
		_refresh("Playing: %s" % music.current_track)
	else:
		_refresh("Press 1 or 2 to start the music.")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_on_track_pressed(TRACK_A)
		KEY_2:
			_on_track_pressed(TRACK_B)
		KEY_S:
			_on_stop_pressed()
		KEY_P:
			_on_pause_pressed()


func _on_track_pressed(track_name: String) -> void:
	music.play_track(track_name)


func _on_stop_pressed() -> void:
	music.stop_music()
	_refresh("Fading out...")


func _on_pause_pressed() -> void:
	get_tree().paused = not get_tree().paused
	_refresh("Game paused: music keeps playing." if get_tree().paused else "Game resumed.")


func _on_track_started(track_name: String) -> void:
	_refresh("Playing: %s" % track_name)


func _on_music_stopped() -> void:
	_refresh("Stopped.")


func _refresh(text: String) -> void:
	status.text = text

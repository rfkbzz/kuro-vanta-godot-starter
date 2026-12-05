class_name MusicLoop
extends Node
## Seamless looping game music with fade in, fade out and equal-power crossfade.
##
## KURO VANTA Drift Phonk Starter - MIT licence (code only, see README.md).
## Uses two internal AudioStreamPlayer "decks" (A and B): the new track fades in
## on one deck while the old one fades out on the other.
##
## Quick use:
##     $MusicLoop.play_track("midnight_touge")   # fade in or crossfade
##     $MusicLoop.stop_music()                   # fade out, then stop

## Emitted when a track actually starts (after the optional bar sync wait).
signal track_started(track_name: String)
## Emitted when the music has fully stopped (end of the fade out).
signal music_stopped

## Track name -> AudioStream (OGG recommended). Example: {"midnight_touge": <ogg>}
@export var tracks: Dictionary = {}
## Track played automatically when the node enters the scene ("" = none).
@export var autoplay_track: String = ""
## Master volume of this music player, applied on top of the fades.
@export_range(-80.0, 6.0, 0.1, "suffix:dB") var volume_db: float = 0.0:
	set = set_volume_db
## Audio bus used by both decks (create a "Music" bus and put its name here).
@export var bus: StringName = &"Master":
	set = set_bus
## Fade in duration when starting from silence.
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_in_time: float = 1.5
## Crossfade duration when switching from one track to another.
@export_range(0.0, 10.0, 0.05, "suffix:s") var crossfade_time: float = 2.0
## Fade out duration used by stop_music().
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_out_time: float = 1.5
## Forces loop = true on OGG / MP3 streams, even if the import setting is off.
@export var force_loop: bool = true
## Keeps the music playing (and fading) while the SceneTree is paused.
@export var play_while_paused: bool = true

@export_group("Bar sync")
## When true and bpm > 0, track switches wait for the next bar of the current track.
@export var sync_to_bar: bool = false
## Tempo of your tracks, used only by sync_to_bar.
@export_range(0.0, 300.0, 0.1, "suffix:BPM") var bpm: float = 0.0
## Beats per bar, used only by sync_to_bar.
@export_range(1, 16, 1) var beats_per_bar: int = 4

## Name of the current (or pending) track, "" when stopped.
var current_track: String = ""

var _players: Array[AudioStreamPlayer] = []
var _deck_track: Array[String] = ["", ""]
var _gains: Array[float] = [0.0, 0.0]
var _active: int = 0
var _tween: Tween
var _request_id: int = 0


func _ready() -> void:
	if play_while_paused:
		process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "DeckA" if i == 0 else "DeckB"
		add_child(player)
		_players.append(player)
	_apply_bus()
	_apply_gain(0)
	_apply_gain(1)
	if autoplay_track != "":
		play_track(autoplay_track)


## Plays a track by name. Fades in from silence, or crossfades from the current
## track. fade_time < 0 uses fade_in_time / crossfade_time. Returns false if the
## track name is unknown.
func play_track(track_name: String, fade_time: float = -1.0) -> bool:
	if not tracks.has(track_name):
		push_error("MusicLoop: unknown track '%s'. Known tracks: %s"
				% [track_name, ", ".join(get_track_names())])
		return false
	var value: Variant = tracks[track_name]
	if not (value is AudioStream):
		push_error("MusicLoop: track '%s' is not an AudioStream." % track_name)
		return false
	if track_name == current_track and is_playing():
		return true

	_request_id += 1
	current_track = track_name
	var wait := _time_to_next_bar() if sync_to_bar else 0.0
	if wait > 0.0:
		var timer := get_tree().create_timer(wait)
		timer.timeout.connect(_start_track.bind(track_name, fade_time, _request_id))
	else:
		_start_track(track_name, fade_time, _request_id)
	return true


## Fades the music out, then stops it. fade_time < 0 uses fade_out_time.
func stop_music(fade_time: float = -1.0) -> void:
	_request_id += 1
	current_track = ""
	_kill_tween()
	var duration := fade_out_time if fade_time < 0.0 else fade_time
	if duration <= 0.0 or not is_playing():
		_stop_now()
		return
	_tween = create_tween()
	_tween.tween_method(_fade_out_step.bind(_gains[0], _gains[1]), 0.0, 1.0, duration)
	_tween.tween_callback(_stop_now)


## Adds or replaces a track at runtime, e.g. add_track("boss", preload("res://boss.ogg")).
func add_track(track_name: String, stream: AudioStream) -> void:
	if stream == null:
		push_error("MusicLoop: add_track('%s') received a null stream." % track_name)
		return
	tracks[track_name] = stream


## Returns the registered track names.
func get_track_names() -> PackedStringArray:
	var names := PackedStringArray()
	for key in tracks.keys():
		names.append(str(key))
	return names


## True while at least one deck is audible.
func is_playing() -> bool:
	if _players.is_empty():
		return false
	return _players[0].playing or _players[1].playing


func set_volume_db(value: float) -> void:
	volume_db = value
	if _players.size() == 2:
		_apply_gain(0)
		_apply_gain(1)


func set_bus(value: StringName) -> void:
	bus = value
	_apply_bus()


# --- internals -------------------------------------------------------------

func _start_track(track_name: String, fade_time: float, request_id: int) -> void:
	if request_id != _request_id:
		return  # a newer play_track() / stop_music() call replaced this one
	var stream := tracks.get(track_name) as AudioStream
	if stream == null:
		return  # track removed while waiting for the bar line
	if force_loop:
		_enable_loop(stream)
	var was_playing := is_playing()

	# Reuse a deck already playing this track (fast A -> B -> A switch):
	# its fade is simply reversed, the music does not restart.
	var deck := _active
	if not (_players[deck].playing and _deck_track[deck] == track_name):
		deck = 1 - _active
		if not (_players[deck].playing and _deck_track[deck] == track_name):
			_gains[deck] = 0.0
			_apply_gain(deck)
			_players[deck].stream = stream
			_deck_track[deck] = track_name
			_players[deck].play()
	_active = deck

	var duration := fade_time
	if duration < 0.0:
		duration = crossfade_time if was_playing else fade_in_time
	_crossfade(deck, 1 - deck, duration)
	track_started.emit(track_name)


func _crossfade(in_deck: int, out_deck: int, duration: float) -> void:
	_kill_tween()
	var in_start: float = _gains[in_deck]
	var out_start: float = _gains[out_deck]
	if duration <= 0.0:
		_crossfade_step(1.0, in_deck, out_deck, in_start, out_start)
		_stop_deck(out_deck)
		return
	_tween = create_tween()
	_tween.tween_method(
			_crossfade_step.bind(in_deck, out_deck, in_start, out_start), 0.0, 1.0, duration)
	_tween.tween_callback(_stop_deck.bind(out_deck))


# Equal-power curves (sin / cos): no loudness dip in the middle of the crossfade.
func _crossfade_step(t: float, in_deck: int, out_deck: int,
		in_start: float, out_start: float) -> void:
	var angle := t * PI * 0.5
	_gains[in_deck] = in_start + (1.0 - in_start) * sin(angle)
	_gains[out_deck] = out_start * cos(angle)
	_apply_gain(in_deck)
	_apply_gain(out_deck)


func _fade_out_step(t: float, start_a: float, start_b: float) -> void:
	var k := cos(t * PI * 0.5)
	_gains[0] = start_a * k
	_gains[1] = start_b * k
	_apply_gain(0)
	_apply_gain(1)


func _stop_deck(deck: int) -> void:
	_players[deck].stop()
	_deck_track[deck] = ""
	_gains[deck] = 0.0
	_apply_gain(deck)


func _stop_now() -> void:
	var was_playing := is_playing()
	_stop_deck(0)
	_stop_deck(1)
	if was_playing:
		music_stopped.emit()


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _apply_gain(deck: int) -> void:
	# Gains are linear (0..1); 0.0001 = -80 dB avoids linear_to_db(0) = -inf.
	_players[deck].volume_db = linear_to_db(maxf(_gains[deck], 0.0001)) + volume_db


func _apply_bus() -> void:
	var target := bus
	if AudioServer.get_bus_index(target) == -1:
		push_warning("MusicLoop: audio bus '%s' not found, using 'Master'." % target)
		target = &"Master"
	for player in _players:
		player.bus = target


func _enable_loop(stream: AudioStream) -> void:
	# Note: this edits the shared imported resource (loop stays on for every user).
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.set("loop", true)
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			push_warning("MusicLoop: WAV loop must be enabled in the Import dock.")


# Seconds until the next bar line of the active deck (0 = switch now).
func _time_to_next_bar() -> float:
	if bpm <= 0.0 or not is_playing():
		return 0.0
	var player: AudioStreamPlayer = _players[_active]
	if not player.playing:
		return 0.0
	var bar_length := 60.0 / bpm * beats_per_bar
	var position := player.get_playback_position() \
			+ AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var wait := bar_length - fposmod(position, bar_length)
	if wait >= bar_length - 0.01:
		return 0.0  # already on a bar line
	return wait

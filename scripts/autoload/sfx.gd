extends Node

const IDS: Array[StringName] = [
	&"sfx_drill", &"sfx_rasp", &"sfx_pour", &"sfx_bead", &"sfx_clatter",
	&"sfx_tick", &"sfx_stamp", &"sfx_caught", &"sfx_till", &"sfx_ui",
]
const LOOPS: Array[StringName] = [&"sfx_drill", &"sfx_rasp"]
const VOICES := 8
const BUS := &"SFX"
const QUIT_WAIT_S := 0.3

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _loops: Dictionary = {}


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, &"Master")
	for id in IDS:
		var stream := load("res://assets/audio/%s.wav" % id) as AudioStreamWAV
		if stream == null:
			continue
		if LOOPS.has(id):
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
		_streams[id] = stream
	for i in VOICES:
		_voices.append(_make_player())
	for id in LOOPS:
		var player := _make_player()
		player.stream = _streams.get(id)
		_loops[id] = player


func play(id: StringName) -> void:
	var stream: AudioStream = _streams.get(id)
	if stream == null:
		return
	for voice in _voices:
		if not voice.playing:
			voice.stream = stream
			voice.play()
			return
	_voices[0].stream = stream
	_voices[0].play()


func start_loop(id: StringName) -> void:
	var player: AudioStreamPlayer = _loops.get(id)
	if player != null and player.stream != null and not player.playing:
		player.play()


func stop_loop(id: StringName) -> void:
	var player: AudioStreamPlayer = _loops.get(id)
	if player != null and player.playing:
		player.stop()


func stop_loops() -> void:
	for id in _loops:
		stop_loop(id)


func stop_all() -> void:
	for voice in _voices:
		voice.stop()
	stop_loops()


# Stops every player and waits briefly so no audio is playing when the engine frees its resources.
func quit_gracefully() -> void:
	stop_all()
	await get_tree().create_timer(QUIT_WAIT_S).timeout
	get_tree().quit()


func _make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = BUS
	add_child(player)
	return player

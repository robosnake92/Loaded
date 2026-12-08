extends TestCase

const AUDIO_DIR := "res://assets/audio/"
const SOUNDS: Dictionary = {
	"sfx_drill": {"rms": -22.0, "loop": true},
	"sfx_rasp": {"rms": -24.0, "loop": true},
	"sfx_pour": {"rms": -24.0, "loop": false},
	"sfx_bead": {"rms": -20.0, "loop": false},
	"sfx_clatter": {"rms": -20.0, "loop": false},
	"sfx_tick": {"rms": -26.0, "loop": false},
	"sfx_stamp": {"rms": -16.0, "loop": false},
	"sfx_caught": {"rms": -18.0, "loop": false},
	"sfx_till": {"rms": -18.0, "loop": false},
	"sfx_ui": {"rms": -28.0, "loop": false},
}
const PEAK_LIMIT_DB := -1.0
const RMS_TOLERANCE_DB := 4.0
const SEAM_LIMIT := 0.02
const SAMPLE_RATE := 44100


func test_sound_files() -> void:
	for id in SOUNDS:
		_check_file(id, SOUNDS[id])


func test_loops_span_full_stream() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var sfx := root.get_node_or_null("Sfx")
	check(sfx != null, "Sfx autoload is present")
	if sfx == null:
		return
	for id in SOUNDS:
		if not bool(SOUNDS[id]["loop"]):
			continue
		var stream := sfx._streams.get(StringName(id)) as AudioStreamWAV
		check(stream != null, "%s is loaded" % id)
		if stream == null:
			continue
		var frames := int(round(stream.get_length() * stream.mix_rate))
		check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops forward" % id)
		check(stream.loop_begin == 0 and stream.loop_end == frames, "%s loops over its full %d frames (end %d)" % [id, frames, stream.loop_end])


func test_sfx_ids_match_catalog() -> void:
	var source := (load("res://scripts/autoload/sfx.gd") as GDScript).source_code
	var start := source.find("const IDS")
	var block := source.substr(start, source.find("const LOOPS") - start)
	check_eq(block.count('&"sfx_'), SOUNDS.size(), "Sfx lists as many sounds as the catalog")
	for id in SOUNDS:
		check(block.contains('&"%s"' % id), "Sfx lists %s" % id)


func _check_file(id: String, spec: Dictionary) -> void:
	var path := AUDIO_DIR + id + ".wav"
	var file := FileAccess.open(path, FileAccess.READ)
	check(file != null, "%s exists" % id)
	if file == null:
		return
	var bytes := file.get_buffer(file.get_length())
	check(bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WAVE", "%s is RIFF/WAVE" % id)
	check(bytes.decode_u16(20) == 1, "%s is PCM" % id)
	check(bytes.decode_u16(22) == 1, "%s is mono" % id)
	check(bytes.decode_u32(24) == SAMPLE_RATE, "%s is 44.1 kHz" % id)
	check(bytes.decode_u16(34) == 16, "%s is 16-bit" % id)
	var offset := 12
	var data_start := -1
	var data_size := 0
	while offset + 8 <= bytes.size():
		var chunk := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var size := bytes.decode_u32(offset + 4)
		if chunk == "data":
			data_start = offset + 8
			data_size = size
			break
		offset += 8 + size + (size & 1)
	check(data_start >= 0, "%s has a data chunk" % id)
	if data_start < 0:
		return
	var count := data_size / 2
	var peak := 0.0
	var energy := 0.0
	var first := 0.0
	var last := 0.0
	for i in count:
		var value := float(bytes.decode_s16(data_start + i * 2)) / 32768.0
		peak = maxf(peak, absf(value))
		energy += value * value
		if i == 0:
			first = value
		last = value
	var peak_db := 20.0 * log(maxf(peak, 1e-9)) / log(10.0)
	var rms_db := 10.0 * log(maxf(energy / float(count), 1e-18)) / log(10.0)
	check(peak_db <= PEAK_LIMIT_DB, "%s peak %.1f dBFS <= -1" % [id, peak_db])
	check(absf(rms_db - float(spec["rms"])) <= RMS_TOLERANCE_DB, "%s rms %.1f dBFS within 4 dB of %.0f" % [id, rms_db, spec["rms"]])
	if bool(spec["loop"]):
		check(absf(last - first) <= SEAM_LIMIT, "%s loop seam step %.4f <= 2%%" % [id, absf(last - first)])

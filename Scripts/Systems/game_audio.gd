class_name GameAudio
extends Node
## All car audio is generated as waveforms at startup: engine, tyre screech, crash,
## gear shift, nitro whoosh and a synthwave music bed. No external audio files.

const RATE := 22050
const MUSIC_RATE := 11025

var vehicle: Vehicle
var _engine: AudioStreamPlayer
var _tyre: AudioStreamPlayer
var _music: AudioStreamPlayer
var _shots: Array = []
var _shot := 0
var _crash_stream: AudioStreamWAV
var _boost_stream: AudioStreamWAV
var _shift_stream: AudioStreamWAV
var _rpm := 0.0
var _tyre_gain := 0.0
var _music_gain := 0.0
var _was_boosting := false
var _gear := 0

func setup(v: Vehicle) -> void:
	vehicle = v
	_engine = _player(-16.0)
	_engine.stream = _engine_loop()
	_engine.pitch_scale = 0.8
	_engine.play()
	_tyre = _player(-60.0)
	_tyre.stream = _tyre_loop()
	_tyre.play()
	_music = _player(-13.0)
	_music.stream = _music_loop()
	_music.play()
	for i in 4:
		_shots.append(_player(-6.0))
	_crash_stream = _crash_hit()
	_boost_stream = _boost_whoosh()
	_shift_stream = _gear_shift()
	if vehicle != null:
		vehicle.crashed.connect(_on_crash)
		vehicle.hit_vehicle.connect(_on_hit)
		_gear = vehicle.gear_number()

func _player(volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = volume
	add_child(p)
	return p

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var follow := 1.0 - exp(-9.0 * delta)
	_rpm = lerpf(_rpm, vehicle.rpm_ratio(), follow)
	var boost := 1.0 if vehicle.boosting else 0.0
	_engine.pitch_scale = lerpf(0.72, 1.95, _rpm) * (1.0 + 0.13 * boost)
	_engine.volume_db = lerpf(-17.0, -6.5, _rpm) + 2.5 * boost
	var slide := clampf((vehicle.slip - 2.0) / 9.0, 0.0, 1.0)
	var speed := vehicle.velocity.length()
	if slide > 0.02 and speed > 4.0:
		_tyre_gain = lerpf(_tyre_gain, slide, 1.0 - exp(-10.0 * delta))
	else:
		_tyre_gain = lerpf(_tyre_gain, 0.0, 1.0 - exp(-5.0 * delta))
	_tyre.volume_db = -60.0 + 48.0 * _tyre_gain
	_tyre.pitch_scale = lerpf(0.85, 1.4, clampf(speed / 40.0, 0.0, 1.0))
	var gear := vehicle.gear_number()
	if gear > _gear and gear > 1:
		_play(_shift_stream, randf_range(0.95, 1.1), -14.0)
	_gear = gear
	if vehicle.boosting and not _was_boosting:
		_play(_boost_stream, randf_range(0.95, 1.06), -8.0)
	_was_boosting = vehicle.boosting
	_music_gain = lerpf(_music_gain, 1.0, 1.0 - exp(-1.5 * delta))
	_music.volume_db = -13.0 + 3.0 * (1.0 - _music_gain)

func _play(stream: AudioStream, pitch: float, volume: float) -> void:
	if stream == null or _shots.is_empty():
		return
	var p: AudioStreamPlayer = _shots[_shot]
	_shot = (_shot + 1) % _shots.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume
	p.play()

func _on_crash(strength: float) -> void:
	var s := clampf(strength, 0.0, 1.0)
	_play(_crash_stream, randf_range(0.92, 1.08), lerpf(-17.0, -2.0, s))

func _on_hit(_other: Node, strength: float) -> void:
	var s := clampf(strength, 0.0, 1.0)
	if s < 0.3:
		return
	_play(_crash_stream, randf_range(1.1, 1.35), lerpf(-22.0, -8.0, s))

## Live audio numbers, used by the tests and for tuning.
func report() -> Dictionary:
	return {
		"engine_playing": _engine.playing if _engine != null else false,
		"engine_db": _engine.volume_db if _engine != null else 0.0,
		"engine_pitch": _engine.pitch_scale if _engine != null else 0.0,
		"tyre_db": _tyre.volume_db if _tyre != null else 0.0,
		"music_playing": _music.playing if _music != null else false,
		"rpm": _rpm,
	}

## --- waveform builders -------------------------------------------------------

func _to_wav(rate: int, samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var frames := samples.size()
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 31000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = frames
	return s

## 44 cycles of a harmonic stack inside the buffer, so the loop has no click.
func _engine_loop() -> AudioStreamWAV:
	var frames := 16384
	var f0 := float(RATE) * 44.0 / float(frames)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8123
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var tone := sin(TAU * f0 * t) * 0.55 + sin(TAU * f0 * 2.0 * t) * 0.26
		tone += sin(TAU * f0 * 3.0 * t) * 0.13 + sin(TAU * f0 * 4.0 * t) * 0.07
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.09)
		out[i] = (tone * 0.8 + lp * 0.5) * 0.55
	return _to_wav(RATE, out, true)

## Tyre squeal: two tones with a slow wobble, plus a hiss layer.
func _tyre_loop() -> AudioStreamWAV:
	var frames := 8192
	var f0 := float(RATE) * 334.0 / float(frames)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var wob := sin(TAU * 3.0 * float(i) / float(frames))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.5)
		var tone := sin(TAU * f0 * t) * 0.34 + sin(TAU * f0 * 2.0 * t) * 0.12
		out[i] = (tone * (0.65 + 0.35 * wob) + lp * 0.22) * 0.6
	return _to_wav(RATE, out, true)

func _crash_hit() -> AudioStreamWAV:
	var frames := int(RATE * 0.6)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5521
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var env := exp(-t * 9.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.4)
		var thump := sin(TAU * 58.0 * t) * exp(-t * 13.0)
		var rattle := sin(TAU * 320.0 * t) * exp(-t * 22.0) * 0.25
		out[i] = (lp * env * 0.85 + thump * 0.75 + rattle) * 0.8
	return _to_wav(RATE, out, false)

func _boost_whoosh() -> AudioStreamWAV:
	var frames := int(RATE * 0.7)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3141
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var k := clampf(t / 0.55, 0.0, 1.0)
		var env := sin(PI * k)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.05 + 0.45 * k)
		var sweep := sin(TAU * lerpf(140.0, 520.0, k) * t) * 0.18
		out[i] = (lp * 0.75 + sweep) * env * 0.8
	return _to_wav(RATE, out, false)

func _gear_shift() -> AudioStreamWAV:
	var frames := int(RATE * 0.13)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var env := exp(-t * 26.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.6)
		out[i] = (lp * 0.5 + sin(TAU * 190.0 * t) * 0.4) * env * 0.7
	return _to_wav(RATE, out, false)

## Four bars at 120 BPM: bass arpeggio, warm pads and a sparse kick/hat.
func _music_loop() -> AudioStreamWAV:
	var rate := MUSIC_RATE
	var bars := 4
	var beat := 0.5
	var frames := int(float(rate) * beat * 4.0 * float(bars))
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var bass := [55.0, 65.406, 82.407, 49.0]
	var pad := [220.0, 261.63, 329.63, 196.0]
	for step in bars * 16:
		var t0 := float(step) * beat * 0.25
		var note: float = bass[step % 4]
		var start := int(t0 * float(rate))
		var count := int(beat * 0.42 * float(rate))
		for i in count:
			var idx := start + i
			if idx >= frames:
				break
			var t := float(i) / float(rate)
			var env := exp(-t * 10.0)
			var v := sin(TAU * note * t) * 0.62 + sin(TAU * note * 2.0 * t) * 0.22
			out[idx] += v * env * 0.26
	for bar in bars:
		var start2 := int(float(bar) * beat * 4.0 * float(rate))
		var count2 := int(beat * 4.0 * float(rate))
		var root: float = pad[bar]
		for i in count2:
			var idx := start2 + i
			if idx >= frames:
				break
			var t := float(i) / float(rate)
			var atk := clampf(t / 0.4, 0.0, 1.0)
			var rel := clampf(float(count2 - i) / (0.45 * float(rate)), 0.0, 1.0)
			var v := sin(TAU * root * t) + sin(TAU * root * 1.5 * t) * 0.65
			v += sin(TAU * root * 2.0 * t) * 0.4 + sin(TAU * root * 1.004 * t) * 0.35
			out[idx] += v * atk * rel * 0.04
	for b in bars * 4:
		var t0 := float(b) * beat
		var start3 := int(t0 * float(rate))
		if b % 2 == 0:
			var count3 := int(0.16 * float(rate))
			for i in count3:
				var idx := start3 + i
				if idx >= frames:
					break
				var t := float(i) / float(rate)
				var env := exp(-t * 18.0)
				var f := lerpf(72.0, 44.0, clampf(t / 0.16, 0.0, 1.0))
				out[idx] += sin(TAU * f * t) * env * 0.5
		else:
			var count4 := int(0.06 * float(rate))
			for i in count4:
				var idx := start3 + i
				if idx >= frames:
					break
				var t := float(i) / float(rate)
				out[idx] += rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.12
	for i in frames:
		out[i] = clampf(out[i] * 0.8, -1.0, 1.0)
	return _to_wav(rate, out, true)

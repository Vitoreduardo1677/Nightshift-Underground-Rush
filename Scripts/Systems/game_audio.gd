class_name GameAudio
extends Node
## All car audio is generated as waveforms at startup: engine, tyre squeal (shared by
## braking and drifting), crash, gear shift, downshift blip, launch control, nitro
## whoosh and a synthwave music bed. No external audio files.

const RATE := 22050
const MUSIC_RATE := 11025
const MUSIC_DB := -8.0
const SILENT_DB := -60.0
const TYRE_MAX_DB := -8.5
const LAUNCH_MAX_DB := -7.5
const SHIFT_GAP := 0.32
const BLIP_TIME := 0.28

var vehicle: Vehicle
var _engine: AudioStreamPlayer
var _tyre: AudioStreamPlayer
var _music: AudioStreamPlayer
var _launch: AudioStreamPlayer
var _shots: Array = []
var _shot := 0
var _crash_stream: AudioStreamWAV
var _boost_stream: AudioStreamWAV
var _shift_stream: AudioStreamWAV
var _blip_stream: AudioStreamWAV
var _burst_stream: AudioStreamWAV
var _rpm := 0.0
var _tyre_gain := 0.0
var _brake_gain := 0.0
var _launch_gain := 0.0
var _music_gain := 0.0
var _blip_timer := 0.0
var _shift_cd := 0.0
var _was_boosting := false
var _gear := 0
var _launch_was := 0.0
var _shift_count := 0
var _downshift_count := 0
var _release_count := 0

func setup(v: Vehicle) -> void:
	vehicle = v
	_engine = _player(-16.0)
	_engine.stream = _engine_loop()
	_engine.pitch_scale = 0.8
	_engine.play()
	_tyre = _player(SILENT_DB)
	_tyre.stream = _tyre_loop()
	_tyre.play()
	_launch = _player(SILENT_DB)
	_launch.stream = _launch_arm_loop()
	_launch.play()
	_music = _player(MUSIC_DB - 4.0)
	_music.stream = _music_loop()
	_music.play()
	for i in 5:
		_shots.append(_player(-6.0))
	_crash_stream = _crash_hit()
	_boost_stream = _boost_whoosh()
	_shift_stream = _gear_shift()
	_blip_stream = _downshift_blip()
	_burst_stream = _tyre_burst()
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
	_shift_cd = maxf(0.0, _shift_cd - delta)
	_blip_timer = maxf(0.0, _blip_timer - delta)
	var boost := 1.0 if vehicle.boosting else 0.0
	var blip := sin(PI * clampf(_blip_timer / BLIP_TIME, 0.0, 1.0))
	var arming := clampf(vehicle.launch_charge, 0.0, 1.0) if vehicle.launch_hold else 0.0

	# --- engine: pitch follows the needle, blips and launch arming push it up
	_engine.pitch_scale = (lerpf(0.72, 1.95, _rpm) + 0.22 * blip + 0.16 * arming) * (1.0 + 0.13 * boost)
	_engine.volume_db = lerpf(-17.0, -6.5, _rpm) + 2.5 * boost + 3.4 * blip + 1.8 * arming

	# --- tyre squeal: the same sound for braking, drifting and launch wheelspin
	var speed := vehicle.velocity.length()
	var speed_k := clampf((speed - 2.5) / 24.0, 0.0, 1.0)
	var slide := clampf((vehicle.slip - 1.2) / 7.5, 0.0, 1.0)
	var brake := clampf((vehicle.brake_input - 0.18) / 0.82, 0.0, 1.0) * speed_k
	var target := maxf(slide, brake * 0.9)
	if vehicle.handbrake and speed_k > 0.15:
		target = maxf(target, 0.52 + 0.4 * speed_k)
	if vehicle.launch_timer > 0.0 and speed_k > 0.05:
		target = maxf(target, 0.95)
	if vehicle.airborne or speed < 2.5:
		target = 0.0
	_brake_gain = brake
	var rate := 13.0 if target > _tyre_gain else 4.5
	_tyre_gain = lerpf(_tyre_gain, target, 1.0 - exp(-rate * delta))
	_tyre.volume_db = SILENT_DB + (TYRE_MAX_DB - SILENT_DB) * _tyre_gain
	_tyre.pitch_scale = lerpf(0.9, 1.26, speed_k) + 0.18 * slide

	# --- launch control arming: engine loads up while the brake is held
	var arm_target := 1.0 if vehicle.launch_hold else 0.0
	_launch_gain = lerpf(_launch_gain, arm_target, 1.0 - exp(-7.0 * delta))
	_launch.volume_db = SILENT_DB + (LAUNCH_MAX_DB - SILENT_DB) * _launch_gain
	_launch.pitch_scale = 0.7 + 0.85 * clampf(vehicle.launch_charge, 0.0, 1.0)
	if vehicle.launch_timer > 0.0 and _launch_was <= 0.0:
		_release_count += 1
		_play(_burst_stream, randf_range(0.97, 1.05), -3.5)
		_tyre_gain = 1.0
	_launch_was = vehicle.launch_timer

	# --- shifts: upshift clunk, downshift blip (punta taco)
	var gear := vehicle.gear_number()
	if gear > _gear and gear > 1 and _shift_cd <= 0.0:
		_play(_shift_stream, randf_range(0.95, 1.08), -12.0)
		_shift_cd = SHIFT_GAP
		_shift_count += 1
	elif gear < _gear and gear >= 1 and speed > 5.0 and _shift_cd <= 0.0:
		_blip_timer = BLIP_TIME
		_play(_blip_stream, randf_range(0.94, 1.06), -8.5)
		_shift_cd = SHIFT_GAP
		_downshift_count += 1
	_gear = gear

	if vehicle.boosting and not _was_boosting:
		_play(_boost_stream, randf_range(0.95, 1.06), -8.0)
	_was_boosting = vehicle.boosting

	# --- music: gentle fade in, then sits louder behind the engine
	_music_gain = lerpf(_music_gain, 1.0, 1.0 - exp(-1.2 * delta))
	_music.volume_db = MUSIC_DB - 4.0 * (1.0 - _music_gain)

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
		"tyre_gain": _tyre_gain,
		"brake_gain": _brake_gain,
		"launch_db": _launch.volume_db if _launch != null else 0.0,
		"launch_gain": _launch_gain,
		"music_playing": _music.playing if _music != null else false,
		"music_db": _music.volume_db if _music != null else 0.0,
		"rpm": _rpm,
		"shifts": _shift_count,
		"downshifts": _downshift_count,
		"launch_releases": _release_count,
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

## 44 cycles of a warm harmonic stack: sub rumble, growl from a soft clip and a
## little intake noise. Integer cycles keep the loop seamless.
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
		var tone := sin(TAU * f0 * t) * 0.44
		tone += sin(TAU * f0 * 0.5 * t) * 0.16
		tone += sin(TAU * f0 * 2.0 * t) * 0.26
		tone += sin(TAU * f0 * 3.0 * t) * 0.13
		tone += sin(TAU * f0 * 4.0 * t) * 0.07
		tone += sin(TAU * f0 * 6.0 * t) * 0.04
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.11)
		out[i] = tanh((tone + lp * 0.34) * 1.35) * 0.6
	return _to_wav(RATE, out, true)

## Tyre squeal used for braking and for drifting: two beating tones, a low scrub
## harmonic and a hiss layer, all on whole cycles so the loop stays clean.
func _tyre_loop() -> AudioStreamWAV:
	var frames := 8192
	var f0 := float(RATE) * 150.0 / float(frames)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var wob := sin(TAU * 3.0 * float(i) / float(frames)) + 0.5 * sin(TAU * 7.0 * float(i) / float(frames))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.44)
		var tone := sin(TAU * f0 * t) * 0.40 + sin(TAU * f0 * 1.5 * t) * 0.18
		tone += sin(TAU * f0 * 2.0 * t) * 0.10 + sin(TAU * f0 * 0.5 * t) * 0.07
		out[i] = (tone * (0.72 + 0.28 * wob) + lp * 0.17) * 0.58
	return _to_wav(RATE, out, true)

## Short loud squeal for a launch: pitch drops fast while the tyres fight for grip.
func _tyre_burst() -> AudioStreamWAV:
	var frames := int(RATE * 0.65)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	var phase := 0.0
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var k := clampf(t / 0.65, 0.0, 1.0)
		var freq := lerpf(620.0, 395.0, k)
		phase += TAU * freq / float(RATE)
		var env := clampf(t / 0.02, 0.0, 1.0) * exp(-t * 3.6)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.5)
		var wob := 0.75 + 0.25 * sin(TAU * 11.0 * t)
		var tone := sin(phase) * 0.42 + sin(phase * 1.5) * 0.18 + sin(phase * 2.0) * 0.1
		out[i] = (tone * wob + lp * 0.2) * env * 0.85
	return _to_wav(RATE, out, false)

## Loop while the brake holds the car at the line: loaded engine pulses plus a
## turbine whine that rises with the charge (pitch is driven from _process).
func _launch_arm_loop() -> AudioStreamWAV:
	var frames := 8192
	var f0 := float(RATE) * 30.0 / float(frames)
	var out := PackedFloat32Array()
	out.resize(frames)
	for i in frames:
		var t := float(i) / float(RATE)
		var pulse := pow(maxf(0.0, sin(TAU * 4.0 * float(i) / float(frames))), 6.0)
		var tone := sin(TAU * f0 * t) * 0.5 + sin(TAU * f0 * 2.0 * t) * 0.22
		tone += sin(TAU * f0 * 3.0 * t) * 0.1
		var whine := sin(TAU * f0 * 6.0 * t + 2.4 * sin(TAU * 2.0 * float(i) / float(frames))) * 0.11
		out[i] = (tone * (0.55 + 0.45 * pulse) + whine) * 0.5
	return _to_wav(RATE, out, true)

func _crash_hit() -> AudioStreamWAV:
	var frames := int(RATE * 0.85)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5521
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		var env := exp(-t * 7.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.42)
		var thump := sin(TAU * 62.0 * t) * exp(-t * 11.0)
		var metal := sin(TAU * 620.0 * t) * exp(-t * 7.0) * 0.22
		metal += sin(TAU * 980.0 * t) * exp(-t * 9.0) * 0.14
		metal += sin(TAU * 1460.0 * t) * exp(-t * 13.0) * 0.08
		out[i] = (lp * env * 0.8 + thump * 0.8 + metal) * 0.85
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
		out[i] = (lp * 0.75 + sweep) * env * 0.85
	return _to_wav(RATE, out, false)

## Mechanical clunk of an upshift: two short noise hits plus a metallic tick.
func _gear_shift() -> AudioStreamWAV:
	var frames := int(RATE * 0.19)
	var out := PackedFloat32Array()
	out.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.6)
		var clunk := lp * exp(-t * 38.0) * 0.55
		if t > 0.055:
			clunk += lp * exp(-(t - 0.055) * 55.0) * 0.35
		var thud := sin(TAU * 175.0 * t) * exp(-t * 24.0) * 0.32
		var tick := sin(TAU * 1240.0 * t) * exp(-t * 32.0) * 0.12
		out[i] = (clunk + thud + tick) * 0.75
	return _to_wav(RATE, out, false)

## Downshift blip: a quick throttle stab that lifts the revs, the punta taco.
func _downshift_blip() -> AudioStreamWAV:
	var frames := int(RATE * 0.34)
	var out := PackedFloat32Array()
	out.resize(frames)
	var phase := 0.0
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2087
	for i in frames:
		var t := float(i) / float(RATE)
		var k := clampf(t / 0.14, 0.0, 1.0)
		var freq := lerpf(95.0, 235.0, k * k)
		phase += TAU * freq / float(RATE)
		var env := clampf(t / 0.015, 0.0, 1.0) * exp(-t * 7.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16)
		var tone := sin(phase) * 0.5 + sin(phase * 2.0) * 0.24 + sin(phase * 3.0) * 0.1
		out[i] = (tone + lp * 0.3) * env * 0.72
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
			out[idx] += v * env * 0.3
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
			out[idx] += v * atk * rel * 0.055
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
				out[idx] += sin(TAU * f * t) * env * 0.55
		else:
			var count4 := int(0.06 * float(rate))
			for i in count4:
				var idx := start3 + i
				if idx >= frames:
					break
				var t := float(i) / float(rate)
				out[idx] += rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.12
	for i in frames:
		out[i] = clampf(out[i] * 0.92, -1.0, 1.0)
	return _to_wav(rate, out, true)

class_name ProceduralAudio
## Generates every sound in the game from code, so no audio assets are required.
## Results are cached in user:// to keep later startups fast.

const CACHE_DIR := "user://audio_cache_v4"
const AMBIENT_RATE := 11025
const SFX_RATE := 22050


static func get_stream(sound: String) -> AudioStreamWAV:
	var path := "%s/%s.res" % [CACHE_DIR, sound]
	if ResourceLoader.exists(path):
		var cached := ResourceLoader.load(path) as AudioStreamWAV
		if cached:
			return cached
	var stream := _generate(sound)
	if stream:
		DirAccess.make_dir_recursive_absolute(CACHE_DIR)
		ResourceSaver.save(stream, path)
	return stream


static func _generate(sound: String) -> AudioStreamWAV:
	match sound:
		"static": return _static_loop()
		"waves": return _waves_loop()
		"wind": return _wind_loop()
		"drone": return _drone_loop()
		"footstep": return _footstep()
		"click": return _click()
		"tick": return _tone(2400.0, 0.012, 0.25)
		"lock": return _two_tone(880.0, 1320.0, 0.09, 0.35)
		"drop": return _two_tone(660.0, 330.0, 0.1, 0.3)
		"call": return _call_tone()
		"pickup": return _two_tone(523.0, 784.0, 0.14, 0.3)
		"paper": return _paper()
		"thud": return _thuds()
		"engine_fail": return _engine_fail()
		"hum": return _hum_loop()
		"generator": return _generator_loop()
		"core": return _core_loop()
		"spark": return _spark()
		"door": return _door()
		"breaker": return _two_tone(180.0, 120.0, 0.08, 0.6)
	push_warning("Unknown procedural sound: %s" % sound)
	return null


# --- Helpers -----------------------------------------------------------------

static func _to_wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


## Blends the extra tail into the head so the loop has no click.
static func _make_seamless(s: PackedFloat32Array, length: int) -> PackedFloat32Array:
	var fade := s.size() - length
	var out := s.slice(0, length)
	for i in fade:
		var w := float(i) / float(fade)
		out[i] = s[i] * w + s[length + i] * (1.0 - w)
	return out


static func _normalize(s: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	var k := peak / m
	for i in s.size():
		s[i] *= k
	return s


# --- Ambient loops -------------------------------------------------------------

static func _static_loop() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := rate * 3
	var total := n + rate / 4
	var s := PackedFloat32Array()
	s.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var crackle := 0.0
	var lp := 0.0
	for i in total:
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.55
		if rng.randf() < 0.0009:
			crackle = rng.randf_range(0.6, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		crackle *= 0.93
		s[i] = lp * 0.45 + crackle * 0.5
	return _to_wav(_normalize(_make_seamless(s, n), 0.8), rate, true)


## Sea: a deep low-passed roar plus a band-limited "wash" that swells with each wave.
## Everything is filtered below ~1.2 kHz: raw white noise here sounded like crackling.
static func _waves_loop() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := rate * 12
	var total := n + rate
	var s := PackedFloat32Array()
	s.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var k_roar := 1.0 - exp(-TAU * 350.0 / rate)
	var k_hi := 1.0 - exp(-TAU * 1100.0 / rate)
	var k_lo := 1.0 - exp(-TAU * 250.0 / rate)
	var k_env := 1.0 - exp(-TAU * 4.0 / rate)
	var brown := 0.0
	var r1 := 0.0
	var r2 := 0.0
	var h1 := 0.0
	var h2 := 0.0
	var l1 := 0.0
	var env := 0.0
	for i in total:
		var t := float(i) / rate
		var w := rng.randf_range(-1.0, 1.0)
		brown = brown * 0.998 + w * 0.04
		r1 += (brown - r1) * k_roar
		r2 += (r1 - r2) * k_roar
		# Band-pass the wash: two-pole low-pass at 1.1 kHz minus a low-pass at 250 Hz.
		h1 += (w - h1) * k_hi
		h2 += (h1 - h2) * k_hi
		l1 += (h2 - l1) * k_lo
		var wash := h2 - l1
		# Two swells per loop, the second one bigger, smoothed so nothing clicks.
		var swell := pow(0.5 + 0.5 * sin(TAU * t / 6.0 - PI / 2.0), 2.0)
		swell *= 0.75 + 0.25 * (0.5 + 0.5 * sin(TAU * t / 12.0))
		env += (swell - env) * k_env
		s[i] = r2 * 5.0 * (0.65 + 0.35 * env) + wash * 2.2 * env * env
	return _to_wav(_normalize(_make_seamless(s, n), 0.6), rate, true)


static func _wind_loop() -> AudioStreamWAV:
	var rate := AMBIENT_RATE
	var n := rate * 12
	var total := n + rate
	var s := PackedFloat32Array()
	s.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var a := 0.0
	var b := 0.0
	for i in total:
		var t := float(i) / rate
		var gust := 0.6 + 0.4 * sin(TAU * t / 12.0)
		var k := 0.015 + 0.06 * gust
		a += (rng.randf_range(-1.0, 1.0) - a) * k
		b += (a - b) * k
		s[i] = b * (0.6 + 0.4 * gust)
	return _to_wav(_normalize(_make_seamless(s, n), 0.8), rate, true)


static func _drone_loop() -> AudioStreamWAV:
	# Frequencies are multiples of 1/16 Hz so the 16 s loop is seamless.
	var rate := AMBIENT_RATE
	var n := rate * 16
	var s := PackedFloat32Array()
	s.resize(n)
	var freqs := [55.0, 65.4375, 82.4375, 110.0625, 164.875]
	var amps := [0.5, 0.25, 0.3, 0.2, 0.06]
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		for j in freqs.size():
			var lfo := 0.6 + 0.4 * sin(TAU * t * 0.0625 * float(j + 1) + float(j))
			v += sin(TAU * float(freqs[j]) * t) * float(amps[j]) * lfo
		s[i] = v
	return _to_wav(_normalize(s, 0.6), rate, true)


# --- One-shots -----------------------------------------------------------------

static func _footstep() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 0.16)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.18
		s[i] = lp * exp(-t * 9.0) * minf(1.0, t * 40.0)
	return _to_wav(_normalize(s, 0.7), rate, false)


static func _click() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 0.04)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		s[i] = (1.0 if fmod(t * 1800.0, 1.0) < 0.5 else -1.0) * exp(-t * 120.0)
	return _to_wav(_normalize(s, 0.5), rate, false)


static func _tone(freq: float, dur: float, peak: float) -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		s[i] = sin(TAU * freq * t) * (1.0 - float(i) / n)
	return _to_wav(_normalize(s, peak), rate, false)


static func _two_tone(f1: float, f2: float, dur: float, peak: float) -> AudioStreamWAV:
	var rate := SFX_RATE
	var half := int(rate * dur)
	var s := PackedFloat32Array()
	s.resize(half * 2)
	for i in half * 2:
		var t := float(i % half) / rate
		var f := f1 if i < half else f2
		var env := minf(1.0, t * 200.0) * exp(-t * 14.0)
		s[i] = sin(TAU * f * t) * env
	return _to_wav(_normalize(s, peak), rate, false)


static func _call_tone() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 1.2)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var gate := 1.0 if fmod(t, 0.3) < 0.15 else 0.0
		s[i] = sin(TAU * 1046.0 * t) * gate * (1.0 - t / 1.2)
	return _to_wav(_normalize(s, 0.35), rate, false)


static func _paper() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 0.35)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hp_prev := 0.0
	for i in n:
		var t := float(i) / rate
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - hp_prev
		hp_prev = w
		var env := absf(sin(t * 38.0)) * exp(-t * 6.0)
		s[i] = hp * env
	return _to_wav(_normalize(s, 0.35), rate, false)


static func _thuds() -> AudioStreamWAV:
	# Three distant, muffled footsteps.
	var rate := SFX_RATE
	var n := int(rate * 2.0)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var local := fmod(t, 0.65)
		var env := exp(-local * 22.0) if t < 1.95 else 0.0
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.04
		s[i] = (lp * 3.0 + sin(TAU * 55.0 * local) * 0.6) * env
	return _to_wav(_normalize(s, 0.6), rate, false)


static func _engine_fail() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 2.5)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var rpm := lerpf(28.0, 4.0, t / 2.5)
		var pulse := pow(0.5 + 0.5 * sin(TAU * rpm * t), 6.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.1
		s[i] = (pulse * 0.7 + lp * 0.5) * (1.0 - t / 2.5)
	return _to_wav(_normalize(s, 0.6), rate, false)


# --- Machinery -------------------------------------------------------------------

static func _hum_loop() -> AudioStreamWAV:
	# 50 Hz mains hum with harmonics; 4 s loop, integer cycles so it is seamless.
	var rate := AMBIENT_RATE
	var n := rate * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 50
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		s[i] = sin(TAU * 50.0 * t) * 0.5 + sin(TAU * 100.0 * t) * 0.3 + sin(TAU * 150.0 * t) * 0.12 \
			+ lp * 0.25 * (0.7 + 0.3 * sin(TAU * 0.25 * t))
	return _to_wav(_normalize(s, 0.5), rate, true)


static func _generator_loop() -> AudioStreamWAV:
	var rate := AMBIENT_RATE
	var n := rate * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var pulse := pow(0.5 + 0.5 * sin(TAU * 25.0 * t), 4.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
		s[i] = pulse * 0.6 + lp * 0.4 + sin(TAU * 50.0 * t) * 0.15
	return _to_wav(_normalize(s, 0.7), rate, true)


static func _core_loop() -> AudioStreamWAV:
	# Deep, slow pulse: the AI core breathing. (A 1320 Hz "shimmer" used to whistle
	# every 4 s in the troughs, right over the finale music: removed.)
	var rate := AMBIENT_RATE
	var n := rate * 8
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / rate
		var breath := 0.7 + 0.3 * sin(TAU * 0.125 * t)
		s[i] = sin(TAU * 41.25 * t) * 0.6 * breath + sin(TAU * 82.5 * t) * 0.15 * breath
	return _to_wav(_normalize(s, 0.7), rate, true)


static func _spark() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 0.5)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		var t := float(i) / rate
		var crackle := 1.0 if rng.randf() < 0.08 * exp(-t * 6.0) else 0.0
		s[i] = (rng.randf_range(-1.0, 1.0) * 0.5 + crackle * rng.randf_range(-1.0, 1.0)) * exp(-t * 8.0)
	return _to_wav(_normalize(s, 0.7), rate, false)


static func _door() -> AudioStreamWAV:
	# Heavy blast door: grinding rumble then a clunk.
	var rate := SFX_RATE
	var n := int(rate * 2.2)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.03
		var grind := lp * 4.0 * (smoothstep(0.0, 0.2, t) - smoothstep(1.6, 1.8, t))
		var clunk := sin(TAU * 60.0 * t) * exp(-(t - 1.8) * 12.0) if t > 1.8 else 0.0
		s[i] = grind * (0.8 + 0.2 * sin(TAU * 9.0 * t)) + clunk
	return _to_wav(_normalize(s, 0.8), rate, false)

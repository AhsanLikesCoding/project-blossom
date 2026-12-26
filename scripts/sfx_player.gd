extends Node

# Lightweight procedural combat SFX synthesizer (16-bit mono PCM AudioStreamWAV).

const MIX_RATE := 22050

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4242
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_pool.append(p)

	_streams["swing"] = _make_whoosh(0.14, 0.42, 1.0)
	_streams["dash"] = _make_whoosh(0.18, 0.36, 1.55)
	_streams["hit"] = _make_hit(0.15, 135.0, 0.72)
	_streams["heavy_hit"] = _make_hit(0.24, 92.0, 0.92)
	_streams["smash"] = _make_smash(0.36)
	_streams["parry"] = _make_parry(0.55)
	_streams["block"] = _make_block(0.14)
	_streams["hurt"] = _make_hit(0.18, 108.0, 0.80)
	_streams["heal"] = _make_heal_chime(0.65)
	_streams["bonfire"] = _make_heal_chime(0.85)


func play(sfx_name: String, pitch_jitter: float = 0.08, vol_db: float = -5.0) -> void:
	if not _streams.has(sfx_name) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = vol_db
	p.play()


func _pack_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


func _make_whoosh(dur: float, amp: float, pitch: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(t * PI) * pow(1.0 - t, 0.6)
		var alpha := clampf(lerpf(0.06, 0.34, sin(t * PI)) * pitch, 0.03, 0.75)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), alpha)
		out[i] = lp * env * amp * 1.6
	return _pack_wav(out)


func _make_hit(dur: float, freq: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var ratio := float(i) / float(n)
		var f := lerpf(freq * 1.8, freq * 0.48, ratio)
		var thump := sin(t * TAU * f) * exp(-ratio * 9.0)
		var crack := _rng.randf_range(-1.0, 1.0) * exp(-ratio * 18.0) * 0.55
		out[i] = (thump + crack) * amp * 0.85
	return _pack_wav(out)


func _make_smash(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var ratio := float(i) / float(n)
		var sub := sin(t * TAU * lerpf(115.0, 34.0, pow(ratio, 0.6))) * exp(-ratio * 5.2)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.16)
		var rumble := lp * exp(-ratio * 4.5) * 1.15
		out[i] = (sub * 0.85 + rumble * 0.55) * 0.92
	return _pack_wav(out)


func _make_parry(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var ratio := float(i) / float(n)
		var ring1 := sin(t * TAU * 1180.0) * exp(-ratio * 5.5)
		var ring2 := sin(t * TAU * 2410.0) * exp(-ratio * 8.2) * 0.65
		var ring3 := sin(t * TAU * 3620.0) * exp(-ratio * 12.0) * 0.35
		var clink := _rng.randf_range(-1.0, 1.0) * exp(-ratio * 28.0) * 0.45
		out[i] = (ring1 + ring2 + ring3 + clink) * 0.52
	return _pack_wav(out)


func _make_block(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var ratio := float(i) / float(n)
		var knock := sin(t * TAU * 420.0) * exp(-ratio * 14.0) * 0.65
		var metal := sin(t * TAU * 910.0) * exp(-ratio * 16.0) * 0.35
		var crunch := _rng.randf_range(-1.0, 1.0) * exp(-ratio * 22.0) * 0.35
		out[i] = (knock + metal + crunch) * 0.72
	return _pack_wav(out)


func _make_heal_chime(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs := [523.25, 659.25, 783.99, 1046.5]
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var ratio := float(i) / float(n)
		var s := 0.0
		for k in range(freqs.size()):
			var delay := float(k) * 0.065
			if t >= delay:
				var lt := t - delay
				s += sin(lt * TAU * freqs[k]) * exp(-lt * 5.2) * 0.24
		out[i] = s * clampf(ratio * 18.0, 0.0, 1.0)
	return _pack_wav(out)

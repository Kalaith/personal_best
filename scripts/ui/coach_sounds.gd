extends "res://addons/hatchery/audio/cue_bank.gd"
## The shed's coaching sounds, synthesised at start (no audio files) on the
## Effects bus, whose level sits beside Music in Settings. Every moment that
## sounds also shows itself on screen, so nothing depends on hearing it.
##
##   stop       the marker stops on the bar
##   right      the right call or a clean hit
##   wrong      a wrong call or a miss
##   safe_stop  holding back or stopping on red: the careful call
##   milestone  a mini goal tested at the end of a week
##   purchase   an order paid for in the catalogue
##   delivery   new kit arrived in the shed
const Synth = preload("res://addons/hatchery/audio/synth.gd")

## The same seed gives the same sounds every launch.
const SEED: int = 4242


func _init() -> void:
	name = "CoachSounds"
	bus = &"Effects"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# A short wooden tick for the marker stopping.
	add("stop", Synth.tone(rng, [[1400.0, 0.5], [2100.0, 0.2]], 0.06, 0.35, 70.0, 0.6), -12.0, 0.05)
	# Two rising notes, a fifth apart.
	add("right", _notes(rng, [Synth.pitch(523.25, 0.0), Synth.pitch(523.25, 7.0)], 0.09, 0.22), -10.0, 0.1)
	# A low, soft double thud: clearly "not that", never harsh.
	add("wrong", _notes(rng, [Synth.pitch(196.0, 0.0), Synth.pitch(196.0, -1.0)], 0.1, 0.2, 0.15), -9.0, 0.1)
	# A warm settling chord for the careful call on red.
	add("safe_stop", Synth.tone(rng, [[392.0, 0.45], [493.88, 0.3], [587.33, 0.25]], 0.7, 0.0, 4.5), -11.0, 0.2)
	# A rising arpeggio for a mini goal.
	add("milestone", _notes(rng, [523.25, 659.25, 783.99, 1046.5], 0.11, 0.5), -10.0, 0.5)
	# A coin: a bright pair of high partials.
	add("purchase", Synth.tone(rng, [[1318.5, 0.5], [1975.5, 0.35]], 0.35, 0.0, 9.0), -12.0, 0.2)
	# A knock on the shed door, then a small chime.
	add("delivery", _knock_chime(rng), -10.0, 0.5)


## Notes one after another, each `step` seconds apart, ringing out over
## `tail` seconds; `noise` roughens them.
func _notes(rng: RandomNumberGenerator, pitches: Array, step: float, tail: float, noise: float = 0.0) -> AudioStreamWAV:
	var parts: Array = []
	for hz in pitches:
		parts.append(Synth.tone(rng, [[float(hz), 0.6], [float(hz) * 2.0, 0.15]], step + tail, noise, 7.0, 0.7))
	return _sequence(parts, step)


func _knock_chime(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var knock: AudioStreamWAV = Synth.tone(rng, [[140.0, 0.6], [310.0, 0.25]], 0.12, 0.4, 35.0, 0.8)
	var chime: AudioStreamWAV = Synth.tone(rng, [[987.77, 0.5], [1479.98, 0.25]], 0.6, 0.0, 5.0, 0.6)
	return _sequence([knock, knock, chime], 0.16)


## Mixes 16-bit mono streams, each starting `step` seconds after the last.
func _sequence(parts: Array, step: float) -> AudioStreamWAV:
	var offset: int = int(step * Synth.RATE)
	var length: int = 0
	for index in range(parts.size()):
		length = maxi(length, index * offset + (parts[index] as AudioStreamWAV).data.size() / 2)
	var mixed := PackedFloat32Array()
	mixed.resize(length)
	for index in range(parts.size()):
		var data: PackedByteArray = (parts[index] as AudioStreamWAV).data
		for i in range(data.size() / 2):
			mixed[index * offset + i] += float(data.decode_s16(i * 2)) / 32768.0
	var out := PackedByteArray()
	out.resize(length * 2)
	for i in range(length):
		out.encode_s16(i * 2, int(clampf(mixed[i], -1.0, 1.0) * 32767.0))
	return Synth.stream(out)

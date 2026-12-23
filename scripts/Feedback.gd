extends Node
## Audio and haptics (autoload "Feedback").
##
## chime(combo): a short synthesized tone whose pitch rises with each good placement
## in a row, so a long combo sounds like a rising run of notes.
## vibrate(ms): Input.vibrate_handheld, only on phones (no-op on desktop).

const RATE := 22050
const CHIME_HZ := 880.0
const CHIME_SECONDS := 0.12
const MAX_PITCH_STEPS := 12
const PITCH_PER_STEP := 0.06

var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = _make_tone(CHIME_HZ, CHIME_SECONDS)
	add_child(_player)


## Plays the chime. `combo` is the number of good placements in a row (1 = first).
func chime(combo: int) -> void:
	if _player == null:
		return
	var steps := clampi(combo - 1, 0, MAX_PITCH_STEPS)
	_player.pitch_scale = 1.0 + PITCH_PER_STEP * steps
	_player.play()


func vibrate(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## Plain 16-bit mono sine with a short decay, built in code so no audio file is needed.
func _make_tone(hz: float, seconds: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var env := 1.0 - float(i) / float(n)
		var sample := sin(TAU * hz * float(i) / float(RATE)) * env * 0.4
		var v: int = int(clampf(sample, -1.0, 1.0) * 32767.0) & 0xFFFF
		data[2 * i] = v & 0xFF
		data[2 * i + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav

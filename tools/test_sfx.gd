extends SceneTree

## Headless checks for the Sfx autoload's voices (audit 2026-12-14):
##   godot --headless --path . --script res://tools/test_sfx.gd
## A long sound is not cut while other voices are free; the same stream twice within REPEAT_GAP_MS
## plays once; every library sound renders.

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run()

func _run() -> void:
	for i in 3:
		await process_frame
	var S: Node = root.get_node_or_null("Sfx")
	ok(S != null, "Sfx autoload present")
	if S == null:
		quit(1)
		return
	for name in S.LIBRARY:
		ok(S.get_stream(name) != null, "library sound renders: " + name)
	# a long sound, then seven more different streams: the long one keeps its voice
	var long: AudioStream = S.get_stream("drumroll")
	S.play_stream(long)
	var first: AudioStreamPlayer = null
	for p in S._players:
		if p.stream == long and p.playing:
			first = p
	ok(first != null, "the long sound is playing")
	for i in 7:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = 22050
		var d := PackedByteArray()
		d.resize(22050)   # 0.5 s of silence
		w.data = d
		S.play_stream(w)
	ok(first.playing and first.stream == long, "seven more sounds use the free voices, not the long one's")
	# the same stream twice at once: one play
	var busy := 0
	for p in S._players:
		busy += 1 if p.playing else 0
	var tap: AudioStream = S.get_stream("tick")
	S.play_stream(tap)
	S.play_stream(tap)
	var after := 0
	var taps := 0
	for p in S._players:
		after += 1 if p.playing else 0
		taps += 1 if (p.playing and p.stream == tap) else 0
	ok(taps == 1, "the same stream twice within REPEAT_GAP_MS plays once (%d)" % taps)
	print("test_sfx: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)

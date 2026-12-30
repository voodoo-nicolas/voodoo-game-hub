extends "res://tools/shot.gd"

## tools/shot.gd with everything in Spanish (Wave Kings's screens; the steps are the same).

func _run(scene: String, steps: Array) -> void:
	for i in 3:
		await process_frame
	TranslationServer.set_locale("es")
	super(scene, steps)

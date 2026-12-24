# =============================================================================
# bake_figures_cli.gd — runs FigureBaker from the command line, see there.
# =============================================================================
extends SceneTree


func _initialize() -> void:
	_bake()


## Loaded only now: a main script is compiled before the autoloads it needs exist.
func _bake() -> void:
	await process_frame
	var baker: Node = load("res://tools/figure_baker/figure_baker.gd").new()
	root.add_child(baker)
	await baker.call(&"bake")
	quit()

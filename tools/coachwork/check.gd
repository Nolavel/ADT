## godot --headless --script tools/coachwork/check.gd
extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var player := CharacterBody3D.new()
	root.add_child(player)
	player.add_to_group("player")
	var camera := Camera3D.new()
	root.add_child(camera)
	for taxi in [false, true]:
		var car = load("res://world/ways/hover_car.gd").new()
		car.is_taxi = taxi
		root.add_child(car)
		car.set_physics_process(false)
		assert(car._yoke.position.distance_to(Vector3(-0.42, 0.66, -0.42)) < 0.001)
		for i in 4:
			var side := 1 if i % 2 else -1
			player.position = Vector3(1.62 * side, -0.42, 0.12 if i < 2 else 0.88)
			car._update_doors(0.6)
			assert(car._doors[i].position.distance_to(Vector3(0.766 * side, 1.33, 0)) < 0.001)
			for j in 4:
				assert(is_equal_approx(car._doors[j].rotation.z, 1.94 * side if i == j else 0.0))
			car._drive.is_flying = true
			car._update_doors(0.6)
			assert(car._lift == Vector4.ZERO)
			car._drive.is_flying = false
		for pair in [[9,0],[33,0],[35,1],[31,1],[29,0],[80,1],[111,1],[114,2],[109,2],[107,1],[961,3],[115,2],[6,0]]:
			camera.position.z = pair[0]
			car._process(0.0)
			assert(car._level == pair[1])
			assert(car._near.visible == (pair[1] == 0))
			assert(car._cruise.visible == (pair[1] == 1))
			assert(car._horizon.visible == (pair[1] == 2))
			assert(car._sign.visible == (taxi and pair[1] < 2))
		car.free()
		print("PASS: hinges, controls and LOD taxi=", taxi)
	quit()

extends RefCounted

# Slit centres from coachwork/form.py, advanced 15 mm clear of the lens.
const BEAM := preload("res://vfx/shaders/ordinata_beam.gdshader")
const LENS := Vector3(0.726, 0.691, -2.102)
const MASK_SIZE := 128

static var _profiles: Array[Texture2D] = []
var lights: Array[SpotLight3D] = []
var _cones: Array[ShaderMaterial] = []
var _high := false
var _until_probe := 0.0


func _init(body: HoverBase) -> void:
	for side: float in [-1.0, 1.0]:
		var lamp := SpotLight3D.new()
		lamp.name = "HeadlampL" if side < 0.0 else "HeadlampR"
		lamp.position = Vector3(side * LENS.x, LENS.y, LENS.z)
		lamp.light_color = Color("dcefff")
		lamp.visible = false
		lamp.spot_attenuation = 0.72
		lamp.spot_angle = 36.0
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.028
		lamp.shadow_normal_bias = 0.45
		body.add_child(lamp)
		lights.append(lamp)
		var volume := MeshInstance3D.new()
		var mist := ShaderMaterial.new()
		mist.shader = BEAM
		_cones.append(mist)
		volume.name = "Scatter"
		volume.mesh = BoxMesh.new()
		volume.material_override = mist
		volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		volume.custom_aabb = AABB(Vector3(-14, -7, -24), Vector3(28, 14, 24))
		lamp.add_child(volume)


# A wide dipped fan and a narrower centre for throw. Generate once for the whole fleet.
static func _profile(high: bool) -> Texture2D:
	var mask := Image.create_empty(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_RGBA8)
	for y in MASK_SIZE:
		for x in MASK_SIZE:
			var u := (2.0 * x + 1.0) / MASK_SIZE - 1.0
			var v := (2.0 * y + 1.0) / MASK_SIZE - 1.0
			var spread := exp(-2.15 * u * u - 10.0 * v * v)
			var core := exp(-22.0 * u * u - 52.0 * v * v)
			var gain := 0.36 if high else 0.72
			var power := lerpf(core, spread, gain)
			mask.set_pixel(x, y, Color(power, power, power))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)


func switch(on: bool, high: bool) -> void:
	_high = high
	_until_probe = 0.0
	if on and _profiles.is_empty():
		_profiles = [_profile(false), _profile(true)]
	for i in lights.size():
		var lamp := lights[i]
		lamp.visible = on
		if not on:
			continue
		lamp.rotation.x = -0.052 if high else -0.157
		lamp.rotation.y = -signf(lamp.position.x) * (0.008 if high else 0.028)
		lamp.spot_range = 76.0 if high else 32.0
		lamp.light_energy = 24.0 if high else 10.5
		lamp.light_projector = _profiles[int(high)]
		_cones[i].set_shader_parameter(&"high", high)


func scatter(body: HoverBase, mist: float, delta: float) -> void:
	if not lights[0].visible:
		return
	_until_probe -= delta
	if _until_probe > 0.0:
		return
	_until_probe = 0.05
	var space := body.get_world_3d().direct_space_state
	var reach := 24.0 if _high else 14.0
	for i in lights.size():
		# Depth clipping covers the viewer. Also cut off the shaft at a wall even
		# when the camera can see around the far side of that wall.
		var lamp := lights[i]
		var from := lamp.global_position
		var ray := PhysicsRayQueryParameters3D.create(from, from - lamp.global_basis.z * reach,
				CollisionLayers.CAMERA_OCCLUSION, [body.get_rid()])
		var hit := space.intersect_ray(ray)
		var limit := reach
		if not hit.is_empty() and hit.normal.y < 0.6:
			limit = maxf(0.12, from.distance_to(hit.position))
		_cones[i].set_shader_parameter(&"reach", limit)
		_cones[i].set_shader_parameter(&"haze", 0.72 + mist * 1.35)

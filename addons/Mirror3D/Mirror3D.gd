@tool
class_name Mirror3D
extends Node3D

@export_group("Camera")
## If valid, this camera will be used as the player camera instead of the active camera.
@export var player_camera_override: Camera3D = null
## The visibility layers rendered by the mirror.
@export_flags_3d_render var cull_mask: int = 0xFFFFF :
	set(value):
		_is_config_dirty = true
		cull_mask = value

@export_group("Appearance")
## The size of the mirror quad mesh in units.
@export var size: Vector2 = Vector2(1, 1) :
	set(value):
		_is_config_dirty = true
		size = value
## The number of pixels to render per unit.
@export var pixels_per_unit: int = 200 :
	set(value):
		_is_config_dirty = true
		pixels_per_unit = value
## If true, uses a linear (anti-aliased) filter; otherwise, uses a nearest (aliased) filter.
@export var use_linear_filter: bool = true :
	set(value):
		_is_config_dirty = true
		use_linear_filter = value
## The modulate applied to the mirror.
@export var color: Color = Color(0.9, 0.97, 0.94) :
	set(value):
		_is_config_dirty = true
		color = value
## The amount to use the distortion texture.
@export_range(0, 100, 0.01) var distortion: float = 0.0 :
	set(value):
		_is_config_dirty = true
		distortion = value
## The noise texture to distort the mirror with.
@export var distortion_texture: Texture2D = preload("res://addons/Mirror3D/Mirror3DNoiseTexture.tres") :
	set(value):
		_is_config_dirty = true
		distortion_texture = value
## The mask texture the mirror uses.
@export var mask_texture: Texture2D = null :
	set(value):
		_is_config_dirty = true
		mask_texture = value

@export_group("Performance")
## The minimum distance of objects in units that the mirror will render.
@export var cull_near: float = 0.05
## The maximum distance of objects in units that the mirror will render.
@export var cull_far: float = 50.0
## The maximum distance of the player camera in units before the mirror is frozen.
@export var freeze_distance: float = 50.0
## The maximum number of mirror updates per second. If negative, unlimited.
@export var max_fps: float = -1.0
## The distance of the player camera in units at which the pixels per unit is halved (with no smooth transition). If negative, resolution falloff is disabled.
@export var halve_resolution_distance: float = 10.0
## The minimum change in the distance of the player camera in units before resolution falloff is updated, to avoid repeated updates when close to the boundaries.
## [br][br]
## [b]Note:[/b] This setting has no effect if [member halve_resolution_distance] is negative.
@export var halve_resolution_hysteresis: float = 0.5
## The minimum resolution in pixels.
## [br][br]
## The resolution will be at least this value, regardless of properties like [member pixels_per_unit] and [member halve_resolution_distance]. The aspect ratio will be preserved up to [member max_resolution].
## [br][br]
## [b]Note:[/b] It's recommended to make this at least 32x32, otherwise SSAO and SSIL may cause errors (see [url]https://github.com/godotengine/godot/issues/86631[/url]).
@export var min_resolution: Vector2i = Vector2i(32, 32) :
	set(value):
		min_resolution = value.max(MINIMUM_VIEWPORT_SIZE)
		max_resolution = max_resolution
## The maximum resolution in pixels.
## [br][br]
## The resolution will be at most this value, regardless of properties like [member pixels_per_unit] and [member halve_resolution_distance]. The aspect ratio will be preserved up to this value.
## [br][br]
## [b]Note:[/b] It's recommended to make this at least 32x32, otherwise SSAO and SSIL may cause errors (see [url]https://github.com/godotengine/godot/issues/86631[/url]).
@export var max_resolution: Vector2i = Vector2i(4096, 4096) :
	set(value):
		max_resolution = value.max(min_resolution)
## Whether to force the mirror to update on the next frame, ignoring [member visible], [member max_fps], and [member freeze_distance].
@export var force_mirror_update_mode: FORCE_MIRROR_UPDATE_MODE = FORCE_MIRROR_UPDATE_MODE.DISABLED

@export_group("Expand Frustum", "expand_frustum_")
# ## If true, increases the frustum width so that directional shadows look correct when the mirror is viewed from an angle.
# ## Leave this setting disabled if your scene does not contain directional shadows.
# ## [br][br]
# ## [b]Note:[/b] Since the viewport is cropped from the frustum, this setting will cause the viewport resolution to appear lower when the mirror is viewed from an angle.
# ## Use [member expand_frustum_boost_resolution_max] to mitigate this, at the cost of performance.
## If true, increases the frustum width when the mirror is viewed from an angle.
## [br][br]
## This fixes the appearance of directional shadows and distortion, but makes the viewport seem lower resolution when the mirror is viewed from an angle.
## [br][br]
## Use [member expand_frustum_boost_resolution_max] to boost the resolution when the mirror is viewed from an angle.
## [br][br]
## Prefer to leave this setting disabled if you are not using directional shadows or distortion.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "") var expand_frustum_enabled: bool = false :
	set(value):
		_is_config_dirty = true
		expand_frustum_enabled = value
## When using [member expand_frustum_enabled], this setting is the maximum amount the viewport resolution will be multiplied by to avoid appearing low resolution when the mirror is viewed from an angle.
## [br][br]
## [b]Note:[/b] Set this to [code]1.0[/code] to avoid increasing the viewport resolution when the mirror is viewed from an angle.
@export_range(1.0, 6.0) var expand_frustum_boost_resolution_max: float = 2.0
## When using [member expand_frustum_enabled], this setting is the minimum change in the resolution boost before the viewport resolution is updated, to avoid repeated updates when close to the boundaries.
@export var expand_frustum_boost_resolution_hysteresis: float = 0.5

## The scene containing the viewport used to render the mirror.
const _mirror_viewport_template: PackedScene = preload("res://addons/Mirror3D/Mirror3DViewport.tscn")
## The scene containing the viewport camera used to sample the mirror.
const _mirror_camera_template: PackedScene = preload("res://addons/Mirror3D/Mirror3DCamera.tscn")
## The scene containing the quad mesh instance used to display the mirror.
const _mirror_quad_template: PackedScene = preload("res://addons/Mirror3D/Mirror3DQuad.tscn")
## The viewport used to render the mirror.
var _mirror_viewport: SubViewport = null
## The viewport camera used to sample the mirror.
var _mirror_camera: Camera3D = null
## The quad mesh instance used to display the mirror.
var _mirror_quad: MeshInstance3D = null
## If true, the mirror will be reconfigured on the next frame.
var _is_config_dirty: bool = true
## The number of seconds since the mirror was updated.
var _time_since_update: float = 0.0
## The distance of the player camera in units during the most recent resolution falloff.
var _last_resolution_falloff_distance: float = -1.0
## The frustum scale calculated in the last frame, used when expanding the frustum.
var _last_frustum_scale: float = 1.0
## The currently applied resolution boost, used when expanding the frustum.
var _last_resolution_boost: float = -1.0

## The possible values for [member force_mirror_update_mode].
enum FORCE_MIRROR_UPDATE_MODE {
	## The mirror will not be forced to update.
	DISABLED = 0,
	## The mirror will be forced to update once, then switch to [constant DISABLED].
	ONCE = 1,
	## The mirror will be forced to update every frame.
	ALWAYS = 2,
}

## The minimum allowed size of a Viewport.
const MINIMUM_VIEWPORT_SIZE: Vector2i = Vector2i(2, 2)

## Initializes the mirror.
func _ready() -> void:
	# Instantiate mirror viewport
	if is_instance_valid(_mirror_viewport):
		_mirror_viewport.queue_free()
	_mirror_viewport = _mirror_viewport_template.instantiate() as SubViewport
	add_child(_mirror_viewport, false, Node.INTERNAL_MODE_BACK)
	
	# Instantiate mirror camera
	if is_instance_valid(_mirror_camera):
		_mirror_camera.queue_free()
	_mirror_camera = _mirror_camera_template.instantiate() as Camera3D
	_mirror_viewport.add_child(_mirror_camera, false, Node.INTERNAL_MODE_BACK)
	
	# Instantiate mirror quad
	if is_instance_valid(_mirror_quad):
		_mirror_quad.queue_free()
	_mirror_quad = _mirror_quad_template.instantiate() as MeshInstance3D
	_mirror_quad.mesh = _mirror_quad.mesh.duplicate_deep()
	add_child(_mirror_quad, false, Node.INTERNAL_MODE_BACK)

## Updates the mirror.
func _process(delta: float) -> void:
	# Prevent changing the scale, because this breaks the reflection
	var current_scale: Vector3 = Vector3.ONE
	var current_node: Node3D = self
	while is_instance_valid(current_node):
		current_scale *= current_node.scale
		current_node = current_node.get_parent_node_3d()
	if !current_scale.is_finite():
		scale = Vector3.ONE
	elif !current_scale.is_equal_approx(Vector3.ONE):
		scale /= current_scale
	
	# Configure mirror
	if _is_config_dirty:
		_is_config_dirty = false
		_last_resolution_falloff_distance = -1.0
		var viewport_texture: ViewportTexture = _mirror_viewport.get_texture()
		var quad_material: ShaderMaterial = _mirror_quad.get_active_material(0)
		_mirror_camera.cull_mask = cull_mask
		_mirror_quad.mesh.size = size
		quad_material.set_shader_parameter(&"color", color)
		quad_material.set_shader_parameter(&"mirror_texture_linear", viewport_texture if use_linear_filter else null)
		quad_material.set_shader_parameter(&"mirror_texture_nearest", viewport_texture if !use_linear_filter else null)
		quad_material.set_shader_parameter(&"use_mirror_texture_linear", use_linear_filter)
		quad_material.set_shader_parameter(&"distortion_texture_linear", distortion_texture if use_linear_filter else null)
		quad_material.set_shader_parameter(&"distortion_texture_nearest", distortion_texture if !use_linear_filter else null)
		quad_material.set_shader_parameter(&"use_distortion_texture_linear", use_linear_filter)
		quad_material.set_shader_parameter(&"distortion_strength", distortion)
		quad_material.set_shader_parameter(&"mask_texture_linear", mask_texture if use_linear_filter else null)
		quad_material.set_shader_parameter(&"mask_texture_nearest", mask_texture if !use_linear_filter else null)
		quad_material.set_shader_parameter(&"use_mask_texture_linear", use_linear_filter)
		quad_material.set_shader_parameter(&"uv_scale", Vector2.ONE)
		quad_material.set_shader_parameter(&"uv_center", Vector2(0.5, 0.5))
	
	# Ensure visible
	if !is_visible_in_tree() && force_mirror_update_mode == FORCE_MIRROR_UPDATE_MODE.DISABLED:
		if !_update_resolution_falloff(INF):
			_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	
	# Get player camera viewing mirror
	var player_camera: Camera3D
	if is_instance_valid(player_camera_override):
		player_camera = player_camera_override
	elif Engine.is_editor_hint():
		player_camera = Engine.get_singleton(&"EditorInterface").get_editor_viewport_3d().get_camera_3d()
	else:
		player_camera = get_viewport().get_camera_3d()
	# Ensure player camera exists
	if !is_instance_valid(player_camera):
		if !_update_resolution_falloff(INF):
			_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	
	# Update resolution falloff based on player camera distance
	var player_camera_distance: float = _mirror_quad.global_position.distance_to(player_camera.global_position)
	var is_updating_resolution: bool = _update_resolution_falloff(player_camera_distance)
	
	# Freeze mirror if player is far away
	if player_camera_distance >= freeze_distance && force_mirror_update_mode == FORCE_MIRROR_UPDATE_MODE.DISABLED:
		if !is_updating_resolution:
			_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	else:
		if !is_updating_resolution:
			if force_mirror_update_mode != FORCE_MIRROR_UPDATE_MODE.DISABLED:
				_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			else:
				_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	
	# Ensure enough time passed since last update
	if max_fps >= 0.0 && force_mirror_update_mode == FORCE_MIRROR_UPDATE_MODE.DISABLED:
		_time_since_update += delta
		if _time_since_update < (1.0 / max_fps):
			if !is_updating_resolution:
				_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return
	if !is_updating_resolution:
		if force_mirror_update_mode != FORCE_MIRROR_UPDATE_MODE.DISABLED:
			_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_time_since_update = 0.0
	
	# Transform mirror camera to opposite side of mirror plane
	var mirror_normal: Vector3 = _mirror_quad.global_basis.z
	var mirror_transform: Transform3D = _get_mirror_transform(mirror_normal, _mirror_quad.global_position)
	_mirror_camera.global_transform = mirror_transform * player_camera.global_transform
	
	# Look perpendicular into mirror plane for frustum camera
	_mirror_camera.global_transform = _mirror_camera.global_transform.looking_at(
		(_mirror_camera.global_position / 2.0) + (player_camera.global_position / 2.0),
		_mirror_quad.global_basis.y
	)
	var camera_to_mirror_offset: Vector3 = _mirror_quad.global_position - _mirror_camera.global_position
	
	# Get near and far cull distances
	var near: float = abs(camera_to_mirror_offset.dot(mirror_normal)) + cull_near
	var far: float = camera_to_mirror_offset.length() + cull_far
	
	# Transform offset to camera's local coordinate system (frustum offset uses local space)
	var cam_to_mirror_offset_camera_local: Vector3 = _mirror_camera.global_basis.inverse() * camera_to_mirror_offset
	var frustum_offset: Vector2 = Vector2(cam_to_mirror_offset_camera_local.x, cam_to_mirror_offset_camera_local.y)
	
	# Set mirror frustum
	if expand_frustum_enabled:
		var viewport_aspect: float = float(_mirror_viewport.size.x) / float(_mirror_viewport.size.y)
		var frustum_width: float = 2.0 * maxf(
			absf(frustum_offset.x) + (size.x / 2.0),
			(absf(frustum_offset.y) + (size.y / 2.0)) * viewport_aspect
		)
		var frustum_height: float = frustum_width / viewport_aspect
		
		_mirror_camera.set_frustum(frustum_width, Vector2.ZERO, near, far)
		_last_frustum_scale = maxf(frustum_width / size.x, frustum_height / size.y)
		
		var quad_material: ShaderMaterial = _mirror_quad.get_active_material(0)
		quad_material.set_shader_parameter(&"uv_scale", size / Vector2(frustum_width, frustum_height))
		quad_material.set_shader_parameter(&"uv_center", Vector2(
			0.5 + (frustum_offset.x / frustum_width),
			0.5 - (frustum_offset.y / frustum_height)
		))
	else:
		_mirror_camera.set_frustum(size.x, frustum_offset, near, far)
		_last_frustum_scale = 1.0
	
	# Update force mirror update mode
	if force_mirror_update_mode == FORCE_MIRROR_UPDATE_MODE.ONCE:
		force_mirror_update_mode = FORCE_MIRROR_UPDATE_MODE.DISABLED

## Updates the mirror resolution based on resolution falloff from the player camera distance.
func _update_resolution_falloff(distance: float) -> bool:
	# Calculate resolution falloff based on player camera distance
	var resolution_scale: float = 1.0
	if halve_resolution_distance >= 0.0:
		if _last_resolution_falloff_distance < 0.0 || absf(distance - _last_resolution_falloff_distance) >= halve_resolution_hysteresis:
			_last_resolution_falloff_distance = distance
		resolution_scale = pow(0.5, floorf(_last_resolution_falloff_distance / halve_resolution_distance))
	
	# Calculate expand frustum resolution boost
	if !expand_frustum_enabled:
		_last_resolution_boost = 1.0
	else:
		var new_resolution_boost: float = clampf(
			_last_frustum_scale,
			1.0,
			expand_frustum_boost_resolution_max
		)
		if _last_resolution_boost < 0.0 || _last_resolution_boost > expand_frustum_boost_resolution_max || absf(new_resolution_boost - _last_resolution_boost) >= expand_frustum_boost_resolution_hysteresis:
			_last_resolution_boost = clampf(
				new_resolution_boost,
				1.0,
				expand_frustum_boost_resolution_max
			)
	
	# Update mirror resolution
	var new_mirror_viewport_size: Vector2i = Vector2i(_clamp_keep_aspect(
		size * pixels_per_unit * resolution_scale * _last_resolution_boost,
		min_resolution,
		max_resolution,
		size
	).round()).max(MINIMUM_VIEWPORT_SIZE)
	if _mirror_viewport.size != new_mirror_viewport_size:
		_mirror_viewport.size = new_mirror_viewport_size
		
		# Force redraw mirror to avoid appearing completely black
		_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return true
	else:
		return false

## Calculates the transformation that mirrors through the plane with the normal and offset.
static func _get_mirror_transform(normal: Vector3, offset: Vector3) -> Transform3D:
	var basis_x: Vector3 = Vector3(1, 0, 0) - (2 * Vector3(normal.x * normal.x, normal.x * normal.y, normal.x * normal.z))
	var basis_y: Vector3 = Vector3(0, 1, 0) - (2 * Vector3(normal.y * normal.x, normal.y * normal.y, normal.y * normal.z))
	var basis_z: Vector3 = Vector3(0, 0, 1) - (2 * Vector3(normal.z * normal.x, normal.z * normal.y, normal.z * normal.z))
	var origin: Vector3 = 2 * normal.dot(offset) * normal
	return Transform3D(basis_x, basis_y, basis_z, origin)

## Scales [param aspect_ratio] up to satisfy [param value] and [param min], then scales it down uniformly to satisfy [param max], so that the aspect ratio is kept.
## [br][br]
## [b]Note:[/b] This may result in an unexpected aspect ratio if the aspect ratio is too extreme to fit between [param min] and [param max].
static func _clamp_keep_aspect(value: Vector2, min: Vector2, max: Vector2, aspect_ratio: Vector2) -> Vector2:
	# Ensure that max >= min
	max = max.max(min)
	# Calculate scale to satisfy value and min
	var scale_multiplier: float = maxf(
		maxf(value.x / aspect_ratio.x, value.y / aspect_ratio.y),
		maxf(min.x / aspect_ratio.x, min.y / aspect_ratio.y),
	)
	# Scale down uniformly to satisfy max
	scale_multiplier = minf(
		scale_multiplier,
		minf(max.x / aspect_ratio.x, max.y / aspect_ratio.y)
	)
	# Scale the aspect ratio
	var result: Vector2 = aspect_ratio * scale_multiplier
	return result.clamp(min, max)

class_name BenchCamera extends Camera3D

const DEFAULT_DISTANCE_CM := 6.0
const MIN_DISTANCE_CM := 4.0
const MAX_DISTANCE_CM := 9.0
const MIN_PITCH_DEG := 10.0
const MAX_PITCH_DEG := 80.0
const DEFAULT_PITCH_DEG := 35.0
const DEFAULT_YAW_DEG := 20.0
const KEY_ORBIT_DEG_S := 70.0
const KEY_ZOOM_CM_S := 3.0
const DRAG_YAW_DEG_PX := 0.4
const DRAG_PITCH_DEG_PX := 0.3
const WHEEL_STEP_CM := 0.4

var yaw_deg := DEFAULT_YAW_DEG
var pitch_deg := DEFAULT_PITCH_DEG
var distance_cm := DEFAULT_DISTANCE_CM


func _ready() -> void:
	fov = 35.0
	_place()


# The rotation that turns a face of the die toward the camera's side of the bench.
static func die_basis_for_face(face: int) -> Basis:
	var normal := DieGeometry.face_normal(face)
	if normal.dot(Vector3.BACK) > 0.999:
		return Basis()
	if normal.dot(Vector3.BACK) < -0.999:
		return Basis(Vector3.UP, PI)
	return Basis(Quaternion(normal, Vector3.BACK))


func frame_default() -> void:
	yaw_deg = DEFAULT_YAW_DEG
	pitch_deg = DEFAULT_PITCH_DEG
	distance_cm = DEFAULT_DISTANCE_CM
	_place()


func orbit(yaw_delta: float, pitch_delta: float) -> void:
	yaw_deg = fposmod(yaw_deg + yaw_delta, 360.0)
	pitch_deg = clampf(pitch_deg + pitch_delta, MIN_PITCH_DEG, MAX_PITCH_DEG)
	_place()


func zoom(distance_delta: float) -> void:
	distance_cm = clampf(distance_cm + distance_delta, MIN_DISTANCE_CM, MAX_DISTANCE_CM)
	_place()


func drag(relative: Vector2) -> void:
	orbit(-relative.x * DRAG_YAW_DEG_PX, relative.y * DRAG_PITCH_DEG_PX)


func wheel(direction: int) -> void:
	zoom(-float(direction) * WHEEL_STEP_CM)


func poll_keys(delta: float) -> void:
	var yaw := Input.get_action_strength(&"orbit_right") - Input.get_action_strength(&"orbit_left")
	var pitch := Input.get_action_strength(&"orbit_up") - Input.get_action_strength(&"orbit_down")
	if yaw != 0.0 or pitch != 0.0:
		orbit(yaw * KEY_ORBIT_DEG_S * delta, pitch * KEY_ORBIT_DEG_S * delta)
	var zoom_in := Input.get_action_strength(&"zoom_in") - Input.get_action_strength(&"zoom_out")
	if zoom_in != 0.0:
		zoom(-zoom_in * KEY_ZOOM_CM_S * delta)


func _place() -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	position = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance_cm
	look_at_from_position(position, Vector3.ZERO, Vector3.UP)

class_name Tumble extends RefCounted

const TURNS := 3.0
const ARC_HEIGHT_CM := 2.4


# The orientation that rests the die with `face` pointing up, turned by `yaw`.
static func rest_basis(face: int, yaw: float) -> Basis:
	var normal := DieGeometry.face_normal(face)
	var turn := Basis()
	if normal.dot(Vector3.UP) < -0.999:
		turn = Basis(Vector3.RIGHT, PI)
	elif normal.dot(Vector3.UP) < 0.999:
		turn = Basis(Quaternion(normal, Vector3.UP))
	return Basis(Vector3.UP, yaw) * turn


# A scripted flight: u runs 0 to 1, the die spins, arcs from `start` to `end` and lands on
# `face` exactly at u = 1. Nothing here decides the face; the caller passes the drawn one.
static func pose(u: float, start: Vector3, end: Vector3, face: int, yaw: float, spin_axis: Vector3) -> Transform3D:
	var clamped := clampf(u, 0.0, 1.0)
	var origin := start.lerp(end, clamped)
	origin.y = end.y + sin(PI * clamped) * ARC_HEIGHT_CM * (1.0 - 0.35 * clamped)
	var remaining := pow(1.0 - clamped, 1.5) * TURNS * TAU
	var basis := Basis(spin_axis.normalized(), remaining) * rest_basis(face, yaw)
	return Transform3D(basis, origin)

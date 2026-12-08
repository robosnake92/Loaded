class_name TestCase extends RefCounted

var failures: PackedStringArray = PackedStringArray()
var checks := 0


func check(condition: bool, message: String = "") -> void:
	checks += 1
	if not condition:
		failures.append(message if not message.is_empty() else "check failed")


func check_near(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	checks += 1
	if absf(actual - expected) > tolerance:
		failures.append("%s: got %s, expected %s ± %s" % [message, actual, expected, tolerance])


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	checks += 1
	if actual != expected:
		failures.append("%s: got %s, expected %s" % [message, str(actual), str(expected)])

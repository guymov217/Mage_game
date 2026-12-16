class_name OrdanTest
extends RefCounted
## Base for pure-logic suites run by tests/run_suites.gd. Write funcs named test_*; check with the helpers below.
## report() lines are printed after the suite (use them for measured numbers: recognition rates, confusion pairs...).

var failures: Array[String] = []
var report_lines: Array[String] = []
var current := ""


func begin(test_name: String) -> void:
	current = test_name
	failures.clear()


func check(cond: bool, msg: String = "check failed") -> bool:
	if not cond:
		failures.append(msg)
	return cond


func eq(a: Variant, b: Variant, msg: String = "") -> bool:
	return check(a == b, "%s expected %s, got %s" % [msg, str(b), str(a)])


func near(a: float, b: float, tol: float, msg: String = "") -> bool:
	return check(absf(a - b) <= tol, "%s expected %.4f +- %.4f, got %.4f" % [msg, b, tol, a])


func at_least(a: float, b: float, msg: String = "") -> bool:
	return check(a >= b, "%s expected >= %.4f, got %.4f" % [msg, b, a])


func at_most(a: float, b: float, msg: String = "") -> bool:
	return check(a <= b, "%s expected <= %.4f, got %.4f" % [msg, b, a])


func report(line: String) -> void:
	report_lines.append(line)

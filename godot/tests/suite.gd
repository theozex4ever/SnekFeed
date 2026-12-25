extends RefCounted
## Assertions shared by the test suites.

var tree: SceneTree
var failures: Array[String] = []
var checks := 0


func ok(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures.append(what)


func eq(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s: got %s, want %s" % [what, got, want])


func near(got: float, want: float, what: String) -> void:
	ok(absf(got - want) <= 1e-9 * maxf(1.0, absf(want)), "%s: got %s, want %s" % [what, got, want])

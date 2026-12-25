class_name Num
extends RefCounted
## Short, friendly number formatting: 999, 1.23K, 45.6M ...

const SUFFIXES: Array[String] = ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func short(n: float) -> String:
	if n < 1000.0:
		return "%.1f" % n if n > 0.0 and n < 10.0 and n != floorf(n) else str(int(n))
	var step := 0
	var value := n
	while value >= 1000.0 and step < SUFFIXES.size():
		value /= 1000.0
		step += 1
	var digits := 2 if value < 10.0 else 1 if value < 100.0 else 0
	return String.num(value, digits).pad_decimals(digits) + SUFFIXES[step - 1]


static func span(seconds: float) -> String:
	var h := int(seconds / 3600.0)
	var m := int(fmod(seconds, 3600.0) / 60.0)
	return "%dh %dm" % [h, m] if h > 0 else "%dm" % m

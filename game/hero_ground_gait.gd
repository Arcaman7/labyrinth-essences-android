extends RefCounted



static func smooth_unit(x: float) -> float:
	var p: = clampf(x, 0.0, 1.0)
	return p * p * (3.0 - 2.0 * p)

static func stride_factor(direction: Vector3) -> float:
	var back: = maxf(direction.z, 0.0)
	return 1.0 - 0.27 * back - 0.14 * absf(direction.x)

static func torso(direction: Vector3, rate: float) -> Vector3:
	var ahead: = maxf( - direction.z, 0.0)
	var back: = maxf(direction.z, 0.0)
	var side: = absf(direction.x)


	var tilt: = 0.108 * ahead + 0.057 * side - 0.043 * back
	return Vector3(direction.z, 0.0, - direction.x) * tilt * rate

static func contact_weight(phase: float, duty: float) -> float:
	return smooth_unit(phase / 0.093) * smooth_unit((duty - phase) / 0.113) if phase < duty else 0.0

static func shoe_roll(phase: float, duty: float, back: float, side: float) -> float:


	var in_lo: float = lerpf(0.147, - 0.093, back) * (1.0 - 0.34 * side)
	var off: float = lerpf( - 0.173, 0.121, back) * (1.0 - 0.31 * side)
	if phase < duty:
		var q: = phase / duty
		return in_lo * (1.0 - smooth_unit(q / 0.28)) + off * smooth_unit((q - 0.67) / 0.33)
	return lerpf(off, in_lo, smooth_unit((phase - duty) / (1.0 - duty)))

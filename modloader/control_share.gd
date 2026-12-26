extends RefCounted
## How far to the side a rider steers, told to the others of a group ride.
##
## A group ride server passes on where along the trail everyone is and nothing
## about sideways, and turns down messages it does not know. So the steering
## travels inside the distance: a 64-bit number, kept here to 1/256 m (4 mm), with
## the finer digits below that holding a mark and the steering. Any server works
## as it is, and a Groove without the mod reads the distance as always.

const GRID := 256.0              ## steps in a metre the distance itself keeps
const FINE := 4194304.0          ## 2^22 finer steps in each of those: 14 bits of mark, 8 of steering
const MARK := 0x2B5D
const FULL := 1.2                ## metres to the side at 100


static func hide(distance: float, aside: float) -> float:
	var code := 128 + clampi(roundi(aside / FULL * 100.0), -100, 100)
	return (floorf(distance * GRID) + float(MARK << 8 | code) / FINE) / GRID


## Metres to the right, or NAN from a rider who does not steer.
static func find(distance: float) -> float:
	var steps := distance * GRID
	var n := roundi((steps - floorf(steps)) * FINE)
	if n >> 8 != MARK:
		return NAN
	return clampf(float((n & 0xFF) - 128) / 100.0, -1.0, 1.0) * FULL

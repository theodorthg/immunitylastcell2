class_name Rig
extends RefCounted
## Vorwärtskinematik für die humanoiden Figuren.
##
## Winkel-Konvention: 0 = Glied zeigt senkrecht nach unten, positiv = nach vorn
## (Blickrichtung, +x). Beine knicken im Knie nach hinten, Arme im Ellbogen nach vorn.

static func dir(a: float) -> Vector2:
	return Vector2(sin(a), cos(a))


## Bein: [Knie, Fuß]
static func leg(hip: Vector2, thigh: float, knee: float, l1: float, l2: float) -> Array[Vector2]:
	var k := hip + dir(thigh) * l1
	var f := k + dir(thigh - knee) * l2
	return [k, f]


## Arm: [Ellbogen, Hand]
static func arm(shoulder: Vector2, upper: float, elbow: float, l1: float, l2: float) -> Array[Vector2]:
	var e := shoulder + dir(upper) * l1
	var h := e + dir(upper + elbow) * l2
	return [e, h]


## Laufzyklus: gibt [Oberschenkel, Knie] für ein Bein bei Phase p zurück.
static func run_leg(p: float, amp := 0.75) -> Vector2:
	var thigh := sin(p) * amp
	var knee := maxf(0.0, sin(p - 1.2)) * 1.3 + 0.15
	return Vector2(thigh, knee)


## Weiche Interpolation zwischen Posen.
static func ease_io(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

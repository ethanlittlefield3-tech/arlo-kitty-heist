class_name InsideTint extends RefCounted
## Colors of the things in the rooms, multiplied into the surface's own. They are linear light: 0.2 is a
## middling dark, and over 1 makes a dark surface (oak, steel) lighter.

const CREAM := Color(0.96, 0.90, 0.78)
const WHITE := Color(1.0, 0.99, 0.97)
const GREY := Color(0.42, 0.43, 0.45)
const SOOT := Color(0.09, 0.09, 0.10)
const INK := Color(0.030, 0.034, 0.042)
const OAK := Color(1.35, 1.25, 1.10)
const WALNUT := Color(0.52, 0.42, 0.36)
const PINE := Color(1.9, 2.0, 2.0)
const RED := Color(0.62, 0.075, 0.045)
const ORANGE := Color(0.92, 0.28, 0.05)
const MUSTARD := Color(0.86, 0.52, 0.12)
const OLIVE := Color(0.30, 0.34, 0.14)
const TEAL := Color(0.07, 0.30, 0.32)
const NAVY := Color(0.06, 0.11, 0.24)
const ROSE := Color(0.80, 0.42, 0.36)
const SKY := Color(0.34, 0.55, 0.72)
const WARM := Color(1.0, 0.72, 0.42)          ## Colors of lamps: these are light, not paint.
const PEACH := Color(1.0, 0.50, 0.30)
const COOL := Color(0.72, 0.88, 1.0)
const ICE := Color(0.20, 0.62, 1.0)
const GLOW: Array[Color] = [WARM, PEACH, Color(1.0, 0.84, 0.62), Color(1.0, 0.62, 0.62), WARM, Color(0.86, 0.90, 1.0)]
const CLOTH: Array[Color] = [MUSTARD, TEAL, ORANGE, OLIVE, ROSE, NAVY, SKY, GREY, RED, CREAM]

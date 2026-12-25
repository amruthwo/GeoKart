class_name KartInput
extends RefCounted
## One tick of driving input. Players, CPU racers and network peers all produce these.

var steer := 0.0     ## -1 left .. 1 right
var throttle := 0.0  ## 0 .. 1
var brake := 0.0     ## 0 .. 1
var drift := false

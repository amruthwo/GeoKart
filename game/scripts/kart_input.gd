class_name KartInput
extends RefCounted
## One tick of driving input. Players, CPU racers and network peers all produce these.

var steer := 0.0     ## -1 left .. 1 right
var throttle := 0.0  ## 0 .. 1
var brake := 0.0     ## 0 .. 1
var drift := false
# Item commands. Each is on for a single tick, whatever device it came from.
var raise := false  ## move the held item up into the guard position
var fire := false   ## fire the raised item
var aim := 0        ## 1 ahead, -1 behind, 0 for the default (ahead)
var launch := 0     ## on the first tick of a race: how many counts of the countdown were hit, 0 to 3

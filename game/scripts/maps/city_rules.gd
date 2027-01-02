class_name CityRules
extends RefCounted
## The numbers behind the city builder's rules, in the order of docs/rulebook.md, which says why they are what they are.
## Everything is in meters, and slopes are in meters per meter, unless it says otherwise. Anything that changes here also
## needs a higher TrackMaker.VERSION, or maps made earlier stay as they are. tools/world_test.py shows what a change does.

# --- 1. Which builder gets the route
const LONGEST_RACE := 25000.0       ## from A to B
const LONGEST_LAP := 12000.0
const LEAST_TOWN := 0.2             ## share of the race through town or on a freeway
const MOST_DIRT := 0.1
const MOST_TUNNEL := 0.2
const BRIDGE_SHARE := 0.4           ## how much of a bridge counts as tunnel there
const UNDRIVABLE := 0.4             ## a finished city with a slope like this is thrown away

# --- 2. The route
const STUB := 120.0                 ## shorter bits of bridge at either end of a race from A to B are left out
const LEAST_BRIDGE := 70.0          ## shorter bridges are plain street
const LEAST_TUNNEL := 40.0
const SLOW := {"primary": 1.0, "secondary": 1.0, "tertiary": 1.0, "pedestrian": 1.5, "living_street": 1.6}     ## how much longer streets seem to whoever looks for a way

# --- 3. Turns
const TIGHTEST := 16.0              ## radius: a street's own bends are never tighter than this
const SWEEPING := 24.0              ## and where no houses are around, not even corners are tighter than this
const HAIRPIN := 17.0                ## and hairpins on a mountain, where the road would be lost otherwise
const WALL_ROOM := 4.5              ## between the race line and walls

# --- 4. Widths, always from the middle of the street
const USUAL := {"motorway": 12.5, "ramp": 7.5, "trunk": 12.5, "primary": 12.5, "secondary": 12.0, "tertiary": 10.5, "residential": 10.5, "unclassified": 9.0}     ## where no houses tell
const LINK_STEEP := 0.2             ## a race only cuts across a loop in its road when the way across isn't steeper than this
const PIGTAIL := 150.0              ## a loop that passes over itself and is shorter than this has no room for two of our roads: the race goes straight on
const OPEN_CORNER := 50.0           ## degrees: where streets meet, a sharper turn than this is a corner, however much room there is
const NARROWEST := 3.2
const WIDEST := 14.0
const LEAST_RACE := 10.5            ## for the race, sidewalks included
const LEAST_WALK := 2.6             ## the race's sidewalks
const LEAST_BESIDE := 3.0           ## a side street with less room beside the race goes

# --- 5. Heights
const STEEP := 0.24                 ## the race between corners, unless a city has its own
const SIDE_STEEP := 0.32            ## side streets
const STEEPEST := 0.3               ## no street is this steep: measured heights are wrong there
const GENTLE := 0.15                ## country roads, where they can
const HILLSIDE := 0.28              ## land this steep across a road makes its heights unreliable
const ASIDE := 14.0                 ## measured this far to both sides
const HAIRPIN_STEEP := 0.04         ## in the turn of a hairpin
const STEEPEST_RACE := 0.38         ## between level corners
const STRAIGHT_LEVEL := 1.5         ## how much of a side street belongs to a level crossing
const LEAN_LEVEL := 7.0             ## the same where streets slope through their crossings
const FOOT := 8.0                   ## how long the bend at the bottom of a slope is
const CREST := 3.5                  ## and at the top, where karts take off
const PEAKS := {"redeemer": 130.0}  ## landmarks on summits that measured land cuts off, and how far around

# --- 6. Bridges, tunnels and freeways
const ROOM_BELOW := 7.2             ## from the road up to the one on a bridge over it

# --- 7. Houses and landmarks
const SEEN := 150.0                 ## how far from the race streets are built
const FAR := 480.0                  ## and buildings stand
const PULL := 160.0                 ## how much closer landmarks move, to be seen
const DEEP := {"ankaracastle": 16.0, "edinburghcastle": 14.0, "saojorge": 14.0, "anitkabir": 14.0}     ## how far down their rocks or stairs reach

# --- 8. The edge of the race
const DROP := 2.4                   ## land this far below the road gets a guardrail
const LEAST_RAIL := 20.0            ## shorter bits of rail become wall
const LEAST_WALL := 30.0            ## and shorter bits of wall between rails become rail
const RISE := 2.6                   ## land that climbs this much within 12 m shows rock
const RISE_IN_TOWN := 1.7           ## times as much there
const LEAST_ROCK := 14.0            ## how long a rock face has to be
const LOWEST_ROCK := 1.6
const HIGHEST_ROCK := 9.0
const PAD_AHEAD := 110.0            ## straight road a boost pad needs
const PAD_EVERY := 1200.0           ## one boost pad for about this much road
const LEAST_PADS := 2
const MOST_PADS := 6

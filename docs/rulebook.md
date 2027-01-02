# The rulebook

How GeoKart turns real streets into a race. Each rule has a reason, and where possible a check that notices when it's broken.

The builder works in two parts. `city_tiles.gd` reads the map: which streets, houses, parks and water there are. `CityMaker` makes the race out of them, in 39 small steps. It's spread over several files in `game/scripts/maps`, one topic each. Each builds on the ones before it:

| File | What it does | Chapters here |
|---|---|---|
| `city_rules.gd` | The numbers behind the rules below | all |
| `city_plan.gd` | What all parts share: everything known about the race so far, and small helpers | |
| `city_route.gd` | Streets, the way through them, and how the line is smoothed | 2, 3 |
| `city_widths.gd` | How wide streets are, and how far crossings reach | 4 |
| `city_heights.gd` | The land, slopes, bridges, banked bends and water | 5, 6 |
| `city_course.gd` | The race line, where karts can drive, and boost pads | 3, 8 |
| `city_houses.gd` | Houses and landmarks | 7 |
| `city_edges.gd` | Barricades, walls, guardrails and rock | 8 |
| `city_dressing.gd` | Paint, signals, neon signs, trees and things on the street | 7, 8 |
| `city_country.gd` | Woods, farms, power lines and freeway signs out of town | 8 |
| `city_maker.gd` | Runs it all: `_plan` lists the steps in order | |

**The checks**
- **World test** (`tools/world_test.py`): builds 100 routes around the world and looks for faults. The words in brackets below, such as *tight* or *holes*, are the names of its faults.
- **Tests** (`game/tests/test_*.gd`): quick, run before every commit.
- **No check yet:** only noticed by looking or driving. These are the weak spots of this rulebook.

## 1. Which builder gets the route

| Rule | Why | Check |
|---|---|---|
| A lap is at most 12 km long, a race from A to B 25 km of real road. | Longer ones take minutes to build. | World test (*plain*) |
| At most a fifth is in tunnels. Bridges count less than half as much. | There's nothing to look at in a tunnel. | World test (*plain*) |
| A finished city with a slope above 40%, or with two parts of the race side by side at different heights, is thrown away and the old builder takes over. | Nobody can drive up a wall. | World test (*plain*, *steep*) |

## 2. The route

| Rule | Why | Check |
|---|---|---|
| The race goes over the real streets, in the order the map planner found. | It's the whole idea of the game. | Tests |
| Pieces driven there and straight back are dropped. So are detours around the middle of a divided street. | They'd be a U-turn on the spot. | World test (*tight*) |
| A race never runs back beside itself on the same road, nor turns around in the width of a street. The planner looks for another way round. | The two halves would overlap, and everyone would cut across (Dubai). | World test (*tight*, *heights*) |
| If the way on plain streets is too long for the new builder, the direct way is used, as long as almost nothing is wrong with it. | Miami's causeway beats a 15 km detour. | World test (*plain*) |
| A race doesn't start or end in a tunnel, or on the last 120 m of a bridge. Stops on the map prefer streets above the ground. | Nobody lines up in one. | None yet |
| Of a street mapped as two lines, one for each way, the race uses one and the other goes. | Otherwise two streets lie on top of each other. | World test (*heights*) |
| Bridges under 70 m and tunnels under 40 m are treated as plain street. Freeway bridges always stay bridges. | A canal bridge in town feels like part of the street. | World test (*heights*) |

## 3. Turns

| Rule | Why | Check |
|---|---|---|
| A street's own bends are never tighter than 16 m. | Karts can't get around them without hitting the wall. | World test (*tight*, *walls*) |
| Where hardly any houses stand, bends and corners get at least 24 m. | There's room, and hillside hairpins are more fun when they swing wide. | World test (*tight*) |
| A bend tighter than the street is wide gets eased. | Its inner sidewalk would fold over itself. | World test (*folds*) |
| Where smoothing would cost a mountain road its hairpins, they swell open instead, and their legs move apart. | Cutting straight through them makes a slope nobody can drive (Stelvio). | Tests, world test (*steep*) |
| Out in the open, races from A to B swing through bends. But where three or more streets meet and the race turns more than 50 degrees, it stays a corner. Freeways and ramps always swing, and so does a road that keeps its name, such as a hairpin with a track joining it. | Crossings were warped into curves (Ogden). | None yet |
| A race from A to B may take a hairpin road when the other way is a long tunnel. | Madeira's pass was refused. | None yet |
| The race only cuts across a loop that leads over other streets, on level ground. A road's own hairpin is never cut off. | The shortcut climbed a cliff (Heaven's Gate). | None yet |
| A loop under 150 m that passes over itself is left out. | There's no room to stack two of our roads (Heaven's Gate). | None yet |
| Legs of a hairpin road move apart 1.5 m at a time, and the size of its turns grows little by little. No hairpin may get lost, and the road may not grow new ones (Heaven's Gate). | They jumped over each other and never came apart (Heaven's Gate, Gotthard). | Tests |
| What a place is known for stands all over the land: fairy chimneys, buttes, giant trees. Balloons fly where they always did, and the Blue Ridge is forest even where the map has none. | The new builder lost them (Cappadocia, Dragon's Tail). | Pictures |
| Where the map marks a neighborhood, shops, industry or a school, it's town, even if no buildings are drawn. Houses go along the empty streets there. | Suburbs became farmland (Fresno). | World test, pictures |
| Buildings of unknown height follow what the land is for: homes have one or two floors and no shops, stores and warehouses are wide, flat and low. Elsewhere, the region's usual floors. | An American suburb had city blocks with shops downstairs. | Pictures |
| American and Australian suburbs have wide lots, lawns, garages and pitched roofs. | The ground between the houses was paved. | Pictures |
| A bridge over the race comes down to the ground at both ends. | One beside a merge ended in the air (Ogden). | `inspect_streets.gd`: STUBS |
| The race line keeps 4.5 m away from walls. | Computer racers follow it. | World test (*walls*, *stuck*) |

## 4. Widths

| Rule | Why | Check |
|---|---|---|
| A street is as wide as the space between its houses, from 3.2 to 14 m on each side of its middle. | It makes an old town feel narrow and a boulevard wide. | None yet |
| The race gets at least 10.5 m on each side, sidewalks included, and keeps one width along a street with one name. | Eight karts need room, and sudden pinches are unfair. | World test (*walls*) |
| Sidewalks are at least 2.6 m wide along the race. | Lamps and people need a place to stand. | World test (*things*) |
| A side street that runs right beside the race gets as narrow as the room there is. Under 3 m, it goes. | They'd overlap. | World test (*heights*) |

## 5. Heights

| Rule | Why | Check |
|---|---|---|
| The race is one smooth line over the real land. | Measured heights are bumpy. | World test (*bump*) |
| Corners are level. | A kart that turns on a tilted crossing leaves the ground. | World test (*bump*) |
| In town, a road along a hillside steeper than 28% is evened out like a country road. Streets straight up a hill aren't. | Beside a cliff, the measured heights are partly those of the cliff (Amalfi). | World test (*heights*, *steep*) |
| When a hairpin road comes out broken, it's built once more with its hairpins in a slightly different shape. | One bad spot of 5 m cost all of Transfagarasan its city roads. | None yet |
| Hairpins climb at most 4%, and the straights between them do the rest. | The inside of the turn is so short that it would be a wall. | World test (*heights*) |
| The race climbs at most 38%. In the country, 15% where it can. | 40% counts as a wall. Country roads follow the hillside. | World test (*steep*) |
| Where land bulges downtown, it's lowered by up to the height of the buildings. | Heights were measured from above, roofs included. | World test (*steep*) |
| Then every dome under 400 m wide goes, even where no buildings are known. Ridges and real hills are longer, and stay. So does any summit on a mountainside. | Towers and groves of trees leave bulges, and the map doesn't know every tower (Dubai, Cairo). | World test (*steep*, *bump*) |
| Side streets leave the race at the race's height and get their own slope later. | A step at the edge would look broken. | World test (*steps*) |
| A crossing starts at exactly the height and lean of the road that leads into it, and eases into its own over 5 m. | Otherwise a ledge stands up across the road, mostly in banked bends. | `inspect_ledges.gd` |
| Two side streets on top of each other: the one leading to the race stays, the other gets narrower or goes. | They'd cut through each other. | World test (*heights*) |
| Bends lean toward their inside, up to 6 degrees in the country and 3.5 in town. Where a side street joins or another street runs close beside them, they're level. | It's faster and more fun, and the surfaces still meet. | Tests |

## 6. Bridges, tunnels and freeways

| Rule | Why | Check |
|---|---|---|
| A road that passes over another has 7.2 m of room below. | Karts jump, and trucks drive there. | Tests |
| A bridge goes straight from one end to the other, with ramps on both sides. | Otherwise it dips into the valley it crosses. | World test (*heights*, *bump*) |
| The land is dug away under the race's bridges. | Hillsides would stick out of the road. | World test (*heights*) |
| A tunnel goes straight from one mouth to the other. | The land above doesn't matter inside. | World test (*heights*, *holes*) |
| Races on a freeway run with the traffic. | Driving the wrong way got a racer stuck in Seoul. | Tests, world test (*stuck*) |

## 7. Houses and landmarks

| Rule | Why | Check |
|---|---|---|
| Houses never reach into the race's streets. What sticks out is cut off, however large the house. | Nobody can drive through a casino. | `check_houses.py` |
| Houses stand back from every street. | They'd stand on the road. | None yet |
| Famous buildings stand in their real place, a little smaller or to the side if there's no room. | They should be recognized, not driven into. | Tests |
| One that can't be seen from the race moves closer, by up to 160 m, and the houses in front of it go. | What's the use of a landmark nobody sees? | None yet |
| No trees grow in the view of a landmark in a park. | Same reason. | None yet |
| Neon signs of well-known addresses stand on the nearest free spot behind the sidewalk, clear of houses, streets and water. | Las Vegas isn't Las Vegas without them. | None yet |

## 8. The edge of the race

| Rule | Why | Check |
|---|---|---|
| Every side street is closed with barricades, and every gap between houses with a low wall. | Nobody can leave the race. | None yet |
| Out of town, where the land falls more than 2.4 m beside the road, a steel guardrail takes the place of the wall. Stretches of rail under 20 m and gaps under 30 m are evened out. | It's what stands there in real life, and the view opens up. | None yet |
| Out of town nothing is made of concrete: wooden fences, and rocks below hillsides or where people build walls of them. Gravel takes the place of sidewalks, and nobody paints crosswalks. | It's what belongs there. | None yet |
| A freeway is 25 m wide with its shoulders, whether the race is on it, leaves it, or passes its other direction. Ramps have two lanes. Lanes are painted through where ramps join, and the line beside the ramp is dashed. | The race's exit was as wide as the freeway, and the real one a thin side road (Ogden). | None yet |
| Freeways have lanes, shoulders and steel rails, and no sidewalks, crosswalks or traffic lights. Roads the map calls unpaved are dirt, and drive like it. | They'd look like any street. | Tests |
| Where the land climbs, the road is cut into rock: up to 9 m high, in the region's color, lower toward both ends, with grass on up the hill. Only where nothing else stands. In town it takes a steeper hill. | A hillside right behind a garden wall looks made of carpet. | World test (*holes*) |
| No hole shows anywhere along the race. | Seeing through the ground spoils everything. | World test (*holes*) |
| Out of town, a house whose height the map doesn't know has one or two floors, and a shed one. | Farms along Norway's Atlantic Road were five floors high, like houses in Oslo. | None yet |
| Out of town, woods grow where the map has woods, and nothing but crops on its fields. Elsewhere trees stand in groves, fewer where it's dry. The ground has the color of the land. | An even sprinkle of trees on green grass made Iowa and the Atacama look the same. | Tests |
| A route has at most 9000 trees out of town. A longer one shares them out. | Speed on phones. | None yet |
| Barns, animals and the like keep the distances in `Details.APART`. | The same thing over and over looks like a copy. | None yet |
| Freeways have a sign every 900 m, with the real street where the race leaves and how far it is. | It's how one knows where the route goes. | None yet |
| Trees, lamps and signs never stand on the road. | Obvious, yet it has happened. | World test (*things*) |
| Paint lies on the street, neither floating nor buried. | It flickers or disappears. | World test (*paint*) |
| Boost pads need 110 m of straight road ahead. They never lie on a crossing, just before a turn or under the start. | A boost into a wall is no gift. | None yet |
| One boost pad for about every 1.2 km, from 2 to 6, spread over the whole race. | Long straight roads have few bends to drift in, so the pads have to make up for it. | None yet |
| Hazards can be seen from 70 m away, with room to pass. | Nobody can dodge what they can't see. | None yet |

## Changing a rule

1. Keep the scores from before: `tools/world_test.py --keep`.
2. Change the rule, often just a number in `city_rules.gd`, and raise `TrackMaker.VERSION` so players' saved maps are rebuilt.
3. Run `tools/world_test.py` again. It lists what got better and what got worse.
4. Look at a few of the routes that changed. A number can't tell whether a street is nice to drive on.
5. Update this page.

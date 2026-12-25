# GeoKart game plan

A free arcade kart racer for Android, played on tracks made from real roads.

## Principles

- **Fun beats accurate.** Places should be recognizable, but streets get widened, hills get exaggerated, and annoying corners get fixed.
- **Works offline.** Built-in tracks ship with the game. Only downloading new places, community tracks and updates needs internet.
- **Free, always.** No ads or purchases.
- **Generated art.** Cars, characters, buildings and textures come from scripts in this repo.
- **Real art over emoji.** Menus, docs and release notes use proper artwork, and emoji only sparingly.
- **Parody only.** Cars and sponsors get joke names and logos. No real badges or racing-series branding.

## Technology

| Area | Choice |
|---|---|
| Engine | Godot 4.7, Compatibility renderer (Android and web) |
| Roads and buildings | OpenStreetMap |
| Elevation | AWS Terrain Tiles, USGS 3DEP |
| Models | Blender, run from Python scripts |
| Builds | Local at first, then GitHub Actions |

## Making it look like the real place

The goal is stylized but detailed, not plain boxes. Google imagery can't be stored offline or used to build models, so we use open sources:

- **Aerial photos** (USGS NAIP, public domain, about 0.6 m per pixel) for ground color, parking lots and planting.
- **Street-level photos** (Mapillary, KartaView, Panoramax) mainly as reference for colors, materials and signs. Any photo used directly needs its license checked and its author credited. Avoid visible faces, license plates and real logos.
- **Building footprints and heights** (OpenStreetMap, with USGS lidar where available).
- **Generated detail:** facades with windows, balconies and lit rooms, neon, parody billboards, street furniture, palms, and wet or dry road surfaces.
- **Hand-directed landmarks** for built-in tracks. Player-made tracks get the automatic version.

### Art direction

Open street-level photos of the Las Vegas Strip vary a lot: dashboard reflections, haze, traffic in front of buildings, and shots from different years. They work as reference, not as textures. A strong illustrated style hides those differences and gives every city one identity.

The prototype has three looks to compare: **Polished**, **Ink** (outlines and flat shading) and **Pop** (bolder colors and halftone dots). Ink is the favorite so far, to be confirmed on the Las Vegas night track.

## Turning real places into game style, automatically

A script does this, with no AI involved (`tools/sample_facades.py`, then `tools/make_las_vegas.py`):

1. **Find:** gather open street photos near the route, with their position and compass heading.
2. **Aim:** work out which mapped building each part of a photo shows.
3. **Clean:** correct the color cast using the asphalt, then drop sky, plants, shadows and the street-level area where cars and people are.
4. **Vote:** combine photos to pick each building's main color.
5. **Stylize:** exaggerate that color and feed it to the facade generator, which draws windows, lights and signs.
6. **Dress:** place signs, props and trees by rule, always checking for clear space.

Photos never ship with the game, only the colors learned from them. Next steps are window spacing and sign colors, which need better photo coverage (Mapillary, with a free access token). Built-in tracks also get hand-picked landmarks and jokes.

### Places with few or no photos

Each layer falls back to the next, so every road is playable:

| Need | Best source | Fallback |
|---|---|---|
| Building shapes | OpenStreetMap | Open building footprints, then plausible houses along the road |
| Heights | OpenStreetMap | USGS lidar, then a guess from building type and size |
| Wall colors | Street photos | A regional palette (desert stucco, brick, painted wood) |
| Roof, lawn and driveway colors | USGS aerial photos, which cover the lower 48 states | Regional palette |
| Trees | OpenStreetMap | Green areas in aerial photos, with species chosen by climate |
| Character | Map tags such as school, church, diner or park | A neighborhood kit: mailboxes, fences, porch lights, basketball hoops |

`tools/make_track.py` builds a track from a short place file: a map area and a few points to drive through. It finds the route, hills, buildings, trees and boost pads on its own. San Francisco was the first track made this way, and the track maker will grow from it.

Players can also pick a style kit and add their own landmarks or colors in the track maker. Any photo they take is processed on their phone and never uploaded.

## Coins and hazards

- Each coin adds 2% to speed, acceleration and steering. The performance meter holds 10.
- Every coin collected, including those past 10, also goes into a bank that hits can't touch. The bank will pay for vehicle upgrades between races.
- Prices and upgrades are drafted under "Coin shop" below.
- Hitting a hazard, or being hit by another racer, takes 3 coins off the meter and causes a spin-out, followed by a short grace period.

## Power-ups

One item is held at a time, from item boxes. Racers further back get stronger items. Every item is both a shield and a weapon, with one rule: **raise it to guard, let go to attack.**

- **Touch:** tap the item to raise it, tap again to fire. Swipe the steering side up or down to aim ahead or behind, up to about a second before tapping or just after. A swipe and one tap fires straight away. Tilt steering uses the same swipe area.
- **Gamepad:** hold the left trigger or bumper to raise, let go to fire, and push the stick up or down to aim.
- **Spare slot:** raising an item frees its slot, so another can be collected while guarding.

| Item | Raised | Fired |
|---|---|---|
| Traffic Cone | Blocks one hit from behind | Thrown ahead, or dropped behind. Spins karts out |
| Oil Change | Blocks one hit from behind and spills a slick | Splashes ahead or behind. Karts lose grip |
| Premium Fuel | Blocks one hit from behind with a small boost | One big boost, or three small ones for the back half |
| Tow Hook | Blocks one hit from the front and gains 2 coins | Reels in the racer ahead, steals 2 coins and slingshots past |
| Bubble Wrap | Blocks one hit from any side and bounces karts away, for 8 seconds | Bursts, shoving neighbors, with a small boost |
| Road Rage | Blocks one hit from any side and honks back, for 5 seconds | A shockwave that shoves neighbors and clears traps |

**Ideas for later:** Runaway Tire (bounces off walls), Pothole (stays for the lap), Speed Trap (tickets fast racers 3 coins), Car Wash (clears effects), Rush Hour (traffic for the leaders) and Detour (scrambles the road signs). Each needs a guard as well as an attack.

## CPU racers

Seven rivals drive with the same controls and rules as players. Difficulty changes their speed, how fast they react, how often they guard and how gently they keep the pack together. In a race, heavier vehicles are harder to shove and lighter ones accelerate faster.

## Handling

- **Drift:** steering out of a drift holds a nearly straight slide, and steering in hooks around tight corners. Boost builds through three levels, faster in tighter drifts. A comic "SKRRRT" grows from the sliding wheel, gaining letters and color with the charge.
- **Stunts:** press drift in the air, or on a boost strip, for a random flip, roll or spin and a short boost on landing.
- **Limits:** drifts need about 38 mph to start, and going off the road slows karts below that.
- **Banked corners:** tilted up to about 6 degrees toward the inside, even where the real street is flat. It looks better at kart speed and helps steering slightly.
- **Steering curve:** precise near the center, stronger toward full lock.
- **Mini-map:** shows the road ahead with corners colored by tightness. Tap it for the whole lap.
- **Cameras:** standard, far, cockpit and bumper, with a dolly zoom on boosts.
- **Sound:** each vehicle type has its own engine character. Heavy trucks get a V8, smaller cars a four-cylinder, and electric cars a motor whine.

- **Heat:** the game draws 60 frames a second at about 1080p by default, with an option for 120.

## Racing help

- **Rubber banding:** rivals far ahead ease off, more so the further they get, and rivals far behind push a little. Nothing changes within 12 m, so passing still takes skill.
- **Slipstream:** staying within 17 m behind another kart fills a meter that ends in a boost. It takes 1.7 seconds, or 1 second for a lone player.
- **Warnings:** icons by the speedometer show who is close behind and what they hold. Red, with a sound, means something is on its way.
- **Single player only:** better item odds, longer safety after a hit, and rivals show an item for 0.9 seconds before throwing it at the player. None of this applies between human players.

## Cars

Every car has its own body, built by `tools/make_cars.py`. Each exaggerates what people recognize about the real one: stance, face and tail lights. No real names or badges.

## Music and sound

- Two original lo-fi tunes, one for day and one for night, made by `tools/make_music.py`.
- Each is recorded at five tempos, from 74 to 98 beats a minute. The music speeds up a notch with each third of the race, on reaching the top three, and in the lead. It changes on a bar line and never rises in pitch.
- Pausing makes it sound like it's in the next room.
- Engines and tires stay in the background. Music and sounds have separate volumes.

## Custom maps

Everything happens on the phone, with no GeoKart server. Streets, water, parks and building heights come from [OpenFreeMap](https://openfreemap.org), elevation from Terrain Tiles and place search from Nominatim. Saved tracks work offline.

- **A to B:** tap a start and a finish.
- **Stops:** tap up to 12 places, and the game finds a loop through them. It avoids using the same street twice.
- **Draw:** drag a finger along the streets. Ending near the start makes a loop, otherwise it's A to B.

Corners are widened until karts can take them, and a route that crosses itself gets a flyover. Tracks can be up to 9 km and raced by day, at sunset or at night. Still to come: sharing tracks with friends, famous landmarks, and signs with more jokes.

- **Bridges and tunnels:** the map says which roads are bridges, tunnels and ramps, and how they stack. The race climbs over, dives under, and passes below other streets. Long bridges over water get towers and cables.
- **No cliffs:** some elevation tiles are blank. They're filled in from coarser ones, and the road has a maximum steepness whatever the data says.
- **Regional looks:** 17 kits, chosen by location, set the roofs, balconies, building heights, trees and roadside things. Turkey gets hipped tile roofs, balconies, simit carts, and hot-air balloons.
- **Layers of scenery:** crowds, lamps and bunting by the road, then houses, then side streets with parked cars, then hills shaped by the real horizon. Generated houses fill gaps where the map has none.
- **Satellite view:** only colors the ground. At 10 m per pixel it can't show buildings or signs.
- **Older tracks** saved with their route are rebuilt when the track maker improves.

## Coin shop (draft)

A race earns very roughly 20 to 60 coins, to be checked against real play.

| Kind | Price | Notes |
|---|---|---|
| Paint | 150 | First few colors free |
| Wheels | 300 to 600 | |
| Graphics, such as stripes, flames and plates | 250 to 800 | |
| New cars | 1,000 to 2,500 | A few available from the start |
| Acceleration, steering or top speed | 400, 1,000, 2,200, 4,500 | Four levels, each worth about 1.5% |

Fully upgrading one car costs 24,300 coins, so it's a long-term goal. Upgrades should give an edge without deciding races, and multiplayer hosts can switch them off.

## The ten cups (draft)

Four races each. Two are finished: Las Vegas and San Francisco. The rest are ideas chosen for variety in hills, water, streets and look.

| Cup | Race 1 | Race 2 | Race 3 | Race 4 |
|---|---|---|---|---|
| Road Trip | Las Vegas Strip | San Francisco | New Orleans French Quarter | New York, Manhattan |
| Bosphorus | Istanbul, Galata | Ankara citadel | Istanbul, Sultanahmet | Izmir waterfront |
| Old World | Rome, Colosseum | Paris, Arc de Triomphe | London, Westminster | Prague Old Town |
| Neon | Tokyo, Shibuya | Hong Kong, Central | Seoul, Gangnam | Osaka, Dotonbori |
| Seaside | Monaco | Amalfi | Rio de Janeiro, Copacabana | Honolulu, Diamond Head |
| Summit | La Paz | Cusco | Innsbruck | Kathmandu |
| Sunbaked | Cairo, Giza | Marrakesh | Petra and Wadi Musa | Dubai Marina |
| Island | Santorini | Havana | Reykjavik | Singapore, Marina Bay |
| Wild | Cape Town, Table Mountain | Queenstown | Banff | Nairobi |
| Legends | Edinburgh | Lisbon, Alfama | Sydney Harbour | Washington, National Mall |

Each needs a check of its map data, streets wide enough to read at speed, and two or three landmarks. The custom map maker is the quickest way to try a location before building it properly.

## Phases

1. **Handling.** One car on a test track, with kart-style drifting that charges boosts, touch, tilt and gamepad. *Done when driving laps is fun by itself.*
2. **Real roads.** Las Vegas street circuit first, day and night. Then a hilly location (San Francisco, Pikes Peak or similar) to play-test climbs, drops and jumps. Pikes Peak runs from bottom to top, so it also needs point-to-point races. *Done when both are recognizable and fun.*
3. **Full race.** CPU racers, three difficulties, items, laps, and light/medium/heavy classes.
4. **Releases.** GitHub builds, a permanent signing key, and in-app updates.
5. **Content.** 20 vehicles, characters, day/night, weather and sound.
6. **Track maker.** Pick or draw a route, save it, share it, and browse community tracks. Warn people that a shared track can reveal where they live.
7. **Cups.** 10 cups, trophies and lap records. Reverse, night and weather variants mean fewer unique locations are needed.
8. **Multiplayer.** Local Wi-Fi first, then a hotspot hosted by one phone.
9. **Stretch: web app.** Playable on iPhone from the home screen, solo play first, then joining local races.

Multiplayer and web support shape the code from phase 1: driving runs on a fixed tick from plain input values, and nothing depends on Android-only rendering.

## Updates

- Check GitHub Releases automatically at most once a day when online, plus a **Check for updates** button.
- Downloading is one tap. Android then asks the player to confirm the install.

## Joining a race

- **Android:** nearby games appear in a list.
- **Any device:** scan a QR code, open an invite link, or type a six-character code.
- **The code** packs the host's local address into six letters and digits. Six digits alone allow only a million combinations, and private networks have about 18 million addresses. Look-alike characters such as O/0 and I/1 are left out.
- **Recent games:** the web app remembers the last five hosts. Addresses can change, so each entry also stores a host ID, and a host that moved needs a new code.
- **Needs an early prototype:** browsers restrict secure web pages from connecting to devices on a local network. We need to prove which connection method works on iPhone before building on it. Joining a hotspot also means joining its Wi-Fi first.

## Vehicle classes (draft inspirations)

- **Heavy:** F-150, Silverado, Ram, Sierra, Explorer, Grand Cherokee
- **Medium:** CR-V, RAV4, Model Y, Tacoma, Equinox, Rogue, Tucson, Forester, Sportage
- **Light:** Camry, Corolla, Civic, Trax, Crosstrek

To be finalized with full-year US sales figures. In-game names will be parodies.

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

- Each coin adds 1.1% to speed, acceleration and steering. The performance meter holds 10.
- Every coin collected, including those past 10, also goes into a bank that hits can't touch. The bank pays for everything in the garage.
- Hitting a hazard, or being hit by another racer, takes 2 coins off the meter and causes a heavy spin-out. A short grace period follows, with quicker acceleration to get back in the race.

## Power-ups

Two items fit, from item boxes: first in, first out, and a raised one counts. Racers further back get stronger items. Three items can be raised: **raise it to guard, let go to attack.** The others work the moment they're used, even with something raised.

- **Touch:** tap the item to raise it, tap again to fire. Swipe the steering side up or down to aim ahead or behind, up to about a second before tapping or just after. A swipe and one tap fires straight away. Tilt steering uses the same swipe area.
- **Gamepad:** hold the left trigger or bumper to raise, let go to fire, and push the stick up or down to aim.
- **Spare slot:** raising an item frees its slot, so another can be collected while guarding.

| Item | Raised | Used |
|---|---|---|
| Traffic Cone | Blocks one hit from behind. Anyone who rear-ends it spins out | Thrown ahead, or dropped behind. Spins karts out |
| Oil Change | Blocks one hit from behind. Anyone who rear-ends it spins out | Splashes ahead or behind. Karts lose grip |
| Bubble Wrap | Blocks one hit from any side and bounces karts away, for 8 seconds | Bursts, shoving neighbors, with a small boost |
| Premium Fuel | Can't be raised | One big boost, or three small ones for the back half |
| Tow Hook | Can't be raised | Pulls alongside the racer ahead and slings past. Steals the item they have raised, or 2 coins. In first place it yanks back whoever is behind, up to 110 m (360 ft) away. With nobody in reach it becomes a small boost |
| Road Rage | Can't be raised | A shockwave that slows neighbors and clears traps and R/C cars |
| Red Light | Can't be raised | Holds everyone else to about half speed for 2.6 seconds. Bubble Wrap blocks it, and any boost runs it |
| Repo Drone | Can't be raised | Flies to whoever is in first and spins them out. Nothing blocks it except bursting Bubble Wrap in the last half second. A ring on screen shows when. At most one every 50 seconds |
| R/C Car | Can't be raised | Chases the next racer ahead, or the one behind if aimed back, at any distance, and spins them out. Raised items, Road Rage, and anything left on the road stop it |

What a box gives depends on position: the leader mostly gets things to defend with, the middle of the pack gets Road Rage and R/C Cars, and the back gets fuel, hooks and the two that reach the whole field. The leader never gets an item that needs someone ahead. After giving out a Red Light or Repo Drone, and boxes wait 14 and 50 seconds before offering the same again.

Item boxes come back after 2.5 seconds, or almost at once when a lone player is about to reach empty ones.

**Ideas for later:** Runaway Tire (bounces off walls), Pothole (stays for the lap), Speed Trap (tickets fast racers 3 coins), Car Wash (clears effects), Rush Hour (traffic for the leaders) and Detour (scrambles the road signs).

## CPU racers

Seven rivals drive with the same controls and rules as players. There are four levels: Easy, Normal, Hard and Expert. Easy is gentle enough for a first race. Difficulty changes their speed, how fast they react, how often they guard and how gently they keep the pack together. After the player takes a hit, rivals ease off for up to 13 seconds.

Bumps swap momentum, so heavy vehicles shove light ones. Every car has speed, acceleration, steering and weight from 0 to 5. `tests/balance.gd` races them all against each other, and all 11 lap within about 1% of the same time.

## Handling

- **Drift:** steering out of a drift holds a nearly straight slide, and steering in hooks around tight corners. Boost builds through three levels, faster in tighter drifts. A comic "SKRRRT" grows from the sliding wheel, gaining letters and color with the charge.
- **Stunts:** press drift in the air, or on a boost strip, for a random flip, roll or spin and a short boost on landing.
- **Limits:** drifts need about 38 mph to start, and going off the road slows karts below that.
- **Banked corners:** tilted up to about 6 degrees toward the inside, even where the real street is flat. It looks better at kart speed and helps steering slightly.
- **Steering curve:** precise near the center, stronger toward full lock.
- **Mini-map:** shows the road ahead with corners colored by tightness. Tap it for the whole lap.
- **Cameras:** standard, far, cockpit and bumper, with a dolly zoom on boosts.
- **Sound:** each vehicle type has its own engine character. Heavy trucks get a V8, smaller cars a four-cylinder, and electric cars a motor whine.

- **Fast start:** two taps of drift on each count of 3, 2, 1 give up to 1.5 seconds of boost. Mashing doesn't count.
- **Jumps:** longer tracks have orange ramps on their straights, and fast crests give some air. Drift in the air does a stunt. A drift hop is measured from the road, so it stays low going downhill.
- **Cup grid:** the first race starts with the player near the back. After that, everyone lines up the way they finished.
- **Track checks:** `tests/audit_tracks.gd` looks for sea, hills, streets, buildings and trees where karts drive. Run it after building tracks.
- **Drawn in pieces:** roads, walls, coins and props are split along the route, so whatever is out of view costs nothing.
- **Side roads:** `maps/side_roads.gd` joins the loose street pieces when a track opens, so older tracks get it too. Streets that meet share a real junction, streets the race cuts through run up to its wall or over it, and raised ends ramp down. Hills are filled in so nothing climbs like a staircase, and scraps that lead nowhere are left out. `tests/test_streets.gd` checks every track.
- **Hazards:** `hazards.gd` gives each region its own thing in the road (a Daruma in Japan, a tea glass in Turkey, a donut in America), all about the size of a traffic cone because they all hit the same. `tests/shot_hazards.gd` shows them side by side.
- **Spacing:** `maps/details.gd` sets how far apart two of the same thing must be (a windmill every 1100 m, a tractor every 800). Trees and rocks fill the gaps.
- **Dirt roads:** the map says which roads aren't paved. They look like dirt, and karts slide more on them, go slightly slower and charge drifts faster.
- **Steering help:** an optional nudge around corners, in the settings and pause menus.
- **Heat:** the game draws 60 frames a second at about 1220 lines by default, with an option for 120. Devices that can't keep up switch themselves to Light detail: three-quarter sharpness, a shorter view and shadows, and a steady 30. On a Mali-G52 handheld this takes the busiest track from 20 to 34 frames a second.

## Racing help

- **Rubber banding:** rivals far ahead ease off, more so the further they get, and rivals far behind push a little. Nothing changes within 12 m, so passing still takes skill.
- **Slipstream:** staying within 17 m behind another kart ends in a boost. Lines of rushing air around the screen grow stronger until it comes, with no words or meter. It takes 1.7 seconds, or 1 second for a lone player.
- **Warnings:** icons by the speedometer show who is close behind and what they hold. Red, with a sound, means something is on its way.
- **Single player only:** better item odds, longer safety after a hit, and rivals show an item for 0.9 seconds before throwing it at the player. None of this applies between human players.

## Cars

Every car has its own body, built by `tools/make_cars.py`. Each exaggerates what people recognize about the real one: stance, face and tail lights. No real names or badges.

## Music and sound

- Four radio stations, each with an original day and night tune: **Turbo FM** (electro funk), **Pixel 8-Bit** (chiptune), **Surf Rock** and **Lo-Fi**. Made by `tools/make_radio.py` and `tools/make_music.py`.
- Every tune is recorded at five tempos. The music speeds up a notch with each third of the race, on reaching the top three, and in the lead. It changes on a bar line and never rises in pitch.
- Pausing makes it sound like it's in the next room.
- Engines and tires stay in the background. Music and sounds have separate volumes.

## Custom maps

Everything happens on the phone, with no GeoKart server. Streets, water, parks and building heights come from [OpenFreeMap](https://openfreemap.org), elevation from Terrain Tiles and place search from Nominatim. Saved tracks work offline.

- **A to B:** tap a start and a finish.
- **Stops:** tap up to 12 places, and the game finds a loop through them. It avoids using the same street twice.
- **Draw:** drag a finger along the streets. Ending near the start makes a loop, otherwise it's A to B.
- **Gamepad:** a crosshair moves with the D-pad or a stick and presses whatever is under it, map or button. L1 and R1 switch between A to B, stops and draw, L2 and R2 zoom, X undoes, Y searches, L3 clears and Start builds. Everything works without sticks.
- **Sharing:** SHARE copies a map as text to send any way you like, and PASTE MAP adds it. Guests can also keep a custom map after racing it. A map shows where it was made, so think before sharing your own street.
- **Your own cups:** pick any four tracks, built in or custom, and race them for a trophy.

Every region has its own architecture. Southern France, Japan and the San Francisco Bay each have a wall design to themselves (`game/scripts/provence.gdshader`, `japan.gdshader`, `victorian.gdshader`). The others combine parts, such as brick or half-timbering, arches, shutters, balconies and gables, listed by place in `game/scripts/maps/walls.gd`.

Corners are widened until karts can take them, and a route that crosses itself gets a flyover. Loops can be up to 9 km and A to B tracks 20 km, and raced by day, at sunset or at night. Still to come: signs with more jokes.

- **Bridges and tunnels:** the map says which roads are bridges, tunnels and ramps, and how they stack. The race climbs over, dives under, and passes below other streets. Long bridges over water get towers and cables. Tunnel lamps are separate, 9 m apart, so they show how fast you go, and their light is painted on walls the sun can't reach. Side streets, their banks and props keep out of tunnels, which `tests/test_streets.gd` checks.
- **Road signs:** big roads get overhead signs with the real street or route name, in the colors and shields of that part of the world. Small streets get a board by the road.
- **No cliffs:** some elevation tiles are blank. They're filled in from coarser ones, and the road has a maximum steepness whatever the data says.
- **Regional looks:** 121 local styles, 18 of them national parks and other wild places, built on 17 base kits. The closest one to the track sets the roofs, colors, balconies, trees, farmland, street life and what hangs on the walls. Adding one is a single line in `region.gd`. `tests/shot_themes.gd` takes pictures of any style.
- **Landmarks:** famous buildings stand in their real places when a track passes within about 500 m, and well-known bridges get their own color and towers. Each is a simple model that reads at a glance at racing speed.
- **Still missing:** land is only drawn about 290 m either side of the road, so there's no view down into the Grand Canyon. That needs a second, coarser layer of real terrain out to several kilometers.
- **Layers of scenery:** crowds, lamps and bunting by the road, then houses, then side streets with parked cars, then hills shaped by the real horizon. Generated houses fill gaps where the map has none.
- **Satellite view:** only colors the ground. At 10 m per pixel it can't show buildings or signs.
- **Older tracks** saved with their route are rebuilt when the track maker improves.

## Garage and coin shop

The garage shows each car on a turntable, with bars for its stats. Anything can be tried on before buying.

| Kind | Price | Notes |
|---|---|---|
| Paint | 100 to 1,200 | Four are free. Works on every car |
| Rims | 300 to 800 | Works on every car |
| Graphics, such as stripes and flames | 250 to 800 | Works on every car |
| Speed, acceleration or steering | 150, 400, 900, 1,800 | Four levels of half a point each, for one car |

Finishing pays 40 coins for first place down to 5 for eighth, times 0.75 on Easy, 1.25 on Hard and 1.5 on Expert. Fully upgrading one car costs 9,750 coins and adds about 2.4% to its top speed. Multiplayer hosts can switch upgrades off.

## The ten cups

Four races each, listed in `game/scripts/cups.gd`.

| Cup | Race 1 | Race 2 | Race 3 | Race 4 |
|---|---|---|---|---|
| Road Trip | Las Vegas | Grand Canyon | Big Sur | San Francisco |
| Crossroads | Istanbul | Cappadocia | Ankara | Two Continents |
| Riviera | Portofino | Riviera Corniche | Amalfi Coast | Monaco |
| Neon | Tokyo | Seoul | Singapore | Hong Kong |
| Frontier | Golden Gate | Yosemite | Dragon's Tail | Pikes Peak |
| Old World | Rome | Prague | Lisbon | Edinburgh |
| Island | Havana | Reykjavik | Hana Road | Madeira |
| Southern | Sydney | Great Ocean Road | Chapman's Peak | Rio |
| High East | Kathmandu | Hai Van Pass | Irohazaka | Heaven's Gate |
| Summit | Troll's Ladder | Tremola | Transylvania | Stelvio Pass |

- **Points:** 10, 8, 6, 5, 4, 3, 2 and 1. The better finish in the latest race settles ties. The same seven rivals race all four.
- **Trophies:** gold, silver and bronze, kept separately for each difficulty, with 300, 150 or 75 coins on Normal (half on Easy, double on Hard, triple on Expert).
- **Progress** is saved after every race, for one cup at a time. Any track can also be raced alone.
- **More tracks:** 15 extra roads outside the cups, such as Paris, London, Osaka and Death Road, are under ALL TRACKS.
- **Length:** most races take 4 to 8 minutes.
- **Building them:** all but two of the tracks come from the same map maker players use. Their stops are in `game/tests/data/places.json`, and `tests/build_cups.gd` builds them. `tests/test_cups.gd` races eight CPU cars on every one.
- **Hairpins:** corners are at least 12.5 m in radius. Roads that double back swell open into proper switchbacks. The steepest slope is 20%, and mountains that average more than 11% are scaled down.
- **Still to do:** lap records in cups, landmarks and jokes for each place, and reverse or night versions.

## Phases

1. **Handling.** One car on a test track, with kart-style drifting that charges boosts, touch, tilt and gamepad. *Done when driving laps is fun by itself.*
2. **Real roads.** Las Vegas street circuit first, day and night. Then a hilly location (San Francisco, Pikes Peak or similar) to play-test climbs, drops and jumps. Pikes Peak runs from bottom to top, so it also needs point-to-point races. *Done when both are recognizable and fun.*
3. **Full race.** CPU racers, three difficulties, items, laps, and light/medium/heavy classes.
4. **Releases.** GitHub builds, a permanent signing key, and in-app updates.
5. **Content.** 20 vehicles, characters, day/night, weather and sound.
6. **Track maker.** Pick or draw a route, save it, share it, and browse community tracks. Warn people that a shared track can reveal where they live.
7. **Cups.** 10 cups, trophies and lap records. Reverse, night and weather variants mean fewer unique locations are needed.
8. **Multiplayer.** Local Wi-Fi first, then a hotspot hosted by one phone. Up to eight people, with CPU cars in the empty seats.
   - **Working between two copies of the game on one computer:** finding nearby games, six-character codes, the lobby, sharing custom tracks, racing, and leaving.
   - **How it runs:** the host's race is the real one (`host_sync.gd`). Each guest runs its own copy slightly ahead (`guest_sync.gd`), so steering is instant, and replays the last few ticks whenever a snapshot arrives, 20 times a second. A CPU drives for anyone who goes quiet.
   - **Tested** between two real devices on Wi-Fi.
   - **Ways to play:** a single race, a cup, or an endless vote where everyone picks from four tracks and ties are drawn at random. The host picks the time of day.
   - **Hotspot:** START HOTSPOT and STOP HOTSPOT are in the host's lobby, with a QR code that joins the network. The game then shows up under GAMES NEARBY. It stays on between games until the host stops it or leaves multiplayer. It uses a little Java (`android/src`) added to Godot's template by `android/make_template.sh`, which has to run once before exporting.
   - **Still to do:** a race over that hotspot between real devices, and invite links or a QR code that open the game itself.
9. **Weather.** Done: rain and snow, chosen for each race or left as a surprise. Both mean longer slides and quicker drift charges. It only snows where it really does, judged from latitude and height. Elsewhere it rains.
10. **Stretch: web app.** Playable on iPhone from the home screen, solo play first, then joining local races.

Multiplayer and web support shape the code from phase 1: driving runs on a fixed tick from plain input values, and nothing depends on Android-only rendering.

## Updates

- The released app checks GitHub Releases when it opens or comes back, at most once an hour. When there's a newer version, a button on the main menu opens its page. Settings shows the version and has a button to check at any time.
- **Making a release:** add notes as `releases/v0.2.0.md`, commit, then push a tag with the same name. `.github/workflows/release.yml` tests, builds, signs and publishes it. The signing key is a repository secret. Without it, players would have to uninstall to update.
- **Still to do:** download and install from inside the game.

## Two screens

- **During a race** the lower screen has the whole track with everyone on it, the ranking with distances to the leader, and a pause button. **In the menus** it has the trophies (tap a cup to open it), the highlighted track or cup, the host's QR codes, the garage's buttons, and a wider map around the one in the map maker.
- `lower_page.gd` draws the page into its own viewport, 30 times a second at most. `SecondScreen.java` opens a window on the second display and copies the picture there on its own thread, with a graphics context that shares the game's textures. Touches come back through `lower_screen.gd`. The window never takes focus, so buttons keep going to the game.
- Only used when the second screen is squarer than 1.7 to 1, so a TV isn't taken over. LOWER SCREEN in the settings turns it off.
- **Draw calls matter:** drawing a hairpin road as thousands of circles halved the frame rate. Roads are baked into one mesh.
- After changing a track, run `tests/build_shapes.gd` to refresh the outlines. `tests/shot_lower.gd` takes pictures of every page on a computer.
- **Edge smoothing (MSAA) and the ink don't mix on Adreno chips.** The ink reads the picture's depth back, which then comes out stale: no outlines, or frozen ones, and flashing grids of white and black boxes. Seen on the Thor (Adreno 740). Smoothing is only used without ink. Screens around 1080p draw a little larger instead.
- **Shaders are never thrown away** (`shaders.gd`). The Thor's graphics chip (Adreno 740, driver 676.53) sometimes drew everything using one shader, such as the road or the buildings, with a grid of 16-pixel black boxes for a frame. It needed a change of track: the old track's shaders were deleted and new ones made, and our best guess is that one of the chip's six shader processors went on running what used to be in that memory. So a new shader must go through a `.gdshader` file or `Shaders.from_code`, never `Shader.new()`. To test it, load Ankara for 4 seconds and then loop Monaco from 185, 345 and 695 m, over and over: 25 to 31 bad frames in 100 seconds with shaders deleted, none with them kept. Loading the same track again hardly shows it. Turning off the lower screen made no difference, and drawing depth first or everything two-sided only made it rarer.

## Matching the scenery to the place

- Real buildings always come from the map. Houses are only made up on built-up land where the map is clearly missing them.
- Woods, parks, fields and shorelines come from the map's land use. Where it says nothing, dark green in the satellite photo counts as woods, or as fields in farm country.
- Buildings with no height on loosely built streets are houses of one or two floors, without shops.
- Crowds, bunting, benches and most street lights stay in town.

## Joining a race

- **Android:** nearby games appear in a list.
- **Any device:** scan a QR code, open an invite link, or type a six-character code.
- **The code** packs the host's local address into six letters and digits. Six digits alone allow only a million combinations, and private networks have about 18 million addresses. Look-alike characters such as O/0 and I/1 are left out.
- **Recent games:** the last three join codes are remembered with the host's name, in the app and in browsers (`recent_games.gd`).
- **Hotspot:** always `GeoKart` and `geokarting`, shown as `DIRECT-GK-GeoKart` over Wi-Fi Direct. Samsung phones accept a name and then use their own, so the game notices and changes to Wi-Fi Direct, which needs Wi-Fi switched on. There the host is always 192.168.49.1, so its join code is always 2GLQSY. A captive portal isn't possible: apps can't answer DNS or port 80 on their own hotspot.
- **Done:** the game runs in browsers at https://amruthwo.github.io/GeoKart/ with touch, keyboard and gamepad (Chrome, Edge, Firefox and Safari all support those). It installs to a home screen and works offline. `.github/workflows/web.yml` deploys it with each release. `tests/shot_manual.gd` makes the README's pictures.
- **Joining from a browser:** the Android host serves the browser version itself on port 8642, shown as a second QR code in the lobby, and browsers connect back with a WebSocket on 24644. It works with no internet. `guest_door.gd` is the web server, `web_link.gd` the connection. The app only carries Godot's web engine (10 MB, put in `game/web` by `tools/make_guest_page.py`); the phone puts the data file together from its own files. Checked in Chrome at 60 fps, and with 3% of messages lost. First iPhone test, 2026-12-25: it joined, but took about a minute to load and raced below 10 fps, while solo from the website ran fine. Since then the download is smaller, `tools/fix_web.py` stops Godot copying each sound every time it loops, and guests limit how much time they spend catching up. Development builds keep the browser's own measurements in `user://browser_notes.txt` on the host.
- **Memory in a browser never comes back.** Whatever a page needs at its worst moment, it keeps until it's closed, and an iPhone reloads pages that grow too big. So the worst moments count, not the usual ones: city blocks are built one at a time (Havana peaked at 260 MB before and 131 MB now), the 3D world is thrown away while making a map (244 MB before, 166 MB now, for a loop in Paris), and map tiles aren't saved, because browsers hold saved files in memory. Phones get a data file with one tempo of each tune, and draw at most two dots per point. `tools/fix_web.py` does those two.
- **Diary in browsers:** `tools/diary.js` notes the track, race time and memory in local storage every 3 seconds, and nothing is sent anywhere. Settings lists the last visits and whether each closed normally or was cut off, because an iPhone 15 Pro Max reloaded in its third multiplayer race (2026-12-27). In Chrome, solo, memory stayed flat over Rome, Cappadocia and Dragon's Tail: 174 MB for the game and about 57 MB of sound. The diary then showed the iPhone cut off after 14 minutes with its counted memory flat at 440 MB, both times. The cause: each drawn shape makes graphics objects for one frame, about 27,000 a second, and Godot's web code numbered every one anew and stretched its lists to match. `tools/fix_web.py` now reuses the numbers.
- **Leaps for a guest** (Pocket Block, 2026-12-27): after a short freeze the guest catches up by up to 12 ticks in one step, 6 to 7 m at full speed, which nothing smoothed. The car now slides there (`GuestSync.SLIDE`). Messages also carry all the steering the host might be missing, not just the last 12 ticks. `sync_notes.txt` lists catch-ups, and the race before is kept in `sync_notes_before.txt`.
- **Sudden sideways pushes for a guest** have two more causes. Road Rage from a car out of sight shoves 3.4 m, so the game now says who honked. With no other cars, a guest that stops for a moment sends its steering late, and the host used to drive its kart on with the wheel held still. Now the host drives that kart again once the real steering arrives (`HostSync._redo`), and the guest catches up tick by tick instead of skipping. Both sides need it: the host says so in the race plan (`replays`), and a guest of an older host keeps its old ways. Development builds write every disagreement between guest and host to `sync_notes.txt` on the guest.
- **iPhone picture too low:** iOS sometimes keeps the upright phone's status bar strip after turning sideways. The page now takes the whole screen (`viewport-fit=cover`) and leaves room for the camera itself.
- **Typing in a browser:** a phone's keyboard shrinks the window. Pages must not be rebuilt while a text box is in use, or the keyboard closes. `web_keys.gd` raises the page instead.
- **Joining from the website:** secure pages can't open WebSockets to a phone nearby, and iPhones run pages without https very slowly (iOS 27 turns off compiled code there: a speed test took 540 ms instead of 115, and the game ran at 5 to 9 fps). So the website connects over WebRTC. `rtc/main.go` is a small Go program that runs beside a hosted game on UDP 24645 and passes everything to the WebSocket door. There's no server to introduce the two sides: the join code gives the address, and `rtc/page.js` makes up the host's name and password. With an older host, the browser goes to that phone's own page instead. An iPhone reached the S24 this way on Wi-Fi and on GeoKart's hotspot. `android/make_template.sh` builds the program into the app as `libgeokart_door.so`; dev builds log to `door.log`.
- **The app carries its tracks as `.json.z`,** so run `tools/pack_tracks.gd` before exporting by hand.
- **Limits of a page served by a phone:** it isn't https, so it's slow on iPhones, with no tilt and no offline copy. It's still the way in without internet for anyone who hasn't saved the website. Next: getting back in after an iPhone locks its screen (Just Cards has working rules for this), and a second WebRTC channel that skips lost race news.

## Vehicle classes (draft inspirations)

- **Heavy:** F-150, Silverado, Ram, Sierra, Explorer, Grand Cherokee
- **Medium:** CR-V, RAV4, Model Y, Tacoma, Equinox, Rogue, Tucson, Forester, Sportage
- **Light:** Camry, Corolla, Civic, Trax, Crosstrek

To be finalized with full-year US sales figures. In-game names will be parodies.

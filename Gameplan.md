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

Players can also pick a style kit and add their own landmarks or colors in the track maker. Any photo they take is processed on their phone and never uploaded.

## Coins and hazards

- Each coin adds 2% to speed, acceleration and steering. The performance meter holds 10.
- Every coin collected, including those past 10, also goes into a bank that hits can't touch. The bank will pay for vehicle upgrades between races.
- Upgrades still need a design. They should widen choices, not decide races, and local multiplayer should have an option to turn them off.
- Hitting a hazard, or being hit by another racer, takes 3 coins off the meter and causes a spin-out, followed by a short grace period.

## Power-ups (draft)

One item is held at a time, from item boxes. Racers further back get stronger items.

| Item | Type | What it does |
|---|---|---|
| Traffic Cone | Attack | Drop behind, or lob forward |
| Road Rage | Attack | Honk a shockwave that shoves nearby racers |
| Tow Hook | Attack | Latch onto the racer ahead, slingshot past and steal 2 coins |
| Runaway Tire | Attack | Bounces off walls until it hits someone |
| Pothole | Trap | Opens a hole that stays for the lap |
| Oil Change | Trap | A slick that sends racers into a forced drift |
| Speed Trap | Trap | Radar that tickets the next fast racer 3 coins |
| Airbag | Defense | Absorbs one hit |
| Full Coverage | Defense | Insurance: the next hit pays you coins instead |
| Mud Flaps | Defense | Bounces back anything from behind for a few seconds |
| Premium Fuel | Boost | One big boost, or three small ones |
| Car Wash | Boost | Clears effects and briefly makes you too slippery to hit |
| Detour | Rare | Swaps everyone's left and right arrows and road signs for a few seconds |
| Rush Hour | Rare | Sends a wave of traffic at the leaders |

Weight matters: heavy vehicles spin out for less time, light ones recover speed faster. First to build: Traffic Cone, Oil Change, Airbag, Premium Fuel, Road Rage and Tow Hook.

## Handling

- **Drift:** steering out of a drift holds a nearly straight slide, and steering in hooks around tight corners. Boost builds through three levels, faster in tighter drifts. A comic "SKRRRT" grows from the sliding wheel, gaining letters and color with the charge.
- **Stunts:** press drift in the air, or on a boost strip, for a random flip, roll or spin and a short boost on landing.
- **Limits:** drifts need about 38 mph to start, and going off the road slows karts below that.
- **Steering curve:** precise near the center, stronger toward full lock.
- **Mini-map:** shows the road ahead with corners colored by tightness. Tap it for the whole lap.
- **Cameras:** standard, far, cockpit and bumper, with a dolly zoom on boosts.
- **Sound:** each vehicle type has its own engine character. Heavy trucks get a V8, smaller cars a four-cylinder, and electric cars a motor whine.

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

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

## Handling

- **Drift:** steering out of a drift holds a nearly straight slide, and steering in hooks around tight corners. Boost builds through three levels, faster in tighter drifts. A comic "SKRRRT" grows from the sliding wheel, gaining letters and color with the charge.
- **Stunts:** press drift in the air, or on a boost strip, for a stunt and a short boost on landing.
- **Limits:** drifts need about 38 mph to start, and going off the road slows karts below that.
- **Steering curve:** precise near the center, stronger toward full lock.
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

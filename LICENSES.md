# Licenses

| What | License |
|---|---|
| Source code, shaders and asset-generation scripts | [GPL-3.0-or-later](LICENSE) |
| Art, models, textures, music and sound | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| Track data derived from OpenStreetMap (`game/tracks/`) | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |

## Data credits

To rebuild the Las Vegas track from source data, run `python3 tools/make_las_vegas.py <cache folder> game/tracks/las_vegas.json`.

- Roads and buildings: © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL.
- Building colors: statistics from street photos by [KartaView](https://kartaview.org) contributors, CC BY-SA 4.0. No photos are included.
- Custom maps: [OpenFreeMap](https://openfreemap.org), © [OpenMapTiles](https://www.openmaptiles.org/), data from OpenStreetMap. Place search by [Nominatim](https://nominatim.org). The test tile in `game/tests/data/` comes from the same sources.
- Elevation: [Terrain Tiles](https://registry.opendata.aws/terrain-tiles). United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.
- Tree cover of the forest test track: Hansen/UMD/Google/USGS/NASA, accessed through [Global Nature Watch](https://www.globalnaturewatch.org), CC BY 4.0.
- Ground colors on custom maps: [Sentinel-2 cloudless](https://s2maps.eu) by EOX IT Services GmbH (contains modified Copernicus Sentinel data 2016 & 2017), CC BY 4.0.
- Game engine: [Godot Engine](https://godotengine.org/license), MIT.
- Road signs: [Overpass](https://github.com/RedHatOfficial/Overpass), [SIL Open Font License 1.1](game/fonts/Overpass-OFL.txt).
- Lettering: [Bangers](https://fonts.google.com/specimen/Bangers) by Vernon Adams, [SIL Open Font License 1.1](game/fonts/Bangers-OFL.txt).

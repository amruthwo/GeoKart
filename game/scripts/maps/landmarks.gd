class_name Landmarks
extends RefCounted
## Well-known buildings. PLACES says where they stand; TYPES of building are drawn by the functions below, so a new
## place is usually a single line. Everything is in real meters and faces +Z.

const WHITE := Color(0.95, 0.94, 0.9)
const STONE := Color(0.86, 0.8, 0.68)
const SAND := Color(0.88, 0.76, 0.56)
const GREY := Color(0.62, 0.6, 0.57)
const DARK := Color(0.24, 0.26, 0.31)
const GLASS := Color(0.3, 0.46, 0.6)
const SLATE := Color(0.34, 0.39, 0.46)
const COPPER := Color(0.42, 0.68, 0.58)
const TILES := Color(0.74, 0.38, 0.25)
const BRICK := Color(0.62, 0.3, 0.23)
const GOLD := Color(1.0, 0.76, 0.22)
const RED := Color(0.8, 0.24, 0.2)
const STEEL := Color(0.8, 0.82, 0.86)

## [name, latitude, longitude, half its width, half its depth, height, type, settings]. In the settings, "face" is the compass
## direction the front looks in; without it, the building stands as the one on the map does, or faces the road.
const PLACES: Array[Array] = [
	["izmirclock", 38.41886, 27.12867, 5.1, 5.1, 25.0, "clocktower", {"tall": 25.0, "color": STONE, "style": "ornate", "wide": 4.4}],
	["montecarlocasino", 43.73944, 7.42889, 38.7, 26.0, 40.0, "palace", {"wide": 76.0, "deep": 40.0, "tall": 18.0, "color": Color(0.96, 0.88, 0.7), "roof": COPPER, "domes": 2, "face": 325}],
	["monacopalace", 43.73142, 7.42028, 40.7, 23.7, 25.0, "palace", {"wide": 80.0, "deep": 44.0, "tall": 15.0, "color": Color(0.96, 0.85, 0.72), "roof": TILES, "battlements": true, "face": 60}],
	["monacocathedral", 43.73021, 7.42266, 14.1, 37.9, 36.0, "church", {"long": 64.0, "wide": 22.0, "tall": 20.0, "color": WHITE, "roof": GREY, "towers": 1, "top": "flat"}],
	["yoyogi", 35.6675, 139.7003, 53.0, 50.0, 40.0, "swoop", {}],
	["shibuya109", 35.65954, 139.69901, 10.7, 11.7, 42.0, "drum", {"tall": 42.0, "color": STEEL, "band": Color(0.85, 0.12, 0.2)}],
	["marinabaysands", 1.2825, 103.86, 32.9, 175.0, 203.0, "marina", {"face": 295, "seen": 1100}],
	["durians", 1.28972, 103.85528, 70.0, 47.8, 33.0, "shells", {"face": 160}],
	["singaporeflyer", 1.2894, 103.86323, 79.8, 15.3, 162.0, "bigwheel", {"radius": 75.0, "color": WHITE, "face": 250, "seen": 900}],
	["merlion", 1.28681, 103.8545, 4.3, 8.3, 10.0, "merlion", {"face": 100}],
	["artscience", 1.28611, 103.85917, 31.9, 32.6, 60.0, "lotus", {}],
	["dotonboritower", 34.66935, 135.50289, 10.0, 11.0, 84.0, "ovalwheel", {"face": 180}],
	["tsutenkaku", 34.65222, 135.50611, 12.9, 12.9, 109.0, "lattice", {"tall": 103.0, "wide": 24.0, "color": STEEL, "cabin": 0.86, "seen": 900}],
	["osakacastle", 34.68722, 135.52583, 23.2, 23.2, 63.0, "keep", {"tiers": 5, "wide": 40.0, "color": WHITE, "roof": COPPER, "seen": 900}],
	["arcdetriomphe", 48.87378, 2.29503, 23.4, 12.1, 49.0, "arch", {"wide": 45.0, "deep": 22.0, "tall": 50.0, "color": STONE, "face": 116, "seen": 900}],
	["grandpalais", 48.8661, 2.3125, 46.5, 101.4, 71.0, "glasshall", {"wide": 88.0, "long": 196.0, "tall": 22.0, "color": STONE, "face": 95}],
	["invalides", 48.855, 2.3125, 29.0, 32.1, 92.0, "domehall", {"wide": 56.0, "tall": 30.0, "dome": 27.0, "drum": 26.0, "color": STONE, "roof": GOLD, "face": 180, "seen": 1000}],
	["luxorobelisk", 48.86556, 2.32111, 1.8, 1.8, 27.0, "obelisk", {"tall": 23.0, "color": SAND, "gold": true}],
	["vittoriano", 41.8947, 12.4831, 57.6, 32.2, 62.0, "colonnade", {"wide": 114.0, "deep": 60.0, "tall": 62.0, "color": WHITE, "face": 345, "seen": 900}],
	["constantinearch", 41.88972, 12.49083, 13.4, 4.7, 21.0, "arch", {"wide": 25.7, "deep": 7.4, "tall": 21.0, "color": STONE, "bays": 3, "face": 165}],
	["trajancolumn", 41.89583, 12.48417, 3.8, 3.8, 34.0, "column", {"tall": 35.0, "color": STONE, "spiral": true}],
	["londoneye", 51.5033, -0.1194, 64.8, 15.3, 130.0, "bigwheel", {"radius": 60.0, "color": WHITE, "face": 280, "seen": 900}],
	["nelsoncolumn", 51.50772, -0.12797, 7.8, 7.8, 50.0, "column", {"tall": 52.0, "color": GREY, "lions": true}],
	["stpauls", 51.5138, -0.0983, 24.2, 85.3, 95.0, "church", {"long": 150.0, "wide": 38.0, "tall": 32.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "cupola", "dome": 34.0, "face": 262, "seen": 1000}],
	["holyrood", 55.9525, -3.1725, 33.9, 32.0, 30.0, "palace", {"wide": 60.0, "deep": 56.0, "tall": 16.0, "color": STONE, "roof": SLATE, "turrets": 4, "face": 280}],
	["scottmonument", 55.95242, -3.19328, 8.1, 8.1, 61.0, "gothicspire", {"tall": 61.0, "color": Color(0.36, 0.33, 0.3), "seen": 900}],
	["nelsonmonument", 55.95433, -3.18258, 6.4, 6.4, 39.0, "roundtower", {"tall": 32.0, "wide": 8.0, "color": GREY, "seen": 1100}],
	["ankaracastle", 39.9409, 32.8642, 78.0, 48.0, 50.0, "citadel", {"wide": 145.0, "deep": 85.0, "color": Color(0.8, 0.62, 0.45), "face": 270, "seen": 1000}],
	["edinburghcastle", 55.94861, -3.20083, 64.6, 48.4, 40.0, "fortress", {"wide": 110.0, "deep": 80.0, "color": GREY, "seen": 1000}],
	["dynamicearth", 55.9505, -3.1744, 38.6, 21.1, 21.0, "tent", {"wide": 60.0, "deep": 40.0}],
	["stvitus", 50.09083, 14.40056, 27.6, 69.2, 91.0, "church", {"long": 120.0, "wide": 34.0, "tall": 34.0, "color": GREY, "roof": COPPER, "towers": 2, "top": "spire", "side": 96.0, "face": 265, "seen": 900}],
	["praguegate", 50.08611, 14.41361, 6.6, 6.6, 42.0, "gate", {"tall": 40.0, "wide": 11.0, "color": Color(0.42, 0.37, 0.32), "roof": SLATE, "face": 270}],
	["praguetheatre", 50.08111, 14.41361, 23.7, 38.9, 46.0, "palace", {"wide": 46.0, "deep": 74.0, "tall": 27.0, "color": STONE, "roof": Color(0.42, 0.47, 0.55), "crown": GOLD, "face": 5}],
	["dancinghouse", 50.07556, 14.41417, 15.7, 12.0, 32.0, "dancers", {"face": 260}],
	["hallgrimskirkja", 64.1417, -21.9266, 18.4, 34.4, 76.0, "organ", {"face": 300, "seen": 1200}],
	["harpa", 64.15028, -21.9325, 47.8, 30.3, 43.0, "honeycomb", {"face": 160, "seen": 900}],
	["perlan", 64.1292, -21.9189, 26.1, 28.8, 36.0, "pearl", {"seen": 1200}],
	["swayambhunath", 27.715, 85.29, 28.0, 28.0, 60.0, "bigstupa", {"radius": 20.5, "seen": 900}],
	["dharahara", 27.7007, 85.3119, 7.2, 7.2, 72.0, "minaret", {"tall": 72.0, "wide": 11.0, "color": WHITE, "seen": 1000}],
	["taleju", 27.70487, 85.30801, 12.6, 17.0, 32.0, "pagoda", {"tiers": 3, "wide": 18.0, "base": 9, "color": BRICK, "roof": Color(0.42, 0.26, 0.2)}],
	["kathmandusquare", 27.70415, 85.30647, 11.2, 15.0, 28.0, "pagoda", {"tiers": 3, "wide": 16.0, "base": 7, "color": BRICK, "roof": Color(0.5, 0.3, 0.2)}],
	["saojorge", 38.71389, -9.13361, 57.0, 46.2, 40.0, "fortress", {"wide": 96.0, "deep": 76.0, "color": SAND, "plain": true, "seen": 1000}],
	["augustaarch", 38.7084, -9.1368, 14.6, 7.1, 39.0, "arch", {"wide": 28.0, "deep": 12.0, "tall": 31.0, "color": WHITE, "crown": true, "face": 165}],
	["secathedral", 38.70972, -9.13306, 15.4, 36.5, 35.0, "church", {"long": 60.0, "wide": 24.0, "tall": 20.0, "color": SAND, "roof": TILES, "towers": 2, "top": "battlements", "face": 270}],
	["lisbonpantheon", 38.71499, -9.12474, 22.0, 25.1, 72.0, "domehall", {"wide": 42.0, "tall": 30.0, "dome": 21.0, "drum": 14.0, "color": WHITE, "roof": WHITE, "face": 270, "seen": 1000}],
	["santajusta", 38.71222, -9.13944, 5.5, 5.5, 52.0, "lift", {"tall": 45.0}],
	["coit", 37.8025, -122.40583, 9.0, 9.0, 54.0, "coit", {"seen": 1000}],
	["pyramid", 37.7952, -122.4028, 19.1, 19.1, 166.0, "pyramid", {"seen": 1200}],
	["stspeterpaul", 37.8016, -122.4102, 10.0, 18.8, 46.0, "twospires", {"scale": 1.5, "face": 170, "seen": 700}],
	["alcatraz", 37.82667, -122.42278, 80.8, 39.0, 52.0, "prison", {"scale": 1.0, "face": 180, "seen": 1500}],
	["ferrybuilding", 37.7955, -122.3937, 100.7, 12.7, 73.0, "palace", {"wide": 200.0, "deep": 24.0, "tall": 14.0, "color": WHITE, "roof": GREY, "clock": 74.0, "face": 235}],
	["finearts", 37.80278, -122.44833, 23.1, 23.1, 48.0, "rotunda", {"tall": 49.0, "color": Color(0.85, 0.66, 0.5)}],
	["redeemer", -22.95194, -43.21056, 6.0, 6.0, 36.0, "openarms", {"face": 80, "seen": 1500}],
	["empirestate", 40.7483, -73.9856, 29.2, 45.2, 443.0, "skytower", {"wide": 58.0, "deep": 90.0, "tall": 381.0, "color": STONE, "steps": [[1.0, 0.1], [0.72, 0.78], [0.55, 0.86], [0.24, 1.0, 0.16]], "spire": 62.0, "seen": 1500}],
	["chrysler", 40.75167, -73.97528, 29.2, 29.2, 330.0, "skytower", {"wide": 58.0, "tall": 246.0, "color": WHITE, "glass": DARK, "steps": [[1.0, 0.2], [0.7, 0.4], [0.52, 1.0]], "cap": 36.0, "roof": STEEL, "spire": 48.0, "seen": 1500}],
	["oneworldtrade", 40.71306, -74.01333, 30.8, 30.8, 541.0, "skytower", {"wide": 61.0, "tall": 417.0, "color": Color(0.55, 0.68, 0.8), "steps": [[1.0, 0.14], [1.0, 1.0, 0.71]], "spire": 124.0, "seen": 1500}],
	["flatiron", 40.74111, -73.98972, 13.8, 26.2, 87.0, "skytower", {"wide": 27.0, "deep": 52.0, "tall": 87.0, "color": SAND, "glass": DARK, "seen": 900}],
	["willis", 41.8789, -87.6358, 34.8, 34.8, 522.0, "skytower", {"wide": 69.0, "tall": 442.0, "color": DARK, "steps": [[1.0, 0.45], [0.82, 0.6], [0.66, 0.82], [0.36, 1.0]], "spire": 80.0, "seen": 1500}],
	["hancockcenter", 41.8988, -87.623, 34.1, 34.1, 444.0, "skytower", {"wide": 68.0, "tall": 344.0, "color": DARK, "steps": [[1.0, 1.0, 0.6]], "spire": 100.0, "seen": 1500}],
	["tribunetower", 41.8904, -87.6237, 8.1, 8.1, 141.0, "gothicspire", {"tall": 141.0, "color": STONE, "seen": 1200}],
	["peachtreespire", 33.7708, -84.3861, 25.2, 25.2, 321.0, "skytower", {"wide": 50.0, "tall": 265.0, "color": BRICK, "cap": 38.0, "roof": GOLD, "spire": 18.0, "seen": 1500}],
	["columbiacenter", 47.60453, -122.33069, 24.2, 24.2, 285.0, "skytower", {"wide": 48.0, "tall": 285.0, "color": Color(0.16, 0.17, 0.2), "steps": [[1.0, 0.6], [0.85, 0.82], [0.66, 1.0]], "seen": 1500}],
	["gatewayarch", 38.6246, -90.185, 100.0, 8.0, 192.0, "bow", {"tall": 192.0, "color": STEEL, "seen": 1200}],
	["cntower", 43.64256, -79.38708, 48.8, 56.2, 553.0, "tvtower", {"tall": 553.0, "wide": 34.0, "color": GREY, "shaft": 0.83, "legs": true, "pods": [[0.62, 42.0, 34.0], [0.81, 14.0, 14.0]], "mast": WHITE, "seen": 1500}],
	["calgarytower", 51.04444, -114.06361, 13.3, 13.3, 191.0, "tvtower", {"tall": 191.0, "wide": 14.0, "color": SAND, "shaft": 0.82, "pods": [[0.84, 26.0, 20.0]], "seen": 1200}],
	["lincolnhall", 38.88928, -77.05014, 20.0, 30.5, 30.0, "temple", {"wide": 36.0, "long": 57.0, "tall": 30.0, "color": WHITE, "front": 8}],
	["jeffersonhall", 38.88139, -77.03653, 24.0, 27.1, 51.2, "domehall", {"wide": 46.0, "tall": 18.0, "dome": 34.0, "drum": 6.0, "color": WHITE, "roof": WHITE}],
	["capitol", 38.88972, -77.00889, 51.0, 54.1, 78.0, "domehall", {"wide": 100.0, "tall": 26.0, "dome": 30.0, "drum": 28.0, "color": WHITE, "roof": WHITE, "face": 270, "seen": 900}],
	["whitehouse", 38.89778, -77.03639, 26.2, 13.7, 18.0, "palace", {"wide": 51.0, "deep": 26.0, "tall": 18.0, "color": WHITE, "roof": GREY, "face": 0}],
	["phillycityhall", 39.95239, -75.1636, 72.2, 73.7, 165.0, "palace", {"wide": 143.0, "deep": 146.0, "tall": 28.0, "color": STONE, "roof": SLATE, "clock": 165.0, "face": 0, "seen": 1200}],
	["griffith", 34.11833, -118.30033, 31.0, 34.1, 36.2, "domehall", {"wide": 60.0, "tall": 12.0, "dome": 24.0, "drum": 5.0, "color": WHITE, "roof": COPPER, "face": 0}],
	["lacityhall", 34.0536, -118.243, 30.2, 30.2, 138.0, "skytower", {"wide": 60.0, "tall": 120.0, "color": WHITE, "glass": DARK, "steps": [[1.0, 0.25], [0.5, 1.0]], "cap": 18.0, "seen": 900}],
	["torrelatino", 19.43389, -99.14056, 17.2, 17.2, 182.0, "skytower", {"wide": 34.0, "tall": 138.0, "color": Color(0.56, 0.68, 0.78), "steps": [[1.0, 0.35], [0.7, 0.9], [0.4, 1.0]], "spire": 44.0, "seen": 1200}],
	["angelcolumn", 19.427, -99.16771, 4.9, 4.9, 45.0, "column", {"tall": 45.0, "color": STONE}],
	["bellasartes", 19.4353, -99.1414, 41.0, 44.1, 54.4, "domehall", {"wide": 80.0, "tall": 24.0, "dome": 28.0, "drum": 8.0, "color": WHITE, "roof": Color(0.9, 0.55, 0.25), "face": 0}],
	["mexicocathedral", 19.43439, -99.13308, 31.8, 68.5, 60.0, "church", {"long": 110.0, "wide": 50.0, "tall": 26.0, "color": STONE, "roof": GREY, "towers": 2, "top": "cupola", "tower": 60.0, "dome": 18.0, "face": 180}],
	["chichen", 20.68289, -88.56861, 31.2, 31.2, 30.0, "tomb", {"tall": 30.0, "wide": 55.0, "color": GREY, "steps": 9, "face": 0}],
	["buenosobelisk", -34.60361, -58.38167, 4.6, 4.6, 58.0, "obelisk", {"tall": 58.0, "color": WHITE}],
	["santiagotower", -33.41694, -70.60667, 24.2, 24.2, 300.0, "skytower", {"wide": 48.0, "tall": 270.0, "color": Color(0.56, 0.68, 0.78), "steps": [[1.0, 0.85], [1.0, 1.0, 0.8]], "spire": 30.0, "seen": 1500}],
	["shard", 51.5045, -0.0865, 28.0, 28.0, 309.0, "skytower", {"wide": 56.0, "tall": 300.0, "color": Color(0.62, 0.72, 0.8), "steps": [[1.0, 1.0, 0.06]], "spire": 9.0, "seen": 1500}],
	["gherkin", 51.51444, -0.08028, 28.1, 28.1, 180.0, "skytower", {"wide": 56.0, "tall": 180.0, "color": GLASS, "glass": DARK, "sides": 20, "steps": [[0.86, 0.35, 1.0], [1.0, 0.7, 0.8], [0.8, 0.9, 0.42], [0.42, 1.0, 0.04]], "seen": 1200}],
	["canadasquare", 51.505, -0.01961, 28.2, 28.2, 236.0, "skytower", {"wide": 56.0, "tall": 200.0, "color": STEEL, "cap": 36.0, "roof": STEEL, "seen": 1200}],
	["bttower", 51.5215, -0.1389, 11.2, 11.2, 189.0, "tvtower", {"tall": 189.0, "wide": 18.0, "color": GREY, "shaft": 0.92, "pods": [[0.62, 22.0, 34.0], [0.84, 20.0, 26.0]], "mast": STEEL, "seen": 1200}],
	["buckingham", 51.50083, -0.14194, 54.7, 50.7, 24.0, "palace", {"wide": 108.0, "deep": 100.0, "tall": 24.0, "color": STONE, "roof": GREY, "face": 70}],
	["alberthall", 51.5011, -0.1774, 41.8, 41.8, 30.0, "skytower", {"wide": 83.0, "tall": 30.0, "color": BRICK, "glass": SAND, "sides": 28, "steps": [[1.0, 0.72], [0.88, 1.0, 0.5]]}],
	["westminsterabbey", 51.49944, -0.1275, 22.9, 87.7, 68.0, "church", {"long": 156.0, "wide": 36.0, "tall": 34.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "battlements", "tower": 68.0, "face": 265, "seen": 900}],
	["toweroflondon", 51.50806, -0.07611, 21.9, 20.0, 27.0, "palace", {"wide": 36.0, "deep": 32.0, "tall": 27.0, "color": STONE, "roof": SLATE, "battlements": true, "turrets": 4, "face": 200}],
	["wembley", 51.5556, -0.2794, 112.8, 147.6, 133.0, "bowl", {"wide": 230.0, "long": 290.0, "tall": 50.0, "color": GREY, "arch": 133.0, "seen": 900}],
	["blackpooltower", 53.81583, -3.05528, 20.5, 20.5, 158.0, "lattice", {"tall": 158.0, "wide": 38.0, "color": Color(0.7, 0.28, 0.22), "cabin": 0.82, "seen": 1200}],
	["spinnaker", 50.79562, -1.10857, 11.2, 11.2, 170.0, "tvtower", {"tall": 170.0, "wide": 14.0, "color": WHITE, "shaft": 0.84, "pods": [[0.62, 22.0, 26.0]], "mast": WHITE, "seen": 1200}],
	["liverbuilding", 53.4058, -2.9958, 46.7, 27.7, 98.0, "palace", {"wide": 92.0, "deep": 54.0, "tall": 50.0, "color": GREY, "roof": SLATE, "clock": 98.0, "face": 260, "seen": 900}],
	["dublinspire", 53.34972, -6.26028, 1.7, 1.7, 118.0, "tvtower", {"wide": 3.4, "shaft": 0.6, "pods": [], "mast": STEEL, "tall": 118.0, "color": STEEL, "seen": 900}],
	["notredame", 48.85306, 2.35, 26.1, 75.1, 69.0, "church", {"long": 128.0, "wide": 41.0, "tall": 34.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "flat", "tower": 69.0, "face": 293, "seen": 900}],
	["pantheonparis", 48.84611, 2.34583, 41.0, 44.1, 73.2, "domehall", {"wide": 80.0, "tall": 28.0, "dome": 24.0, "drum": 26.0, "color": STONE, "roof": SLATE, "face": 270, "seen": 900}],
	["montparnasse", 48.8421, 2.322, 25.2, 16.2, 210.0, "skytower", {"wide": 50.0, "deep": 32.0, "tall": 210.0, "color": Color(0.22, 0.19, 0.17), "glass": DARK, "seen": 1200}],
	["vendome", 48.8675, 2.32944, 4.8, 4.8, 44.0, "column", {"tall": 44.0, "color": COPPER, "spiral": true}],
	["strasbourg", 48.58167, 7.75083, 27.8, 67.3, 142.0, "church", {"long": 112.0, "wide": 42.0, "tall": 34.0, "color": Color(0.74, 0.5, 0.42), "roof": COPPER, "towers": 1, "top": "spire", "tower": 142.0, "face": 250, "seen": 1200}],
	["fourviere", 45.7625, 4.8225, 21.7, 52.2, 48.0, "church", {"long": 86.0, "wide": 34.0, "tall": 32.0, "color": WHITE, "roof": GREY, "towers": 2, "top": "flat", "tower": 48.0, "face": 270}],
	["brandenburggate", 52.5163, 13.3777, 31.3, 11.0, 26.0, "columngate", {"wide": 62.0, "deep": 11.0, "tall": 26.0, "color": SAND, "face": 90}],
	["berlintvtower", 52.52083, 13.40944, 16.2, 16.2, 368.0, "tvtower", {"tall": 368.0, "wide": 20.0, "color": GREY, "shaft": 0.68, "pods": [[0.58, 32.0, 32.0, true]], "seen": 1500}],
	["berlincathedral", 52.51917, 13.40111, 41.0, 44.1, 78.4, "domehall", {"wide": 80.0, "tall": 32.0, "dome": 33.0, "drum": 20.0, "color": STONE, "roof": COPPER, "face": 270, "seen": 900}],
	["victorycolumn", 52.51444, 13.35, 7.2, 7.2, 67.0, "column", {"tall": 67.0, "color": Color(0.7, 0.55, 0.45), "seen": 900}],
	["reichstag", 52.51861, 13.37611, 56.0, 59.1, 64.0, "domehall", {"wide": 110.0, "tall": 30.0, "dome": 40.0, "drum": 2.0, "color": STONE, "roof": GLASS, "face": 270, "seen": 900}],
	["colognecathedral", 50.94139, 6.95833, 31.8, 85.5, 157.0, "church", {"long": 144.0, "wide": 50.0, "tall": 48.0, "color": Color(0.42, 0.4, 0.37), "roof": COPPER, "towers": 2, "top": "spire", "tower": 157.0, "face": 270, "seen": 1200}],
	["munichtowers", 48.13861, 11.57389, 25.5, 65.3, 98.0, "church", {"long": 109.0, "wide": 40.0, "tall": 34.0, "color": BRICK, "roof": TILES, "towers": 2, "top": "cupola", "tower": 98.0, "face": 280, "seen": 900}],
	["olympiaturm", 48.17444, 11.55361, 13.3, 13.3, 291.0, "tvtower", {"tall": 291.0, "wide": 17.0, "color": GREY, "shaft": 0.76, "pods": [[0.6, 26.0, 18.0], [0.66, 24.0, 18.0]], "seen": 1500}],
	["dresdenchurch", 51.05194, 13.74167, 23.0, 26.1, 72.8, "domehall", {"wide": 44.0, "tall": 34.0, "dome": 26.0, "drum": 18.0, "color": SAND, "roof": SAND, "seen": 900}],
	["commerzbank", 50.11123, 8.67436, 27.2, 27.2, 300.0, "skytower", {"wide": 54.0, "tall": 258.0, "color": WHITE, "steps": [[1.0, 0.86], [0.6, 1.0]], "spire": 42.0, "seen": 1500}],
	["stephansdom", 48.2085, 16.373, 25.1, 63.8, 136.0, "church", {"long": 107.0, "wide": 38.0, "tall": 38.0, "color": STONE, "roof": Color(0.5, 0.55, 0.3), "towers": 1, "top": "spire", "tower": 136.0, "face": 300, "seen": 900}],
	["donauturm", 48.24, 16.41083, 12.2, 12.2, 252.0, "tvtower", {"tall": 252.0, "wide": 13.0, "color": GREY, "shaft": 0.72, "pods": [[0.64, 24.0, 22.0]], "seen": 1200}],
	["karlskirche", 48.19828, 16.3719, 30.0, 33.1, 62.0, "domehall", {"wide": 58.0, "tall": 22.0, "dome": 25.0, "drum": 20.0, "color": WHITE, "roof": COPPER, "face": 330, "seen": 900}],
	["riesenrad", 48.21665, 16.39595, 34.8, 15.3, 64.0, "bigwheel", {"radius": 30.0, "color": Color(0.6, 0.2, 0.17), "seen": 900}],
	["budapestparliament", 47.50694, 19.04556, 101.0, 104.1, 81.2, "domehall", {"wide": 200.0, "tall": 28.0, "dome": 24.0, "drum": 34.0, "color": WHITE, "roof": Color(0.6, 0.3, 0.24), "face": 270, "seen": 900}],
	["budapestbasilica", 47.50083, 19.05389, 28.5, 31.6, 75.2, "domehall", {"wide": 55.0, "tall": 32.0, "dome": 24.0, "drum": 24.0, "color": STONE, "roof": SLATE, "face": 290, "seen": 900}],
	["atomium", 50.89472, 4.34111, 40.5, 46.3, 102.0, "atoms", {"seen": 900}],
	["brusselsjustice", 50.83667, 4.35167, 81.0, 84.1, 88.8, "domehall", {"wide": 160.0, "tall": 40.0, "dome": 26.0, "drum": 28.0, "color": GREY, "roof": GOLD, "seen": 900}],
	["euromast", 51.90611, 4.46583, 14.3, 14.3, 185.0, "tvtower", {"tall": 185.0, "wide": 12.0, "color": GREY, "shaft": 0.93, "pods": [[0.54, 28.0, 16.0]], "mast": STEEL, "seen": 1200}],
	["westerkerk", 52.37444, 4.88361, 17.9, 31.6, 85.0, "church", {"long": 48.0, "wide": 28.0, "tall": 22.0, "color": BRICK, "roof": SLATE, "towers": 1, "top": "cupola", "tower": 85.0, "seen": 900}],
	["sagrada", 41.40369, 2.17433, 35.0, 48.6, 172.0, "spires", {"tall": 172.0, "color": SAND, "seen": 1200}],
	["glories", 41.40333, 2.18944, 19.7, 19.7, 144.0, "skytower", {"wide": 39.0, "tall": 144.0, "color": Color(0.35, 0.45, 0.7), "glass": Color(0.75, 0.25, 0.25), "sides": 20, "steps": [[0.94, 0.4, 1.0], [1.0, 0.72, 0.88], [0.88, 0.92, 0.5], [0.5, 1.0, 0.05]], "seen": 1200}],
	["columbuscolumn", 41.3758, 2.17776, 6.5, 6.5, 60.0, "column", {"tall": 60.0, "color": GREY}],
	["madridpalace", 40.41806, -3.71417, 68.2, 65.7, 32.0, "palace", {"wide": 135.0, "deep": 130.0, "tall": 32.0, "color": STONE, "roof": GREY, "face": 180}],
	["puertaalcala", 40.42, -3.68889, 20.8, 7.6, 22.0, "arch", {"wide": 40.0, "deep": 12.0, "tall": 22.0, "color": STONE, "bays": 3, "face": 90}],
	["giralda", 37.38619, -5.99242, 6.1, 6.1, 97.0, "clocktower", {"plain": true, "tall": 97.0, "color": SAND, "wide": 13.6, "seen": 900}],
	["milancathedral", 45.46417, 9.19139, 41.9, 96.8, 45.0, "church", {"long": 158.0, "wide": 66.0, "tall": 45.0, "color": Color(0.94, 0.88, 0.85), "roof": WHITE, "towers": 0, "dome": 14.0, "face": 290}],
	["moleantonelliana", 45.06889, 7.69306, 22.0, 25.1, 108.8, "domehall", {"wide": 42.0, "tall": 40.0, "dome": 36.0, "drum": 40.0, "color": STONE, "roof": GREY, "seen": 900}],
	["florenceduomo", 43.77306, 11.25694, 28.6, 88.7, 85.0, "church", {"long": 153.0, "wide": 45.0, "tall": 40.0, "color": Color(0.92, 0.88, 0.84), "roof": TILES, "towers": 1, "top": "flat", "tower": 85.0, "dome": 45.0, "face": 290, "seen": 900}],
	["palazzovecchio", 43.7694, 11.2561, 21.7, 26.7, 94.0, "palace", {"wide": 42.0, "deep": 50.0, "tall": 42.0, "color": SAND, "roof": TILES, "battlements": true, "clock": 94.0, "face": 270, "seen": 900}],
	["stpeters", 41.90222, 12.45333, 58.5, 61.6, 115.2, "domehall", {"wide": 115.0, "tall": 46.0, "dome": 44.0, "drum": 34.0, "color": STONE, "roof": SLATE, "face": 90, "seen": 900}],
	["pantheonrome", 41.8986, 12.4768, 27.0, 30.1, 65.2, "domehall", {"wide": 52.0, "tall": 24.0, "dome": 44.0, "drum": 6.0, "color": Color(0.72, 0.62, 0.52), "roof": GREY, "face": 0, "seen": 900}],
	["santangelo", 41.9031, 12.4663, 32.2, 32.2, 44.0, "skytower", {"wide": 64.0, "tall": 44.0, "color": SAND, "glass": Color(0.7, 0.56, 0.4), "sides": 28, "steps": [[1.0, 0.7], [0.5, 1.0]]}],
	["parthenon", 37.9715, 23.7266, 17.5, 37.0, 15.0, "temple", {"wide": 31.0, "long": 70.0, "tall": 15.0, "color": STONE, "ruin": true, "face": 260}],
	["zeustemple", 37.96937, 23.73308, 22.5, 50.0, 22.0, "temple", {"wide": 41.0, "long": 96.0, "tall": 22.0, "color": SAND, "ruin": true, "face": 80}],
	["whitetower", 40.6264, 22.9483, 18.4, 18.4, 27.0, "roundtower", {"tall": 27.0, "wide": 23.0, "color": WHITE}],
	["stbasils", 55.7525, 37.62306, 18.0, 18.1, 56.0, "onions", {}],
	["warsawpalace", 52.23167, 21.00639, 50.2, 50.2, 230.0, "skytower", {"wide": 100.0, "tall": 180.0, "color": SAND, "glass": DARK, "steps": [[1.0, 0.22], [0.42, 0.8], [0.3, 0.92], [0.16, 1.0]], "spire": 50.0, "seen": 1200}],
	["stockholmhall", 59.3275, 18.055, 40.7, 30.7, 106.0, "palace", {"wide": 80.0, "deep": 60.0, "tall": 24.0, "color": BRICK, "roof": COPPER, "clock": 106.0, "face": 180, "seen": 900}],
	["kaknastornet", 59.335, 18.12639, 12.2, 12.2, 170.0, "tvtower", {"tall": 170.0, "wide": 20.0, "color": GREY, "shaft": 0.86, "pods": [[0.8, 24.0, 20.0]], "seen": 1200}],
	["helsinkicathedral", 60.17028, 24.95222, 28.0, 31.1, 54.0, "domehall", {"wide": 54.0, "tall": 24.0, "dome": 20.0, "drum": 14.0, "color": WHITE, "roof": COPPER, "face": 180}],
	["tallinncathedral", 59.43583, 24.73936, 18.0, 21.1, 45.2, "domehall", {"wide": 34.0, "tall": 22.0, "dome": 14.0, "drum": 12.0, "color": Color(0.85, 0.7, 0.62), "roof": DARK, "face": 270}],
	["selimiye", 41.67806, 26.55944, 35.3, 35.4, 44.0, "mosque", {"wide": 60.0, "dome": 32.0, "tall": 44.0, "high": 72.0, "color": STONE, "roof": SLATE, "face": 330}],
	["dolmabahce", 41.03944, 29.00167, 125.7, 25.7, 22.0, "palace", {"wide": 250.0, "deep": 50.0, "tall": 22.0, "color": WHITE, "roof": GREY, "face": 150}],
	["camlicatower", 41.01644, 29.06547, 22.7, 23.0, 365.0, "skytower", {"wide": 46.0, "tall": 220.0, "color": WHITE, "sides": 18, "steps": [[0.6, 0.4, 0.42], [0.42, 0.62, 1.0], [1.0, 1.0, 0.3]], "spire": 145.0, "seen": 1500}],
	["khufu", 29.97917, 31.13417, 115.0, 115.0, 139.0, "tomb", {"tall": 139.0, "wide": 230.0, "color": SAND, "face": 0, "seen": 900}],
	["khafre", 29.97611, 31.13083, 107.5, 107.5, 136.0, "tomb", {"tall": 136.0, "wide": 215.0, "color": SAND, "top": WHITE, "face": 0, "seen": 900}],
	["cairotower", 30.04583, 31.22444, 9.0, 9.0, 187.0, "tvtower", {"tall": 187.0, "wide": 18.0, "color": SAND, "shaft": 0.88, "pods": [[0.86, 17.0, 18.0]], "seen": 1200}],
	["koutoubia", 31.62412, -7.99354, 5.8, 5.8, 77.0, "clocktower", {"plain": true, "tall": 77.0, "color": Color(0.78, 0.52, 0.38), "wide": 12.8, "seen": 900}],
	["hassanmosque", 33.6085, -7.6327, 11.2, 11.2, 210.0, "clocktower", {"plain": true, "tall": 210.0, "color": STONE, "wide": 25.0, "seen": 1200}],
	["burjkhalifa", 25.1972, 55.2742, 54.4, 55.2, 828.0, "skytower", {"wide": 110.0, "tall": 640.0, "color": Color(0.66, 0.74, 0.82), "sides": 9, "steps": [[1.0, 0.14], [0.84, 0.28], [0.68, 0.44], [0.54, 0.6], [0.4, 0.76], [0.27, 0.9], [0.15, 1.0]], "spire": 188.0, "seen": 1500}],
	["burjalarab", 25.14139, 55.18528, 40.0, 40.0, 321.0, "sailhotel", {"face": 315, "seen": 1500}],
	["emiratestowers", 25.21722, 55.28306, 77.2, 22.2, 330.0, "skytower", {"wide": 44.0, "tall": 290.0, "color": STEEL, "twin": 110.0, "cap": 40.0, "roof": STEEL, "seen": 1500}],
	["kingdomcentre", 24.7113, 46.6744, 35.2, 18.2, 300.0, "skytower", {"wide": 70.0, "deep": 36.0, "tall": 225.0, "eye": 75.0, "color": Color(0.56, 0.68, 0.78), "seen": 1500}],
	["miladtower", 35.74472, 51.37528, 29.6, 29.6, 435.0, "tvtower", {"tall": 435.0, "wide": 28.0, "color": GREY, "shaft": 0.73, "pods": [[0.7, 58.0, 44.0]], "seen": 1500}],
	["tajmahal", 27.175, 78.0419, 54.0, 54.1, 66.0, "mosque", {"wide": 57.0, "dome": 28.0, "tall": 66.0, "high": 43.0, "color": WHITE, "roof": WHITE, "tallish": true, "out": 0.9, "face": 180, "seen": 900}],
	["indiagate", 28.61286, 77.22931, 14.6, 8.0, 42.0, "arch", {"wide": 28.0, "deep": 14.0, "tall": 42.0, "color": SAND, "face": 90}],
	["qutbminar", 28.52435, 77.18525, 9.1, 9.1, 73.0, "minaret", {"tall": 73.0, "wide": 14.0, "color": Color(0.75, 0.45, 0.32), "seen": 900}],
	["gatewayofindia", 18.92198, 72.83466, 16.6, 8.3, 26.0, "arch", {"wide": 32.0, "deep": 14.0, "tall": 26.0, "color": SAND, "bays": 3, "face": 120}],
	["charminar", 17.36163, 78.47467, 18.2, 18.4, 56.0, "fourtowers", {"color": SAND, "face": 0}],
	["minarepakistan", 31.5925, 74.3095, 7.8, 7.8, 70.0, "minaret", {"tall": 70.0, "wide": 12.0, "color": WHITE, "seen": 900}],
	["lotustower", 6.92703, 79.85828, 25.5, 25.5, 351.0, "tvtower", {"tall": 351.0, "wide": 24.0, "color": Color(0.35, 0.6, 0.4), "shaft": 0.72, "pods": [[0.66, 50.0, 44.0]], "mast": STEEL, "seen": 1500}],
	["petronas", 3.1578, 101.7117, 64.2, 23.2, 452.0, "skytower", {"wide": 46.0, "tall": 378.0, "color": STEEL, "sides": 16, "twin": 82.0, "bridge": 0.45, "steps": [[1.0, 0.72], [0.82, 0.84], [0.62, 0.94], [0.36, 1.0, 0.1]], "spire": 74.0, "seen": 1500}],
	["merdeka118", 3.14167, 101.70072, 34.2, 34.2, 670.0, "skytower", {"wide": 68.0, "tall": 510.0, "color": Color(0.6, 0.7, 0.78), "steps": [[1.0, 0.8, 0.72], [0.72, 1.0, 0.36]], "spire": 160.0, "seen": 1500}],
	["watarun", 13.74361, 100.48889, 27.0, 27.0, 82.0, "chedi", {"tall": 82.0, "wide": 54.0, "color": Color(0.9, 0.86, 0.76), "seen": 900}],
	["grandpalacebkk", 13.75139, 100.4925, 18.0, 18.0, 40.0, "chedi", {"tall": 40.0, "wide": 36.0, "color": GOLD}],
	["baiyoke", 13.75417, 100.54056, 25.2, 25.2, 324.0, "skytower", {"wide": 50.0, "tall": 284.0, "color": SAND, "steps": [[1.0, 0.3], [0.8, 0.85], [0.5, 1.0]], "spire": 40.0, "seen": 1500}],
	["shwedagon", 16.79835, 96.1497, 70.4, 70.4, 105.0, "chedi", {"tall": 105.0, "wide": 110.0, "color": GOLD, "around": 16, "seen": 900}],
	["monas", -6.17539, 106.82714, 14.3, 14.3, 132.0, "column", {"tall": 132.0, "color": WHITE, "seen": 900}],
	["landmark81", 10.795, 106.7219, 29.2, 29.2, 460.0, "skytower", {"wide": 58.0, "tall": 410.0, "color": Color(0.5, 0.64, 0.76), "steps": [[1.0, 0.4], [0.84, 0.62], [0.64, 0.82], [0.4, 1.0]], "spire": 50.0, "seen": 1500}],
	["bitexco", 10.77167, 106.70444, 21.9, 22.2, 256.0, "skytower", {"wide": 44.0, "tall": 256.0, "color": Color(0.56, 0.68, 0.78), "sides": 18, "steps": [[0.9, 0.35, 1.0], [1.0, 1.0, 0.45]], "seen": 1200}],
	["taipei101", 25.0336, 121.5647, 31.0, 31.0, 508.0, "stacked", {"tall": 508.0, "wide": 62.0, "color": Color(0.4, 0.62, 0.58), "seen": 1500}],
	["orientalpearl", 31.24167, 121.49472, 37.3, 43.0, 468.0, "tvtower", {"tall": 468.0, "wide": 26.0, "color": GREY, "shaft": 0.76, "legs": true, "ball": Color(0.75, 0.25, 0.42), "pods": [[0.2, 50.0, 50.0, true], [0.57, 45.0, 45.0, true], [0.73, 15.0, 15.0, true]], "seen": 1500}],
	["shanghaitower", 31.2355, 121.501, 41.1, 42.1, 632.0, "skytower", {"wide": 84.0, "tall": 632.0, "color": Color(0.62, 0.72, 0.8), "sides": 14, "steps": [[1.0, 1.0, 0.5]], "seen": 1500}],
	["shanghaifinance", 31.23667, 121.50278, 29.2, 29.2, 492.0, "skytower", {"wide": 58.0, "tall": 440.0, "eye": 52.0, "color": Color(0.45, 0.58, 0.7), "steps": [[1.0, 0.5], [1.0, 1.0, 0.55]], "seen": 1500}],
	["jinmao", 31.23722, 121.50139, 27.2, 27.2, 420.0, "skytower", {"wide": 54.0, "tall": 370.0, "color": STEEL, "steps": [[1.0, 0.45], [0.88, 0.7], [0.74, 0.88], [0.5, 1.0, 0.24]], "spire": 50.0, "seen": 1500}],
	["cantontower", 23.10889, 113.31889, 36.2, 36.2, 600.0, "waist", {"tall": 600.0, "wide": 70.0, "color": STEEL, "seen": 1500}],
	["templeofheaven", 39.8822, 116.4066, 45.0, 45.0, 38.0, "roundhall", {}],
	["bankofchina", 22.27917, 114.16139, 26.2, 26.2, 367.0, "skytower", {"wide": 52.0, "tall": 315.0, "color": Color(0.5, 0.62, 0.72), "steps": [[1.0, 0.4], [0.84, 0.64], [0.62, 0.84], [0.42, 1.0, 0.3]], "spire": 52.0, "seen": 1500}],
	["hkfinance", 22.285, 114.15917, 28.8, 28.8, 412.0, "skytower", {"wide": 57.0, "tall": 412.0, "color": STEEL, "steps": [[1.0, 0.7], [0.92, 0.88], [0.8, 1.0]], "seen": 1500}],
	["nseoultower", 37.55122, 126.98828, 14.3, 14.3, 236.0, "tvtower", {"tall": 236.0, "wide": 15.0, "color": WHITE, "shaft": 0.58, "pods": [[0.52, 28.0, 32.0]], "seen": 1200}],
	["lotteworld", 37.5125, 127.10278, 35.3, 36.2, 555.0, "skytower", {"wide": 72.0, "tall": 555.0, "color": Color(0.74, 0.82, 0.88), "sides": 14, "steps": [[1.0, 0.5, 0.86], [0.86, 1.0, 0.34]], "seen": 1500}],
	["building63", 37.51972, 126.94, 30.2, 20.2, 249.0, "skytower", {"wide": 60.0, "deep": 40.0, "tall": 249.0, "color": Color(0.85, 0.62, 0.3), "glass": GOLD, "seen": 1200}],
	["skytree", 35.7101, 139.8107, 29.0, 29.0, 634.0, "tvtower", {"tall": 634.0, "wide": 58.0, "color": Color(0.82, 0.87, 0.92), "shaft": 0.78, "pods": [[0.55, 46.0, 34.0], [0.71, 32.0, 20.0]], "mast": WHITE, "seen": 1500}],
	["sensoji", 35.71472, 139.79675, 23.8, 30.6, 45.0, "pagoda", {"tiers": 2, "wide": 34.0, "base": 3, "color": Color(0.75, 0.2, 0.15), "roof": SLATE, "face": 180}],
	["tokyogovernment", 35.68972, 139.69222, 52.2, 20.2, 243.0, "skytower", {"wide": 40.0, "tall": 243.0, "color": GREY, "twin": 64.0, "bridge": 0.4, "steps": [[1.0, 0.66], [0.72, 1.0]], "seen": 1200}],
	["yokohamatower", 35.45472, 139.63167, 31.2, 31.2, 296.0, "skytower", {"wide": 62.0, "tall": 296.0, "color": STONE, "steps": [[1.0, 0.86, 0.8], [0.86, 1.0]], "seen": 1500}],
	["nagoyatower", 35.17242, 136.90833, 19.4, 19.4, 180.0, "lattice", {"tall": 180.0, "wide": 36.0, "color": STEEL, "cabin": 0.52, "seen": 1200}],
	["kyototower", 34.9875, 135.75917, 10.2, 10.2, 131.0, "tvtower", {"tall": 131.0, "wide": 14.0, "color": WHITE, "shaft": 0.76, "pods": [[0.74, 20.0, 18.0]], "seen": 900}],
	["himeji", 34.83944, 134.69389, 18.6, 18.6, 50.0, "keep", {"tiers": 5, "wide": 32.0, "color": WHITE, "roof": GREY, "face": 180}],
	["nagoyacastle", 35.18556, 136.89861, 20.9, 20.9, 50.0, "keep", {"tiers": 5, "wide": 36.0, "color": WHITE, "roof": COPPER, "face": 180}],
	["kumamoto", 32.80606, 130.70597, 15.1, 15.1, 50.0, "keep", {"tiers": 4, "wide": 26.0, "color": DARK, "roof": GREY, "face": 180}],
	["kobetower", 34.68264, 135.18669, 12.4, 12.4, 108.0, "waist", {"tall": 108.0, "wide": 24.0, "color": Color(0.85, 0.22, 0.17), "seen": 900}],
	["fukuokatower", 33.59325, 130.35147, 16.2, 16.2, 234.0, "skytower", {"wide": 32.0, "tall": 150.0, "color": Color(0.56, 0.68, 0.78), "sides": 3, "spire": 84.0, "seen": 1200}],
	["sapporotower", 43.06111, 141.35639, 16.1, 16.1, 147.0, "lattice", {"tall": 147.0, "wide": 30.0, "color": Color(0.8, 0.27, 0.2), "cabin": 0.62, "seen": 1200}],
	["toji", 34.98056, 135.74778, 11.2, 14.4, 45.0, "pagoda", {"tiers": 5, "wide": 16.0, "base": 1, "color": Color(0.5, 0.33, 0.24), "roof": SLATE, "face": 180}],
	["sydneyopera", -33.85681, 151.21514, 53.0, 88.0, 66.0, "sails", {"face": 10, "seen": 1200}],
	["sydneytower", -33.8704, 151.2089, 16.3, 16.3, 309.0, "tvtower", {"tall": 309.0, "wide": 14.0, "color": Color(0.75, 0.66, 0.4), "shaft": 0.86, "ball": GOLD, "pods": [[0.83, 32.0, 32.0]], "seen": 1500}],
	["eurekatower", -37.82167, 144.96444, 22.2, 17.2, 297.0, "skytower", {"wide": 44.0, "deep": 34.0, "tall": 297.0, "color": GLASS, "glass": GOLD, "steps": [[1.0, 0.86], [0.8, 1.0]], "seen": 1500}],
	["mcg", -37.82, 144.98333, 112.8, 131.9, 42.0, "bowl", {"wide": 230.0, "long": 270.0, "tall": 42.0, "color": GREY}],
	["q1tower", -28.00611, 153.42944, 22.7, 23.2, 321.0, "skytower", {"wide": 46.0, "deep": 36.0, "tall": 235.0, "color": Color(0.6, 0.75, 0.85), "sides": 14, "steps": [[1.0, 0.86], [0.8, 1.0, 0.4]], "spire": 86.0, "seen": 1500}],
	["aucklandtower", -36.84847, 174.76231, 25.8, 29.8, 328.0, "tvtower", {"tall": 328.0, "wide": 18.0, "color": WHITE, "shaft": 0.75, "legs": true, "pods": [[0.6, 34.0, 36.0], [0.74, 12.0, 14.0]], "mast": WHITE, "seen": 1500}],
	["voortrekker", -25.77639, 28.1775, 20.2, 20.2, 40.0, "skytower", {"wide": 40.0, "tall": 40.0, "color": Color(0.62, 0.45, 0.36), "glass": Color(0.5, 0.36, 0.28), "steps": [[1.0, 0.9], [0.8, 1.0]]}],
	["pontetower", -26.19056, 28.05708, 25.0, 25.2, 173.0, "skytower", {"wide": 50.0, "tall": 173.0, "color": GREY, "sides": 22, "seen": 1200}],
	["alohatower", 21.30708, -157.86597, 4.9, 4.9, 56.0, "clocktower", {"tall": 56.0, "color": WHITE, "wide": 11.0}],
	["rockefeller", 40.75861, -73.97917, 17.2, 50.2, 259.0, "skytower", {"wide": 34.0, "deep": 100.0, "tall": 259.0, "color": SAND, "glass": DARK, "steps": [[1.0, 0.7], [0.86, 0.88], [0.7, 1.0]], "seen": 1200}],
	["woolworth", 40.71222, -74.00806, 23.2, 23.2, 250.0, "skytower", {"wide": 46.0, "tall": 200.0, "color": WHITE, "glass": DARK, "steps": [[1.0, 0.5], [0.6, 1.0]], "cap": 36.0, "roof": COPPER, "spire": 14.0, "seen": 1200}],
	["parkavenue432", 40.76167, -73.97194, 14.5, 14.5, 426.0, "skytower", {"wide": 28.5, "tall": 426.0, "color": WHITE, "seen": 1500}],
	["grandcentral", 40.7528, -73.9772, 45.7, 45.7, 32.0, "palace", {"wide": 90.0, "deep": 90.0, "tall": 32.0, "color": STONE, "roof": COPPER, "face": 200}],
	["yankeestadium", 40.82917, -73.92639, 98.4, 108.0, 40.0, "bowl", {"wide": 200.0, "long": 220.0, "tall": 40.0, "color": STONE}],
	["customhouse", 42.3591, -71.0535, 13.2, 13.2, 150.0, "skytower", {"wide": 26.0, "tall": 120.0, "color": STONE, "glass": DARK, "cap": 30.0, "roof": GREY, "seen": 1200}],
	["pruboston", 42.34716, -71.08252, 25.2, 25.2, 268.0, "skytower", {"wide": 50.0, "tall": 228.0, "color": GREY, "spire": 40.0, "seen": 1200}],
	["aoncenter", 41.88528, -87.62139, 29.8, 29.8, 346.0, "skytower", {"wide": 59.0, "tall": 346.0, "color": WHITE, "glass": DARK, "seen": 1500}],
	["soldierfield", 41.8623, -87.6167, 93.6, 117.5, 46.0, "bowl", {"wide": 190.0, "long": 240.0, "tall": 46.0, "color": STONE, "face": 0}],
	["rencen", 42.3289, -83.0397, 29.2, 29.2, 221.0, "skytower", {"wide": 58.0, "tall": 221.0, "color": GLASS, "glass": DARK, "sides": 20, "seen": 1200}],
	["terminaltower", 41.49833, -81.69389, 23.2, 23.2, 216.0, "skytower", {"wide": 46.0, "tall": 180.0, "color": SAND, "glass": DARK, "steps": [[1.0, 0.6], [0.6, 1.0]], "cap": 36.0, "roof": SAND, "seen": 1200}],
	["steeltower", 40.4413, -79.9947, 36.2, 36.2, 256.0, "skytower", {"wide": 72.0, "tall": 256.0, "color": Color(0.36, 0.26, 0.22), "glass": DARK, "seen": 1200}],
	["usbanktower", 34.051, -118.2542, 27.8, 28.2, 310.0, "skytower", {"wide": 56.0, "tall": 310.0, "color": WHITE, "sides": 18, "steps": [[1.0, 0.6], [0.88, 0.8], [0.74, 1.0]], "seen": 1500}],
	["capitolrecords", 34.10309, -118.32619, 14.2, 14.2, 73.0, "skytower", {"wide": 28.0, "tall": 46.0, "color": WHITE, "glass": DARK, "sides": 24, "spire": 27.0, "seen": 900}],
	["salesforce", 37.7899, -122.3969, 26.2, 26.2, 326.0, "skytower", {"wide": 52.0, "tall": 326.0, "color": Color(0.8, 0.86, 0.92), "sides": 16, "steps": [[1.0, 0.5], [1.0, 0.8, 0.86], [0.86, 1.0, 0.56]], "seen": 1500}],
	["sathertower", 37.87194, -122.25778, 5.8, 5.8, 94.0, "skytower", {"wide": 11.0, "tall": 80.0, "color": GREY, "glass": Color(0.56, 0.54, 0.52), "cap": 14.0, "roof": GREY, "seen": 900}],
	["reuniontower", 32.7753, -96.8089, 18.2, 18.2, 171.0, "tvtower", {"tall": 171.0, "wide": 14.0, "color": GREY, "shaft": 0.9, "pods": [[0.9, 36.0, 36.0, true]], "seen": 1200}],
	["dallasplaza", 32.7799, -96.8038, 27.2, 27.2, 281.0, "skytower", {"wide": 54.0, "tall": 281.0, "color": DARK, "glass": Color(0.25, 0.6, 0.45), "steps": [[1.0, 0.86], [0.8, 0.94], [0.55, 1.0]], "seen": 1500}],
	["houstontower", 29.76056, -95.36389, 25.2, 25.2, 305.0, "skytower", {"wide": 50.0, "tall": 305.0, "color": GREY, "seen": 1500}],
	["sanjacinto", 29.7499, -95.0807, 12.6, 12.6, 158.0, "obelisk", {"tall": 158.0, "color": STONE, "gold": true, "seen": 1200}],
	["texascapitol", 30.27472, -97.74056, 46.0, 49.1, 84.4, "domehall", {"wide": 90.0, "tall": 28.0, "dome": 28.0, "drum": 34.0, "color": Color(0.8, 0.6, 0.52), "roof": Color(0.8, 0.6, 0.52), "face": 180, "seen": 900}],
	["sanantoniotower", 29.41889, -98.48361, 16.3, 16.3, 229.0, "tvtower", {"tall": 229.0, "wide": 15.0, "color": GREY, "shaft": 0.8, "pods": [[0.8, 32.0, 22.0]], "seen": 1200}],
	["stlouiscathedral", 29.95778, -90.06361, 13.1, 28.5, 42.0, "church", {"long": 44.0, "wide": 24.0, "tall": 16.0, "color": WHITE, "roof": SLATE, "towers": 2, "top": "spire", "tower": 42.0, "face": 140}],
	["superdome", 29.95083, -90.08111, 104.0, 104.0, 82.0, "skytower", {"wide": 208.0, "tall": 82.0, "color": Color(0.8, 0.68, 0.44), "glass": Color(0.7, 0.58, 0.36), "sides": 32, "steps": [[0.86, 0.36, 1.0], [1.0, 0.6, 0.96], [0.94, 0.85, 0.7], [0.7, 1.0, 0.1]], "seen": 900}],
	["sunsphere", 35.9617, -83.9232, 11.6, 11.6, 81.0, "tvtower", {"tall": 81.0, "wide": 11.0, "color": Color(0.3, 0.5, 0.42), "shaft": 0.86, "ball": GOLD, "pods": [[0.85, 23.0, 23.0, true]], "mast": GOLD, "seen": 900}],
	["nashvilleparthenon", 36.14972, -86.81333, 17.5, 37.0, 20.0, "temple", {"wide": 31.0, "long": 70.0, "tall": 20.0, "color": SAND, "face": 90}],
	["smithtower", 47.60209, -122.3318, 19.2, 19.2, 140.0, "skytower", {"wide": 38.0, "tall": 118.0, "color": WHITE, "glass": DARK, "steps": [[1.0, 0.6], [0.4, 1.0]], "cap": 22.0, "roof": WHITE, "seen": 900}],
	["saltlaketemple", 40.77056, -111.89194, 22.9, 38.2, 64.0, "church", {"long": 57.0, "wide": 36.0, "tall": 32.0, "color": WHITE, "roof": GREY, "towers": 2, "top": "spire", "tower": 64.0, "face": 90, "seen": 900}],
	["denvercapitol", 39.73923, -104.98487, 46.0, 49.1, 72.0, "domehall", {"wide": 90.0, "tall": 26.0, "dome": 15.0, "drum": 34.0, "color": GREY, "roof": GOLD, "face": 270, "seen": 900}],
	["devilstower", 44.59056, -104.71528, 150.0, 150.0, 264.0, "stump", {"tall": 264.0, "wide": 300.0, "color": Color(0.56, 0.52, 0.46), "seen": 1200}],
	["parliamenthill", 45.42472, -75.69944, 72.7, 37.7, 92.0, "palace", {"wide": 144.0, "deep": 74.0, "tall": 28.0, "color": SAND, "roof": COPPER, "clock": 92.0, "face": 170, "seen": 900}],
	["frontenac", 46.81194, -71.205, 48.9, 29.0, 80.0, "palace", {"wide": 90.0, "deep": 50.0, "tall": 50.0, "color": BRICK, "roof": COPPER, "turrets": 4, "clock": 80.0, "face": 120, "seen": 900}],
	["montrealstadium", 45.558, -73.552, 122.3, 146.3, 52.0, "bowl", {"wide": 250.0, "long": 300.0, "tall": 52.0, "color": STONE}],
	["montrealbasilica", 45.50444, -73.55611, 28.0, 50.9, 66.0, "church", {"long": 78.0, "wide": 44.0, "tall": 32.0, "color": GREY, "roof": COPPER, "towers": 2, "top": "battlements", "tower": 66.0, "face": 300, "seen": 900}],
	["bcplace", 49.27667, -123.11194, 93.6, 112.7, 40.0, "bowl", {"wide": 190.0, "long": 230.0, "tall": 40.0, "color": WHITE}],
	["harbourcentre", 49.2846, -123.1123, 20.2, 20.2, 160.0, "skytower", {"wide": 40.0, "tall": 110.0, "color": GREY, "steps": [[1.0, 0.84], [0.3, 0.9], [0.9, 1.0]], "spire": 50.0, "seen": 1200}],
	["elcapitolio", 23.13528, -82.35944, 66.0, 69.1, 75.6, "domehall", {"wide": 130.0, "tall": 26.0, "dome": 32.0, "drum": 24.0, "color": WHITE, "roof": GOLD, "face": 90, "seen": 900}],
	["lajas", 0.8055, -77.586, 9.0, 18.3, 40.0, "church", {"long": 28.0, "wide": 16.0, "tall": 20.0, "color": WHITE, "roof": GREY, "towers": 2, "top": "spire", "tower": 40.0}],
	["quitobasilica", -0.215, -78.5074, 22.9, 79.7, 100.0, "church", {"long": 140.0, "wide": 36.0, "tall": 32.0, "color": GREY, "roof": SLATE, "towers": 2, "top": "spire", "tower": 100.0, "seen": 900}],
	["limacathedral", -12.04694, -77.02972, 28.0, 56.9, 40.0, "church", {"long": 90.0, "wide": 44.0, "tall": 20.0, "color": Color(0.95, 0.85, 0.6), "roof": GREY, "towers": 2, "top": "cupola", "tower": 40.0, "face": 215}],
	["maracana", -22.9122, -43.2303, 131.9, 151.1, 32.0, "bowl", {"wide": 270.0, "long": 310.0, "tall": 32.0, "color": WHITE}],
	["riocathedral", -22.9108, -43.1807, 53.0, 53.0, 75.0, "skytower", {"wide": 106.0, "tall": 75.0, "color": GREY, "glass": DARK, "sides": 24, "steps": [[1.0, 1.0, 0.32]], "seen": 900}],
	["edificioitalia", -23.54556, -46.64361, 20.2, 20.2, 165.0, "skytower", {"wide": 40.0, "tall": 165.0, "color": Color(0.45, 0.36, 0.3), "sides": 16, "seen": 1200}],
	["altinoarantes", -23.54583, -46.63389, 22.2, 22.2, 161.0, "skytower", {"wide": 44.0, "tall": 140.0, "color": WHITE, "glass": DARK, "steps": [[1.0, 0.6], [0.7, 0.85], [0.4, 1.0]], "spire": 21.0, "seen": 1200}],
	["teatrocolon", -34.60108, -58.38308, 29.7, 50.7, 28.0, "palace", {"wide": 58.0, "deep": 100.0, "tall": 28.0, "color": SAND, "roof": GREY}],
	["palaciosalvo", -34.90673, -56.19831, 21.2, 21.2, 98.0, "skytower", {"wide": 42.0, "tall": 86.0, "color": SAND, "glass": DARK, "steps": [[1.0, 0.5], [0.5, 1.0]], "cap": 12.0, "roof": GREY, "seen": 900}],
	["brightonpavilion", 50.82306, -0.1375, 36.4, 36.6, 32.0, "mosque", {"wide": 62.0, "dome": 18.0, "tall": 32.0, "high": 28.0, "color": STONE, "roof": STONE, "tallish": true, "minarets": 6, "face": 90}],
	["cardiffcastle", 51.4823, -3.1812, 86.2, 86.2, 34.0, "fortress", {"wide": 150.0, "deep": 150.0, "color": STONE, "plain": true}],
	["belfasthall", 54.59648, -5.93005, 41.0, 44.1, 46.8, "domehall", {"wide": 80.0, "tall": 20.0, "dome": 16.0, "drum": 14.0, "color": WHITE, "roof": COPPER, "face": 0}],
	["angelnorth", 54.9141, -1.5895, 25.4, 7.2, 20.0, "giant", {"tall": 20.0, "foot": 0.5, "sits": false, "wings": true, "color": Color(0.55, 0.3, 0.2), "face": 180}],
	["yorkminster", 53.96194, -1.08194, 26.7, 90.3, 60.0, "church", {"long": 158.0, "wide": 42.0, "tall": 34.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "battlements", "tower": 60.0, "face": 270}],
	["durham", 54.77361, -1.57611, 21.7, 80.7, 44.0, "church", {"long": 143.0, "wide": 34.0, "tall": 28.0, "color": SAND, "roof": SLATE, "towers": 2, "top": "battlements", "tower": 44.0, "face": 270}],
	["canterbury", 51.2797, 1.0831, 21.7, 89.2, 48.0, "church", {"long": 160.0, "wide": 34.0, "tall": 30.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "battlements", "tower": 48.0, "face": 270}],
	["salisbury", 51.06472, -1.7975, 22.5, 76.7, 123.0, "church", {"long": 135.0, "wide": 34.0, "tall": 32.0, "color": GREY, "roof": SLATE, "towers": 1, "top": "spire", "tower": 123.0, "face": 270, "seen": 900}],
	["stonehenge", 51.17889, -1.82611, 16.1, 16.1, 7.0, "stones", {}],
	["radcliffe", 51.7534, -1.2539, 15.2, 15.2, 42.0, "skytower", {"wide": 30.0, "tall": 34.0, "color": SAND, "glass": Color(0.6, 0.52, 0.4), "sides": 24, "steps": [[1.0, 0.6], [0.8, 0.8], [0.8, 1.0, 0.16]], "spire": 8.0}],
	["windsor", 51.4839, -0.6044, 107.8, 53.8, 34.0, "fortress", {"wide": 190.0, "deep": 90.0, "color": GREY, "face": 180}],
	["arctriomf", 41.39083, 2.18056, 15.6, 5.0, 30.0, "arch", {"wide": 30.0, "deep": 8.0, "tall": 30.0, "color": BRICK, "face": 150}],
	["campnou", 41.3808, 2.1228, 108.0, 131.9, 48.0, "bowl", {"wide": 220.0, "long": 270.0, "tall": 48.0, "color": GREY}],
	["montsaintmichel", 48.636, -1.511, 117.8, 121.0, 158.0, "abbeyrock", {"face": 180, "seen": 1200}],
	["reims", 49.25389, 4.03417, 28.0, 80.9, 81.0, "church", {"long": 138.0, "wide": 44.0, "tall": 38.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "flat", "tower": 81.0, "face": 290, "seen": 900}],
	["versailles", 48.8047, 2.1203, 90.7, 30.7, 22.0, "palace", {"wide": 180.0, "deep": 60.0, "tall": 22.0, "color": SAND, "roof": SLATE, "face": 90}],
	["chambord", 47.61611, 1.51722, 58.9, 29.0, 56.0, "palace", {"wide": 110.0, "deep": 50.0, "tall": 24.0, "color": WHITE, "roof": SLATE, "turrets": 4, "clock": 56.0, "face": 315}],
	["grandearche", 48.89278, 2.23583, 53.0, 56.2, 110.0, "frame", {"wide": 106.0, "tall": 110.0, "deep": 112.0, "thick": 19.0, "color": WHITE, "face": 116, "seen": 900}],
	["saintjacques", 48.85797, 2.34892, 8.1, 8.1, 54.0, "gothicspire", {"tall": 54.0, "color": STONE}],
	["stadefrance", 48.9244, 2.36, 127.1, 141.5, 42.0, "bowl", {"wide": 260.0, "long": 290.0, "tall": 42.0, "color": GREY}],
	["marseillebasilica", 43.2841, 5.371, 12.9, 30.4, 58.0, "church", {"long": 50.0, "wide": 20.0, "tall": 20.0, "color": WHITE, "roof": GREY, "towers": 1, "top": "cupola", "tower": 58.0, "face": 270}],
	["zytglogge", 46.94806, 7.44778, 4.9, 4.9, 54.0, "clocktower", {"tall": 54.0, "color": STONE, "wide": 11.0, "face": 90}],
	["grossmunster", 47.37014, 8.54399, 16.6, 35.0, 62.0, "church", {"long": 56.0, "wide": 26.0, "tall": 20.0, "color": STONE, "roof": TILES, "towers": 2, "top": "cupola", "tower": 62.0, "face": 270, "seen": 900}],
	["jetdeau", 46.20722, 6.15611, 31.9, 4.4, 140.0, "jet", {"tall": 140.0, "seen": 900}],
	["neuschwanstein", 47.5575, 10.74944, 23.8, 52.8, 80.0, "fairycastle", {"color": WHITE, "roof": SLATE, "face": 90, "seen": 900}],
	["allianzarena", 48.21878, 11.62475, 111.3, 126.2, 50.0, "bowl", {"wide": 227.0, "long": 258.0, "tall": 50.0, "color": WHITE}],
	["holstentor", 53.8662, 10.6797, 19.9, 12.0, 22.0, "palace", {"wide": 32.0, "deep": 16.0, "tall": 22.0, "color": BRICK, "roof": SLATE, "turrets": 4, "face": 270}],
	["hamburgmichel", 53.54833, 9.97889, 28.0, 46.9, 132.0, "church", {"long": 70.0, "wide": 44.0, "tall": 28.0, "color": BRICK, "roof": COPPER, "towers": 1, "top": "cupola", "tower": 132.0, "face": 270, "seen": 900}],
	["elbphilharmonie", 53.54139, 9.98417, 50.2, 40.2, 96.0, "skytower", {"wide": 100.0, "deep": 80.0, "tall": 96.0, "color": Color(0.72, 0.82, 0.9), "glass": Color(0.42, 0.56, 0.68), "seen": 900}],
	["ulmminster", 48.39861, 9.9925, 31.7, 74.5, 161.0, "church", {"long": 123.0, "wide": 48.0, "tall": 40.0, "color": STONE, "roof": TILES, "towers": 1, "top": "spire", "tower": 161.0, "face": 270, "seen": 1200}],
	["schonbrunn", 48.18452, 16.31187, 88.2, 28.2, 24.0, "palace", {"wide": 175.0, "deep": 55.0, "tall": 24.0, "color": Color(0.96, 0.82, 0.45), "roof": GREY, "face": 35}],
	["hohensalzburg", 47.795, 13.04722, 102.4, 48.4, 34.0, "fortress", {"wide": 180.0, "deep": 80.0, "color": WHITE, "face": 0}],
	["brugesbelfry", 51.20833, 3.22472, 5.8, 5.8, 83.0, "clocktower", {"tall": 83.0, "color": BRICK, "wide": 13.0, "seen": 900}],
	["antwerpcathedral", 51.22056, 4.40056, 34.4, 73.0, 123.0, "church", {"long": 118.0, "wide": 52.0, "tall": 34.0, "color": STONE, "roof": SLATE, "towers": 1, "top": "spire", "tower": 123.0, "face": 290, "seen": 900}],
	["rijksmuseum", 52.36, 4.8853, 68.9, 49.0, 26.0, "palace", {"wide": 130.0, "deep": 90.0, "tall": 26.0, "color": BRICK, "roof": SLATE, "turrets": 4, "face": 30}],
	["domtower", 52.09065, 5.1214, 8.1, 8.1, 112.0, "gothicspire", {"tall": 112.0, "color": SAND, "seen": 900}],
	["oslohall", 59.91176, 10.73358, 45.7, 20.7, 66.0, "palace", {"wide": 90.0, "deep": 40.0, "tall": 30.0, "color": BRICK, "roof": COPPER, "clock": 66.0, "face": 0, "seen": 900}],
	["nidaros", 63.4267, 10.3962, 25.5, 61.8, 40.0, "church", {"long": 102.0, "wide": 40.0, "tall": 28.0, "color": GREY, "roof": COPPER, "towers": 2, "top": "flat", "tower": 40.0, "face": 270}],
	["uppsala", 59.85806, 17.63333, 25.5, 69.8, 118.0, "church", {"long": 118.0, "wide": 40.0, "tall": 34.0, "color": BRICK, "roof": COPPER, "towers": 2, "top": "spire", "tower": 118.0, "face": 270, "seen": 900}],
	["wawel", 50.05389, 19.93472, 53.9, 49.0, 24.0, "palace", {"wide": 100.0, "deep": 90.0, "tall": 24.0, "color": STONE, "roof": TILES, "turrets": 4}],
	["krakowbasilica", 50.06167, 19.93917, 19.1, 48.1, 76.0, "church", {"long": 80.0, "wide": 30.0, "tall": 28.0, "color": BRICK, "roof": COPPER, "towers": 2, "top": "spire", "tower": 76.0, "face": 300, "seen": 900}],
	["zizkov", 50.08083, 14.45139, 17.3, 17.3, 216.0, "tvtower", {"tall": 216.0, "wide": 20.0, "color": STEEL, "shaft": 0.66, "pods": [[0.34, 34.0, 20.0], [0.47, 34.0, 20.0]], "seen": 1200}],
	["bratislavacastle", 48.14222, 17.1, 43.9, 39.0, 36.0, "palace", {"wide": 80.0, "deep": 70.0, "tall": 36.0, "color": WHITE, "roof": TILES, "turrets": 4, "face": 180}],
	["saintsava", 44.79806, 20.46854, 40.6, 40.9, 70.0, "mosque", {"wide": 80.0, "dome": 35.0, "tall": 70.0, "high": 44.0, "color": WHITE, "roof": COPPER, "minarets": 4, "out": 0.46, "face": 270, "seen": 900}],
	["bucharestpalace", 44.4275, 26.0875, 120.2, 100.2, 84.0, "skytower", {"wide": 240.0, "deep": 200.0, "tall": 84.0, "color": STONE, "glass": DARK, "steps": [[1.0, 0.5], [0.72, 0.78], [0.4, 1.0]], "face": 60, "seen": 900}],
	["sofiacathedral", 42.69583, 23.33296, 30.2, 30.8, 50.0, "mosque", {"wide": 60.0, "dome": 28.0, "tall": 45.0, "high": 50.0, "color": STONE, "roof": GOLD, "minarets": 2, "out": 0.4, "face": 270}],
	["spilledblood", 59.94, 30.32861, 18.0, 18.1, 56.0, "onions", {}],
	["saintisaac", 59.9341, 30.3062, 48.5, 51.6, 88.8, "domehall", {"wide": 95.0, "tall": 40.0, "dome": 26.0, "drum": 28.0, "color": GREY, "roof": GOLD, "seen": 900}],
	["peterpaul", 59.9502, 30.3164, 17.8, 37.8, 122.0, "church", {"long": 61.0, "wide": 27.0, "tall": 20.0, "color": Color(0.96, 0.85, 0.5), "roof": SLATE, "towers": 1, "top": "spire", "tower": 122.0, "face": 270, "seen": 900}],
	["ostankino", 55.81972, 37.61167, 25.0, 25.0, 540.0, "tvtower", {"tall": 540.0, "wide": 50.0, "color": GREY, "shaft": 0.72, "pods": [[0.62, 24.0, 40.0]], "seen": 1500}],
	["christsavior", 55.74444, 37.60556, 40.0, 43.1, 90.0, "domehall", {"wide": 78.0, "tall": 42.0, "dome": 30.0, "drum": 24.0, "color": WHITE, "roof": GOLD, "seen": 900}],
	["moscowuniversity", 55.70306, 37.53028, 65.2, 45.2, 240.0, "skytower", {"wide": 130.0, "deep": 90.0, "tall": 182.0, "color": SAND, "glass": DARK, "steps": [[1.0, 0.36], [0.46, 0.8], [0.26, 1.0]], "spire": 58.0, "face": 45, "seen": 1200}],
	["belemtower", 38.69167, -9.21611, 7.7, 8.7, 30.0, "palace", {"wide": 14.0, "deep": 14.0, "tall": 30.0, "color": STONE, "roof": GREY, "battlements": true, "face": 180}],
	["jeronimos", 38.69778, -9.20611, 90.7, 26.7, 22.0, "palace", {"wide": 180.0, "deep": 50.0, "tall": 22.0, "color": STONE, "roof": TILES, "battlements": true, "face": 170}],
	["clerigos", 41.14567, -8.61458, 4.9, 4.9, 75.0, "clocktower", {"tall": 75.0, "color": GREY, "wide": 11.0, "seen": 900}],
	["santiago", 42.88056, -8.54444, 25.5, 59.3, 74.0, "church", {"long": 97.0, "wide": 40.0, "tall": 28.0, "color": Color(0.66, 0.62, 0.52), "roof": TILES, "towers": 2, "top": "cupola", "tower": 74.0, "face": 270, "seen": 900}],
	["alhambra", 37.1775, -3.59, 113.2, 59.2, 34.0, "fortress", {"wide": 200.0, "deep": 100.0, "color": Color(0.8, 0.52, 0.38), "plain": true, "face": 0}],
	["torremangia", 43.31821, 11.33225, 4.1, 4.1, 87.0, "clocktower", {"tall": 87.0, "color": BRICK, "wide": 9.0, "seen": 900}],
	["asinelli", 44.4943, 11.3468, 4.8, 4.8, 97.0, "skytower", {"wide": 9.0, "tall": 97.0, "color": BRICK, "glass": Color(0.56, 0.27, 0.2), "seen": 900}],
	["sforza", 45.47, 9.17861, 90.7, 31.7, 70.0, "palace", {"wide": 180.0, "deep": 60.0, "tall": 20.0, "color": BRICK, "roof": TILES, "battlements": true, "clock": 70.0, "face": 130, "seen": 900}],
	["sansiro", 45.47806, 9.12389, 108.0, 131.9, 55.0, "bowl", {"wide": 220.0, "long": 270.0, "tall": 55.0, "color": GREY}],
	["veronaarena", 45.43889, 10.99444, 55.2, 68.6, 27.0, "bowl", {"wide": 110.0, "long": 138.0, "tall": 27.0, "color": Color(0.88, 0.72, 0.6), "glass": Color(0.55, 0.42, 0.34), "roof": Color(0.8, 0.65, 0.54)}],
	["bosco", 45.48583, 9.19028, 41.2, 13.2, 105.0, "skytower", {"wide": 26.0, "tall": 105.0, "color": GREY, "glass": Color(0.27, 0.5, 0.25), "twin": 56.0, "seen": 900}],
	["ephesus", 37.93914, 27.34075, 11.1, 5.5, 17.0, "facade", {"wide": 21.0, "tall": 17.0, "color": STONE, "face": 80}],
	["topkapi", 41.013, 28.984, 48.9, 24.0, 12.0, "palace", {"wide": 90.0, "deep": 40.0, "tall": 12.0, "color": STONE, "roof": SLATE, "turrets": 2}],
	["rumelihisari", 41.08472, 29.05611, 70.0, 97.0, 34.0, "fortress", {"wide": 120.0, "deep": 170.0, "color": STONE, "plain": true, "face": 90}],
	["ortakoy", 41.04694, 29.02694, 15.3, 15.3, 40.0, "mosque", {"wide": 26.0, "dome": 15.0, "tall": 32.0, "high": 40.0, "color": WHITE, "roof": GREY, "minarets": 2, "face": 150}],
	["istanbulsapphire", 41.085, 29.00583, 22.2, 15.2, 261.0, "skytower", {"wide": 44.0, "deep": 30.0, "tall": 238.0, "color": Color(0.62, 0.74, 0.84), "spire": 23.0, "seen": 1200}],
	["hidirlik", 36.88139, 30.70361, 12.8, 12.8, 14.0, "roundtower", {"tall": 14.0, "wide": 16.0, "color": SAND}],
	["mevlana", 37.87056, 32.50472, 7.4, 7.4, 24.1, "skytower", {"wide": 14.0, "tall": 26.0, "color": Color(0.2, 0.62, 0.58), "glass": Color(0.26, 0.7, 0.64), "sides": 16, "steps": [[1.0, 0.62], [1.06, 1.0, 0.04]]}],
	["alanyacastle", 36.53321, 31.99076, 97.0, 70.0, 34.0, "fortress", {"wide": 170.0, "deep": 120.0, "color": SAND, "plain": true}],
	["bodrumcastle", 37.03167, 27.42944, 64.6, 64.6, 34.0, "fortress", {"wide": 110.0, "deep": 110.0, "color": GREY, "plain": true}],
	["sabancimosque", 36.99139, 35.33417, 47.0, 47.2, 99.0, "mosque", {"wide": 80.0, "dome": 32.0, "tall": 54.0, "high": 99.0, "color": STONE, "roof": GREY, "minarets": 6, "face": 150, "seen": 900}],
	["izmirlift", 38.4088, 27.11749, 4.1, 4.1, 50.0, "clocktower", {"tall": 50.0, "color": BRICK, "wide": 9.0, "plain": true}],
	["petra", 30.32208, 35.45154, 13.2, 7.5, 39.0, "facade", {"wide": 25.0, "tall": 39.0, "deep": 9.0, "color": Color(0.85, 0.52, 0.38), "columns": 6}],
	["zayedmosque", 24.412, 54.474, 84.2, 84.5, 107.0, "mosque", {"wide": 130.0, "dome": 33.0, "tall": 85.0, "high": 107.0, "color": WHITE, "roof": WHITE, "tallish": true, "out": 0.6, "seen": 900}],
	["futuremuseum", 25.21912, 55.2821, 38.4, 37.0, 77.0, "eye", {"seen": 900}],
	["dubaiframe", 25.23548, 55.30034, 46.5, 6.2, 150.0, "frame", {"wide": 93.0, "tall": 150.0, "deep": 12.0, "thick": 14.0, "color": GOLD, "glass": GOLD, "seen": 1200}],
	["kuwaittowers", 29.39, 48.00306, 16.2, 16.2, 187.0, "tvtower", {"tall": 187.0, "wide": 16.0, "color": WHITE, "shaft": 0.8, "ball": Color(0.2, 0.55, 0.62), "pods": [[0.42, 32.0, 32.0, true], [0.66, 19.0, 19.0, true]], "mast": WHITE, "seen": 1200}],
	["flametowers", 40.35944, 49.82667, 53.9, 54.3, 182.0, "flames", {"seen": 1200}],
	["gureamir", 39.64833, 66.96889, 17.6, 17.7, 36.0, "mosque", {"wide": 30.0, "dome": 15.0, "tall": 36.0, "high": 32.0, "color": SAND, "roof": Color(0.2, 0.55, 0.68), "tallish": true, "minarets": 2, "face": 0}],
	["baiterek", 51.12833, 71.43056, 11.1, 11.1, 97.0, "tvtower", {"tall": 97.0, "wide": 16.0, "color": WHITE, "shaft": 0.96, "ball": GOLD, "pods": [[0.89, 22.0, 22.0, true]], "seen": 900}],
	["humayun", 28.59328, 77.25069, 24.2, 24.8, 47.0, "mosque", {"wide": 48.0, "dome": 22.0, "tall": 47.0, "high": 20.0, "color": Color(0.75, 0.4, 0.3), "roof": WHITE, "tallish": true, "out": 0.44}],
	["kolkatamemorial", 22.5449, 88.3425, 46.0, 49.1, 57.2, "domehall", {"wide": 90.0, "tall": 24.0, "dome": 24.0, "drum": 14.0, "color": WHITE, "roof": WHITE, "face": 0}],
	["mysorepalace", 12.30389, 76.65444, 39.6, 39.8, 44.0, "mosque", {"wide": 75.0, "dome": 14.0, "tall": 44.0, "high": 40.0, "color": SAND, "roof": Color(0.75, 0.3, 0.32), "tallish": true, "out": 0.48}],
	["hawamahal", 26.9239, 75.8267, 21.2, 5.5, 26.0, "facade", {"wide": 40.0, "tall": 26.0, "floors": 5, "less": 0.16, "columns": 14, "color": Color(0.86, 0.48, 0.38), "face": 90}],
	["faisalmosque", 33.72972, 73.03722, 46.0, 31.4, 40.0, "tent", {"wide": 60.0, "deep": 60.0, "face": 90}],
	["badshahi", 31.58806, 74.30944, 49.4, 49.6, 60.0, "mosque", {"wide": 84.0, "dome": 24.0, "tall": 48.0, "high": 60.0, "color": Color(0.72, 0.34, 0.27), "roof": WHITE, "tallish": true, "face": 90}],
	["boudhanath", 27.72139, 85.36194, 26.8, 26.8, 44.0, "bigstupa", {"radius": 20.0}],
	["angkorwat", 13.4125, 103.86667, 109.0, 109.0, 65.0, "templemount", {"tall": 65.0, "wide": 200.0, "color": Color(0.5, 0.48, 0.42), "face": 270, "seen": 900}],
	["thatluang", 17.97617, 102.63425, 39.8, 39.8, 45.0, "chedi", {"tall": 45.0, "wide": 64.0, "color": GOLD, "around": 12}],
	["borobudur", -7.608, 110.204, 66.3, 66.3, 35.0, "tomb", {"tall": 35.0, "wide": 118.0, "steps": 9, "color": Color(0.42, 0.42, 0.42), "face": 90}],
	["prambanan", -7.75222, 110.49167, 49.0, 49.0, 47.0, "templemount", {"tall": 47.0, "wide": 90.0, "more": true, "color": Color(0.45, 0.43, 0.4), "face": 90}],
	["birdsnest", 39.99167, 116.39056, 141.5, 160.7, 62.0, "bowl", {"wide": 290.0, "long": 330.0, "tall": 62.0, "color": Color(0.72, 0.68, 0.66), "seen": 900}],
	["tiananmen", 39.90733, 116.39108, 37.0, 22.4, 35.0, "greathall", {"wide": 66.0, "deep": 37.0, "tall": 35.0, "base": 13.0, "gate": true, "color": Color(0.72, 0.18, 0.13), "stone": Color(0.66, 0.2, 0.15), "roof": Color(0.93, 0.7, 0.2), "face": 180}],
	["forbiddencity", 39.91583, 116.39083, 35.8, 35.2, 35.0, "greathall", {"wide": 64.0, "deep": 37.0, "tall": 35.0, "base": 8.0, "color": Color(0.7, 0.18, 0.13), "roof": Color(0.93, 0.7, 0.2), "face": 180}],
	["pinganfinance", 22.5367, 114.0503, 33.2, 33.2, 590.0, "skytower", {"wide": 66.0, "tall": 550.0, "color": Color(0.68, 0.76, 0.84), "steps": [[1.0, 0.7], [1.0, 0.92, 0.7], [0.7, 1.0, 0.2]], "spire": 40.0, "seen": 1500}],
	["wildgoose", 34.21984, 108.95935, 12.5, 12.5, 64.0, "stacked", {"tall": 64.0, "wide": 25.0, "color": Color(0.72, 0.56, 0.4), "seen": 900}],
	["yellowcrane", 30.54694, 114.29694, 19.0, 27.0, 51.0, "greathall", {"wide": 34.0, "deep": 34.0, "tall": 51.0, "tiers": 5, "less": 0.1, "color": Color(0.7, 0.25, 0.15), "roof": GOLD, "face": 90}],
	["xiandrumtower", 34.26167, 108.93861, 29.1, 23.0, 36.0, "greathall", {"wide": 52.0, "deep": 38.0, "tall": 36.0, "base": 9.0, "gate": true, "color": Color(0.6, 0.22, 0.15), "stone": GREY, "roof": Color(0.3, 0.42, 0.36), "face": 180}],
	["potala", 29.65778, 91.11694, 150.7, 35.7, 110.0, "palace", {"wide": 300.0, "deep": 70.0, "tall": 70.0, "color": WHITE, "roof": Color(0.55, 0.2, 0.16), "clock": 110.0, "face": 170, "seen": 900}],
	["macauruins", 22.1975, 113.54056, 12.2, 4.3, 27.0, "facade", {"wide": 23.0, "tall": 27.0, "deep": 2.7, "floors": 4, "less": 0.1, "color": STONE, "face": 170}],
	["bigbuddha", 22.25411, 113.90514, 12.2, 12.2, 34.0, "giant", {"tall": 34.0, "color": Color(0.45, 0.42, 0.34), "face": 0}],
	["ckshall", 25.03444, 121.52167, 29.2, 29.2, 60.0, "skytower", {"wide": 58.0, "tall": 34.0, "color": WHITE, "glass": Color(0.88, 0.88, 0.86), "steps": [[1.0, 0.3], [0.78, 1.0]], "cap": 26.0, "roof": Color(0.16, 0.3, 0.6), "face": 270}],
	["gyeongbokgung", 37.57988, 126.9768, 24.6, 25.8, 28.0, "greathall", {"wide": 44.0, "deep": 32.0, "tall": 28.0, "color": Color(0.62, 0.24, 0.18), "stone": GREY, "roof": DARK, "face": 180}],
	["busantower", 35.10122, 129.03229, 8.2, 8.2, 120.0, "tvtower", {"tall": 120.0, "wide": 11.0, "color": WHITE, "shaft": 0.86, "pods": [[0.86, 16.0, 16.0]], "seen": 900}],
	["umedasky", 34.70528, 135.48972, 44.0, 20.2, 173.0, "frame", {"wide": 88.0, "tall": 173.0, "deep": 40.0, "thick": 28.0, "color": Color(0.6, 0.7, 0.78), "seen": 1200}],
	["harukas", 34.646, 135.51339, 33.2, 25.2, 300.0, "skytower", {"wide": 66.0, "deep": 50.0, "tall": 300.0, "color": Color(0.66, 0.76, 0.86), "steps": [[1.0, 0.24], [0.84, 0.6], [0.68, 1.0]], "seen": 1500}],
	["kinkakuji", 35.0395, 135.7285, 6.7, 7.2, 13.0, "greathall", {"wide": 12.0, "deep": 9.0, "tall": 13.0, "base": 1.0, "tiers": 3, "less": 0.12, "color": GOLD, "stone": GREY, "roof": Color(0.4, 0.33, 0.28), "face": 180}],
	["kiyomizu", 34.995, 135.785, 20.2, 39.6, 32.0, "greathall", {"wide": 36.0, "deep": 31.0, "tall": 32.0, "base": 13.0, "tiers": 1, "color": Color(0.5, 0.32, 0.22), "stone": Color(0.45, 0.3, 0.2), "roof": Color(0.42, 0.33, 0.27), "face": 200}],
	["matsumoto", 36.23889, 137.96917, 12.8, 12.8, 32.0, "keep", {"tiers": 5, "wide": 22.0, "color": Color(0.18, 0.18, 0.2), "roof": GREY, "face": 180}],
	["kamakura", 35.31686, 139.53572, 4.8, 4.8, 13.4, "giant", {"tall": 13.4, "color": COPPER, "stone": GREY, "face": 200}],
	["hiroshimacastle", 34.40278, 132.45917, 14.5, 14.5, 32.0, "keep", {"tiers": 5, "wide": 25.0, "color": Color(0.36, 0.26, 0.2), "roof": GREY, "face": 180}],
	["cocoon", 35.69167, 139.69694, 21.8, 22.1, 204.0, "skytower", {"wide": 44.0, "tall": 204.0, "color": WHITE, "glass": Color(0.2, 0.32, 0.46), "sides": 18, "steps": [[0.84, 0.3, 1.0], [1.0, 0.7, 0.88], [0.88, 0.92, 0.5], [0.5, 1.0, 0.1]], "seen": 1200}],
	["meijishrine", 35.67611, 139.69917, 16.8, 15.8, 18.0, "greathall", {"wide": 30.0, "deep": 22.0, "tall": 18.0, "base": 1.5, "tiers": 1, "color": Color(0.48, 0.33, 0.24), "stone": GREY, "roof": Color(0.36, 0.52, 0.46), "face": 180}],
	["shrineremembrance", -37.83056, 144.97344, 26.2, 26.2, 34.0, "tomb", {"tall": 34.0, "wide": 46.0, "steps": 5, "color": GREY, "face": 0}],
	["flindersstreet", -37.81808, 144.96681, 27.0, 30.1, 37.6, "domehall", {"wide": 52.0, "tall": 18.0, "dome": 17.0, "drum": 6.0, "color": Color(0.88, 0.7, 0.35), "roof": COPPER, "face": 45}],
	["adelaideoval", -34.91556, 138.59611, 103.2, 122.3, 40.0, "bowl", {"wide": 210.0, "long": 250.0, "tall": 40.0, "color": WHITE}],
	["beehive", -41.2784, 174.7767, 29.2, 29.2, 68.0, "skytower", {"wide": 58.0, "tall": 68.0, "color": GREY, "glass": DARK, "sides": 24, "steps": [[1.0, 0.3], [0.8, 0.8, 0.62], [0.4, 1.0]], "seen": 900}],
	["muhammadali", 30.02861, 31.25972, 32.9, 33.0, 84.0, "mosque", {"wide": 56.0, "dome": 21.0, "tall": 52.0, "high": 84.0, "color": SAND, "roof": GREY, "minarets": 2, "face": 300, "seen": 900}],
	["karnak", 25.7183, 32.6583, 27.0, 52.0, 24.0, "temple", {"wide": 50.0, "long": 100.0, "tall": 24.0, "color": SAND, "front": 6, "ruin": true, "face": 300}],
	["unionbuildings", -25.74047, 28.21202, 115.7, 26.0, 22.0, "palace", {"wide": 230.0, "deep": 40.0, "tall": 22.0, "color": SAND, "roof": TILES, "domes": 2, "face": 190}],
	["mosesmabhida", -29.829, 31.0303, 117.5, 147.6, 106.0, "bowl", {"wide": 240.0, "long": 290.0, "tall": 46.0, "color": WHITE, "arch": 106.0, "seen": 900}],
	["capetownhall", -33.92528, 18.42389, 30.7, 20.7, 60.0, "palace", {"wide": 60.0, "deep": 40.0, "tall": 22.0, "color": SAND, "roof": SLATE, "clock": 60.0, "face": 40}],
	["nairobitower", -1.28861, 36.82306, 24.0, 24.0, 105.0, "skytower", {"wide": 34.0, "tall": 105.0, "color": Color(0.68, 0.46, 0.34), "glass": DARK, "sides": 20, "steps": [[1.0, 0.9], [1.4, 1.0]], "seen": 900}],
	["dakarstatue", 14.72222, -17.495, 18.7, 18.7, 52.0, "giant", {"tall": 52.0, "sits": false, "foot": 8.0, "color": Color(0.6, 0.42, 0.28), "face": 240}],
	["algiersmemorial", 36.74583, 3.06972, 52.0, 8.0, 92.0, "bow", {"tall": 92.0, "color": GREY, "seen": 900}],
	["yamoussoukro", 6.81111, -5.29694, 66.0, 69.1, 130.0, "domehall", {"wide": 130.0, "tall": 36.0, "dome": 90.0, "drum": 22.0, "color": STONE, "roof": STONE, "seen": 900}],
]

## Everyday buildings any place can have: [half its width, half its depth, type, settings].
const KINDS := {
	"church_stone": [8.4, 22.0, "church", {"long": 36.0, "wide": 15.0, "tall": 11.0, "color": GREY, "roof": SLATE, "towers": 1, "top": "battlements"}],
	"church_white": [6.9, 18.6, "church", {"long": 26.0, "wide": 12.0, "tall": 9.0, "color": WHITE, "roof": DARK, "towers": 1, "top": "spire"}],
	"church_ochre": [10.0, 23.9, "church", {"long": 38.0, "wide": 18.0, "tall": 15.0, "color": SAND, "roof": TILES, "towers": 2, "top": "cupola"}],
	"church_baroque": [9.0, 22.3, "church", {"long": 36.0, "wide": 16.0, "tall": 14.0, "color": Color(0.95, 0.85, 0.6), "roof": COPPER, "towers": 1, "top": "cupola"}],
	"church_brick": [8.4, 21.0, "church", {"long": 34.0, "wide": 15.0, "tall": 12.0, "color": BRICK, "roof": SLATE, "towers": 1, "top": "spire"}],
	"temple_pagoda": [7.7, 10.1, "pagoda", {"tiers": 2, "wide": 11.0, "base": 3, "color": BRICK, "roof": Color(0.45, 0.28, 0.2)}],
}

## The older ones are drawn smaller than life. This is how much larger the real ones are.
const OLDER := {"eiffel": 2.85, "bigben": 1.33, "colosseum": 2.2, "pisa": 1.2, "obelisk": 2.0, "needle": 1.9, "liberty": 1.6, "galata": 1.35, "windmill": 1.3, "anitkabir": 1.5, "maidentower": 1.0, "atakule": 1.45, "castle": 1.3}
const TALL := {"eiffel": 335.0, "bigben": 98.0, "colosseum": 63.0, "pisa": 53.0, "obelisk": 170.0, "needle": 171.0, "liberty": 90.0, "galata": 65.0, "windmill": 14.0, "anitkabir": 35.0, "maidentower": 18.0, "atakule": 119.0, "castle": 40.0}
const SEEN := 420.0        ## how near most of them must be to the race, in meters

static var _all: Array[Array] = []
static var _index := {}


## Every known building: [name, latitude, longitude, half its width, half its depth, how much to enlarge its model, how far it is seen from, front or null, height].
static func all() -> Array[Array]:
	if _all.is_empty():
		for p in PLACES:
			_index[p[0]] = p
			_all.append([p[0], p[1], p[2], p[3], p[4], 1.0, float(p[7].get("seen", SEEN)), p[7].get("face"), p[5]])
		for kind: String in KINDS:
			_index[kind] = [kind, 0.0, 0.0, KINDS[kind][0], KINDS[kind][1], 0.0, KINDS[kind][2], KINDS[kind][3]]
		for m in Region.LANDMARKS:
			if m[0] in Region.LIVE or m[0] == "grandmosque":
				continue
			var more: float = OLDER.get(m[0], 1.0)
			_all.append([m[0], m[1], m[2], m[3] * more, m[3] * more, more, 900.0 if more > 1.4 else SEEN, null, TALL.get(m[0], 40.0)])
	return _all


static func has(name: String) -> bool:
	all()
	return _index.has(name) or OLDER.has(name)


## Whether it is one of the models here, which are as large as life.
static func full_size(name: String) -> bool:
	all()
	return _index.has(name)


static func size(name: String) -> Vector2:
	all()
	return Vector2(_index[name][3], _index[name][4]) if _index.has(name) else Vector2.ONE


## The church of a region's towns.
static func church(region: String) -> String:
	match Region.root(region):
		"britain", "oceania": return "church_stone"
		"nordic", "america", "pacificcoast", "hawaii": return "church_white"
		"mediterranean", "latin", "aegean", "southwest": return "church_ochre"
		"europe": return "church_baroque"
	return "church_brick"


## Whether a flat rectangle around a spot, turned this way, holds a point.
static func inside(p: Vector2, at: Vector2, half: Vector2, turn: float) -> bool:
	var q := (p - at).rotated(turn)
	return absf(q.x) < half.x and absf(q.y) < half.y


## The corners of that rectangle.
static func corners(at: Vector2, half: Vector2, turn: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + (c * half).rotated(-turn))
	return out


## Which way a front looks: the turn around the upright axis for a compass direction.
static func turn(face: float) -> float:
	var way := deg_to_rad(face)
	return atan2(sin(way), -cos(way))


## The model of a named place, or an empty one if this version of the game doesn't know it.
static func make(name: String, night: bool) -> Node3D:
	all()
	if not _index.has(name):
		return Node3D.new()
	return build(_index[name][6], _index[name][7], night)


## Any type of building with the settings given.
static func build(type: String, o: Dictionary, night: bool) -> Node3D:
	var k := Bricks.new()
	k.night = night
	match type:
		"coit": BayPieces.coit(k.p)
		"pyramid": BayPieces.pyramid(k.p)
		"twospires": BayPieces.church(k.p)
		"prison": BayPieces.prison(k.p)
		_: k.call("_" + type, o)
	for node in k.p.find_children("*", "Label3D", true, false):
		node.free()
	if o.has("scale"):
		var whole := Node3D.new()
		k.p.scale = Vector3.ONE * float(o["scale"])
		whole.add_child(k.p)
		return whole
	return k.p


## The Eiffel Tower in its real proportions, in meters times this scale.
static func eiffel(scale: float) -> Node3D:
	const IRON := Color(0.52, 0.38, 0.27)
	const LACE := Color(0.62, 0.46, 0.33)
	# Height, half the width there, and how wide each leg is.
	const SHAPE: Array[Vector3] = [Vector3(4, 60, 25), Vector3(20, 52, 22.5), Vector3(38, 43.5, 19.5), Vector3(57, 35, 17), Vector3(76, 29, 14.5), Vector3(95, 24, 12.5), Vector3(115, 19.5, 11)]
	const TOP: Array[Vector2] = [Vector2(115, 18.5), Vector2(135, 14.6), Vector2(157, 11.6), Vector2(181, 9.2), Vector2(207, 7.4), Vector2(235, 6.0), Vector2(274, 4.6)]
	var k := Bricks.new()
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			var spot := func(at: Vector3, x: int, z: int) -> Vector3:
				return Vector3(sx * (at.y - x * at.z), at.x, sz * (at.y - z * at.z))
			k.box(Vector3(31, 6, 31), Vector3(sx * 48.5, 2.0, sz * 48.5), Color(0.78, 0.72, 0.62))
			for i in SHAPE.size() - 1:
				var a := SHAPE[i]
				var b := SHAPE[i + 1]
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					k.rod(spot.call(a, c.x, c.y), spot.call(b, c.x, c.y), 1.5 - i * 0.08, IRON, 4)
				# Crosses on the two outer sides of the leg, and a bar where the next ones begin.
				for side: Array in [[0, 0, 1, 0], [0, 0, 0, 1]]:
					k.rod(spot.call(a, side[0], side[1]), spot.call(b, side[2], side[3]), 0.75, LACE, 3)
					k.rod(spot.call(a, side[2], side[3]), spot.call(b, side[0], side[1]), 0.75, LACE, 3)
					k.rod(spot.call(b, side[0], side[1]), spot.call(b, side[2], side[3]), 0.8, IRON, 3)
	for n in 4:
		var turn := Basis(Vector3.UP, n * PI / 2.0)
		# The arch under the first floor leans in with the legs.
		var arc := func(t: float, r: float) -> Vector3:
			var y := 14.0 + sin(t) * r
			return turn * Vector3(cos(t) * r, y, lerpf(56.0, 35.5, (y - 12.0) / 45.0))
		for i in 12:
			var from := PI * i / 12.0
			var to := PI * (i + 1) / 12.0
			k.rod(arc.call(from, 35.0), arc.call(to, 35.0), 1.0, LACE, 4)
			k.rod(arc.call(from, 38.5), arc.call(to, 38.5), 0.8, IRON, 3)
			k.rod(arc.call(from, 35.0), arc.call(to, 38.5), 0.5, LACE, 3)
		for i in TOP.size() - 1:
			var a := TOP[i]
			var b := TOP[i + 1]
			var corners: Array[Vector3] = [turn * Vector3(-a.y, a.x, a.y), turn * Vector3(a.y, a.x, a.y), turn * Vector3(-b.y, b.x, b.y), turn * Vector3(b.y, b.x, b.y)]
			k.rod(corners[0], corners[2], 1.35 - i * 0.08, IRON, 4)
			k.rod(corners[0], corners[3], 0.7, LACE, 3)
			k.rod(corners[1], corners[2], 0.7, LACE, 3)
			k.rod(corners[2], corners[3], 0.7, IRON, 3)
	for floor: Array in [[57.0, 73.0, 5.0], [115.0, 42.0, 4.0], [276.0, 17.0, 4.0]]:
		var wide: float = floor[1]
		k.box(Vector3(wide, floor[2], wide), Vector3(0, floor[0], 0), IRON)
		k.box(Vector3(wide + 2.0, 1.2, wide + 2.0), Vector3(0, floor[0] + floor[2] * 0.5, 0), LACE.lightened(0.12))
		k.box(Vector3(wide * 0.8, 3.6, wide * 0.8), Vector3(0, floor[0] + floor[2] * 0.5 + 2.2, 0), IRON.darkened(0.2))
	k.box(Vector3(9, 8, 9), Vector3(0, 284, 0), IRON)
	k.dome(9.0, 6.0, Vector3(0, 288, 0), LACE)
	k.tube(1.6, 0.4, 38.0, Vector3(0, 311, 0), IRON, 5)
	k.p.scale = Vector3.ONE * scale
	return k.p


## Puts models together from simple shapes.
class Bricks:
	var p := Node3D.new()
	var night := false

	func box(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.box(p, size, at, SetPieces.paint(c, glow), turn)

	func tube(low: float, high: float, tall: float, at: Vector3, c: Color, sides := 12, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.tube(p, low, high, tall, at, SetPieces.paint(c, glow), turn, sides)

	func ball(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.ball(p, size, at, SetPieces.paint(c, glow), turn)

	## A roof with its ridge along Z.
	func gable(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO) -> void:
		var mesh := PrismMesh.new()
		mesh.size = size
		mesh.material = SetPieces.paint(c, 0.12)
		SetPieces.add(p, mesh, at, turn)

	## A four-sided roof: at is the middle of its foot.
	func tent(wide: float, tall: float, at: Vector3, c: Color, top := 0.02) -> void:
		tube(wide * 0.7071, top, tall, at + Vector3(0, tall / 2.0, 0), c, 4, Vector3(0, PI / 4, 0))

	func beam(a: Vector3, b: Vector3, thick: float, c: Color, sides := 5) -> void:
		var way := (b - a).normalized()
		var basis := Basis(Quaternion(Vector3.UP, way)) if way.y > -0.999 else Basis(Vector3.RIGHT, PI)
		SetPieces.tube(p, thick, thick, a.distance_to(b), (a + b) / 2.0, SetPieces.paint(c, 0.12), basis.get_euler(), sides)

	## A beam with nothing at its ends, for lattices of hundreds.
	func rod(a: Vector3, b: Vector3, thick: float, c: Color, sides := 3) -> void:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = thick
		mesh.top_radius = thick
		mesh.height = a.distance_to(b)
		mesh.radial_segments = sides
		mesh.rings = 0
		mesh.cap_top = false
		mesh.cap_bottom = false
		mesh.material = SetPieces.paint(c, 0.12)
		SetPieces.add(p, mesh, (a + b) / 2.0, Basis(Quaternion(Vector3.UP, (b - a).normalized())).get_euler())

	## A flat strip from one point to another.
	func slab(a: Vector3, b: Vector3, wide: float, thick: float, c: Color) -> void:
		var way := (b - a).normalized()
		var side := Vector3(-way.z, 0, way.x).normalized()
		box(Vector3(wide, thick, a.distance_to(b)), (a + b) / 2.0, c, Basis(side, way.cross(side), way).orthonormalized().get_euler())

	## The upper half of a ball, on a base at this height.
	func dome(wide: float, tall: float, at: Vector3, c: Color) -> void:
		ball(Vector3(wide, tall * 2.0, wide), at, c)

	func lit(c: Color) -> Color:
		return Color(1.0, 0.82, 0.45) if night else c

	func shine() -> float:
		return 1.1 if night else 0.15

	## Windows in rows on the front and back of a block, or on all four sides.
	func windows(wide: float, deep: float, from: float, to: float, floors: int, c := DARK, step := 5.0, sides := true, mid := Vector3.ZERO) -> void:
		var tall := (to - from) / floors
		for f in floors:
			var y := from + (f + 0.5) * tall
			var n := maxi(int(wide / step), 1)
			for i in n:
				var x := (i - (n - 1) / 2.0) * wide / n
				box(Vector3(minf(step * 0.36, 2.2), tall * 0.62, deep + 0.3), mid + Vector3(x, y, 0), lit(c), Vector3.ZERO, shine())
			if sides:
				n = maxi(int(deep / step), 1)
				for i in n:
					box(Vector3(wide + 0.3, tall * 0.62, minf(step * 0.36, 2.2)), mid + Vector3(0, y, (i - (n - 1) / 2.0) * deep / n), lit(c), Vector3.ZERO, shine())

	func columns(wide: float, n: int, tall: float, at: Vector3, thick: float, c: Color) -> void:
		for i in n:
			tube(thick, thick * 0.86, tall, at + Vector3((i - (n - 1) / 2.0) * wide / maxf(n - 1, 1.0), tall / 2.0, 0), c, 8)

	func battlements(wide: float, deep: float, y: float, c: Color, step := 3.0, mid := Vector3.ZERO) -> void:
		for i in int(wide / step):
			for z: float in [-1.0, 1.0]:
				box(Vector3(step * 0.55, 1.6, 0.9), mid + Vector3((i + 0.5) * step - wide / 2.0, y + 0.8, z * (deep / 2.0 - 0.45)), c)
		for i in int(deep / step):
			for x: float in [-1.0, 1.0]:
				box(Vector3(0.9, 1.6, step * 0.55), mid + Vector3(x * (wide / 2.0 - 0.45), y + 0.8, (i + 0.5) * step - deep / 2.0), c)

	func clock(at: Vector3, r: float, turn := 0.0) -> void:
		var way := Vector3(sin(turn), 0, cos(turn))
		beam(at - way * 0.2, at + way * 0.25, r, Color(0.98, 0.96, 0.88), 16)
		box(Vector3(r * 0.14, r * 0.8, 0.2), at + way * 0.35 + Vector3(0, r * 0.35, 0), DARK, Vector3(0, turn, 0))
		box(Vector3(r * 0.6, r * 0.14, 0.2), at + way * 0.35 + Vector3(way.z, 0, -way.x) * r * 0.26, DARK, Vector3(0, turn, 0))


	func _clocktower(o: Dictionary) -> void:
		var tall: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		if o.get("style", "") == "ornate":
			for i in 3:
				tube(w * (1.15 - i * 0.1), w * (1.15 - i * 0.1), 0.5, Vector3(0, 0.25 + i * 0.5, 0), c.darkened(0.1), 8)
			for i in 4:
				var a := i * PI / 2 + PI / 4
				var at := Vector3(sin(a), 0, cos(a)) * w * 0.78
				for j in 4:
					var b := j * PI / 2
					tube(0.14, 0.14, 3.4, at + Vector3(sin(b) * 0.7, 3.1, cos(b) * 0.7), WHITE, 6)
				box(Vector3(2.0, 0.6, 2.0), at + Vector3(0, 5.0, 0), c, Vector3(0, a, 0))
				dome(2.0, 1.7, at + Vector3(0, 5.3, 0), c.darkened(0.12))
				tube(0.1, 0.02, 1.2, at + Vector3(0, 7.4, 0), GOLD, 5)
		box(Vector3(w * 0.72, tall * 0.42, w * 0.72), Vector3(0, tall * 0.21 + 1.0, 0), c)
		box(Vector3(w * 0.9, 0.6, w * 0.9), Vector3(0, tall * 0.44, 0), c.lightened(0.2))
		box(Vector3(w * 0.64, tall * 0.26, w * 0.64), Vector3(0, tall * 0.57, 0), c)
		for i in 4:
			if not o.get("plain", false):
				clock(Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * w * 0.33 + Vector3(0, tall * 0.62, 0), w * 0.2, i * PI / 2)
			box(Vector3(w * 0.2, tall * 0.2, w * 0.74), Vector3(0, tall * 0.26, 0), DARK, Vector3(0, i * PI / 2, 0))
		box(Vector3(w * 0.84, 0.6, w * 0.84), Vector3(0, tall * 0.71, 0), c.lightened(0.2))
		for i in 8:
			var a := i * TAU / 8
			tube(0.16, 0.16, tall * 0.13, Vector3(sin(a) * w * 0.28, tall * 0.78, cos(a) * w * 0.28), WHITE, 5)
		tube(w * 0.36, w * 0.36, 0.5, Vector3(0, tall * 0.85, 0), c, 10)
		dome(w * 0.62, tall * 0.08, Vector3(0, tall * 0.86, 0), c.darkened(0.15))
		tube(0.16, 0.02, tall * 0.08, Vector3(0, tall * 0.96, 0), GOLD, 5, Vector3.ZERO, 0.5)


	func _palace(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		box(Vector3(w, h + 4.0, d), Vector3(0, h / 2.0 - 2.0, 0), c)
		box(Vector3(w + 1.4, 0.9, d + 1.4), Vector3(0, h, 0), c.lightened(0.2))
		box(Vector3(w + 0.7, 0.6, d + 0.7), Vector3(0, h * 0.36, 0), c.lightened(0.15))
		windows(w * 0.94, d, h * 0.06, h * 0.94, maxi(int(h / 5.5), 2))
		if o.get("battlements", false):
			battlements(w, d, h + 0.4, c)
			for x: float in [-0.5, 0.5]:
				var at := Vector3(x * (w - 8.0), 0, d / 2.0 - 3.0)
				box(Vector3(9.0, h + 11.0, 9.0), at + Vector3(0, (h + 11.0) / 2.0 - 2.0, 0), c.darkened(0.06))
				battlements(9.4, 9.4, h + 8.8, c, 2.4, at)
				windows(9.0, 9.0, h * 0.3, h + 6.0, 3, DARK, 4.5, true, at)
		else:
			for i in 3:
				box(Vector3(w - 1.0 - i * 3.0, 1.8, d - 1.0 - i * 3.0), Vector3(0, h + 1.2 + i * 1.7, 0), roof.darkened(0.04 * i))
		for i in int(o.get("domes", 0)):
			var at := Vector3((i * 2 - 1) * w * 0.4, 0, d * 0.5 - 4.0)
			box(Vector3(9.0, h + 10.0, 9.0), at + Vector3(0, (h + 10.0) / 2.0 - 2.0, 0), c)
			windows(9.0, 9.0, h * 0.5, h + 7.0, 2, DARK, 4.5, true, at)
			box(Vector3(10.0, 0.8, 10.0), at + Vector3(0, h + 8.2, 0), c.lightened(0.2))
			tent(9.0, 6.0, at + Vector3(0, h + 8.4, 0), roof, 2.2)
			dome(4.6, 3.4, at + Vector3(0, h + 14.2, 0), roof)
			tube(0.3, 0.03, 5.0, at + Vector3(0, h + 19.6, 0), GOLD, 5, Vector3.ZERO, 0.5)
		if o.get("domes", 0) > 0:      # an entrance between them
			clock(Vector3(0, h + 3.4, d / 2.0 + 0.4), 1.8)
			box(Vector3(7.0, 6.0, 1.0), Vector3(0, h + 3.2, d / 2.0 - 0.4), c)
			box(Vector3(22.0, 0.5, 6.0), Vector3(0, 5.4, d / 2.0 + 3.0), COPPER)
			for x: float in [-10.0, -4.0, 4.0, 10.0]:
				tube(0.24, 0.24, 6.4, Vector3(x, 2.2, d / 2.0 + 5.6), DARK, 6)
		for i in int(o.get("turrets", 0)):
			var at := Vector3((i % 2 * 2 - 1) * (w / 2.0 - (0.0 if i < 2 else 11.0)), 0, d / 2.0)
			tube(3.6, 3.6, h + 9.0, at + Vector3(0, (h + 5.0) / 2.0, 0), c, 14)
			for y in 3:
				tube(3.7, 3.7, 0.4, at + Vector3(0, h * 0.36 * (y + 1), 0), c.lightened(0.15), 14)
			tube(4.0, 0.05, 7.0, at + Vector3(0, h + 10.4, 0), roof, 14)
		if o.has("crown"):
			tent(minf(w, d) * 0.62, 11.0, Vector3(0, h + 5.0, d * 0.2), roof, 7.0)
			for i in 12:
				var a := i * TAU / 12
				tube(0.35, 0.1, 3.0, Vector3(sin(a) * 6.5, h + 17.2, d * 0.2 + cos(a) * 6.5), o["crown"], 5, Vector3.ZERO, 0.5)
			box(Vector3(w * 0.8, 1.2, 0.5), Vector3(0, h - 1.4, d / 2.0 + 0.5), o["crown"], Vector3.ZERO, 0.4)
			columns(w * 0.7, 6, h * 0.5, Vector3(0, h * 0.38, d / 2.0 + 1.0), 0.9, c.lightened(0.15))
		if o.has("clock"):
			var high: float = o["clock"]
			box(Vector3(9.0, high * 0.62, 9.0), Vector3(0, high * 0.31, 0), c)
			for i in 4:
				clock(Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * 4.5 + Vector3(0, high * 0.54, 0), 3.0, i * PI / 2)
			for i in 4:
				var s := 7.6 - i * 1.4
				box(Vector3(s, high * 0.075, s), Vector3(0, high * (0.66 + i * 0.075), 0), c.darkened(0.05 * (i % 2)))
				box(Vector3(s + 1.0, 0.5, s + 1.0), Vector3(0, high * (0.695 + i * 0.075), 0), c.lightened(0.2))
			tent(2.6, high * 0.07, Vector3(0, high * 0.92, 0), roof)


	## A long church: a nave with a gabled roof, and towers at the front.
	func _church(o: Dictionary) -> void:
		var l: float = o["long"]
		var w: float = o["wide"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		var n := int(o.get("towers", 1))
		box(Vector3(w * 0.56, h + 4.0, l), Vector3(0, h / 2.0 - 2.0, 0), c)
		box(Vector3(w, h * 0.55 + 4.0, l * 0.96), Vector3(0, h * 0.275 - 2.0, 0), c.darkened(0.05))
		gable(Vector3(w * 0.62, h * 0.34, l + 0.8), Vector3(0, h * 1.17, 0), roof)
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.25, 0.8, l * 0.98), Vector3(s * w * 0.39, h * 0.6, 0), roof, Vector3(0, 0, -s * 0.32))
			for i in maxi(int(l / 9.0), 3):
				var z := (i + 0.5) * 9.0 - int(l / 9.0) * 4.5
				box(Vector3(0.7, h * 0.3, 2.0), Vector3(s * w * 0.28, h * 0.78, z), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(0.7, h * 0.32, 2.4), Vector3(s * w * 0.495, h * 0.28, z), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(1.6, h * 0.55, 1.2), Vector3(s * w * 0.51, h * 0.25, z + 4.5), c)
		if l > 45.0:      # the arms of the cross
			box(Vector3(w * 1.25, h, w * 0.5), Vector3(0, h / 2.0, -l * 0.18), c)
			gable(Vector3(w * 0.54, h * 0.32, w * 1.27), Vector3(0, h * 1.16, -l * 0.18), roof, Vector3(0, PI / 2, 0))
			for s: float in [-1.0, 1.0]:
				tube(w * 0.13, w * 0.13, 0.5, Vector3(s * w * 0.63, h * 0.66, -l * 0.18), lit(GLASS), 14, Vector3(0, 0, PI / 2), shine())
		tube(w * 0.25, w * 0.25, h * 0.9, Vector3(0, h * 0.4, -l / 2.0), c, 10)
		tube(w * 0.27, 0.1, h * 0.24, Vector3(0, h * 0.97, -l / 2.0), roof, 10)
		# The front
		var front := l / 2.0
		box(Vector3(w * 0.13, h * 0.3, 0.8), Vector3(0, h * 0.15, front + 0.2), Color(0.38, 0.24, 0.16))
		tube(w * 0.12, w * 0.12, 0.8, Vector3(0, h * 0.68, front + 0.2), lit(GLASS), 16, Vector3(PI / 2, 0, 0), shine())
		var t := w * (0.3 if n == 2 else 0.34)
		var high: float = o.get("tower", h * 1.65)
		for i in n:
			var at := Vector3(0 if n == 1 else (i * 2 - 1) * w * 0.36, 0, front - t * 0.4)
			if n == 1:
				at.x = w * 0.45 if l > 45.0 else 0.0
			_belfry(at, t, high, c, roof, o.get("top", "spire"))
		if o.has("side"):
			_belfry(Vector3(w * 0.62, 0, -l * 0.02), w * 0.36, float(o["side"]) * 0.68, c, roof, "cupola")
		if o.has("dome"):
			var r: float = float(o["dome"]) / 2.0
			var z := -l * 0.12
			tube(r * 1.06, r, h * 0.9, Vector3(0, h * 1.35, z), c, 20)
			for i in 20:
				var a := i * TAU / 20
				tube(0.7, 0.6, h * 0.6, Vector3(sin(a) * r * 1.12, h * 1.45, z + cos(a) * r * 1.12), WHITE, 6)
			tube(r * 1.2, r * 1.2, 1.2, Vector3(0, h * 1.78, z), WHITE, 20)
			dome(r * 2.0, r * 1.15, Vector3(0, h * 1.8, z), roof)
			tube(r * 0.18, r * 0.16, r * 0.5, Vector3(0, h * 1.8 + r * 1.35, z), WHITE, 8)
			dome(r * 0.36, r * 0.2, Vector3(0, h * 1.8 + r * 1.6, z), roof)
			tube(0.3, 0.05, r * 0.4, Vector3(0, h * 1.8 + r * 2.0, z), GOLD, 5, Vector3.ZERO, 0.5)

	func _belfry(at: Vector3, w: float, h: float, c: Color, roof: Color, top: String) -> void:
		box(Vector3(w, h + 4.0, w), at + Vector3(0, h / 2.0 - 2.0, 0), c)
		for y: float in [0.45, 0.72, 0.98]:
			box(Vector3(w + 0.8, 0.6, w + 0.8), at + Vector3(0, h * y, 0), c.lightened(0.16))
		for x: float in [-0.2, 0.2]:
			box(Vector3(w * 0.18, h * 0.17, w + 0.3), at + Vector3(x * w, h * 0.85, 0), DARK)
			box(Vector3(w + 0.3, h * 0.17, w * 0.18), at + Vector3(0, h * 0.85, x * w), DARK)
		match top:
			"spire":
				tube(w * 0.62, 0.05, h * 0.55, at + Vector3(0, h * 1.27, 0), roof, 8)
				for x: float in [-0.42, 0.42]:
					for z: float in [-0.42, 0.42]:
						tube(w * 0.1, 0.02, h * 0.16, at + Vector3(x * w, h * 1.08, z * w), c, 5)
			"tent": tent(w * 1.1, w * 0.8, at + Vector3(0, h, 0), roof)
			"cupola":
				tube(w * 0.46, w * 0.42, w * 0.4, at + Vector3(0, h + w * 0.2, 0), c, 8)
				dome(w * 0.92, w * 0.55, at + Vector3(0, h + w * 0.4, 0), roof)
				tube(w * 0.12, w * 0.1, w * 0.4, at + Vector3(0, h + w * 1.1, 0), c, 6)
				dome(w * 0.26, w * 0.2, at + Vector3(0, h + w * 1.28, 0), roof)
			"battlements": battlements(w, w, h, c, maxf(w / 4.0, 1.2), at)
			_: box(Vector3(w * 0.8, 0.6, w * 0.8), at + Vector3(0, h + 0.3, 0), roof)
		if top != "battlements":
			var y := h * (1.6 if top == "spire" else 1.0) + (w * 1.7 if top == "cupola" else w * 0.9 if top == "tent" else 1.4 if top == "flat" else 0.4)
			box(Vector3(0.25, 2.6, 0.25), at + Vector3(0, y, 0), GOLD, Vector3.ZERO, 0.4)
			box(Vector3(1.4, 0.25, 0.25), at + Vector3(0, y + 0.4, 0), GOLD, Vector3.ZERO, 0.4)


	## An arena under two sweeping roofs hung from masts.
	func _swoop(_o: Dictionary) -> void:
		tube(46.0, 50.0, 9.0, Vector3(0, 3.0, 0), Color(0.72, 0.7, 0.66), 28)
		for i in 28:
			var a := i * TAU / 28
			box(Vector3(6.0, 3.0, 0.5), Vector3(sin(a) * 49.6, 5.0, cos(a) * 49.6), GLASS, Vector3(0, a, 0))
		for s: float in [-1.0, 1.0]:
			beam(Vector3(s * 32.0, 0, 0), Vector3(s * 34.0, 40.0, 0), 2.0, GREY, 8)
			for i in 40:
				var a := (i / 39.0 - 0.5) * PI
				var x := sin(a)
				var foot := Vector3(x * 52.0, 8.0, s * (cos(a) * 46.0 + 3.0))
				var ridge := Vector3(x * 34.0, 15.0 + x * x * 23.0, s * 0.6)
				var mid := (foot + ridge) / 2.0 - Vector3(0, 4.0, 0)
				slab(foot, mid, 5.2, 0.8, SLATE.lightened(0.16 + 0.05 * (i % 2)))
				slab(mid, ridge, 3.6, 0.8, SLATE.lightened(0.24 + 0.05 * (i % 2)))
		for i in 12:
			var x := (i - 6) / 6.0
			var y := (i - 5) / 6.0
			beam(Vector3(x * 34.0, 16.0 + x * x * 23.0, 0), Vector3(y * 34.0, 16.0 + y * y * 23.0, 0), 1.0, WHITE)


	## A shop with a tall round tower at its corner.
	func _drum(o: Dictionary) -> void:
		var h: float = o["tall"]
		box(Vector3(19.0, h * 0.62, 17.0), Vector3(-1.0, h * 0.31, -3.0), WHITE)
		windows(17.0, 17.0, h * 0.1, h * 0.58, 5, GLASS, 4.0, true, Vector3(-1.0, 0, -3.0))
		tube(7.4, 7.4, h, Vector3(3.0, h / 2.0, 4.0), o["color"], 24)
		for i in 6:
			tube(7.5, 7.5, 0.5, Vector3(3.0, h * (0.2 + i * 0.1), 4.0), DARK, 24)
		tube(7.7, 7.7, h * 0.13, Vector3(3.0, h * 0.86, 4.0), o["band"], 24, Vector3.ZERO, 0.8)
		tube(7.6, 7.6, 1.0, Vector3(3.0, h, 4.0), WHITE, 24)


	## Three leaning towers with a ship across their tops.
	func _marina(_o: Dictionary) -> void:
		for i in 3:
			var z := (i - 1) * 100.0
			for s: float in [-1.0, 1.0]:
				beam(Vector3(s * 24.0, -2.0, z), Vector3(s * 7.0, 96.0, z), 9.0, STEEL, 4)
			for k in 5:
				var y := 8.0 + k * 9.0
				var x := 23.0 - y * 0.17
				box(Vector3(x * 2.0, 1.0, 34.0 - k), Vector3(0, y, z), WHITE)
			box(Vector3(26.0, 188.0, 38.0), Vector3(0, 94.0, z), GLASS)
			for k in 26:
				box(Vector3(26.8, 1.3, 39.0), Vector3(0, 6.0 + k * 7.0, z), WHITE)
			for s: float in [-1.0, 1.0]:
				box(Vector3(27.5, 188.0, 1.6), Vector3(0, 94.0, z + s * 19.0), STEEL)
		box(Vector3(34.0, 6.0, 300.0), Vector3(0, 193.0, 8.0), STEEL)
		tube(17.0, 17.0, 6.0, Vector3(0, 193.0, 158.0), STEEL, 16)
		tube(17.0, 17.0, 6.0, Vector3(0, 193.0, -142.0), STEEL, 16)
		box(Vector3(12.0, 0.8, 150.0), Vector3(-9.0, 196.4, 0), Color(0.2, 0.7, 0.85), Vector3.ZERO, 0.4)
		for k in 22:
			ball(Vector3(7.0, 8.0, 7.0), Vector3(8.0, 199.0, -130.0 + k * 13.0), Color(0.2, 0.5, 0.24))


	## Two round spiky roofs, like fruit that isn't allowed on trains.
	func _shells(_o: Dictionary) -> void:
		box(Vector3(140.0, 9.0, 44.0), Vector3(0, 2.5, -14.0), STONE)
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * 36.0, 5.0, 8.0)
			var turn := s * 0.25
			ball(Vector3(56.0, 52.0, 76.0), at, Color(0.66, 0.7, 0.64), Vector3(0, turn, 0))
			for i in 9:
				var up := 0.12 + i * 0.16
				var n := 22 - i * 2
				for k in n:
					var a := (k + 0.5 * (i % 2)) * TAU / n
					var way := Vector3(sin(a) * cos(up) * 28.0, sin(up) * 26.0, cos(a) * cos(up) * 38.0).rotated(Vector3.UP, turn)
					tube(2.5, 0.1, 3.4, at + way * 1.03, Color(0.86, 0.85, 0.74) if i % 2 else Color(0.76, 0.77, 0.66), 4, Basis(Quaternion(Vector3.UP, way.normalized())).get_euler())


	func _bigwheel(o: Dictionary) -> void:
		var r: float = o["radius"]
		var c: Color = o["color"]
		var mid := Vector3(0, r * 1.09, 0)
		for z: float in [-1.6, 1.6]:
			for i in 36:
				var a := i * TAU / 36
				var b := (i + 1) * TAU / 36
				beam(mid + Vector3(sin(a) * r, cos(a) * r, z), mid + Vector3(sin(b) * r, cos(b) * r, z), 0.6, c, 4)
		for i in 18:
			var a := i * TAU / 18
			beam(mid, mid + Vector3(sin(a), cos(a), 0) * r, 0.18, STEEL, 3)
		for i in 28:
			var a := i * TAU / 28
			ball(Vector3(4.6, 4.6, 7.6), mid + Vector3(sin(a) * (r + 2.6), cos(a) * (r + 2.6), 0), lit(Color(0.6, 0.78, 0.88)), Vector3.ZERO, 1.0 if night else 0.25)
		beam(mid - Vector3(0, 0, 7), mid + Vector3(0, 0, 7), 2.2, c, 12)
		for x: float in [-0.36, 0.36]:
			for z: float in [-1.0, 1.0]:
				beam(Vector3(x * r, 0, z * 14.0), mid + Vector3(0, 0, z * 5.0), 1.3, c, 8)
		box(Vector3(r * 0.8, 5.0, 16.0), Vector3(0, 1.5, 0), STEEL)
		box(Vector3(r * 0.82, 1.6, 16.4), Vector3(0, 2.6, 0), GLASS)


	func _ovalwheel(_o: Dictionary) -> void:
		var yellow := Color(0.98, 0.8, 0.12)
		box(Vector3(20.0, 30.0, 14.0), Vector3(0, 14.0, -1.0), WHITE)
		windows(18.0, 14.0, 3.0, 28.0, 6, GLASS, 4.0, true, Vector3(0, 0, -1.0))
		for s: float in [-1.0, 1.0]:
			box(Vector3(3.0, 56.0, 4.0), Vector3(s * 8.0, 48.0, 4.0), yellow, Vector3.ZERO, 0.4)
			box(Vector3(1.0, 56.0, 4.4), Vector3(s * 5.4, 48.0, 4.0), RED_TRIM, Vector3.ZERO, 0.4)
		for i in 10:
			var a := i * PI / 9 - PI / 2
			box(Vector3(3.4, 3.0, 4.0), Vector3(sin(a) * 8.0, 75.0 + cos(a) * 7.0, 4.0), yellow, Vector3(0, 0, -a), 0.4)
		for i in 14:
			box(Vector3(2.2, 2.6, 2.6), Vector3(-3.0 if i % 2 else 3.0, 26.0 + (i / 2) * 7.6, 6.2), [Color(0.9, 0.2, 0.2), Color(0.2, 0.55, 0.9), Color(0.25, 0.75, 0.4)][i % 3], Vector3.ZERO, 0.4)
		ball(Vector3(8.0, 9.0, 4.0), Vector3(0, 40.0, 7.6), Color(0.98, 0.86, 0.74))      # a jolly fisherman
		tube(4.0, 1.4, 5.0, Vector3(0, 46.0, 7.0), DARK, 10)
		for x: float in [-1.6, 1.6]:
			ball(Vector3(1.0, 1.4, 0.8), Vector3(x, 41.0, 9.4), DARK)
		box(Vector3(3.6, 0.6, 0.6), Vector3(0, 38.0, 9.5), RED_TRIM)


	const RED_TRIM := Color(0.86, 0.16, 0.16)


	## Half lion, half fish, on a wave.
	func _merlion(_o: Dictionary) -> void:
		for i in 3:
			tube(4.4 - i * 0.6, 4.0 - i * 0.6, 0.8, Vector3(0, i * 0.8, 0), Color(0.5, 0.72, 0.85), 14)
		for i in 6:
			ball(Vector3(3.0 - i * 0.16, 1.9, 2.8 - i * 0.1), Vector3(0, 2.6 + i * 0.75, -0.9 + absf(i - 2.4) * 0.32), WHITE.darkened(0.06 * (i % 2)))
		beam(Vector3(0, 2.6, -1.4), Vector3(0, 4.6, -3.2), 0.6, WHITE)
		for s: float in [-1.0, 1.0]:
			box(Vector3(1.6, 0.4, 0.9), Vector3(s * 0.7, 5.0, -3.4), WHITE, Vector3(0, 0, s * 0.5))
		var mane := Color(0.8, 0.77, 0.7)
		for r in 2:
			for i in 14:
				var a := i * TAU / 14 + r * 0.2
				var out := Vector3(sin(a), cos(a), 0)
				beam(Vector3(0, 7.5, 0.4 - r * 0.9), Vector3(0, 7.5, -0.2 - r * 1.1) + out * (2.5 - r * 0.2), 0.42, mane.darkened(0.08 * ((i + r) % 2)), 5)
		ball(Vector3(2.7, 2.9, 2.6), Vector3(0, 7.6, 0.8), WHITE)
		ball(Vector3(1.0, 0.7, 1.2), Vector3(0, 8.0, 1.9), WHITE)
		ball(Vector3(0.7, 0.44, 0.5), Vector3(0, 8.1, 2.5), DARK)
		ball(Vector3(1.5, 0.7, 1.3), Vector3(0, 7.5, 1.8), WHITE)
		ball(Vector3(0.9, 0.7, 0.8), Vector3(0, 7.0, 1.9), DARK)
		ball(Vector3(1.2, 0.4, 1.2), Vector3(0, 6.5, 1.7), WHITE)
		for s: float in [-1.0, 1.0]:
			ball(Vector3(0.36, 0.3, 0.3), Vector3(s * 0.7, 8.4, 1.8), DARK)
			beam(Vector3(s * 0.3, 8.7, 1.9), Vector3(s * 1.1, 8.9, 1.6), 0.16, mane, 4)
			ball(Vector3(0.8, 0.8, 0.4), Vector3(s * 1.5, 9.1, 0.7), WHITE)
		for i in 7:
			var u := i / 6.0
			ball(Vector3(0.7, 0.7, 1.4), Vector3(0, 6.9 - u * u * 5.6, 2.8 + u * 5.0), Color(0.75, 0.92, 1.0), Vector3(u * 0.9, 0, 0), 0.5)


	## Petals opening around a bowl.
	func _lotus(_o: Dictionary) -> void:
		tube(9.0, 13.0, 9.0, Vector3(0, 3.0, 0), GLASS, 16)
		for i in 10:
			var a := i * TAU / 10
			var tall: float = [58.0, 42.0, 34.0, 28.0, 25.0, 25.0, 28.0, 34.0, 42.0, 50.0][i]
			var foot := Vector3(sin(a), 0, cos(a))
			var tip := foot * 30.0 + Vector3(0, tall, 0)
			var turn := Basis(Quaternion(Vector3.UP, (tip - foot * 6.0 - Vector3(0, 5, 0)).normalized())).get_euler()
			ball(Vector3(14.0, tip.distance_to(foot * 6.0), 10.0), (tip + foot * 8.0) / 2.0 + Vector3(0, 2, 0), WHITE, turn)
			ball(Vector3(8.0, 1.6, 8.0), tip + foot * -1.0, GLASS, Vector3(cos(a) * 0.5, 0, -sin(a) * 0.5))


	## An iron tower with a cabin near its top.
	func _lattice(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var cabin: float = h * float(o.get("cabin", 0.6))
		var at := func(i: int, u: float) -> Vector3:
			var a := i * PI / 2 + PI / 4
			return Vector3(sin(a), 0, cos(a)) * lerpf(w * 0.7, w * 0.14, pow(u, 0.62)) + Vector3(0, u * cabin, 0)
		for k in 9:
			for i in 4:
				var a: Vector3 = at.call(i, k / 9.0)
				var b: Vector3 = at.call(i, (k + 1) / 9.0)
				var side: Vector3 = at.call(i + 1, (k + 1) / 9.0)
				beam(a, b, w * 0.045, c, 4)
				beam(a, side, w * 0.022, c, 3)
				beam(b, side, w * 0.022, c, 3)
		tube(w * 0.24, w * 0.3, h * 0.03, Vector3(0, cabin, 0), WHITE, 10)
		tube(w * 0.3, w * 0.3, h * 0.045, Vector3(0, cabin + h * 0.037, 0), lit(GLASS), 10, Vector3.ZERO, shine())
		tube(w * 0.32, w * 0.2, h * 0.02, Vector3(0, cabin + h * 0.07, 0), WHITE, 10)
		tube(w * 0.05, 0.1, h - cabin, Vector3(0, (h + cabin) / 2.0 + h * 0.06, 0), c, 5)


	## A Japanese castle: white walls under curved roofs on a stone base.
	func _keep(o: Dictionary) -> void:
		var w: float = o["wide"]
		var n: int = o["tiers"]
		tube(w * 0.82, w * 0.68, w * 0.36, Vector3(0, w * 0.14, 0), GREY, 4, Vector3(0, PI / 4, 0))
		var y := w * 0.32
		for i in n:
			var s := w * (0.86 - 0.13 * i)
			var h := w * 0.17
			box(Vector3(s, h, s * 0.9), Vector3(0, y + h / 2.0, 0), o["color"])
			windows(s, s * 0.9, y + h * 0.25, y + h * 0.75, 1, DARK, 5.0)
			_eaves(s * 1.18, h * 0.5, Vector3(0, y + h, 0), o["roof"])
			if i % 2 == 0 and i < n - 1:
				for z: float in [-1.0, 1.0]:
					gable(Vector3(s * 0.44, h * 0.6, 3.0), Vector3(0, y + h * 1.2, z * s * 0.44), o["roof"])
			y += h * 1.28
		gable(Vector3(w * 0.34, w * 0.13, w * 0.46), Vector3(0, y + w * 0.05, 0), o["roof"], Vector3(0, PI / 2, 0))
		for x: float in [-1.0, 1.0]:
			beam(Vector3(x * w * 0.21, y + w * 0.1, 0), Vector3(x * w * 0.23, y + w * 0.17, 0), 0.5, GOLD)

	func _eaves(w: float, h: float, at: Vector3, c: Color) -> void:
		tube(w * 0.7071, w * 0.5, h * 0.45, at + Vector3(0, h * 0.2, 0), c, 4, Vector3(0, PI / 4, 0))
		tube(w * 0.5, w * 0.3, h * 0.8, at + Vector3(0, h * 0.8, 0), c.darkened(0.06), 4, Vector3(0, PI / 4, 0))
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				box(Vector3(w * 0.05, h * 0.24, w * 0.05), at + Vector3(x * w, h * 0.2, z * w), c.lightened(0.12))


	func _pagoda(o: Dictionary) -> void:
		var w: float = o["wide"]
		var steps := int(o.get("base", 2))
		var y := 0.0
		for i in steps:
			var s := w * (1.4 - 0.06 * i)
			box(Vector3(s, 1.6, s), Vector3(0, y + 0.1, 0), BRICK.darkened(0.08 * (i % 2)))
			y += 0.85
		box(Vector3(w * 0.24, y, w * 0.6), Vector3(0, y / 2.0, w * 0.6), STONE, Vector3(0.25, 0, 0))
		for i in int(o["tiers"]):
			var s := w * (0.72 - 0.17 * i)
			var h := w * (0.32 - 0.03 * i)
			box(Vector3(s, h, s), Vector3(0, y + h / 2.0, 0), o["color"])
			for k in 4:
				var a := k * PI / 2
				for x: float in [-0.28, 0.0, 0.28]:
					box(Vector3(s * 0.13, h * 0.6, 0.4), Vector3(sin(a), 0, cos(a)) * s * 0.5 + Vector3(cos(a), 0, -sin(a)) * x * s + Vector3(0, y + h * 0.42, 0), lit(Color(0.3, 0.18, 0.12)), Vector3(0, a, 0), shine())
				for x: float in [-0.5, 0.5]:
					beam(Vector3(sin(a), 0, cos(a)) * s * 0.5 + Vector3(cos(a), 0, -sin(a)) * x * s + Vector3(0, y + h * 0.55, 0), Vector3(sin(a), 0, cos(a)) * s * 0.78 + Vector3(cos(a), 0, -sin(a)) * x * s * 1.3 + Vector3(0, y + h * 0.95, 0), 0.2, Color(0.5, 0.3, 0.18), 4)
			tube(s * 1.24, s * 0.4, h * 0.5, Vector3(0, y + h * 1.16, 0), o["roof"], 4, Vector3(0, PI / 4, 0))
			box(Vector3(s * 1.76, 0.25, s * 1.76), Vector3(0, y + h * 0.92, 0), GOLD.darkened(0.2), Vector3.ZERO, 0.3)
			y += h * 1.32
		tube(w * 0.06, 0.04, w * 0.24, Vector3(0, y + w * 0.1, 0), GOLD, 8, Vector3.ZERO, 0.5)


	## A gateway with one opening or three.
	func _arch(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var three: bool = o.get("bays", 1) == 3
		var gap := w * (0.24 if three else 0.33)
		var high := h * (0.54 if three else 0.56)
		if three:
			for s: float in [-1.0, 1.0]:
				box(Vector3(w * 0.13, h * 0.7 + 2.0, d), Vector3(s * w * 0.435, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.11, h * 0.7 + 2.0, d), Vector3(s * w * 0.175, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.16, h * 0.32, d), Vector3(s * w * 0.3, h * 0.54, 0), c)
				_ring(w * 0.07, h * 0.34, d, c, s * w * 0.3)
		else:
			for s: float in [-1.0, 1.0]:
				box(Vector3((w - gap) / 2.0, h * 0.7 + 2.0, d), Vector3(s * (w + gap) / 4.0, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.18, h * 0.2, 1.2), Vector3(s * (w + gap) / 4.0, h * 0.2, d / 2.0 + 0.4), c.darkened(0.1))
				box(Vector3(w * 0.18, h * 0.2, 1.2), Vector3(s * (w + gap) / 4.0, h * 0.2, -d / 2.0 - 0.4), c.darkened(0.1))
				box(Vector3(1.4, h * 0.36, d * 0.4), Vector3(s * (w / 2.0 - 0.3), h * 0.18, 0), DARK)
		box(Vector3(gap + 0.2, h * 0.7 - high, d), Vector3(0, (h * 0.7 + high) / 2.0, 0), c)
		_ring(gap / 2.0, high, d, c, 0.0)
		box(Vector3(w * 1.04, h * 0.035, d * 1.1), Vector3(0, h * 0.7, 0), c.lightened(0.18))
		box(Vector3(w, h * 0.24, d), Vector3(0, h * 0.84, 0), c)
		box(Vector3(w * 0.9, h * 0.05, d + 0.6), Vector3(0, h * 0.76, 0), c.darkened(0.1))
		box(Vector3(w * 1.04, h * 0.03, d * 1.1), Vector3(0, h * 0.965, 0), c.lightened(0.18))
		if three or o.has("crown"):
			for z: float in [-1.0, 1.0]:
				for x: float in [-0.46, -0.17, 0.17, 0.46]:
					tube(w * 0.02, w * 0.018, h * 0.56, Vector3(x * w, h * 0.4, z * (d / 2.0 + w * 0.02)), c.lightened(0.12), 8)
		if o.has("crown"):
			clock(Vector3(0, h * 0.84, d / 2.0 + 0.3), w * 0.05)
			for x: float in [-0.16, 0.0, 0.16]:
				tube(w * 0.035, w * 0.02, h * (0.24 if x == 0.0 else 0.13), Vector3(x * w, h * (1.1 if x == 0.0 else 1.04), 0), c, 8)
				ball(Vector3.ONE * w * 0.045, Vector3(x * w, h * (1.24 if x == 0.0 else 1.13), 0), c)

	## The round top of an opening.
	func _ring(r: float, y: float, d: float, c: Color, x: float) -> void:
		for i in 7:
			var a := (i / 6.0 - 0.5) * PI
			box(Vector3(r * 0.62, r * 0.34, d + 0.5), Vector3(x + sin(a) * r * 0.98, y - r * 0.9 + cos(a) * r * 0.95, 0), c.lightened(0.1), Vector3(0, 0, -a))


	## A long hall under a glass roof with a dome in the middle.
	func _glasshall(o: Dictionary) -> void:
		var w: float = o["wide"]
		var l: float = o["long"]
		var h: float = o["tall"]
		box(Vector3(w, h + 3.0, l), Vector3(0, h / 2.0 - 1.5, 0), o["color"])
		for s: float in [-1.0, 1.0]:
			for i in int(l / 7.0):
				tube(1.1, 1.0, h * 0.72, Vector3(s * (w / 2.0 + 1.2), h * 0.44, (i + 0.5) * 7.0 - l / 2.0), Color(0.93, 0.89, 0.8), 8)
		box(Vector3(w + 5.0, 1.8, l + 3.0), Vector3(0, h * 0.86, 0), Color(0.93, 0.89, 0.8))
		var glass := Color(0.62, 0.78, 0.8)
		tube(w * 0.3, w * 0.3, l * 0.94, Vector3(0, h * 0.9, 0), glass, 18, Vector3(PI / 2, 0, 0), 0.25)
		for i in 15:
			tube(w * 0.306, w * 0.306, 0.8, Vector3(0, h * 0.9, (i - 7) * l * 0.066), COPPER.darkened(0.2), 18, Vector3(PI / 2, 0, 0))
		tube(w * 0.29, w * 0.29, w * 0.98, Vector3(0, h * 0.9, 0), glass, 18, Vector3(0, 0, PI / 2), 0.25)
		dome(w * 0.62, w * 0.3, Vector3(0, h * 1.5, 0), glass)
		for i in 8:
			beam(Vector3(sin(i * TAU / 8) * w * 0.31, h * 1.5, cos(i * TAU / 8) * w * 0.31), Vector3(0, h * 1.5 + w * 0.31, 0), 0.4, COPPER.darkened(0.2), 4)
		tube(2.0, 0.1, 12.0, Vector3(0, h * 1.5 + w * 0.36, 0), COPPER, 8)
		columns(w * 0.6, 8, h * 0.72, Vector3(0, h * 0.08, l / 2.0 + 2.0), 1.4, Color(0.93, 0.89, 0.8))


	## A square hall with columns at its door and a big dome.
	func _domehall(o: Dictionary) -> void:
		var w: float = o["wide"]
		var h: float = o["tall"]
		var r: float = float(o["dome"]) / 2.0
		var drum: float = o["drum"]
		var c: Color = o["color"]
		box(Vector3(w, h + 4.0, w), Vector3(0, h / 2.0 - 2.0, 0), c)
		windows(w * 0.9, w, h * 0.08, h * 0.92, 2, DARK, 7.0)
		box(Vector3(w + 2.0, 1.2, w + 2.0), Vector3(0, h, 0), c.lightened(0.15))
		box(Vector3(w + 1.2, 1.0, w + 1.2), Vector3(0, h * 0.5, 0), c.lightened(0.15))
		columns(w * 0.4, 6, h * 0.46, Vector3(0, 0, w / 2.0 + 2.6), 1.1, c.lightened(0.15))
		columns(w * 0.34, 4, h * 0.46, Vector3(0, h * 0.52, w / 2.0 + 1.4), 1.0, c.lightened(0.15))
		box(Vector3(w * 0.46, 1.4, 5.0), Vector3(0, h * 0.49, w / 2.0 + 1.6), c.lightened(0.1))
		gable(Vector3(w * 0.44, h * 0.18, 4.0), Vector3(0, h * 1.1, w / 2.0 + 0.4), c)
		tube(r * 1.05, r * 1.0, drum, Vector3(0, h + drum / 2.0, 0), c, 24)
		for i in 16:
			var a := i * TAU / 16
			tube(r * 0.07, r * 0.06, drum * 0.66, Vector3(sin(a) * r * 1.1, h + drum * 0.4, cos(a) * r * 1.1), c.lightened(0.15), 6)
			box(Vector3(r * 0.16, drum * 0.42, 0.6), Vector3(sin(a + 0.2) * r * 1.03, h + drum * 0.42, cos(a + 0.2) * r * 1.03), lit(DARK), Vector3(0, a + 0.2, 0), shine())
		tube(r * 1.18, r * 1.18, 1.2, Vector3(0, h + drum * 0.76, 0), c.lightened(0.15), 24)
		dome(r * 2.06, r * 1.3, Vector3(0, h + drum, 0), o["roof"])
		for i in 12:
			var a := i * TAU / 12
			for k in 3:
				var u := 0.2 + k * 0.4
				var v := u + 0.4
				beam(Vector3(sin(a) * cos(u) * r * 1.05, h + drum + sin(u) * r * 1.32, cos(a) * cos(u) * r * 1.05), Vector3(sin(a) * cos(v) * r * 1.05, h + drum + sin(v) * r * 1.32, cos(a) * cos(v) * r * 1.05), r * 0.03, Color(o["roof"]).darkened(0.16), 3)
		tube(r * 0.2, r * 0.18, r * 0.6, Vector3(0, h + drum + r * 1.5, 0), c, 8)
		dome(r * 0.4, r * 0.24, Vector3(0, h + drum + r * 1.8, 0), o["roof"])
		tube(0.6, 0.05, r * 0.7, Vector3(0, h + drum + r * 2.3, 0), GOLD, 5, Vector3.ZERO, 0.5)


	func _obelisk(o: Dictionary) -> void:
		var h: float = o["tall"]
		box(Vector3(h * 0.16, h * 0.24, h * 0.16), Vector3(0, h * 0.08, 0), GREY)
		tube(h * 0.075, h * 0.05, h * 0.9, Vector3(0, h * 0.64, 0), o["color"], 4, Vector3(0, PI / 4, 0))
		tube(h * 0.05, 0.02, h * 0.08, Vector3(0, h * 1.13, 0), GOLD if o.get("gold", false) else o["color"], 4, Vector3(0, PI / 4, 0), 0.4)


	## A huge curved row of columns above steps, with chariots at both ends.
	func _colonnade(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		for i in 12:
			box(Vector3(w * (0.36 + (0.1 if i > 5 else 0.0)), h * 0.05, d * 0.075), Vector3(0, h * 0.022 * (i + 1) - h * 0.02, d * (0.5 - i * 0.06)), c.darkened(0.05 * (i % 2)))
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.3, h * 0.3, d * 0.62), Vector3(s * w * 0.35, h * 0.13, 0), c.darkened(0.03))
		box(Vector3(w, h * 0.44, d * 0.46), Vector3(0, h * 0.2, -d * 0.26), c)
		box(Vector3(w * 1.01, h * 0.02, d * 0.48), Vector3(0, h * 0.42, -d * 0.26), c.lightened(0.2))
		for i in 16:
			var x := (i / 15.0 - 0.5) * 2.0
			var z := -d * 0.3 + x * x * d * 0.1
			tube(w * 0.013, w * 0.011, h * 0.27, Vector3(x * w * 0.36, h * 0.56, z), c, 8)
			box(Vector3(w * 0.056, h * 0.1, d * 0.13), Vector3(x * w * 0.36, h * 0.73, z), c, Vector3(0, -x * 0.2, 0))
			box(Vector3(w * 0.05, h * 0.27, 0.8), Vector3(x * w * 0.36, h * 0.56, z - d * 0.07), c.darkened(0.22), Vector3(0, -x * 0.2, 0))
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * w * 0.44, h * 0.42, -d * 0.2)
			box(Vector3(w * 0.12, h * 0.37, d * 0.26), at + Vector3(0, h * 0.18, 0), c)
			for x: float in [-0.036, 0.0, 0.036]:
				tube(w * 0.012, w * 0.01, h * 0.26, at + Vector3(x * w, h * 0.15, d * 0.15), c.lightened(0.1), 8)
			gable(Vector3(w * 0.13, h * 0.06, d * 0.3), at + Vector3(0, h * 0.4, 0), c)
			for k in 4:
				ball(Vector3(1.6, 3.4, 4.6), at + Vector3((k - 1.5) * 2.0, h * 0.47, 3.0), Color(0.25, 0.32, 0.3))
			beam(at + Vector3(0, h * 0.44, -2.0), at + Vector3(0, h * 0.56, -2.0), 1.0, Color(0.25, 0.32, 0.3))
			for x: float in [-1.0, 1.0]:
				box(Vector3(4.0, 3.0, 0.4), at + Vector3(x * 2.2, h * 0.55, -2.4), Color(0.25, 0.32, 0.3), Vector3(0, 0, x * 0.5))
		box(Vector3(5.0, h * 0.2, 9.0), Vector3(0, h * 0.34, d * 0.02), c)
		ball(Vector3(3.0, 5.0, 9.0), Vector3(0, h * 0.5, d * 0.02), Color(0.3, 0.38, 0.34))      # the king on his horse
		beam(Vector3(0, h * 0.5, 3.5 + d * 0.02), Vector3(0, h * 0.57, 5.4 + d * 0.02), 0.9, Color(0.3, 0.38, 0.34))
		beam(Vector3(0, h * 0.52, d * 0.02 - 0.5), Vector3(0, h * 0.61, d * 0.02 - 0.5), 1.0, Color(0.3, 0.38, 0.34))
		for x: float in [-1.0, 1.0]:
			for z: float in [-3.0, 3.0]:
				beam(Vector3(x, h * 0.43, d * 0.02 + z), Vector3(x, h * 0.49, d * 0.02 + z), 0.45, Color(0.3, 0.38, 0.34))


	func _column(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		var r := h * 0.04
		for i in 3:
			box(Vector3(r * (5.4 - i), 0.7, r * (5.4 - i)), Vector3(0, i * 0.7, 0), c.darkened(0.06))
		box(Vector3(r * 3.0, h * 0.13, r * 3.0), Vector3(0, h * 0.1, 0), c)
		tube(r * 1.05, r * 0.92, h * 0.66, Vector3(0, h * 0.49, 0), c, 14)
		if o.get("spiral", false):
			for i in 60:
				var a := i * 0.62
				box(Vector3(r * 0.66, h * 0.012, 0.3), Vector3(sin(a) * r * 1.02, h * (0.17 + i * 0.0106), cos(a) * r * 1.02), c.darkened(0.2), Vector3(0, a, 0.1))
		box(Vector3(r * 2.7, h * 0.03, r * 2.7), Vector3(0, h * 0.83, 0), c.lightened(0.1))
		tube(r * 0.42, r * 0.3, h * 0.1, Vector3(0, h * 0.895, 0), c.darkened(0.2), 8)
		ball(Vector3.ONE * r * 0.44, Vector3(0, h * 0.96, 0), c.darkened(0.2))
		if o.get("lions", false):
			for i in 4:
				var a := i * PI / 2 + PI / 4
				var at := Vector3(sin(a), 0, cos(a)) * r * 3.6
				box(Vector3(2.4, 2.0, 4.6), at + Vector3(0, 1.0, 0), GREY, Vector3(0, a, 0))
				ball(Vector3(1.6, 1.4, 4.2), at + Vector3(0, 2.8, 0), DARK, Vector3(0, a, 0))
				ball(Vector3(1.6, 1.8, 1.6), at + Vector3(sin(a) * 1.7, 3.9, cos(a) * 1.7), DARK)


	func _gothicspire(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		for i in 4:
			var a := i * PI / 2 + PI / 4
			var way := Vector3(sin(a), 0, cos(a))
			box(Vector3(3.4, h * 0.3, 3.4), way * 8.0 + Vector3(0, h * 0.14, 0), c, Vector3(0, a, 0))
			tent(3.0, h * 0.14, way * 8.0 + Vector3(0, h * 0.29, 0), c)
			beam(way * 8.0 + Vector3(0, h * 0.24, 0), way * 3.6 + Vector3(0, h * 0.42, 0), 0.9, c)
			box(Vector3(2.2, h * 0.4, 2.2), way * 4.4 + Vector3(0, h * 0.2, 0), c, Vector3(0, a, 0))
			tent(1.8, h * 0.1, way * 4.0 + Vector3(0, h * 0.58, 0), c)
		box(Vector3(8.6, h * 0.08, 8.6), Vector3(0, h * 0.38, 0), c.lightened(0.06))
		box(Vector3(6.4, h * 0.24, 6.4), Vector3(0, h * 0.5, 0), c)
		for i in 4:
			box(Vector3(2.2, h * 0.15, 6.7), Vector3(0, h * 0.5, 0), DARK.darkened(0.4), Vector3(0, i * PI / 2, 0))
		box(Vector3(7.4, 1.0, 7.4), Vector3(0, h * 0.62, 0), c.lightened(0.06))
		box(Vector3(4.0, h * 0.13, 4.0), Vector3(0, h * 0.69, 0), c)
		box(Vector3(5.0, 0.8, 5.0), Vector3(0, h * 0.76, 0), c.lightened(0.06))
		tent(3.6, h * 0.24, Vector3(0, h * 0.76, 0), c)
		box(Vector3(2.4, 2.4, 2.4), Vector3(0, 2.4, 0), WHITE)
		ball(Vector3(2.0, 2.8, 2.2), Vector3(0, 4.6, 0), WHITE)


	func _roundtower(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r: float = float(o["wide"]) / 2.0
		var c: Color = o["color"]
		box(Vector3(r * 3.2, 7.0, r * 3.2), Vector3(0, 1.5, 0), c.darkened(0.08))
		battlements(r * 3.2, r * 3.2, 5.0, c.darkened(0.08), 1.8)
		for i in 3:
			tube(r * (1.0 - i * 0.16), r * (0.96 - i * 0.16), h * 0.34, Vector3(0, h * (0.17 + i * 0.31), 0), c, 14)
			tube(r * (1.14 - i * 0.16), r * (1.14 - i * 0.16), 0.8, Vector3(0, h * (0.34 + i * 0.31), 0), c.lightened(0.1), 14)
			for k in 4:
				box(Vector3(0.8, 2.2, r * (1.98 - i * 0.32)), Vector3(0, h * (0.2 + i * 0.3), 0), DARK, Vector3(0, k * PI / 4, 0))
		tube(0.2, 0.12, h * 0.26, Vector3(0, h * 1.1, 0), WHITE, 5)
		ball(Vector3.ONE * 1.7, Vector3(0, h * 1.16, 0), DARK)


	## Castle walls with towers around a yard.
	func _fortress(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var c: Color = o["color"]
		var spots := [Vector2(-0.5, -0.5), Vector2(0, -0.54), Vector2(0.5, -0.5), Vector2(0.54, 0), Vector2(0.46, 0.5), Vector2(0.1, 0.52), Vector2(-0.3, 0.5), Vector2(-0.54, 0.1)]
		for i in spots.size():
			var a := Vector3(spots[i].x * w, 0, spots[i].y * d)
			var next: Vector2 = spots[(i + 1) % spots.size()]
			var b := Vector3(next.x * w, 0, next.y * d)
			var tall := 13.0 + 4.0 * (i % 3)
			box(Vector3(10.0, tall + 14.0, 10.0), a + Vector3(0, tall / 2.0 - 7.0, 0), c)
			battlements(10.4, 10.4, tall, c, 2.6, a)
			var turn := atan2(-(b.z - a.z), b.x - a.x)
			var long := a.distance_to(b)
			box(Vector3(long, 24.0, 3.0), (a + b) / 2.0 + Vector3(0, -2.0, 0), c.darkened(0.06), Vector3(0, turn, 0))
			for k in int(long / 3.4):
				box(Vector3(1.8, 1.5, 3.0), a.lerp(b, (k + 0.5) / int(long / 3.4)) + Vector3(0, 10.7, 0), c.darkened(0.06), Vector3(0, turn, 0))
		if o.get("plain", false):
			box(Vector3(w * 0.22, 26.0, d * 0.2), Vector3(-w * 0.12, 11.0, -d * 0.14), c)
			battlements(w * 0.22, d * 0.2, 24.0, c, 2.8, Vector3(-w * 0.12, 0, -d * 0.14))
		else:
			for b: Array in [[-0.2, -0.16, 0.34, 0.2, 21.0], [0.2, -0.2, 0.2, 0.3, 26.0], [0.12, 0.2, 0.36, 0.18, 17.0]]:
				var at := Vector3(b[0] * w, 0, b[1] * d)
				box(Vector3(b[2] * w, b[4], b[3] * d), at + Vector3(0, b[4] / 2.0, 0), c)
				windows(b[2] * w, b[3] * d, 6.0, b[4] - 1.0, 3, DARK, 5.0, true, at)
				gable(Vector3(b[3] * d + 1.0, 7.0, b[2] * w + 1.0), at + Vector3(0, b[4] + 3.5, 0), SLATE, Vector3(0, PI / 2, 0))
			tube(16.0, 16.0, 19.0, Vector3(w * 0.36, 6.0, d * 0.3), c, 18)      # the round battery
		tube(0.25, 0.16, 16.0, Vector3(0, 32.0, -d * 0.16), WHITE, 5)


	## A long ring of walls with towers close together, and a smaller one higher up inside.
	func _citadel(o: Dictionary) -> void:
		var c: Color = o["color"]
		for ring: Array in [[1.0, 26, 15.0, 0.0], [0.45, 12, 27.0, -0.1]]:
			var w: float = o["wide"] * 0.5 * ring[0]
			var d: float = o["deep"] * 0.5 * ring[0]
			var n: int = ring[1]
			var tall: float = ring[2]
			var spots := PackedVector3Array()
			for i in n:
				var a := i * TAU / n
				# Rounder than a box, squarer than an egg.
				var far := pow(pow(absf(cos(a)), 3.0) + pow(absf(sin(a)), 3.0), -1.0 / 3.0)
				spots.append(Vector3(cos(a) * far * w, 0, sin(a) * far * d + o["deep"] * ring[3]))
			for i in n:
				var a := spots[i]
				var b := spots[(i + 1) % n]
				var high := tall + 4.0 + 1.5 * (i % 3)
				var tone := c.darkened(0.05 * (i % 2))
				tube(4.6, 4.0, high + 16.0, a + Vector3(0, high / 2.0 - 8.0, 0), tone, 5, Vector3(0, atan2(a.x, a.z), 0))
				tube(4.7, 4.7, 1.8, a + Vector3(0, high, 0), tone.lightened(0.12), 5, Vector3(0, atan2(a.x, a.z), 0))
				var turn := atan2(-(b.z - a.z), b.x - a.x)
				var long := a.distance_to(b)
				box(Vector3(long, tall + 16.0, 2.6), (a + b) / 2.0 + Vector3(0, tall / 2.0 - 8.0, 0), c.darkened(0.12), Vector3(0, turn, 0))
				for k in int(long / 4.0):
					box(Vector3(2.0, 1.6, 2.6), a.lerp(b, (k + 0.5) / int(long / 4.0)) + Vector3(0, tall + 0.7, 0), c.darkened(0.06), Vector3(0, turn, 0))
		var top := Vector3(0, 0, -o["deep"] * 0.1)
		box(Vector3(16, 34, 14), top + Vector3(0, 17, 0), c.lightened(0.05))
		battlements(16.0, 14.0, 34.0, c, 2.8, top)
		tube(0.35, 0.22, 16.0, top + Vector3(0, 42, 0), WHITE, 5)
		var red := Color(0.89, 0.04, 0.09)
		box(Vector3(10.5, 7.0, 0.2), top + Vector3(5.4, 46.3, 0), red, Vector3.ZERO, 0.4)
		tube(2.0, 2.0, 0.34, top + Vector3(4.0, 46.3, 0), WHITE, 16, Vector3(PI / 2, 0, 0), 0.4)
		tube(1.6, 1.6, 0.42, top + Vector3(4.6, 46.3, 0), red, 16, Vector3(PI / 2, 0, 0), 0.4)


	## A white roof stretched over masts.
	func _tent(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		tube(0.5, 0.5, 6.0, Vector3(0, 2.0, 0), GLASS, 24)
		var base: MeshInstance3D = p.get_child(p.get_child_count() - 1)
		base.scale = Vector3(w * 0.9, 1, d * 0.9)
		for i in 5:
			var x := (i - 2) * w * 0.2
			var s := 1.0 - absf(i - 2) * 0.13
			tube(d * 0.52 * s, d * 0.1, 8.0, Vector3(x, 8.6, 0), WHITE, 10, Vector3.ZERO, 0.25)
			tube(d * 0.1, 0.3, 6.0, Vector3(x, 15.4, 0), WHITE, 10, Vector3.ZERO, 0.25)
			for z: float in [-1.0, 1.0]:
				beam(Vector3(x, 0, z * d * 0.52), Vector3(x, 21.0, z * d * 0.16), 0.35, STEEL)


	func _gate(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.27, h * 0.3 + 3.0, w), Vector3(s * w * 0.365, h * 0.15 - 1.5, 0), c)
		box(Vector3(w, h * 0.38, w), Vector3(0, h * 0.44, 0), c)
		_ring(w * 0.23, h * 0.27, w, c, 0.0)
		for y: float in [0.3, 0.45, 0.63]:
			box(Vector3(w + 0.8, 0.5, w + 0.8), Vector3(0, h * y, 0), c.lightened(0.2))
		windows(w * 0.9, w, h * 0.32, h * 0.62, 2, SAND, 3.4)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				box(Vector3(w * 0.18, h * 0.12, w * 0.18), Vector3(x * w, h * 0.66, z * w), c)
				tent(w * 0.2, h * 0.17, Vector3(x * w, h * 0.72, z * w), o["roof"])
		gable(Vector3(w * 0.92, h * 0.34, w * 0.8), Vector3(0, h * 0.8, 0), o["roof"])
		for z: float in [-0.36, 0.36]:
			tube(0.14, 0.03, h * 0.09, Vector3(0, h * 1.0, z * w), GOLD, 5, Vector3.ZERO, 0.5)


	## Two towers that hold on to each other: one of stone, one of glass with a narrow waist.
	func _dancers(_o: Dictionary) -> void:
		box(Vector3(20.0, 25.0, 18.0), Vector3(-4.0, 11.0, -3.0), Color(0.86, 0.82, 0.74))
		for f in 6:
			for i in 5:
				box(Vector3(1.9, 2.2, 0.7), Vector3(-11.6 + i * 3.7, 3.4 + f * 3.8 + sin(i * 1.3 + f) * 0.5, 6.1), lit(DARK), Vector3.ZERO, shine())
		tube(5.0, 6.4, 26.0, Vector3(-9.0, 13.0, 5.0), Color(0.9, 0.86, 0.78), 14)
		for f in 5:
			for i in 7:
				var a := (i - 3) * 0.44
				box(Vector3(1.5, 2.2, 0.8), Vector3(-9.0 + sin(a) * (5.5 + f * 0.2), 5.0 + f * 4.6, 5.0 + cos(a) * (5.4 + f * 0.2)), lit(DARK), Vector3(0, a, 0), shine())
		for i in 11:      # Fred's hair
			var a := i * TAU / 11
			beam(Vector3(-9.0, 27.0, 5.0) + Vector3(sin(a), 0.4, cos(a)) * 4.0, Vector3(-9.0, 30.0, 5.0) + Vector3(sin(a + 0.8), 0.2 * (i % 3), cos(a + 0.8)) * 5.0, 0.3, DARK, 4)
		for f in 8:
			var r := 3.2 + absf(f - 3.4) * 0.72
			var next := 3.2 + absf(f - 2.4) * 0.72
			tube(r, next, 3.2, Vector3(5.0 - f * 0.34, 3.6 + f * 3.2, 5.0), Color(0.5, 0.72, 0.8), 14, Vector3.ZERO, 0.25)
			tube(r + 0.25, r + 0.25, 0.35, Vector3(5.0 - f * 0.34, 2.0 + f * 3.2, 5.0), WHITE, 14)
		for i in 5:
			beam(Vector3(1.0 + i * 2.2, -1.0, 9.0), Vector3(2.8 + i * 1.1, 3.2, 7.0), 0.4, GREY, 6)


	## A church front that climbs in steps like pillars of lava.
	func _organ(_o: Dictionary) -> void:
		var c := Color(0.82, 0.8, 0.75)
		box(Vector3(9.0, 60.0, 9.0), Vector3(0, 28.0, 24.0), c)
		box(Vector3(6.0, 6.0, 6.0), Vector3(0, 61.0, 24.0), c)
		tent(6.0, 8.0, Vector3(0, 64.0, 24.0), c.darkened(0.1))
		box(Vector3(0.4, 5.0, 0.4), Vector3(0, 73.5, 24.0), GOLD, Vector3.ZERO, 0.4)
		box(Vector3(2.4, 0.4, 0.4), Vector3(0, 74.4, 24.0), GOLD, Vector3.ZERO, 0.4)
		for s: float in [-1.0, 1.0]:
			for i in 11:
				var tall := 50.0 * pow(1.0 - i / 12.0, 1.7) + 4.0
				box(Vector3(1.5, tall + 3.0, 3.4), Vector3(s * (4.6 + i * 1.3), tall / 2.0 - 1.5, 27.0 - i * 0.7), c.darkened(0.06 * (i % 2)))
		for x: float in [-2.6, 0.0, 2.6]:
			box(Vector3(1.0, 34.0, 0.4), Vector3(x, 30.0, 28.7), DARK)
		box(Vector3(5.0, 9.0, 0.6), Vector3(0, 4.0, 28.8), Color(0.42, 0.28, 0.18))
		clock(Vector3(0, 53.0, 28.6), 2.4)
		box(Vector3(18.0, 20.0, 46.0), Vector3(0, 9.0, -2.0), c)
		gable(Vector3(19.0, 11.0, 47.0), Vector3(0, 24.5, -2.0), Color(0.5, 0.52, 0.5))
		for s: float in [-1.0, 1.0]:
			for i in 8:
				box(Vector3(0.8, 13.0, 1.8), Vector3(s * 9.0, 11.0, -21.0 + i * 5.4), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(2.0, 17.0, 1.0), Vector3(s * 9.8, 7.0, -18.4 + i * 5.4), c)
		tube(9.4, 9.4, 21.0, Vector3(0, 9.0, -25.0), c, 14)
		dome(18.8, 11.0, Vector3(0, 19.4, -25.0), c.darkened(0.08))


	## Slanted blocks of glass in six-sided pieces.
	func _honeycomb(_o: Dictionary) -> void:
		var dark := Color(0.13, 0.19, 0.26)
		box(Vector3(52.0, 44.0, 50.0), Vector3(-14.0, 19.0, 0), dark, Vector3(0, 0.12, 0.06))
		box(Vector3(46.0, 36.0, 44.0), Vector3(20.0, 15.0, -4.0), dark, Vector3(0, -0.2, -0.05))
		for r in 9:
			for i in 17:
				var x := -38.0 + i * 4.6 + (r % 2) * 2.3
				if x > 10.0 and r > 6:
					continue
				var front := Vector3(x, 3.0 + r * 4.3, 26.6 if x < 11.0 else 20.2)
				var c: Color = [Color(0.35, 0.6, 0.72), Color(0.24, 0.42, 0.56), Color(0.52, 0.76, 0.78), Color(0.86, 0.66, 0.3), Color(0.3, 0.5, 0.66)][(i * 7 + r * 3) % 5]
				tube(2.3, 2.3, 1.2, front, c, 6, Vector3(PI / 2, 0, 0), 1.2 if night else 0.3)


	## A mirrored dome resting on round tanks.
	func _pearl(_o: Dictionary) -> void:
		for i in 6:
			var a := i * TAU / 6
			tube(9.6, 9.6, 18.0, Vector3(sin(a) * 19.0, 7.0, cos(a) * 19.0), Color(0.78, 0.8, 0.8), 18)
			tube(9.8, 9.8, 0.8, Vector3(sin(a) * 19.0, 16.0, cos(a) * 19.0), WHITE, 18)
		tube(20.0, 20.0, 3.0, Vector3(0, 17.4, 0), DARK, 24)
		dome(38.0, 17.0, Vector3(0, 18.6, 0), Color(0.5, 0.68, 0.8))
		for i in 12:
			var a := i * TAU / 12
			for k in 3:
				var u := k * 0.45
				var v := u + 0.45
				beam(Vector3(sin(a) * cos(u) * 19.2, 18.6 + sin(u) * 17.2, cos(a) * cos(u) * 19.2), Vector3(sin(a) * cos(v) * 19.2, 18.6 + sin(v) * 17.2, cos(a) * cos(v) * 19.2), 0.3, WHITE, 3)


	func _bigstupa(o: Dictionary) -> void:
		var r: float = o["radius"]
		for i in 3:
			tube(r * (1.34 - i * 0.12), r * (1.3 - i * 0.12), r * 0.16, Vector3(0, r * (0.02 + i * 0.14), 0), WHITE.darkened(0.05 * (i % 2)), 24)
		dome(r * 2.0, r * 0.78, Vector3(0, r * 0.3, 0), WHITE)
		tube(r * 1.0, r * 0.98, r * 0.06, Vector3(0, r * 0.4, 0), GOLD, 24)
		box(Vector3.ONE * r * 0.46, Vector3(0, r * 1.26, 0), GOLD, Vector3.ZERO, 0.3)
		for k in 4:
			var a := k * PI / 2
			var way := Vector3(sin(a), 0, cos(a))
			var side := Vector3(cos(a), 0, -sin(a))
			for s: float in [-1.0, 1.0]:
				box(Vector3(r * 0.15, r * 0.075, 0.2), way * r * 0.235 + side * s * r * 0.11 + Vector3(0, r * 1.3, 0), WHITE, Vector3(0, a, 0))
				box(Vector3(r * 0.06, r * 0.075, 0.3), way * r * 0.238 + side * s * r * 0.11 + Vector3(0, r * 1.3, 0), Color(0.1, 0.25, 0.6), Vector3(0, a, 0))
				box(Vector3(r * 0.18, r * 0.03, 0.25), way * r * 0.235 + side * s * r * 0.11 + Vector3(0, r * 1.37, 0), DARK, Vector3(0, a, s * 0.15))
			box(Vector3(r * 0.035, r * 0.12, 0.3), way * r * 0.236 + Vector3(0, r * 1.2, 0), Color(0.1, 0.25, 0.6), Vector3(0, a, 0))
			gable(Vector3(r * 0.5, r * 0.3, 0.5), way * r * 0.24 + Vector3(0, r * 1.62, 0), GOLD, Vector3(0, a, 0))
		for k in 13:
			tube(r * (0.26 - k * 0.015), r * (0.24 - k * 0.015), r * 0.06, Vector3(0, r * (1.54 + k * 0.075), 0), GOLD, 14, Vector3.ZERO, 0.35)
		tube(r * 0.14, r * 0.14, r * 0.04, Vector3(0, r * 2.6, 0), GOLD, 14, Vector3.ZERO, 0.5)
		tube(r * 0.04, 0.02, r * 0.24, Vector3(0, r * 2.72, 0), GOLD, 6, Vector3.ZERO, 0.5)
		var flags: Array[Color] = [Color(0.2, 0.4, 0.85), WHITE, Color(0.86, 0.14, 0.14), Color(0.25, 0.65, 0.3), GOLD]
		for i in 8:
			var a := i * TAU / 8 + 0.2
			for k in 16:
				var u := (k + 0.5) / 16.0
				box(Vector3(r * 0.07, r * 0.055, 0.06), Vector3(sin(a) * u * r * 1.35, r * (2.5 - u * 2.3 - sin(u * PI) * 0.14), cos(a) * u * r * 1.35), flags[k % 5], Vector3(0, a + PI / 2, 0), 0.3)


	func _minaret(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r: float = float(o["wide"]) / 2.0
		var c: Color = o["color"]
		tube(r * 1.3, r * 1.2, 3.0, Vector3(0, 0.5, 0), GREY, 12)
		tube(r, r * 0.7, h * 0.8, Vector3(0, h * 0.4, 0), c, 14)
		for i in 9:
			var a := i * 0.9
			box(Vector3(1.0, 2.4, 0.5), Vector3(sin(a), 0, cos(a)) * r * (0.98 - i * 0.032) + Vector3(0, h * (0.06 + i * 0.08), 0), DARK, Vector3(0, a, 0))
		tube(r * 0.95, r * 0.95, 1.2, Vector3(0, h * 0.8, 0), c, 14)
		tube(r * 0.56, r * 0.5, h * 0.08, Vector3(0, h * 0.85, 0), c, 12)
		dome(r * 1.1, r * 0.6, Vector3(0, h * 0.89, 0), COPPER)
		tube(r * 0.12, 0.03, h * 0.09, Vector3(0, h * 0.96, 0), GOLD, 6, Vector3.ZERO, 0.5)


	## An iron lift up to a walkway.
	func _lift(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c := Color(0.4, 0.38, 0.36)
		for x: float in [-3.6, 3.6]:
			for z: float in [-3.6, 3.6]:
				box(Vector3(0.9, h, 0.9), Vector3(x, h / 2.0, z), c)
		for i in 7:
			var y := h * (i + 1) / 7.0
			box(Vector3(8.4, 0.7, 8.4), Vector3(0, y, 0), c.lightened(0.1))
			for k in 4:
				var a := k * PI / 2
				for x: float in [-1.8, 0.0, 1.8]:
					box(Vector3(0.3, h / 7.0, 0.3), Vector3(sin(a), 0, cos(a)) * 3.8 + Vector3(cos(a), 0, -sin(a)) * x + Vector3(0, y - h / 14.0, 0), c)
				tube(1.6, 1.6, 0.3, Vector3(sin(a), 0, cos(a)) * 3.9 + Vector3(0, y - 1.9, 0), c.lightened(0.06), 12, Vector3(PI / 2, a, 0) if k % 2 == 0 else Vector3(PI / 2, 0, PI / 2))
		box(Vector3(5.4, h * 0.96, 5.4), Vector3(0, h * 0.48, 0), Color(0.55, 0.42, 0.3))
		box(Vector3(11.0, 0.8, 11.0), Vector3(0, h, 0), c)
		battlements(11.0, 11.0, h + 0.3, c.lightened(0.1), 1.2)
		tube(3.0, 3.0, 4.0, Vector3(0, h + 2.4, 0), c, 8)
		tube(3.8, 0.4, 2.4, Vector3(0, h + 5.6, 0), COPPER, 8)


	## Eight big arches under a dome.
	func _rotunda(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r := h * 0.36
		var c: Color = o["color"]
		for i in 8:
			var a := i * TAU / 8 + PI / 8
			var way := Vector3(sin(a), 0, cos(a))
			box(Vector3(r * 0.3, h * 0.52, r * 0.3), way * r + Vector3(0, h * 0.25, 0), c, Vector3(0, a, 0))
			for s: float in [-1.0, 1.0]:
				tube(r * 0.07, r * 0.06, h * 0.42, way * r * 1.2 + Vector3(way.z, 0, -way.x) * s * r * 0.13 + Vector3(0, h * 0.23, 0), c.lightened(0.15), 8)
			box(Vector3(r * 0.42, r * 0.1, r * 0.42), way * r * 1.12 + Vector3(0, h * 0.46, 0), c.lightened(0.15), Vector3(0, a, 0))
			var b := i * TAU / 8
			var out := Vector3(sin(b), 0, cos(b)) * r * 0.94
			box(Vector3(r * 0.66, h * 0.1, r * 0.26), out + Vector3(0, h * 0.47, 0), c, Vector3(0, b, 0))
		tube(r * 1.16, r * 1.16, h * 0.04, Vector3(0, h * 0.53, 0), c.lightened(0.15), 8, Vector3(0, PI / 8, 0))
		tube(r * 1.04, r * 1.0, h * 0.13, Vector3(0, h * 0.61, 0), c, 8, Vector3(0, PI / 8, 0))
		tube(r * 1.06, r * 1.06, h * 0.03, Vector3(0, h * 0.68, 0), c.lightened(0.15), 8, Vector3(0, PI / 8, 0))
		dome(r * 1.94, h * 0.28, Vector3(0, h * 0.69, 0), Color(0.86, 0.56, 0.38))


	## A very tall figure with open arms.
	func _openarms(_o: Dictionary) -> void:
		var c := Color(0.86, 0.87, 0.84)
		box(Vector3(11.0, 6.0, 11.0), Vector3(0, 0, 0), GREY)
		box(Vector3(6.4, 8.0, 6.4), Vector3(0, 4.0, 0), DARK)
		tube(4.0, 2.7, 19.0, Vector3(0, 17.5, 0), c, 12)
		for i in 7:
			var a := (i - 3) * 0.42
			beam(Vector3(sin(a) * 3.8, 8.4, cos(a) * 3.8), Vector3(sin(a) * 2.7, 25.0, cos(a) * 2.7), 0.4, c.darkened(0.08), 5)
		ball(Vector3(7.0, 6.4, 5.0), Vector3(0, 27.6, 0), c)
		for s: float in [-1.0, 1.0]:
			beam(Vector3(s * 2.0, 29.6, 0), Vector3(s * 12.4, 29.4, 0), 1.25, c, 8)
			beam(Vector3(s * 2.0, 27.8, 0), Vector3(s * 9.8, 27.9, 0), 1.3, c.darkened(0.04), 8)
			ball(Vector3(2.8, 1.0, 1.5), Vector3(s * 13.8, 29.4, 0), c)
		tube(0.9, 0.9, 2.0, Vector3(0, 31.4, 0), c, 8)
		ball(Vector3(2.8, 3.7, 3.0), Vector3(0, 33.8, 0.3), c)
		ball(Vector3(3.3, 3.8, 2.6), Vector3(0, 33.4, -0.4), c.darkened(0.08))


	## A high-rise. Its steps are [how wide, up to where, how wide there if it tapers], as parts of the whole.
	func _skytower(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var d: float = o.get("deep", w)
		var c: Color = o["color"]
		var glass: Color = o.get("glass", GLASS)
		var sides := int(o.get("sides", 0))
		var apart: float = o.get("twin", 0.0)
		var last := 1.0
		for x: float in [-apart / 2.0, apart / 2.0] if apart > 0.0 else [0.0]:
			var y := 0.0
			for s: Array in o.get("steps", [[1.0, 1.0]]):
				var to: float = h * s[1]
				var low: float = s[0]
				last = s[2] if s.size() > 2 else low
				var straight := sides == 0 and is_equal_approx(low, last)
				var part := func(from: float, tall: float, more: float, tone: Color, glow: float) -> void:
					var one := lerpf(low, last, (from - y) / (to - y))
					var two := lerpf(low, last, (from + tall - y) / (to - y))
					var at := Vector3(x, from + tall / 2.0, 0)
					if straight:
						box(Vector3(w * one + more, tall, d * one + more), at, tone, Vector3.ZERO, glow)
					elif sides == 0:
						tube((w * one + more) * 0.7071, (w * two + more) * 0.7071, tall, at, tone, 4, Vector3(0, PI / 4, 0), glow)
					else:
						tube((w * one + more) / 2.0, (w * two + more) / 2.0, tall, at, tone, sides, Vector3.ZERO, glow)
				part.call(y, to - y, 0.0, c, 0.12)
				var many := maxi(int((to - y) / 11.0), 1)
				var each := (to - y) / many
				for i in many:
					part.call(y + each * (i + 0.28), each * 0.55, 0.5, lit(glass) if (i * 7 + int(x)) % 3 else glass, shine() if (i * 7 + int(x)) % 3 else 0.15)
				y = to
			if o.has("eye"):
				# An opening near the top, under a beam.
				var eye: float = o["eye"]
				for z: float in [-1.0, 1.0]:
					box(Vector3(w * last * 0.24, eye, d * last), Vector3(x + z * w * last * 0.38, h + eye / 2.0, 0), c)
				box(Vector3(w * last, eye * 0.16, d * last), Vector3(x, h + eye * 0.92, 0), c)
			if o.has("cap"):
				tent(w * last, o["cap"], Vector3(x, h, 0), o.get("roof", c))
			if o.has("spire"):
				tube(w * 0.045, 0.2, o["spire"], Vector3(x, h + float(o["spire"]) / 2.0 + float(o.get("cap", 0.0)) * 0.7, 0), STEEL, 6)
		if apart > 0.0 and o.has("bridge"):
			box(Vector3(apart - w * 0.7, 6.0, 6.0), Vector3(0, h * float(o["bridge"]), 0), STEEL)


	## A slender tower with cabins: [how far up, how wide, how high it is, whether it's a ball].
	func _tvtower(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var shaft: float = h * float(o.get("shaft", 0.72))
		tube(w * 0.5, w * 0.26, shaft, Vector3(0, shaft / 2.0, 0), c, 12)
		if o.get("legs", false):
			for i in 3:
				var a := TAU * i / 3.0
				beam(Vector3(sin(a) * w * 1.5, 0, cos(a) * w * 1.5), Vector3(sin(a), 0, cos(a)) * w * 0.3 + Vector3(0, h * 0.24, 0), w * 0.16, c, 6)
		for pod: Array in o["pods"]:
			var at := Vector3(0, h * float(pod[0]), 0)
			var r: float = pod[1] / 2.0
			var tall: float = pod[2]
			if pod.size() > 3:
				ball(Vector3.ONE * r * 2.0, at, o.get("ball", STEEL))
				tube(r * 1.01, r * 1.01, r * 0.3, at, lit(GLASS), 16, Vector3.ZERO, shine())
				continue
			tube(r * 0.4, r, tall * 0.35, at + Vector3(0, tall * -0.32, 0), c.lightened(0.15), 16)
			tube(r, r, tall * 0.35, at + Vector3(0, tall * 0.03, 0), lit(GLASS), 16, Vector3.ZERO, shine())
			tube(r * 1.02, r * 0.5, tall * 0.3, at + Vector3(0, tall * 0.35, 0), c.lightened(0.15), 16)
		tube(w * 0.13, 0.25, h - shaft, Vector3(0, (h + shaft) / 2.0, 0), o.get("mast", RED), 6)


	## A great dome over half domes, with minarets around it.
	func _mosque(o: Dictionary) -> void:
		var w: float = o["wide"]
		var r: float = float(o["dome"]) / 2.0
		var h: float = o["tall"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		var wall := h * 0.42
		box(Vector3(w, wall, w), Vector3(0, wall / 2.0, 0), c)
		for z: float in [-1.0, 1.0]:
			box(Vector3(w * 0.24, wall * 1.16, 1.2), Vector3(0, wall * 0.58, z * w * 0.5), c.lightened(0.08))
			box(Vector3(w * 0.13, wall * 0.8, 1.4), Vector3(0, wall * 0.4, z * w * 0.502), DARK)
			for x: float in [-0.4, -0.24, 0.24, 0.4]:
				box(Vector3(w * 0.07, wall * 0.5, w + 0.5), Vector3(x * w, wall * 0.45, 0), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(w + 0.5, wall * 0.5, w * 0.07), Vector3(0, wall * 0.45, x * w), lit(DARK), Vector3.ZERO, shine())
		tube(r * 1.06, r * 1.02, h * 0.2, Vector3(0, wall + h * 0.1, 0), c, 20)
		ball(Vector3(r * 2.04, h * (0.76 if o.get("tallish", false) else 0.64), r * 2.04), Vector3(0, wall + h * 0.2, 0), roof)
		tube(0.4, 0.1, h * 0.12, Vector3(0, h * 1.0, 0), GOLD, 5, Vector3.ZERO, 0.4)
		for i in 4:
			var a := i * PI / 2
			if o.get("tallish", false):
				dome(r * 0.7, r * 0.5, Vector3(sin(a + PI / 4) * w * 0.42, wall, cos(a + PI / 4) * w * 0.42), roof)
			else:
				ball(Vector3(r * 1.5, h * 0.36, r * 1.5), Vector3(sin(a) * r * 0.95, wall, cos(a) * r * 0.95), roof)
		var high: float = o["high"]
		var off: float = w * float(o.get("out", 0.54))
		for i in int(o.get("minarets", 4)):
			var at := Vector3([-1, 1, -1, 1, -1, 1][i], 0, [1, 1, -1, -1, 0, 0][i]) * off
			tube(w * 0.032, w * 0.026, high * 0.8, at + Vector3(0, high * 0.4, 0), c.lightened(0.05), 10)
			for y: float in [0.5, 0.78]:
				tube(w * 0.034, w * 0.05, high * 0.025, at + Vector3(0, high * y, 0), c.lightened(0.1), 10)
			tube(w * 0.03, 0.05, high * 0.2, at + Vector3(0, high * 0.9, 0), roof, 10)


	## A Greek temple.
	func _temple(o: Dictionary) -> void:
		var w: float = o["wide"]
		var l: float = o["long"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		for i in 3:
			box(Vector3(w + 4.0 - i * 1.3, 1.0, l + 4.0 - i * 1.3), Vector3(0, i + 0.5, 0), c.darkened(0.05 * (3 - i)))
		var tall := h * 0.62
		for z: float in [-1.0, 1.0]:
			columns(w * 0.92, int(o.get("front", 8)), tall, Vector3(0, 3.0, z * l * 0.47), w * 0.028, c)
		var many := maxi(int(l / (w * 0.14)), 4)
		for i in range(1, many):
			for x: float in [-0.46, 0.46]:
				tube(w * 0.028, w * 0.024, tall, Vector3(x * w, 3.0 + tall / 2.0, (float(i) / many - 0.5) * l * 0.94), c, 8)
		if not o.get("ruin", false):
			box(Vector3(w * 0.7, tall, l * 0.76), Vector3(0, 3.0 + tall / 2.0, 0), c.darkened(0.18))
			gable(Vector3(w, h * 0.16, l), Vector3(0, 3.0 + tall + h * 0.18, 0), o.get("roof", c))
		box(Vector3(w, h * 0.1, l), Vector3(0, 3.0 + tall + h * 0.05, 0), c.lightened(0.05))


	## A stadium: leaning stands around a pitch.
	func _bowl(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		var many := 32
		var spot := func(i: int, more: float) -> Vector3:
			var a := TAU * i / many
			return Vector3(sin(a) * float(o["wide"]) * 0.5 * more, 0, cos(a) * float(o["long"]) * 0.5 * more)
		for i in many:
			var a: Vector3 = spot.call(i, 0.94)
			var b: Vector3 = spot.call(i + 1, 0.94)
			slab(a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), 5.0, h, c if i % 2 else c.darkened(0.08))
			slab(a * 1.02 + Vector3(0, h * 0.55, 0), b * 1.02 + Vector3(0, h * 0.55, 0), 5.0, h * 0.18, lit(o.get("glass", GLASS)))
			var e: Vector3 = spot.call(i, 0.84)
			var f: Vector3 = spot.call(i + 1, 0.84)
			slab(e + Vector3(0, h, 0), f + Vector3(0, h, 0), float(o["wide"]) * 0.13, 1.4, o.get("roof", WHITE))
		if o.has("arch"):
			for k in 20:
				var u := PI * k / 20.0
				var v := PI * (k + 1) / 20.0
				beam(Vector3(0, sin(u) * float(o["arch"]), cos(u) * float(o["long"]) * 0.5), Vector3(0, sin(v) * float(o["arch"]), cos(v) * float(o["long"]) * 0.5), 2.6, WHITE, 6)


	## A pyramid, smooth or in steps.
	func _tomb(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var steps := int(o.get("steps", 0))
		for i in steps:
			box(Vector3(w * (1.0 - i * 0.75 / steps), h * 0.8 / steps, w * (1.0 - i * 0.75 / steps)), Vector3(0, h * 0.8 * (i + 0.5) / steps, 0), c if i % 2 else c.darkened(0.07))
		if steps:
			for k in 4:
				var way := Vector3(sin(k * PI / 2), 0, cos(k * PI / 2))
				slab(way * w * 0.56, way * w * 0.13 + Vector3(0, h * 0.82, 0), w * 0.15, 1.0, c.lightened(0.12))
			box(Vector3(w * 0.24, h * 0.18, w * 0.24), Vector3(0, h * 0.89, 0), c)
			box(Vector3(w * 0.1, h * 0.12, w * 0.25), Vector3(0, h * 0.86, 0), DARK)
			return
		for i in 14:
			var one := 1.0 - i / 14.0
			tube(w * 0.7071 * one, w * 0.7071 * (one - 0.055), h / 14.0, Vector3(0, h * (i + 0.5) / 14.0, 0), (o["top"] if o.has("top") and i > 10 else c).darkened(0.05 * (i % 2)), 4, Vector3(0, PI / 4, 0))


	## Colorful onion domes around a tall tent roof.
	func _onions(_o: Dictionary) -> void:
		const TONES: Array[Color] = [Color(0.2, 0.55, 0.42), Color(0.85, 0.7, 0.25), Color(0.25, 0.45, 0.75), Color(0.8, 0.3, 0.25)]
		var onion := func(at: Vector3, r: float, c: Color, d: Color) -> void:
			ball(Vector3(r * 2.0, r * 1.9, r * 2.0), at + Vector3(0, r * 0.7, 0), c)
			for i in 6:
				var a := TAU * i / 6.0
				ball(Vector3(r * 0.5, r * 1.75, r * 0.5), at + Vector3(sin(a) * r * 0.82, r * 0.7, cos(a) * r * 0.82), d)
			tube(r * 0.6, 0.1, r * 1.1, at + Vector3(0, r * 1.95, 0), c, 8)
			ball(Vector3.ONE * r * 0.3, at + Vector3(0, r * 2.6, 0), GOLD, Vector3.ZERO, 0.4)
		box(Vector3(36, 9, 36), Vector3(0, 4.5, 0), WHITE)
		for i in 8:
			var a := TAU * i / 8.0
			var big := i % 2 == 0
			var tall := 27.0 if big else 20.0
			var at := Vector3(sin(a), 0, cos(a)) * (14.0 if big else 12.5)
			tube(3.6 if big else 2.9, 3.2 if big else 2.6, tall, at + Vector3(0, tall / 2.0, 0), BRICK, 8)
			tube(3.9 if big else 3.2, 3.9 if big else 3.2, 1.4, at + Vector3(0, tall - 1.0, 0), WHITE, 8)
			onion.call(at + Vector3(0, tall, 0), 3.9 if big else 3.1, TONES[i % 4], TONES[(i + 1) % 4].lightened(0.2))
		tube(6.0, 5.0, 30.0, Vector3(0, 15, 0), BRICK, 8)
		tube(5.6, 1.4, 20.0, Vector3(0, 40, 0), Color(0.78, 0.36, 0.26), 8)
		onion.call(Vector3(0, 50, 0), 2.0, GOLD, GOLD.darkened(0.1))


	## A bell-shaped temple spire, with smaller ones around it.
	func _chedi(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		for i in 5:
			box(Vector3(w * (1.0 - i * 0.12), h * 0.05, w * (1.0 - i * 0.12)), Vector3(0, h * 0.05 * (i + 0.5), 0), c.darkened(0.16 if i % 2 else 0.05), Vector3.ZERO, 0.2)
		var y := 0.25
		for s: Array in [[0.26, 0.24, 0.06], [0.23, 0.17, 0.12], [0.17, 0.09, 0.12], [0.1, 0.07, 0.08], [0.07, 0.04, 0.13], [0.035, 0.004, 0.24]]:
			tube(w * s[0], w * s[1], h * s[2], Vector3(0, h * (y + s[2] / 2.0), 0), c, 16, Vector3.ZERO, 0.25)
			y += s[2]
		for i in int(o.get("around", 4)):
			var a := TAU * i / float(o.get("around", 4)) + PI / 4
			var at := Vector3(sin(a), 0, cos(a)) * w * 0.55
			tube(w * 0.09, w * 0.06, h * 0.2, at + Vector3(0, h * 0.1, 0), c, 8, Vector3.ZERO, 0.2)
			tube(w * 0.06, 0.1, h * 0.24, at + Vector3(0, h * 0.32, 0), c, 8, Vector3.ZERO, 0.2)


	## A slim steel arch, as high as it is wide.
	func _bow(o: Dictionary) -> void:
		var h: float = o["tall"]
		var spot := func(k: int) -> Vector3:
			var x := k / 14.0 - 1.0
			return Vector3(x * h * 0.48, h * (1.0 - (cosh(x * 2.2) - 1.0) / (cosh(2.2) - 1.0)), 0)
		for k in 28:
			var high: Vector3 = spot.call(k)
			beam(high, spot.call(k + 1), lerpf(8.0, 3.2, high.y / h), o["color"], 3)


	## Nine balls joined by tubes.
	func _atoms(_o: Dictionary) -> void:
		var spots: Array[Vector3] = [Vector3(0, 9, 0), Vector3(0, 51, 0), Vector3(0, 93, 0)]
		for i in 6:
			var a := TAU * i / 6.0
			spots.append(Vector3(sin(a) * 36.0, 37.0 if i % 2 else 65.0, cos(a) * 36.0))
		for s in spots:
			ball(Vector3.ONE * 18.0, s, STEEL, Vector3.ZERO, 0.25)
			tube(9.1, 9.1, 1.2, s, lit(GLASS), 16, Vector3.ZERO, shine())
			beam(s, spots[1], 1.6, STEEL)
		for i in 6:
			beam(spots[3 + i], spots[3 + (i + 1) % 6], 1.5, STEEL)
			beam(spots[3 + i], spots[0 if i % 2 else 2], 1.5, STEEL)
			if i % 2:
				beam(Vector3(spots[3 + i].x * 1.25, 0, spots[3 + i].z * 1.25), spots[3 + i], 1.6, WHITE)


	## White shells over a platform by the water.
	func _sails(_o: Dictionary) -> void:
		box(Vector3(100, 12, 176), Vector3(0, 6, 0), Color(0.72, 0.6, 0.5))
		box(Vector3(101, 3, 156), Vector3(0, 8, 0), lit(DARK), Vector3.ZERO, shine())
		for row: Array in [[-25.0, 1.0], [25.0, 0.84]]:
			# [where its mouth is, how high, which way it opens]
			for s: Array in [[62.0, 54.0, 1.0], [30.0, 44.0, 1.0], [0.0, 33.0, 1.0], [-58.0, 24.0, -1.0]]:
				var high: float = s[1] * row[1]
				# Ribs from a ridge that rises to a point over the mouth, down to the platform on both sides.
				for k in 8:
					var u := k / 8.0
					var v := (k + 1) / 8.0
					var one := high * sqrt(1.0 - u * u)
					var two := high * sqrt(maxf(1.0 - v * v, 0.0))
					var tone := WHITE if k % 2 else WHITE.darkened(0.05)
					for x: float in [-1.0, 1.0]:
						var last := Vector3.ZERO
						for m in 5:
							# Pointed at the top, bulging at the sides.
							var t := m / 4.0
							var side := x * sin(t * PI / 2.0) * 0.46
							var y := 1.0 - pow(t, 1.55)
							var from := Vector3(row[0] + side * one * 0.95, 12.0 + one * y, float(s[0]) + float(s[2]) * (high * 0.3 * y - u * high * 0.95))
							var to := Vector3(row[0] + side * two * 0.95, 12.0 + two * y, float(s[0]) + float(s[2]) * (high * 0.3 * y - v * high * 0.95))
							var mid := (from + to) / 2.0
							if m:
								slab(last, mid, high * 0.17, 1.0, tone)
							last = mid
				box(Vector3(high * 0.62, high * 0.34, 0.8), Vector3(row[0], 12.0 + high * 0.17, float(s[0]) - float(s[2]) * high * 0.12), lit(GLASS), Vector3.ZERO, shine())
				box(Vector3(high * 0.3, high * 0.34, 0.8), Vector3(row[0], 12.0 + high * 0.5, float(s[0]) - float(s[2]) * high * 0.12), lit(GLASS), Vector3.ZERO, shine())


	## Two rows of columns under a heavy beam, with a chariot on top.
	func _columngate(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var c: Color = o["color"]
		for z: float in [-0.5, 0.5]:
			columns(w * 0.62, 6, 13.5, Vector3(0, 0, z * d), 0.95, c)
		for i in 6:
			box(Vector3(1.0, 13.5, d * 0.8), Vector3((i - 2.5) * w * 0.124, 6.75, 0), c.darkened(0.08))
		box(Vector3(w * 0.68, 2.4, d + 3.0), Vector3(0, 14.7, 0), c.lightened(0.06))
		box(Vector3(w * 0.62, 3.6, d + 0.6), Vector3(0, 17.7, 0), c)
		box(Vector3(w * 0.3, 1.4, d * 0.8), Vector3(0, 20.2, 0), c)
		for i in 4:
			ball(Vector3(1.0, 1.7, 3.2), Vector3((i - 1.5) * 1.4, 22.6, 2.4), COPPER)
			box(Vector3(0.6, 2.2, 0.7), Vector3((i - 1.5) * 1.4, 23.6, 3.9), COPPER)
			box(Vector3(0.7, 1.4, 2.4), Vector3((i - 1.5) * 1.4, 21.4, 2.4), COPPER.darkened(0.2))
		box(Vector3(2.4, 1.8, 1.8), Vector3(0, 21.9, -1.0), COPPER)
		tube(0.8, 0.4, 3.4, Vector3(0, 24.2, -1.0), COPPER, 7)
		beam(Vector3(1.0, 21.0, -1.0), Vector3(1.0, 27.0, -1.0), 0.18, COPPER)
		for x: float in [-1.0, 1.0]:
			box(Vector3(w * 0.13, 9.0, d + 6.0), Vector3(x * w * 0.43, 4.5, 2.0), c)
			gable(Vector3(w * 0.15, 2.6, d + 7.0), Vector3(x * w * 0.43, 10.3, 2.0), c.lightened(0.06))


	## A forest of pointed towers.
	func _spires(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		box(Vector3(44, 42, 86), Vector3(0, 21, 0), c)
		gable(Vector3(44, 12, 86), Vector3(0, 48, 0), c.darkened(0.12))
		box(Vector3(60, 38, 28), Vector3(0, 19, -8), c)
		windows(44, 86, 8, 38, 2, GLASS, 8.0)
		var one := func(at: Vector3, tall: float, r: float, tip: Color) -> void:
			tube(r, r * 0.86, tall * 0.5, at + Vector3(0, tall * 0.25, 0), c, 10)
			tube(r * 0.86, r * 0.2, tall * 0.44, at + Vector3(0, tall * 0.72, 0), c.lightened(0.06), 10)
			for k in 5:
				box(Vector3(r * 0.4, tall * 0.045, r * 1.86 - k * r * 0.18), at + Vector3(0, tall * (0.4 + k * 0.07), 0), DARK)
			ball(Vector3.ONE * r * 0.8, at + Vector3(0, tall * 0.96, 0), tip, Vector3.ZERO, 0.4)
		for x: float in [-16.0, -6.0, 6.0, 16.0]:
			one.call(Vector3(x, 0, 44), 112.0 if absf(x) < 10.0 else 100.0, 4.6, GOLD)
		for x: float in [-1.0, 1.0]:
			for z: float in [-20.0, -12.0, -3.0, 5.0]:
				one.call(Vector3(x * 31.0, 0, z), 108.0 if absf(z + 7.5) < 6.0 else 96.0, 4.2, GOLD)
		for i in 4:
			one.call(Vector3(-8.0 if i % 2 else 8.0, 0, -16.0 if i < 2 else 0.0), 135.0, 4.6, WHITE)
		one.call(Vector3(0, 0, -36), 138.0, 5.4, GOLD)
		one.call(Vector3(0, 0, -8), h, 8.0, WHITE)


	## A hotel like a sail before the wind.
	func _sailhotel(_o: Dictionary) -> void:
		const TALL := 270.0
		for k in 18:
			var u := (k + 0.5) / 18.0
			var out := 46.0 * sqrt(maxf(1.0 - u * u * 0.96, 0.02))
			var y := TALL * u
			box(Vector3(64.0 * (1.0 - u * u * 0.6), TALL / 18.0 - 2.0, out), Vector3(0, y, out / 2.0 - 22.0), WHITE, Vector3.ZERO, 0.2)
			box(Vector3(60.0 * (1.0 - u * u * 0.6), 2.4, out - 1.0), Vector3(0, y + TALL / 36.0, out / 2.0 - 22.0), lit(GLASS), Vector3.ZERO, shine())
		for x: float in [-1.0, 1.0]:
			beam(Vector3(x * 33.0, 0, -24), Vector3(x * 4.0, TALL, -24), 2.0, WHITE)
		beam(Vector3(0, 0, -25), Vector3(0, 321, -25), 2.4, WHITE)
		tube(4.0, 12.0, 4.0, Vector3(0, 212, 26), WHITE, 14)
		box(Vector3(80, 7, 80), Vector3(0, 1.5, 0), STONE)


	## Woven tubes, narrow in the middle.
	func _waist(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var body := h * 0.75
		var spot := func(i: float, u: float) -> Vector3:
			var a := TAU * i / 12.0 + u * 1.9
			var r := w * lerpf(0.5, 0.34, u) * (1.0 - 0.52 * sin(PI * clampf(u * 1.02, 0.0, 1.0)))
			return Vector3(sin(a) * r, u * body, cos(a) * r)
		for i in 12:
			for k in 10:
				beam(spot.call(i, k / 10.0), spot.call(i, (k + 1) / 10.0), w * 0.018, c, 4)
				if k % 2 == i % 2:
					beam(spot.call(i, k / 10.0), spot.call(i - 1, (k + 1) / 10.0), w * 0.01, c, 3)
		tube(w * 0.09, w * 0.09, body, Vector3(0, body / 2.0, 0), lit(GLASS), 8, Vector3.ZERO, shine())
		for u: float in [0.12, 0.3, 0.72, 0.86, 0.97]:
			var r := w * lerpf(0.5, 0.34, u) * (1.0 - 0.52 * sin(PI * u)) * 0.88
			tube(r, r, h * 0.035, Vector3(0, u * body, 0), lit(GLASS), 14, Vector3.ZERO, shine())
		tube(w * 0.05, 0.3, h - body, Vector3(0, (h + body) / 2.0, 0), c, 6)


	## A high-rise of flared boxes on top of each other.
	func _stacked(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		tube(w * 0.7071, w * 0.56, h * 0.22, Vector3(0, h * 0.11, 0), c, 4, Vector3(0, PI / 4, 0))
		for i in 8:
			var y := h * (0.22 + i * 0.079)
			tube(w * 0.46, w * 0.58, h * 0.07, Vector3(0, y + h * 0.035, 0), c, 4, Vector3(0, PI / 4, 0))
			tube(w * 0.5, w * 0.56, h * 0.03, Vector3(0, y + h * 0.04, 0), lit(GLASS), 4, Vector3(0, PI / 4, 0), shine())
			tube(w * 0.6, w * 0.6, h * 0.006, Vector3(0, y + h * 0.073, 0), c.lightened(0.2), 4, Vector3(0, PI / 4, 0))
		tube(w * 0.3, w * 0.24, h * 0.06, Vector3(0, h * 0.88, 0), c, 8)
		tube(w * 0.06, 0.3, h * 0.12, Vector3(0, h * 0.95, 0), STEEL, 6)


	## A round hall with three blue roofs on marble terraces.
	func _roundhall(_o: Dictionary) -> void:
		for i in 3:
			tube(45.0 - i * 10.0, 45.0 - i * 10.0, 2.0, Vector3(0, i * 2.0 + 1.0, 0), WHITE, 28)
		var y := 6.0
		for s: Array in [[15.0, 9.0], [11.5, 6.0], [8.0, 5.0]]:
			tube(s[0] * 0.8, s[0] * 0.8, s[1], Vector3(0, y + s[1] / 2.0, 0), Color(0.7, 0.2, 0.17), 20)
			tube(s[0] * 0.82, s[0] * 0.82, s[1] * 0.2, Vector3(0, y + s[1] * 0.85, 0), Color(0.2, 0.5, 0.45), 20)
			tube(s[0] * 1.2, s[0] * 0.6, 4.0, Vector3(0, y + s[1] + 1.6, 0), Color(0.16, 0.26, 0.55), 24)
			y += s[1] + 1.6
		tube(5.0, 0.8, 5.0, Vector3(0, y + 4.0, 0), Color(0.16, 0.26, 0.55), 24)
		ball(Vector3(2.6, 3.2, 2.6), Vector3(0, y + 7.6, 0), GOLD, Vector3.ZERO, 0.4)


	## Four towers with balconies around a crossing of arches.
	func _fourtowers(o: Dictionary) -> void:
		var c: Color = o["color"]
		for i in 4:
			var a := i * PI / 2
			var at := Vector3(sin(a + PI / 4), 0, cos(a + PI / 4)) * 19.5
			tube(3.6, 2.8, 46.0, at + Vector3(0, 23, 0), c, 10)
			for y: float in [18.0, 29.0, 39.0]:
				tube(3.6, 4.6, 1.8, at + Vector3(0, y, 0), c.lightened(0.12), 10)
			ball(Vector3(6.0, 8.0, 6.0), at + Vector3(0, 47, 0), c.lightened(0.08))
			tube(0.4, 0.1, 5.0, at + Vector3(0, 53, 0), GOLD, 5)
			box(Vector3(24, 9, 5), Vector3(sin(a) * 13.8, 16.5, cos(a) * 13.8), c, Vector3(0, a, 0))
			box(Vector3(24, 5, 4), Vector3(sin(a) * 13.8, 23.5, cos(a) * 13.8), c.darkened(0.1), Vector3(0, a, 0))
			for x: float in [-1.0, 1.0]:
				box(Vector3(5, 12, 5), Vector3(sin(a) * 13.8 + cos(a) * x * 9.5, 6, cos(a) * 13.8 - sin(a) * x * 9.5), c, Vector3(0, a, 0))


	## A wooden hall under sweeping roofs on a stone terrace.
	func _greathall(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		var base: float = o.get("base", 4.0)
		var many := int(o.get("tiers", 2))
		var each := (float(o["tall"]) - base) / (many + 0.35)
		box(Vector3(w * 1.12, base + 3.0, d * 1.2), Vector3(0, base / 2.0 - 1.5, 0), o.get("stone", WHITE))
		if o.get("gate", false):
			for k in 5:
				box(Vector3(w * 0.07, base * 0.6, d * 1.21), Vector3((k - 2) * w * 0.15, base * 0.3, 0), DARK)
		else:
			slab(Vector3(0, 0, d * 0.6 + base * 1.6), Vector3(0, base, d * 0.6), w * 0.2, 0.8, Color(o.get("stone", WHITE)).darkened(0.12))
		var y := base
		for i in many:
			var s := 1.0 - i * float(o.get("less", 0.16))
			var wall := each * 0.5
			box(Vector3(w * s * 0.86, wall, d * s * 0.8), Vector3(0, y + wall / 2.0, 0), c)
			for z: float in [-1.0, 1.0]:
				columns(w * s * 0.92, 10, wall, Vector3(0, y, z * d * s * 0.45), maxf(w * 0.008, 0.35), c.lightened(0.1))
				for k in 5:
					box(Vector3(w * s * 0.08, wall * 0.6, 0.4), Vector3((k - 2) * w * s * 0.17, y + wall * 0.4, z * d * s * 0.405), lit(Color(0.35, 0.2, 0.13)), Vector3.ZERO, shine())
			_hip(w * s * 1.12, d * s * 1.16, each * 0.55, y + wall, roof, 0.62 if i == many - 1 else 0.86)
			y += each
		box(Vector3(w * 0.5 * (1.0 - (many - 1) * 0.16), each * 0.07, each * 0.12), Vector3(0, y + each * 0.06, 0), roof.lightened(0.15))


	## A four-sided roof that flares at its foot: this wide and deep, this high, ending this narrow.
	func _hip(w: float, d: float, h: float, y: float, c: Color, top: float) -> void:
		const STEPS := 5
		for k in STEPS:
			var u := float(k) / STEPS
			var v := u + 1.0 / STEPS
			var less := lerpf(0.0, 1.0, sqrt(u))
			box(Vector3(w * lerpf(1.0, top, less), h / STEPS + 0.12, d * lerpf(1.0, 0.1 if top < 0.7 else top, less)), Vector3(0, y + h * (u + v) / 2.0, 0), c if k % 2 else c.darkened(0.07))


	## Someone very large, sitting or standing, on a pedestal.
	func _giant(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		var foot: float = o.get("foot", h * 0.2)
		tube(h * 0.36, h * 0.3, foot, Vector3(0, foot / 2.0, 0), o.get("stone", STONE), 16)
		var s := h - foot
		if o.get("sits", true):
			ball(Vector3(s * 0.86, s * 0.3, s * 0.56), Vector3(0, foot + s * 0.13, s * 0.06), c)
			ball(Vector3(s * 0.56, s * 0.66, s * 0.4), Vector3(0, foot + s * 0.42, 0), c)
			for x: float in [-1.0, 1.0]:
				beam(Vector3(x * s * 0.25, foot + s * 0.58, 0), Vector3(x * s * 0.3, foot + s * 0.3, s * 0.12), s * 0.07, c, 8)
				beam(Vector3(x * s * 0.3, foot + s * 0.3, s * 0.12), Vector3(x * s * 0.06, foot + s * 0.26, s * 0.26), s * 0.055, c, 8)
			ball(Vector3(s * 0.23, s * 0.28, s * 0.24), Vector3(0, foot + s * 0.84, s * 0.02), c)
			ball(Vector3(s * 0.12, s * 0.12, s * 0.12), Vector3(0, foot + s * 0.98, 0), c.darkened(0.12))
			return
		tube(s * 0.13, s * 0.1, s * 0.5, Vector3(0, foot + s * 0.25, 0), c, 10)
		ball(Vector3(s * 0.26, s * 0.42, s * 0.18), Vector3(0, foot + s * 0.62, 0), c)
		ball(Vector3(s * 0.12, s * 0.15, s * 0.13), Vector3(0, foot + s * 0.88, 0), c)
		if o.get("wings", false):
			box(Vector3(s * 2.6, s * 0.28, s * 0.05), Vector3(0, foot + s * 0.68, -s * 0.05), c)
		else:
			for x: float in [-1.0, 1.0]:
				beam(Vector3(x * s * 0.1, foot + s * 0.76, 0), Vector3(x * s * 0.3, foot + s * (0.96 if x > 0.0 else 0.5), s * 0.08), s * 0.035, c, 7)


	## A temple like a mountain: terraces with towers like buds.
	func _templemount(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var bud := func(at: Vector3, tall: float, r: float) -> void:
			box(Vector3(r * 1.7, tall * 0.3, r * 1.7), at + Vector3(0, tall * 0.15, 0), c)
			for k in 6:
				var u := k / 6.0
				tube(r * (1.0 - u * u * 0.8), r * (0.92 - u * u * 0.8), tall * 0.12, at + Vector3(0, tall * (0.36 + k * 0.1), 0), c if k % 2 else c.darkened(0.1), 10)
			tube(r * 0.24, 0.1, tall * 0.1, at + Vector3(0, tall * 0.95, 0), c.darkened(0.15), 6)
		for i in 3:
			box(Vector3(w * (1.0 - i * 0.24), h * 0.12, w * (1.0 - i * 0.24)), Vector3(0, h * 0.12 * (i + 0.5), 0), c.darkened(0.06 * (i % 2)))
			box(Vector3(w * (1.02 - i * 0.24), h * 0.02, w * (1.02 - i * 0.24)), Vector3(0, h * 0.12 * (i + 1), 0), c.lightened(0.08))
			for k in 4:
				var way := Vector3(sin(k * PI / 2), 0, cos(k * PI / 2)) * w * (0.5 - i * 0.12)
				box(Vector3(w * 0.09, h * 0.12, w * 0.09), way + Vector3(0, h * 0.12 * (i + 0.5), 0), c.lightened(0.05))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				bud.call(Vector3(x * w * 0.21, h * 0.36, z * w * 0.21), h * 0.42, w * 0.055)
				if o.get("more", false):
					bud.call(Vector3(x * w * 0.42, h * 0.12, z * w * 0.42), h * 0.3, w * 0.045)
		bud.call(Vector3(0, h * 0.36, 0), h * 0.64, w * 0.085)


	## A front with columns on every floor, and little behind it.
	func _facade(o: Dictionary) -> void:
		var w: float = o["wide"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var floors := int(o.get("floors", 2))
		var deep: float = o.get("deep", 5.0)
		var y := 1.5
		var each := (h - y) / (floors + 0.35)
		box(Vector3(w * 1.06, 3.0, deep + 5.0), Vector3(0, 0, 0.5), c.darkened(0.1))
		for f in floors:
			var s := 1.0 - f * float(o.get("less", 0.06))
			box(Vector3(w * s, each, deep), Vector3(0, y + each / 2.0, -0.5), c.darkened(0.06))
			for z: float in [-1.0, 1.0]:
				columns(w * s * 0.94, int(o.get("columns", 8)), each * 0.84, Vector3(0, y, z * (deep / 2.0 + 0.7) - 0.5), w * 0.017, c.lightened(0.06))
				for k in 5:
					box(Vector3(w * s * 0.075, each * 0.56, 0.5), Vector3((k - 2) * w * s * 0.2, y + each * 0.34, z * (deep / 2.0 + 0.05) - 0.5), lit(DARK), Vector3.ZERO, shine())
			box(Vector3(w * s * 1.02, each * 0.12, deep + 2.6), Vector3(0, y + each * 0.92, -0.5), c.lightened(0.1))
			y += each
		var last := 1.0 - (floors - 1) * float(o.get("less", 0.06))
		gable(Vector3(w * last * 0.5, each * 0.35, deep * 0.8), Vector3(0, y + each * 0.17, -0.5), c)


	## A giant picture frame.
	func _frame(o: Dictionary) -> void:
		var w: float = o["wide"]
		var h: float = o["tall"]
		var d: float = o["deep"]
		var t: float = o["thick"]
		var c: Color = o["color"]
		for x: float in [-1.0, 1.0]:
			box(Vector3(t, h, d), Vector3(x * (w - t) / 2.0, h / 2.0, 0), c)
			for k in int(h / 9.0):
				box(Vector3(t * 0.7, 4.0, d + 0.5), Vector3(x * (w - t) / 2.0, 6.0 + k * 9.0, 0), lit(o.get("glass", GLASS)), Vector3.ZERO, shine())
		for y: float in [h - t / 2.0, t * 0.25]:
			box(Vector3(w, t if y > t else t * 0.5, d), Vector3(0, y, 0), c)
		box(Vector3(w * 0.9, t * 0.5, d + 0.5), Vector3(0, h - t / 2.0, 0), lit(o.get("glass", GLASS)), Vector3.ZERO, shine())


	## A building like a ring standing on a green hill.
	func _eye(_o: Dictionary) -> void:
		for k in 24:
			var a := TAU * k / 24.0
			var b := TAU * (k + 1) / 24.0
			var fat := 10.5 - 3.0 * absf(sin(a))
			beam(Vector3(cos(a) * 28.0, 44.0 + sin(a) * 23.0, 0), Vector3(cos(b) * 28.0, 44.0 + sin(b) * 23.0, 0), fat, STEEL, 8)
			box(Vector3(1.4, 7.0, fat * 2.0 + 0.8), Vector3(cos(a) * 28.0, 44.0 + sin(a) * 23.0, 0), lit(GLASS), Vector3(0, 0, a), shine())
		dome(76.0, 15.0, Vector3.ZERO, Color(0.3, 0.55, 0.28))


	## Standing stones, some still carrying others.
	func _stones(_o: Dictionary) -> void:
		for i in 24:
			var a := TAU * i / 24.0
			if i in [4, 9, 10, 15, 19]:
				continue
			var at := Vector3(sin(a), 0, cos(a)) * 15.5
			box(Vector3(2.1, 4.3, 1.1), at + Vector3(0, 2.15, 0), GREY.darkened(0.05 * (i % 3)), Vector3(0, a, 0))
			if i % 24 in [0, 1, 2, 5, 6, 11, 12, 20, 21]:
				var b := a + TAU / 48.0
				box(Vector3(4.0, 0.9, 1.1), Vector3(sin(b) * 15.4, 4.7, cos(b) * 15.4), GREY.lightened(0.06), Vector3(0, b, 0))
		for i in 5:
			var a := PI + (i - 2) * 0.85
			var at := Vector3(sin(a), 0, cos(a)) * 7.0
			for x: float in [-1.4, 1.4]:
				box(Vector3(1.9, 6.4, 1.2), at + Vector3(cos(a) * x, 3.2, -sin(a) * x), GREY, Vector3(0, a, 0))
			box(Vector3(4.8, 1.1, 1.3), at + Vector3(0, 6.9, 0), GREY.lightened(0.05), Vector3(0, a, 0))


	## Three glass flames.
	func _flames(_o: Dictionary) -> void:
		for f: Array in [[Vector3(0, 0, 30), 182.0, 0.0], [Vector3(-34, 0, -18), 165.0, 2.1], [Vector3(34, 0, -18), 161.0, 4.2]]:
			var h: float = f[1]
			for k in 16:
				var u := k / 16.0
				var v := (k + 1) / 16.0
				var fat := func(t: float) -> float: return 19.0 * sqrt(maxf(1.0 - pow(t, 2.4), 0.0)) * (0.86 + 0.3 * sin(t * PI)) + 0.3
				var lean := Vector3(sin(f[2]), 0, cos(f[2])) * 16.0 * u * u
				tube(fat.call(u), fat.call(v), h / 16.0, f[0] + lean + Vector3(0, h * (u + v) / 2.0, 0), lit(Color(0.95, 0.5, 0.2)) if night else (GLASS if k % 2 else GLASS.lightened(0.15)), 12, Vector3.ZERO, shine())


	## An island town climbing to an abbey with a spire.
	func _abbeyrock(_o: Dictionary) -> void:
		for i in 5:
			tube(115.0 - i * 18.0, 101.0 - i * 18.0, 13.0, Vector3(0, i * 12.0 + 5.0, 0), GREY.darkened(0.1) if i % 2 else Color(0.36, 0.48, 0.3), 18)
		for i in 44:
			var ring := i % 3
			var a := i * 2.399
			var r := 104.0 - ring * 17.0
			var at := Vector3(sin(a) * r, 11.0 + ring * 12.0, cos(a) * r)
			box(Vector3(9, 11, 8), at + Vector3(0, 3, 0), STONE.darkened(0.06 * (i % 3)), Vector3(0, a, 0))
			gable(Vector3(9.6, 5, 8.6), at + Vector3(0, 11, 0), SLATE, Vector3(0, a, 0))
		for i in 28:
			var a := TAU * i / 28.0
			box(Vector3(26, 13, 4), Vector3(sin(a) * 114.0, 5, cos(a) * 114.0), GREY, Vector3(0, a, 0))
			if i % 4 == 0:
				tube(7, 7, 19, Vector3(sin(a) * 114.0, 7, cos(a) * 114.0), GREY.lightened(0.05), 10)
		box(Vector3(60, 24, 72), Vector3(0, 70, 0), STONE)
		windows(60, 72, 60, 80, 2, DARK, 7.0)
		box(Vector3(18, 26, 66), Vector3(0, 93, 0), STONE.lightened(0.05))
		gable(Vector3(19, 9, 67), Vector3(0, 110, 0), SLATE)
		box(Vector3(12, 34, 12), Vector3(0, 107, 0), STONE)
		tent(12.0, 34.0, Vector3(0, 124, 0), SLATE)


	## A white castle with slim round towers under pointed roofs.
	func _fairycastle(o: Dictionary) -> void:
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		var one := func(at: Vector3, r: float, tall: float) -> void:
			tube(r, r, tall + 8.0, at + Vector3(0, tall / 2.0 - 4.0, 0), c, 12)
			tube(r * 1.2, r * 1.2, 2.0, at + Vector3(0, tall, 0), c.lightened(0.1), 12)
			tube(r * 1.25, 0.1, r * 3.2, at + Vector3(0, tall + 1.0 + r * 1.6, 0), roof, 12)
			for y: float in [0.45, 0.7, 0.9]:
				box(Vector3(1.0, 2.0, r * 2.1), at + Vector3(0, tall * y, 0), lit(DARK), Vector3.ZERO, shine())
		box(Vector3(21, 40, 46), Vector3(0, 16, -16), c)
		windows(21, 46, 6, 34, 4, DARK, 5.0, true, Vector3(0, 0, -16))
		gable(Vector3(22, 13, 47), Vector3(0, 42, -16), roof)
		box(Vector3(14, 30, 34), Vector3(-12, 11, 22), c)
		windows(14, 34, 5, 24, 3, DARK, 5.0, true, Vector3(-12, 0, 22))
		gable(Vector3(15, 8, 35), Vector3(-12, 30, 22), roof)
		box(Vector3(26, 22, 14), Vector3(6, 7, 44), BRICK.lightened(0.15))
		box(Vector3(5, 9, 15), Vector3(6, 4, 44), DARK)
		one.call(Vector3(-11, 0, 0), 4.4, 65.0)
		one.call(Vector3(11, 0, -38), 4.0, 50.0)
		one.call(Vector3(-11, 0, -38), 3.6, 46.0)
		one.call(Vector3(11, 0, 6), 3.4, 44.0)
		for x: float in [-7.0, 19.0]:
			one.call(Vector3(x, 0, 48), 3.8, 24.0)


	## A lone rock like a tree stump, grooved from top to bottom.
	func _stump(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r: float = float(o["wide"]) / 2.0
		tube(r, r * 0.72, h * 0.3, Vector3(0, h * 0.15, 0), Color(0.5, 0.46, 0.4), 16)
		tube(r * 0.62, r * 0.36, h * 0.7, Vector3(0, h * 0.65, 0), o["color"], 14)
		for i in 26:
			var a := TAU * i / 26.0
			var way := Vector3(sin(a), 0, cos(a)) * r
			beam(way * 0.63 + Vector3(0, h * 0.28, 0), way * 0.365 + Vector3(0, h * 0.99, 0), r * 0.05, Color(o["color"]).darkened(0.08 + 0.08 * (i % 2)), 5)


	## Water shot straight up, drifting off at the top.
	func _jet(o: Dictionary) -> void:
		var h: float = o["tall"]
		tube(1.0, 2.4, h * 0.8, Vector3(0, h * 0.4, 0), Color(0.93, 0.97, 1.0), 8, Vector3.ZERO, 0.5)
		for k in 16:
			var u := k / 15.0
			ball(Vector3(5.0 + u * 11.0, 26.0 - u * 6.0, 4.0 + u * 5.0), Vector3(u * u * 24.0, h * (0.92 - u * 0.62), 0), Color(0.93, 0.97, 1.0), Vector3(0, 0, -0.25 * u), 0.5)

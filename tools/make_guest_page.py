#!/usr/bin/env python3
"""Puts the browser version's engine in game/web, so the Android app can hand the game to browsers itself.

    godot --headless --path game -s ../tools/pack_tracks.gd
    godot --headless --path game --export-release Web "$PWD/build/web/index.html"
    tools/fix_web.py build/web
    tools/make_guest_page.py build/web
    then export for Android

The game's own data isn't copied: game/scripts/guest_door.gd builds it on the phone from the list written here.
The page is served without https, where browsers switch some features off, so a few lines are changed for that.
"""
import gzip, hashlib, json, pathlib, re, shutil, struct, sys

web = pathlib.Path(sys.argv[1])
out = pathlib.Path(__file__).resolve().parent.parent / "game" / "web"
shutil.rmtree(out, ignore_errors=True)
out.mkdir()


def swap(text, old, new):
    assert text.count(old) == 1, f"expected once, found {text.count(old)}: {old[:70]}"
    return text.replace(old, new)


# What's in the data file, and a mark that changes whenever any of it does.
pck = next(web.glob("index*.pck")).read_bytes()
magic, version = struct.unpack_from("<4sI", pck)
assert magic == b"GDPC" and version >= 3, "unknown kind of data file"
at, = struct.unpack_from("<Q", pck, 32)
many, = struct.unpack_from("<I", pck, at)
at += 4
paths = []
for _ in range(many):
    size, = struct.unpack_from("<I", pck, at)
    paths.append(pck[at + 4:at + 4 + size].rstrip(b"\0").decode().removeprefix("res://"))
    at += 4 + size + 36

# Each tune comes at five tempos, but phones only play the first in a browser (see music.gd). That's a third of
# the download.
slowest = {}
for f in (out.parent / "music").glob("*_*_*.ogg"):
    tune, tempo = f.stem.rsplit("_", 1)
    slowest[tune] = min(slowest.get(tune, 999), int(tempo))
paths = [p for p in paths if not (m := re.search(r"(?:^|/)(\w+_(?:day|night))_(\d+)\.ogg", p)) or int(m[2]) == slowest[m[1]]]

js = (web / "index.js").read_text()
js = swap(js, "missing.push('Secure Context - Check web server configuration (use HTTPS)');", "/* fine: this page comes from a phone nearby */")
# Sound worklets only exist on secure pages. Without them Godot has an older way that works everywhere.
js = swap(js, "return GodotAudio.ctx&&GodotAudio.ctx.audioWorklet?1:0", "return GodotAudio.ctx&&window.isSecureContext&&GodotAudio.ctx.audioWorklet?1:0")
js = swap(js, "GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet.addModule(path)", "GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet?ctx.audioWorklet.addModule(path):Promise.resolve()")

SHIM = """<script>
// Godot tells how far along each sound is with a worklet, which only exist on secure pages. This stands in for
// it and lets the sound through.
if (!window.isSecureContext) window.AudioWorkletNode = function (ctx) {
	const node = ctx.createGain();
	node.port = { onmessage: null, postMessage() {} };
	node.parameters = new Map([['reset', ctx.createGain().gain]]);
	return node;
};
window.GEOKART_HOST = location.hostname;
// Development builds of the app keep notes on how well this runs, on the host's phone and nowhere else. Others
// answer 404, and then this stops.
let frames = 0, worst = 0, before = performance.now(), sums = 0;
const tick = (now) => { frames++; worst = Math.max(worst, now - before); before = now; requestAnimationFrame(tick); };
requestAnimationFrame(tick);
const speed = () => { const t = performance.now(); let x = 1; for (let i = 0; i < 2e7; i++) x = (x * 16807 + i) | 0; sums = x; return Math.round(performance.now() - t); };
let since = performance.now(), notes = 0;
const note = async () => {
	const now = performance.now(), canvas = document.querySelector('canvas'), took = (f) => { const e = performance.getEntriesByName(location.origin + '/' + f)[0]; return e ? Math.round(e.responseStart) + '-' + Math.round(e.responseEnd) : ''; };
	const said = { at: Math.round(now / 1000), fps: Math.round(frames * 10000 / (now - since)) / 10, worst: Math.round(worst), canvas: canvas ? canvas.width + 'x' + canvas.height : '', game: window.GEOKART_NOTE || '' };
	if (notes++ % 6 == 0) Object.assign(said, { js20M: speed(), wasm: took('index.wasm'), pck: took('index.pck'), ratio: devicePixelRatio, agent: navigator.userAgent });
	frames = 0; worst = 0; since = performance.now();
	const got = await fetch('/note?' + encodeURIComponent(JSON.stringify(said))).catch(() => null);
	if (!got || got.ok) setTimeout(note, 5000);
};
setTimeout(note, 5000);
</script>
"""
html = (web / "index.html").read_text()
html = swap(html, "</head>", SHIM + "</head>")
config = re.search(r"const GODOT_CONFIG = (\{.*\});", html)
settings = json.loads(config[1])
settings.pop("serviceWorker", None)
settings.pop("mainPack")
settings["fileSizes"] = {"index.wasm": settings["fileSizes"]["index.wasm"], "index.pck": next(web.glob("phone-*.pck")).stat().st_size}
# There's only one data file here, already the kind for phones.
html, cut = re.subn(r"const GODOT_CONFIG = \{.*\};\nif \(.*mainPack = .*;", lambda _: f"const GODOT_CONFIG = {json.dumps(settings)};", html)
assert cut == 1
html = re.sub(r'<link[^>]*rel="manifest"[^>]*>', "", html)

(out / "page.html").write_text(html)
(out / "engine.js").write_text(js)
(out / "engine.wasm.gz").write_bytes(gzip.compress((web / "index.wasm").read_bytes(), 9, mtime=0))
shutil.copy(web / "index.180x180.png", out / "icon.bin")
shutil.copy(web / "index.png", out / "splash.bin")
mark = hashlib.sha256(pck + html.encode() + js.encode()).hexdigest()[:16]
(out / "files.txt").write_text("\n".join([mark] + paths) + "\n")
print(f"game/web is ready: {len(paths)} of {many} files listed, {sum(f.stat().st_size for f in out.iterdir()) / 1e6:.1f} MB added to the app")

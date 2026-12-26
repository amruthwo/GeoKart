#!/usr/bin/env python3
"""Puts the browser version's engine in game/web, so the Android app can hand the game to browsers itself.

    godot --headless --path game -s ../tools/pack_tracks.gd
    godot --headless --path game --export-release Web "$PWD/build/web/index.html"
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
pck = (web / "index.pck").read_bytes()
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
</script>
"""
html = (web / "index.html").read_text()
html = swap(html, "</head>", SHIM + "</head>")
config = re.search(r"const GODOT_CONFIG = (\{.*\});", html)
settings = json.loads(config[1])
settings.pop("serviceWorker", None)
html = html.replace(config[1], json.dumps(settings))
html = re.sub(r'<link[^>]*rel="manifest"[^>]*>', "", html)

(out / "page.html").write_text(html)
(out / "engine.js").write_text(js)
(out / "engine.wasm.gz").write_bytes(gzip.compress((web / "index.wasm").read_bytes(), 9, mtime=0))
shutil.copy(web / "index.180x180.png", out / "icon.bin")
shutil.copy(web / "index.png", out / "splash.bin")
mark = hashlib.sha256(pck + html.encode() + js.encode()).hexdigest()[:16]
(out / "files.txt").write_text("\n".join([mark] + paths) + "\n")
print(f"game/web is ready: {many} files listed, {sum(f.stat().st_size for f in out.iterdir()) / 1e6:.1f} MB added to the app")

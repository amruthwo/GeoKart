#!/usr/bin/env python3
"""Mends two things after exporting for the web: tools/fix_web.py build/web

The sound code: as exported, it copies a sound's whole recording every time it plays, and again every time it
loops. With eight engines humming that's megabytes each second, which stutters, and on an iPhone it can end with
Safari running out of memory and reloading the page. Browsers can share one recording and loop it themselves.

Typing: a phone's keyboard shrinks the window, which would squash the game while someone types into it.

Memory: phones get a smaller data file, with each tune at one tempo, because in a browser that whole file stays in
memory and music.gd never uses the others there. They also draw at most two dots per point, not three.

Graphics: every shape on the screen gets a few graphics objects of its own for one frame, thousands a second. As
exported, each takes a new number and the lists of objects grow to match, by hundreds of MB in a quarter of an hour,
until an iPhone closes the page. Deleted objects leave gaps, so new ones can use those numbers again.

Updates: the game's data gets a name of its own in each version, so a browser that saved an older one for offline
play can never mix the two up.
"""
import hashlib, json, pathlib, re, struct, sys

web = pathlib.Path(sys.argv[1])
page = web / "index.js"
js = page.read_text()


def swap(old, new, times=1):
    global js
    assert js.count(old) == times, f"expected {times}, found {js.count(old)}: {old[:70]}"
    js = js.replace(old, new)


swap("getAudioBuffer(){return this._duplicateAudioBuffer()}", "getAudioBuffer(){return this._audioBuffer}")
swap("this._source.buffer=this.getSample().getAudioBuffer();", 'this._source.buffer=this.getSample().getAudioBuffer();this._source.loop=this.getSample().loopMode==="forward";', 2)
# A looping sound can have played for longer than its recording lasts.
swap("this._source.start(this.startTime,this.offset+pauseTime)", "this._source.start(this.startTime,(this.offset+pauseTime)%Math.max(this._source.buffer.duration,0.001))")

swap("updateSize:function(){const isFullscreen=", 'updateSize:function(){if(document.activeElement&&/^(INPUT|TEXTAREA)$/.test(document.activeElement.tagName))return 0;const isFullscreen=')
swap("height=Math.floor(window.innerHeight*scale)", "height=Math.floor((window.GEOKART_TALL?GEOKART_TALL():window.innerHeight)*scale)")
# Room for an iPhone's camera, measured by the page itself (see head_include in export_presets.cfg).
swap("width=Math.floor(window.innerWidth*scale);", "const sides=window.GEOKART_SIDES||[0,0];width=Math.floor((window.innerWidth-sides[0]-sides[1])*scale);canvas.style.marginLeft=`${sides[0]}px`;")
swap("return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1", "return GodotDisplayScreen.hidpi?Math.min(window.devicePixelRatio||1,/iPad|iPhone|iPod|Android/.test(navigator.userAgent)?2:9):1")
# Phones scroll the page to show whatever is being typed in, and iPhones zoom in on small letters. The game draws
# the text itself, so its hidden text box stays near the top, where the keyboard never reaches.
swap("elem.style.height=`${rect.height}px`", "elem.style.height=`${rect.height*0.3}px`")
swap('elem.style.outline="none";', 'elem.style.outline="none";elem.style.fontSize="16px";for(const[k,v]of[["autocomplete","off"],["autocorrect","off"],["autocapitalize","characters"],["spellcheck","false"],["enterkeyhint","done"]])elem.setAttribute(k,v);')
swap('"blur",function(evt){elem.style.display="none";', '"blur",function(evt){window.scrollTo(0,0);elem.style.display="none";')
# Goes round the list looking for gaps. When a whole round finds few, the list grows by half, so looking
# stays quick.
swap("getNewId:table=>{var ret=GL.counter++;for(var i=table.length;i<ret;i++){table[i]=null}return ret}", """getNewId:table=>{
	const gap=(from)=>{while(from<table.length&&table[from])from++;return from};
	let id=gap(table.nextId||1);
	if(id>=table.length&&(!table.wholeRound||table.foundIds*2>=table.length)){table.wholeRound=true;table.foundIds=0;id=gap(1)}
	if(id>=table.length){
		table.wholeRound=false;
		id=Math.max(table.length,1);
		for(let more=Math.max(256,table.length>>1);more>0;more--)table.push(null);
	}
	table.nextId=id+1;
	table.foundIds=(table.foundIds||0)+1;
	return id}""")
page.write_text(js)


def without_extra_tempos(pck):
    """The same data file, minus every tempo of a tune but the slowest."""
    assert struct.unpack_from("<4sI", pck) == (b"GDPC", 4), "unknown kind of data file"
    flags, base, at = struct.unpack_from("<IQQ", pck, 20)
    many, = struct.unpack_from("<I", pck, at)
    start, at = at, at + 4
    entries, slowest = [], {}
    for _ in range(many):
        size, = struct.unpack_from("<I", pck, at)
        path = pck[at + 4:at + 4 + size]
        where, length = struct.unpack_from("<QQ", pck, at + 4 + size)
        rest = pck[at + 4 + size + 16:at + 4 + size + 36]
        tune = re.search(r"(?:^|/)(\w+_(?:day|night))_(\d+)\.ogg", path.rstrip(b"\0").decode())
        if tune:
            slowest[tune[1]] = min(slowest.get(tune[1], 999), int(tune[2]))
        entries.append((path, where, length, rest, tune))
        at += 4 + size + 36
    body, listing = bytearray(pck[:base]), bytearray()
    kept = [e for e in entries if not e[4] or int(e[4][2]) == slowest[e[4][1]]]
    for path, where, length, rest, _ in kept:
        body += b"\0" * (-len(body) % 32)
        listing += struct.pack("<I", len(path)) + path + struct.pack("<QQ", len(body) - base, length) + rest
        body += pck[base + where:base + where + length]
    body += b"\0" * (-len(body) % 32)
    struct.pack_into("<Q", body, 32, len(body))
    return bytes(body + struct.pack("<I", len(kept)) + listing), many - len(kept)


data = web / "index.pck"
whole = data.read_bytes()
small, dropped = without_extra_tempos(whole)
assert dropped > 0 and len(small) < len(whole)
data.unlink()
names = []
for part, bytes_ in (("index", whole), ("phone", small)):
    names.append(f"{part}-{hashlib.sha256(bytes_).hexdigest()[:12]}.pck")
    (web / names[-1]).write_bytes(bytes_)
html = (web / "index.html").read_text()
config = re.search(r"const GODOT_CONFIG = (\{.*\});", html)
settings = json.loads(config[1])
settings["mainPack"] = names[0]
del settings["fileSizes"]["index.pck"]
settings["fileSizes"] |= {names[0]: len(whole), names[1]: len(small)}
choose = f"\nif (/iPad|iPhone|iPod|Android/.test(navigator.userAgent)) GODOT_CONFIG.mainPack = '{names[1]}';"
html = html.replace("<head>", "<head>\n<script>\n" + pathlib.Path(__file__).with_name("diary.js").read_text() + "</script>", 1)
assert "GEOKART_DIARY" in html
html = html.replace("</head>", "<script>\n" + pathlib.Path(__file__).with_name("links.js").read_text() + "</script>\n</head>", 1)
link = pathlib.Path(__file__).with_name("ghost.html").read_text()
(web / "ghost.html").write_text(link)
for old, new, times in (("Beat my ghost in GeoKart", "Race my map in GeoKart", 2), ("A friend dares you to beat their lap.", "A friend made a track on real roads.", 2),
                        ("BEAT MY GHOST!", "RACE MY MAP!", 1), ("A friend sent you a lap to race against.", "A friend sent you a track on real roads.", 1)):
    assert link.count(old) == times, old
    link = link.replace(old, new)
(web / "map.html").write_text(link)
html = html.replace("</head>", "<script>\n" + (pathlib.Path(__file__).resolve().parent.parent / "rtc" / "page.js").read_text() + "</script>\n</head>", 1)
(web / "index.html").write_text(html.replace(config[0], f"const GODOT_CONFIG = {json.dumps(settings)};{choose}"))
worker = (web / "index.service.worker.js").read_text()
assert worker.count('"index.pck"') == 1
worker = worker.replace('"index.pck"', f'"{names[0]}","{names[1]}"')
# GitHub lets browsers reuse files for ten minutes, so an update has to ask for fresh ones.
assert worker.count("cache.addAll(CACHED_FILES)") == 1
worker = worker.replace("cache.addAll(CACHED_FILES)", "cache.addAll(CACHED_FILES.map((f) => new Request(f, { cache: 'reload' })))")
(web / "index.service.worker.js").write_text(worker)
print(f"sound and typing mended, data is {names[0]} ({len(whole) / 1e6:.0f} MB), for phones {names[1]} ({len(small) / 1e6:.0f} MB)")

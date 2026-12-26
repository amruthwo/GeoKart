#!/usr/bin/env python3
"""Mends two things after exporting for the web: tools/fix_web.py build/web

The sound code: as exported, it copies a sound's whole recording every time it plays, and again every time it
loops. With eight engines humming that's megabytes each second, which stutters, and on an iPhone it can end with
Safari running out of memory and reloading the page. Browsers can share one recording and loop it themselves.

Updates: the game's data gets a name of its own in each version, so a browser that saved an older one for offline
play can never mix the two up.
"""
import hashlib, json, pathlib, re, sys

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
page.write_text(js)

data = web / "index.pck"
name = f"index-{hashlib.sha256(data.read_bytes()).hexdigest()[:12]}.pck"
data.rename(web / name)
html = (web / "index.html").read_text()
config = re.search(r"const GODOT_CONFIG = (\{.*\});", html)
settings = json.loads(config[1])
settings["mainPack"] = name
settings["fileSizes"][name] = settings["fileSizes"].pop("index.pck")
(web / "index.html").write_text(html.replace(config[1], json.dumps(settings)))
worker = (web / "index.service.worker.js").read_text()
assert worker.count('"index.pck"') == 1
worker = worker.replace('"index.pck"', f'"{name}"')
# GitHub lets browsers reuse files for ten minutes, so an update has to ask for fresh ones.
assert worker.count("cache.addAll(CACHED_FILES)") == 1
worker = worker.replace("cache.addAll(CACHED_FILES)", "cache.addAll(CACHED_FILES.map((f) => new Request(f, { cache: 'reload' })))")
(web / "index.service.worker.js").write_text(worker)
print("sound code mended, data is", name)

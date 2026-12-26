#!/usr/bin/env python3
"""Mends Godot's browser sound code after exporting for the web: tools/fix_web.py build/web

As exported, it copies a sound's whole recording every time it plays, and again every time it loops. With eight
engines humming that's megabytes each second, which stutters, and on an iPhone it can end with Safari
running out of memory and reloading the page. Browsers can share one recording and loop it themselves.
"""
import pathlib, sys

page = pathlib.Path(sys.argv[1]) / "index.js"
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
print("sound code mended")

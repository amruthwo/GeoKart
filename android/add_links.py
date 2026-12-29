#!/usr/bin/env python3
"""Lets links open the game: adds them to the compiled manifest in Godot's Android template.

    android/add_links.py AndroidManifest.xml     changes the file in place

geokart://ghost/... and geokart://map/... always work. The website's own links only open the app without asking once the site lists the
app's key in .well-known/assetlinks.json, and until then Android shows the page, which has a button for it.
"""
import struct, sys

ANDROID = "http://schemas.android.com/apk/res/android"
# Names of attributes go with their numbers, so they come first in the list of words.
NAMES = {"scheme": 0x01010027, "host": 0x01010028, "pathPrefix": 0x0101002B, "autoVerify": 0x010104EE}
VIEW = [("action", {"name": "android.intent.action.VIEW"}), ("category", {"name": "android.intent.category.DEFAULT"}),
        ("category", {"name": "android.intent.category.BROWSABLE"})]
FILTERS = [({}, VIEW + [("data", {"scheme": "geokart", "host": "ghost"})]),
           ({}, VIEW + [("data", {"scheme": "geokart", "host": "map"})]),
           ({"autoVerify": True}, VIEW + [("data", {"scheme": "https", "host": "amruthwo.github.io", "pathPrefix": "/GeoKart/ghost.html"})]),
           ({"autoVerify": True}, VIEW + [("data", {"scheme": "https", "host": "amruthwo.github.io", "pathPrefix": "/GeoKart/map.html"})])]

old = open(sys.argv[1], "rb").read()
kind, head, size, count, styles, flags, start, _ = struct.unpack_from("<HHIIIIII", old, 8)
assert kind == 1 and styles == 0 and not flags & 256, "a kind of manifest this doesn't know"
words = []
for i in range(count):
    at = 8 + start + struct.unpack_from("<I", old, 36 + i * 4)[0]
    long, = struct.unpack_from("<H", old, at)
    words.append(old[at + 2:at + 2 + long * 2].decode("utf-16le"))
at = 8 + size
kind, head, size = struct.unpack_from("<HHI", old, at)
assert kind == 0x180
ids = list(struct.unpack_from(f"<{(size - 8) // 4}I", old, at + 8))
at += size
first, more = len(ids), len(NAMES)
assert not set(NAMES) & set(words[:first]), "the links are there already"
words[first:first] = NAMES
ids += NAMES.values()


def moved(i):
    return i + more if i != 0xFFFFFFFF and i >= first else i


def word(text, among=None):
    if text not in words:
        words.append(text)
    return words.index(text)


def element(name, attributes):
    body = b""
    for key, value in attributes.items():
        said = 0xFFFFFFFF if value is True else word(value)
        body += struct.pack("<IIIHBBI", word(ANDROID), words.index(key), said, 8, 0, 0x12 if value is True else 3, 0xFFFFFFFF if value is True else said)
    return struct.pack("<HHIIIIIHHHHHH", 0x102, 16, 36 + len(body), 1, 0xFFFFFFFF, 0xFFFFFFFF, word(name), 20, 20, len(attributes), 0, 0, 0) + body


def ending(name):
    return struct.pack("<HHIIIII", 0x103, 16, 24, 1, 0xFFFFFFFF, 0xFFFFFFFF, word(name))


body, inside, done = bytearray(), [], False
while at < len(old):
    kind, head, size = struct.unpack_from("<HHI", old, at)
    part = bytearray(old[at:at + size])
    at += size
    spots = [12]
    if kind in (0x100, 0x101, 0x103):
        spots += [16, 20]
    elif kind == 0x102:
        spots += [16, 20]
        for i in range(struct.unpack_from("<H", part, 28)[0]):
            a = 36 + i * 20
            spots += [a, a + 4, a + 8] + ([a + 16] if part[a + 15] == 3 else [])
    elif kind == 0x104:
        spots += [16]
    for s in spots:
        struct.pack_into("<I", part, s, moved(struct.unpack_from("<I", part, s)[0]))
    body += part
    if kind == 0x102:
        inside.append(words[struct.unpack_from("<I", part, 20)[0]])
    elif kind == 0x103:
        if inside[-2:] == ["activity-alias", "intent-filter"] and not done:
            done = True
            for about, parts in FILTERS:
                body += element("intent-filter", about)
                for name, attributes in parts:
                    body += element(name, attributes) + ending(name)
                body += ending("intent-filter")
        inside.pop()
assert done, "nothing in this manifest starts the game"
texts, offsets = b"", []
for w in words:
    offsets.append(len(texts))
    texts += struct.pack("<H", len(w)) + w.encode("utf-16le") + b"\0\0"
texts += b"\0" * (-len(texts) % 4)
where = 28 + len(words) * 4
pool = struct.pack("<HHIIIIII", 1, 28, where + len(texts), len(words), 0, 0, where, 0) + struct.pack(f"<{len(words)}I", *offsets) + texts
table = struct.pack("<HHI", 0x180, 8, 8 + len(ids) * 4) + struct.pack(f"<{len(ids)}I", *ids)
open(sys.argv[1], "wb").write(struct.pack("<HHI", 3, 8, 8 + len(pool) + len(table) + len(body)) + pool + table + body)

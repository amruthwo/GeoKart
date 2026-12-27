# Joining from the website

Browsers on https pages can't open plain WebSockets to a phone nearby, and iPhones run pages without https very slowly. This small program answers browsers over WebRTC instead, with no server in between, and passes everything to the game. `page.js` is the browser's half; `tools/fix_web.py` puts it in the website.

The app carries it (`android/make_template.sh`). On a computer: `go build -o door .`, then run the game with `GEOKART_DOOR` set to its full path.

`test.html` measures the connection by itself: `./door -page .`, without `-game`, and open the page from somewhere secure.

`cert.pem` is public on purpose. Browsers want to know the certificate beforehand, so every phone uses the same one. `./door -newcert` makes another; its fingerprint goes in `page.js` and `test.html`.

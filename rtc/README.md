# Joining from a secure page

A trial, not part of the game yet. Browsers on https pages can't open plain WebSockets to a phone nearby, and iPhones run pages without https very slowly. This small program answers them over WebRTC instead, with no server in between.

    go build -o door . && ./door -cert new > door.pem    # put the fingerprint it prints in test.html
    ./door -cert door.pem -page .                        # then open test.html from a secure page

For Android: `CGO_ENABLED=0 GOOS=android GOARCH=arm64 go build -trimpath -ldflags="-s -w -checklinkname=0"`.

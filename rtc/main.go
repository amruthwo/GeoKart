// Lets browsers on secure (https) pages join a race on this phone, over WebRTC. Browsers don't allow plain
// WebSockets from such pages. There is no server in the middle to introduce the two sides, so the browser makes
// up both halves of the introduction: it knows this phone's address from the join code, and picks the name and
// password for this side itself. The first packet carries that name, which is all this side needs.
//
// Everything that arrives is handed to the game's own WebSocket door, and the other way around.
package main

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"crypto/x509/pkix"
	_ "embed"
	"flag"
	"fmt"
	"log"
	"math/big"
	"net"
	"net/http"
	"net/netip"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/coder/websocket"
	"github.com/pion/ice/v4"
	"github.com/pion/stun/v4"
	"github.com/pion/webrtc/v4"
	"github.com/wlynxg/anet"
)

const mostGuests = 12
const full = 48000 // bytes waiting for a browser before the game is kept waiting too, so it notices

// Browsers insist on knowing the certificate beforehand, and the join code has no room for that, so every phone
// uses this one. That makes the key no secret: as with the plain connection, this trusts everyone on the Wi-Fi.
//
//go:embed cert.pem
var certText string

// Hears from every network, but claims a single address. Android doesn't let apps list their networks, and nobody
// is told this address anyway: the browser already knows where to find us.
type anywhere struct{ *net.UDPConn }

func (a anywhere) LocalAddr() net.Addr {
	return &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: a.UDPConn.LocalAddr().(*net.UDPAddr).Port}
}

type door struct {
	mux    *ice.UDPMuxDefault
	cert   webrtc.Certificate
	game   string // the game's WebSocket door, or "" to send everything straight back
	mu     sync.Mutex
	guests map[string]*webrtc.PeerConnection
}

func main() {
	port := flag.Int("port", 24645, "UDP port browsers reach")
	game := flag.String("game", "", "the game's door, such as ws://127.0.0.1:24644; without it, messages come straight back")
	page := flag.String("page", "", "folder to serve on port 8650, for tests")
	fresh := flag.Bool("newcert", false, "print a new certificate and the fingerprint to put in page.js and test.html")
	notes := flag.String("log", "", "file to write to")
	flag.Parse()
	anet.SetAndroidVersion(14) // asks for networks the way new versions allow
	if *notes != "" {
		f, err := os.Create(*notes)
		check(err)
		log.SetOutput(f)
	}

	if *fresh {
		makeCert()
		return
	}
	cert, err := webrtc.CertificateFromPEM(certText)
	check(err)
	socket, err := net.ListenUDP("udp4", &net.UDPAddr{Port: *port})
	check(err)
	d := &door{cert: *cert, game: *game, guests: map[string]*webrtc.PeerConnection{}}
	d.mux = ice.NewUDPMuxDefault(ice.UDPMuxParams{UDPConn: anywhere{socket}, OnUnhandledPacket: d.knock})
	if *page != "" {
		go func() { check(http.ListenAndServe(":8650", http.FileServer(http.Dir(*page)))) }()
	}
	log.Printf("open on UDP %d", *port)
	// Leave together with the game, even when it crashes.
	for parent := os.Getppid(); os.Getppid() == parent; {
		time.Sleep(time.Second)
	}
}

func check(err error) {
	if err != nil {
		log.Fatal(err)
	}
}

// A packet from someone unknown. A browser starts with a STUN message for "<our name>:<its name>".
func (d *door) knock(packet []byte, from netip.AddrPort) {
	if stun.IsMessage(packet) {
		go d.consider(append([]byte(nil), packet...), from) // the packets of everyone else are waiting
	}
}

func (d *door) consider(packet []byte, from netip.AddrPort) {
	m := &stun.Message{Raw: packet}
	if m.Decode() != nil || m.Type != stun.BindingRequest {
		return
	}
	var name stun.Username
	if name.GetFrom(m) != nil {
		return
	}
	ours, theirs, ok := strings.Cut(string(name), ":")
	if !ok || !strings.HasPrefix(ours, "geokart") || len(ours) < 22 || len(ours) > 64 || strings.ContainsAny(theirs, "\r\n ") || len(theirs) > 256 {
		return
	}
	// Only someone who knows the password, which is the same as the name, gets any further.
	if stun.NewShortTermIntegrity(ours).Check(m) != nil {
		return
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	if d.guests[ours] != nil || len(d.guests) >= mostGuests {
		return
	}
	pc, err := d.welcome(ours, theirs)
	if err != nil {
		log.Print("no welcome: ", err)
		return
	}
	d.guests[ours] = pc
	log.Print("knock from ", from)
	time.AfterFunc(20*time.Second, func() {
		if pc.ConnectionState() != webrtc.PeerConnectionStateConnected {
			d.forget(ours)
		}
	})
}

func (d *door) forget(ours string) {
	d.mu.Lock()
	pc := d.guests[ours]
	delete(d.guests, ours)
	d.mu.Unlock()
	if pc != nil {
		_ = pc.Close()
	}
}

func (d *door) welcome(ours, theirs string) (*webrtc.PeerConnection, error) {
	s := webrtc.SettingEngine{}
	s.SetLite(true)
	s.SetICECredentials(ours, ours)
	s.SetICEUDPMux(d.mux)
	s.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	s.SetIncludeLoopbackCandidate(true)
	// The browser's certificate is new every time and there was no way to hear about it.
	s.DisableCertificateFingerprintVerification(true)
	check(s.SetAnsweringDTLSRole(webrtc.DTLSRoleServer))
	pc, err := webrtc.NewAPI(webrtc.WithSettingEngine(s)).NewPeerConnection(webrtc.Configuration{Certificates: []webrtc.Certificate{d.cert}})
	if err != nil {
		return nil, err
	}
	pc.OnConnectionStateChange(func(state webrtc.PeerConnectionState) {
		log.Print("guest is ", state)
		if state == webrtc.PeerConnectionStateFailed || state == webrtc.PeerConnectionStateClosed || state == webrtc.PeerConnectionStateDisconnected {
			go d.forget(ours)
		}
	})
	pc.OnDataChannel(func(c *webrtc.DataChannel) { d.connect(ours, c) })
	offer := "v=0\r\no=- 1 1 IN IP4 0.0.0.0\r\ns=-\r\nt=0 0\r\na=group:BUNDLE 0\r\nm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\nc=IN IP4 0.0.0.0\r\na=mid:0\r\n" +
		"a=ice-ufrag:" + theirs + "\r\na=ice-pwd:unknownunknownunknownunknown\r\na=setup:actpass\r\na=sctp-port:5000\r\na=max-message-size:262144\r\n" +
		"a=fingerprint:sha-256 " + strings.TrimSuffix(strings.Repeat("00:", 32), ":") + "\r\n"
	if err = pc.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeOffer, SDP: offer}); err == nil {
		var answer webrtc.SessionDescription
		if answer, err = pc.CreateAnswer(nil); err == nil {
			err = pc.SetLocalDescription(answer)
		}
	}
	if err != nil {
		_ = pc.Close()
		return nil, err
	}
	return pc, nil
}

// Joins a browser's channel to the game's door.
func (d *door) connect(ours string, c *webrtc.DataChannel) {
	if d.game == "" {
		c.OnMessage(func(m webrtc.DataChannelMessage) {
			if m.IsString {
				log.Printf("NOTE %.600q", m.Data)
				return
			}
			_ = c.Send(m.Data)
		})
		return
	}
	if c.Label() != "game" {
		return
	}
	ctx, stop := context.WithCancel(context.Background())
	inbox := make(chan []byte, 512)
	c.OnMessage(func(m webrtc.DataChannelMessage) {
		select {
		case inbox <- m.Data:
		case <-ctx.Done():
		}
	})
	c.OnClose(func() { stop(); go d.forget(ours) })
	c.OnOpen(func() { go d.carry(ctx, stop, ours, c, inbox) })
}

func (d *door) carry(ctx context.Context, stop func(), ours string, c *webrtc.DataChannel, inbox chan []byte) {
	defer d.forget(ours)
	defer stop()
	link, _, err := websocket.Dial(ctx, d.game, nil)
	if err != nil {
		log.Print("the game isn't answering: ", err)
		return
	}
	defer link.CloseNow()
	link.SetReadLimit(1 << 24)
	go func() {
		defer stop()
		for {
			select {
			case data := <-inbox:
				if link.Write(ctx, websocket.MessageBinary, data) != nil {
					return
				}
			case <-ctx.Done():
				return
			}
		}
	}()
	for {
		_, data, err := link.Read(ctx)
		if err != nil || c.Send(data) != nil {
			break
		}
		for c.BufferedAmount() > full && ctx.Err() == nil {
			time.Sleep(4 * time.Millisecond)
		}
	}
	// Let the last words, such as goodbye, get through.
	for i := 0; i < 50 && c.BufferedAmount() > 0; i++ {
		time.Sleep(10 * time.Millisecond)
	}
	time.Sleep(200 * time.Millisecond)
}

func makeCert() {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	check(err)
	der, err := x509.CreateCertificate(rand.Reader, &x509.Certificate{SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "GeoKart"}, NotBefore: time.Unix(1700000000, 0), NotAfter: time.Unix(4000000000, 0)}, &x509.Certificate{SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "GeoKart"}}, &key.PublicKey, key)
	check(err)
	cert, err := x509.ParseCertificate(der)
	check(err)
	c := webrtc.CertificateFromX509(key, cert)
	text, err := c.PEM()
	check(err)
	fmt.Print(text)
	fmt.Fprintf(os.Stderr, "fingerprint %s\n", strings.ToUpper(strings.TrimSuffix(fmt.Sprintf("% x", sha256.Sum256(der)), " ")))
}

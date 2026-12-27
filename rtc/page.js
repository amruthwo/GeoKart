// Lets the website reach a phone hosting a game. Secure pages can't open plain WebSockets to an address on the
// Wi-Fi, so this stands in for them and goes over WebRTC, to rtc/main.go on the phone. There is nobody in between
// to introduce the two sides, so the browser writes the phone's half of the introduction as well.
if (window.isSecureContext && window.RTCPeerConnection) (() => {
	const CERT = '40:C5:25:1C:F6:27:AD:94:B5:E7:F8:1B:0C:32:A6:6B:C0:73:CD:25:60:2A:BE:DC:D3:DF:02:27:1F:65:06:D2';
	const PORT = 24645, PATIENCE = 7000;
	const Plain = window.WebSocket;
	// Chrome on computers can also connect the plain way once the player agrees, which reaches older versions.
	const agent = navigator.userAgentData;
	const plainWorks = !!agent && !agent.mobile && agent.brands.some((b) => b.brand === 'Chromium' && +b.version >= 147);
	class Direct {
		constructor(url, host) {
			Object.assign(this, { CONNECTING: 0, OPEN: 1, CLOSING: 2, CLOSED: 3, readyState: 0, protocol: '', binaryType: 'arraybuffer', url });
			this.timer = setTimeout(() => this.fail(), PATIENCE);
			this.start(host).catch(() => this.fail());
		}
		async start(host) {
			const name = 'geokart' + [...crypto.getRandomValues(new Uint8Array(20))].map((b) => (b % 36).toString(36)).join('');
			const pc = this.pc = new RTCPeerConnection();
			const channel = this.channel = pc.createDataChannel('game');
			channel.binaryType = 'arraybuffer';
			channel.onopen = () => { if (this.readyState === 0 && !this.plain) { clearTimeout(this.timer); this.readyState = 1; this.onopen?.({}); } };
			channel.onmessage = (e) => { if (this.readyState === 1) this.onmessage?.({ data: e.data }); };
			channel.onclose = () => this.end();
			pc.onconnectionstatechange = () => { if (pc.connectionState === 'failed') this.readyState === 0 ? this.fail() : this.end(); };
			await pc.setLocalDescription(await pc.createOffer());
			await pc.setRemoteDescription({ type: 'answer', sdp: ['v=0', 'o=- 1 1 IN IP4 0.0.0.0', 's=-', 't=0 0', 'a=ice-lite', 'a=group:BUNDLE 0',
				`m=application ${PORT} UDP/DTLS/SCTP webrtc-datachannel`, `c=IN IP4 ${host}`, 'a=mid:0', `a=ice-ufrag:${name}`, `a=ice-pwd:${name}`,
				`a=fingerprint:sha-256 ${CERT}`, 'a=setup:passive', 'a=sctp-port:5000', 'a=max-message-size:262144',
				`a=candidate:1 1 UDP 2130706431 ${host} ${PORT} typ host`, 'a=end-of-candidates', ''].join('\r\n') });
		}
		fail() {
			if (this.readyState !== 0 || this.plain) return;
			clearTimeout(this.timer);
			this.pc?.close();
			if (!plainWorks) return this.end();
			const plain = this.plain = new Plain(this.url);
			plain.binaryType = 'arraybuffer';
			plain.onopen = () => { this.readyState = 1; this.onopen?.({}); };
			plain.onmessage = (e) => this.onmessage?.(e);
			plain.onclose = () => this.end();
		}
		end() {
			if (this.readyState === 3 || (this.plain && this.plain.readyState < 2)) return;
			clearTimeout(this.timer);
			this.readyState = 3;
			this.pc?.close();
			this.onclose?.({ code: 1000, reason: '', wasClean: true });
		}
		get bufferedAmount() { return (this.plain || this.channel)?.bufferedAmount || 0; }
		send(data) { (this.plain || this.channel).send(data); }
		close() {
			if (this.readyState > 1) return;
			this.readyState = 2;
			this.plain?.close();
			// The channel sends what's left first.
			this.channel?.close();
			setTimeout(() => this.end(), 300);
		}
	}
	window.WebSocket = function (url, protocols) {
		const at = /^ws:\/\/(\d+\.\d+\.\d+\.\d+):\d+/.exec(url);
		return at ? new Direct(url, at[1]) : new Plain(url, protocols);
	};
})();

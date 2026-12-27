// Notes on how the game is doing, kept in this browser and sent nowhere. An iPhone closes a page that takes too
// much memory without a word and opens it again. The next visit finds the notes of the last one, and Settings shows
// how it ended.
window.GEOKART_DIARY = (() => {
	const KEY = 'geokart-diary', MOST = 4;
	const read = () => { try { const all = JSON.parse(localStorage.getItem(KEY)); return Array.isArray(all) ? all : []; } catch { return []; } };
	const kind = performance.getEntriesByType('navigation')[0]?.type || '';
	const past = read().slice(-(MOST - 1));
	const now = { began: Date.now(), last: Date.now(), kind, end: '', hidden: document.hidden, trouble: '', tracks: [] };
	const save = () => { now.last = Date.now(); try { localStorage.setItem(KEY, JSON.stringify([...past, now])); } catch {} };
	let memory = null;
	const look = (got) => { for (const one of Object.values((got.instance || got).exports)) if (one instanceof WebAssembly.Memory) memory = one; return got; };
	for (const how of ['instantiate', 'instantiateStreaming']) {
		const plain = WebAssembly[how];
		if (plain) WebAssembly[how] = (...all) => plain.apply(WebAssembly, all).then(look);
	}
	// All the sound ever unpacked, 4 bytes a sample. If this climbs with every race, sounds are loaded again each time.
	let sound = 0;
	const makes = window.BaseAudioContext?.prototype;
	if (makes) {
		const plain = makes.createBuffer, unpack = makes.decodeAudioData;
		const count = (b) => { sound += b.length * b.numberOfChannels * 4; return b; };
		makes.createBuffer = function (...all) { return count(plain.apply(this, all)); };
		makes.decodeAudioData = function (...all) { const got = unpack.apply(this, all); got?.then(count, () => {}); return got; };
	}
	const trouble = (words) => { now.trouble = String(words).slice(0, 80); save(); };
	addEventListener('error', (e) => trouble(e.message || 'error'));
	addEventListener('unhandledrejection', (e) => trouble(e.reason?.message || e.reason));
	addEventListener('webglcontextlost', () => trouble('graphics lost'), true);
	addEventListener('pagehide', () => { now.end = 'closed'; save(); });
	addEventListener('pageshow', () => { now.end = ''; save(); });
	document.addEventListener('visibilitychange', () => { now.hidden = document.hidden; save(); });
	save();
	const clock = (s) => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
	const MB = (n) => Math.round(n / 1e6);
	return {
		sound: () => sound,
		// The game calls this every few seconds: the track, what's going on, seconds into the race, bytes for graphics.
		note(track, doing, seconds, graphics) {
			let t = now.tracks[now.tracks.length - 1];
			if (!t || t.track !== track || (t.raced && seconds < t.seconds)) {
				t = { track, raced: false, game: 0, graphics: 0 };
				now.tracks.push(t);
				if (now.tracks.length > 12) now.tracks.shift();
			}
			t.doing = doing; t.seconds = seconds; t.raced ||= seconds > 0;
			t.game = memory ? MB(memory.buffer.byteLength) : 0;
			t.graphics = Math.max(t.graphics, MB(graphics));
			t.sound = MB(sound);
			save();
		},
		// The visits before this one, newest first: [[title, line, line...], ...]
		told: () => past.slice().reverse().map((v) => {
			const at = v.tracks[v.tracks.length - 1];
			const how = v.end ? 'CLOSED NORMALLY' : v.hidden ? 'ENDED WHILE HIDDEN' : 'CUT OFF';
			const title = `${new Date(v.began).toTimeString().slice(0, 5)}, ${Math.round((v.last - v.began) / 60000)} MIN: ${how}`;
			return [title, ...(at && !v.end ? [`${at.doing} ON ${at.track} ${at.seconds > 0 ? 'AT ' + clock(at.seconds) : ''}`.trim()] : []),
				...v.tracks.slice(-4).map((t) => `${t.track}: ${t.game} + ${t.graphics} + ${t.sound} MB`), ...(v.trouble ? [v.trouble.toUpperCase()] : [])];
		}),
	};
})();

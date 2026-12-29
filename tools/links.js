// Links to a friend's ghost, and sheets for sending and pasting. Browsers only share or read what was copied right
// after a tap on something of the page's own, and the game's buttons are just a drawing to them.
window.GEOKART_LINKS = (() => {
	let link = '';
	if (location.hash.startsWith('#ghost=')) {
		link = location.hash;
		history.replaceState(null, '', location.pathname + location.search);
	}
	let open = null;
	const close = () => { open?.remove(); open = null; document.getElementById('canvas')?.focus(); };
	const sheet = (title, more) => {
		close();
		open = document.createElement('div');
		open.style.cssText = 'position:fixed;inset:0;z-index:8;background:#120829e6;display:flex;flex-direction:column;gap:12px;align-items:center;justify-content:center;font:italic 900 20px sans-serif;color:#ffd23f;text-align:center;padding:16px';
		for (const kind of ['keydown', 'keyup', 'keypress', 'touchstart', 'touchmove', 'touchend', 'mousedown', 'mouseup', 'pointerdown', 'pointerup', 'paste'])
			open.addEventListener(kind, (e) => e.stopPropagation());
		const words = document.createElement('div');
		words.textContent = title;
		const row = document.createElement('div');
		row.style.cssText = 'display:flex;gap:14px;flex-wrap:wrap;justify-content:center';
		open.append(words, ...more, row);
		document.body.append(open);
		return { words, button(text, color, tap) {
			const b = document.createElement('button');
			b.textContent = text;
			b.style.cssText = `font:inherit;color:#fff;background:${color};border:3px solid #120829;border-radius:10px;padding:14px 26px`;
			b.onclick = tap;
			row.append(b);
		} };
	};
	return {
		take() { const at = link; link = ''; return at; },
		share(text) {
			const s = sheet('SEND IT TO A FRIEND', []);
			if (navigator.share) s.button('SHARE', '#26b859', () => navigator.share({ text }).then(close, () => {}));
			if (navigator.clipboard) s.button('COPY', '#1a85db', () => navigator.clipboard.writeText(text).then(() => { s.words.textContent = 'COPIED'; setTimeout(close, 700); }, () => { s.words.textContent = "THIS BROWSER WON'T COPY"; }));
			s.button('CLOSE', '#452e85', close);
		},
		paste(then) {
			const box = document.createElement('textarea');
			box.placeholder = 'or hold here and paste';
			box.style.cssText = 'font:16px sans-serif;width:min(80vw,460px);height:64px;border-radius:8px;padding:8px;-webkit-user-select:text;user-select:text';
			const done = (text) => { if (text.trim()) { close(); then(text); } };
			box.oninput = () => done(box.value);
			const s = sheet("PASTE YOUR FRIEND'S MESSAGE", [box]);
			if (navigator.clipboard?.readText) s.button('PASTE', '#26b859', () => navigator.clipboard.readText().then(done, () => { s.words.textContent = 'HOLD THE WHITE BOX AND PICK PASTE'; }));
			s.button('CLOSE', '#452e85', close);
		},
	};
})();

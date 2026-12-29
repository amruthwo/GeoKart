// Links to a friend's ghost or map, and sheets for sending and pasting. Browsers only share or read what was copied right
// after a tap on something of the page's own, and the game's buttons are just a drawing to them.
window.GEOKART_LINKS = (() => {
	let link = '';
	if (/^#(ghost|map)=/.test(location.hash)) {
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
		card(data, text, name) {
			const bytes = Uint8Array.from(atob(data), (c) => c.charCodeAt(0));
			const file = new File([bytes], name || 'geokart-ghost.png', { type: 'image/png' });
			const at = URL.createObjectURL(file);
			const show = document.createElement('img');
			show.src = at;
			show.style.cssText = 'max-height:62vh;max-width:80vw;border-radius:8px;-webkit-touch-callout:default';
			const s = sheet('SEND IT TO A FRIEND', [show]);
			if (navigator.canShare?.({ files: [file] })) s.button('SHARE', '#26b859', () => navigator.share({ files: [file], text }).then(close, () => {}));
			s.button('SAVE', '#1a85db', () => { const a = document.createElement('a'); a.href = at; a.download = file.name; a.click(); });
			s.button('CLOSE', '#452e85', close);
		},
		paste(then, cards) {
			const box = document.createElement('textarea');
			box.placeholder = 'or hold here and paste';
			box.style.cssText = 'font:16px sans-serif;width:min(80vw,460px);height:64px;border-radius:8px;padding:8px;-webkit-user-select:text;user-select:text';
			const done = (text) => { if (text.trim()) { close(); then(text); } };
			box.oninput = () => done(box.value);
			const s = sheet("PASTE YOUR FRIEND'S MESSAGE", [box]);
			if (cards) {
				s.words.textContent = "PASTE YOUR FRIEND'S MESSAGE, OR PICK THEIR CARD";
				const pick = document.createElement('input');
				pick.type = 'file';
				pick.accept = 'image/*';
				pick.onchange = async () => {
					if (!pick.files[0]) return;
					try {
						// Whatever kind of picture it is, the game gets one it knows.
						const from = document.createElement('img');
						from.src = URL.createObjectURL(pick.files[0]);
						await from.decode();
						const fit = Math.min(1, 2000 / Math.max(from.naturalWidth, from.naturalHeight));
						const c = document.createElement('canvas');
						c.width = Math.round(from.naturalWidth * fit);
						c.height = Math.round(from.naturalHeight * fit);
						c.getContext('2d').drawImage(from, 0, 0, c.width, c.height);
						done('PICTURE:' + c.toDataURL('image/png').split(',')[1]);
					} catch { s.words.textContent = "THAT PICTURE DOESN'T OPEN"; }
				};
				s.button('PICK A CARD', '#f24066', () => pick.click());
			}
			if (navigator.clipboard?.readText) s.button('PASTE', '#26b859', () => navigator.clipboard.readText().then(done, () => { s.words.textContent = 'HOLD THE WHITE BOX AND PICK PASTE'; }));
			s.button('CLOSE', '#452e85', close);
		},
	};
})();

// rp_ui: gemeinsame Helfer aller Oberflächen. Nutzung: README.md
(() => {
    const ICONS = {
        user: '<circle cx="12" cy="8" r="4"/><path d="M4.5 20c.8-3.6 3.8-5.5 7.5-5.5s6.7 1.9 7.5 5.5"/>',
        plus: '<path d="M12 5v14M5 12h14"/>',
        trash: '<path d="M4 7h16M9 7V4.5h6V7M6.5 7l.8 12.5h9.4L17.5 7M10 11v5M14 11v5"/>',
        back: '<path d="M14.5 5.5 8 12l6.5 6.5"/>',
        close: '<path d="m6 6 12 12M18 6 6 18"/>',
        next: '<path d="M9.5 5.5 16 12l-6.5 6.5"/>',
        play: '<path d="M8 5.5v13l10.5-6.5z"/>',
        check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
        retry: '<path d="M19 12a7 7 0 1 1-2.1-5M19.5 4v4h-4"/>',
        heart: '<path d="M12 20S4 15.2 4 9.4A4.4 4.4 0 0 1 12 6.8a4.4 4.4 0 0 1 8 2.6C20 15.2 12 20 12 20z"/>',
        shield: '<path d="M12 3.5 5 6v5.5c0 4.3 2.9 7.4 7 9 4.1-1.6 7-4.7 7-9V6z"/>',
        food: '<path d="M7 3.5V9a2.5 2.5 0 0 0 5 0V3.5M9.5 3.5v17M17 20.5v-17c-2 1.2-3 3.7-3 6.5 0 2 1 3.5 3 3.5"/>',
        drop: '<path d="M12 3.5s6.5 6.6 6.5 11a6.5 6.5 0 0 1-13 0c0-4.4 6.5-11 6.5-11z"/>',
        cash: '<rect x="3" y="6.5" width="18" height="11" rx="1.5"/><circle cx="12" cy="12" r="2.5"/>',
        bank: '<path d="M4 9.5 12 4l8 5.5zM6 12.5v4.5M10 12.5v4.5M14 12.5v4.5M18 12.5v4.5M4 20h16"/>',
        pin: '<path d="M12 20.5s6.5-5.9 6.5-10.7a6.5 6.5 0 0 0-13 0c0 4.8 6.5 10.7 6.5 10.7z"/><circle cx="12" cy="9.8" r="2.25"/>',
        fuel: '<path d="M5 20.5V5a1.5 1.5 0 0 1 1.5-1.5h6A1.5 1.5 0 0 1 14 5v15.5M3.5 20.5h12M7.5 7h4v3.5h-4zM14 13h1.5a1.5 1.5 0 0 1 1.5 1.5V16a1.5 1.5 0 0 0 3 0V8.5L17 5.5"/>',
        bag: '<path d="M6 10.5A6 6 0 0 1 12 4.5a6 6 0 0 1 6 6V19a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 6 19zM9.5 4.800V3h5v1.800M9 13h6v4H9z"/>',
        bucket: '<path d="M5 8h14l-1.800 11.500a1.200 1.200 0 0 1-1.200 1H8a1.200 1.200 0 0 1-1.200-1zM5.500 8a6.500 5 0 0 1 13 0"/>',
        pocket: '<path d="M5 4.5h14V13c0 4-3 6.5-7 7.5-4-1-7-3.5-7-7.5zM5 8.5h14"/>',
        wallet: '<path d="M4 7.5A1.5 1.5 0 0 1 5.5 6H17v3M4 7.5V18a1.5 1.5 0 0 0 1.5 1.5H20V9H5.5A1.5 1.5 0 0 1 4 7.5zM16 14.200h.1"/>',
        belt: '<path d="M3 9h18v6H3zM9 7.5h6v9H9zM12 12h3"/>',
        ground: '<path d="M12 3.5v9.5M8 9.5l4 4 4-4M4 17.5h16M7 20.5h10"/>',
        chest: '<path d="M4 9.5 6 5h12l2 4.5V19H4zM4 9.5h16M10 9.5V13h4V9.5"/>',
        weight: '<path d="M7 8.5h10l2.5 11h-15zM12 8.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z"/>',
        give: '<path d="M3.5 13.5 7 12l4 2h3.5a1.5 1.5 0 0 1 0 3H11M14.5 16l4.5-2.5a1.400 1.400 0 0 1 1.5 2.300L14 20.5H8l-4.5-2M14.5 4v6M11.5 7h6"/>',
        split: '<path d="M12 4v5M12 9c0 4-6 3-6 9M12 9c0 4 6 3 6 9M3.5 15.5 6 18l2.5-2.5M15.5 15.5 18 18l2.5-2.5"/>',
        hand: '<path d="M8 12V6.5a1.5 1.5 0 0 1 3 0V11M11 10.5V5a1.5 1.5 0 0 1 3 0v5.5M14 11V6.5a1.5 1.5 0 0 1 3 0V14c0 4-2.5 6.5-6 6.5-3 0-4.5-1.5-6-4.5l-1.5-3c-.5-1.200 1-2 2-1L8 14"/>',
        key: '<circle cx="8" cy="16" r="4"/><path d="m11 13 8.5-8.5M15.5 8.500l3 3M18 6l1.500 1.5"/>',
        phone: '<path d="M6.5 3.5h3l1.5 4-2 1.500a11 11 0 0 0 6 6l1.500-2 4 1.500v3a2 2 0 0 1-2 2A16 16 0 0 1 4.500 5.500a2 2 0 0 1 2-2z"/>',
        message: '<path d="M12 4.500c4.700 0 8.500 3 8.500 7s-3.800 7-8.500 7c-1 0-2-.1-2.900-.4L4.500 20l1.200-3.600c-1.400-1.300-2.200-3-2.200-4.900 0-4 3.800-7 8.500-7z"/>',
        contacts: '<circle cx="9.500" cy="8.500" r="3.500"/><path d="M3 19.500c.6-3.200 3.200-5 6.500-5s5.900 1.800 6.500 5M15.500 5.300a3.500 3.500 0 0 1 0 6.400M18 14.900c1.600.8 2.700 2.400 3 4.600"/>',
        settings: '<path d="M4 7h9M17 7h3M4 12h3M11 12h9M4 17h7M15 17h5"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="13" cy="17" r="2"/>',
        mic: '<rect x="9" y="3.500" width="6" height="11" rx="3"/><path d="M5.500 11.500a6.500 6.500 0 0 0 13 0M12 18v2.500"/>',
        micoff: '<path d="M9 9v2.500a3 3 0 0 0 4.500 2.600M15 11V6.500a3 3 0 0 0-5.700-1.300M5.500 11.500a6.500 6.500 0 0 0 10.300 5.300M18.300 13c.1-.5.2-1 .2-1.500M12 18v2.500M4 4l16 16"/>',
        search: '<circle cx="10.500" cy="10.500" r="6"/><path d="m15 15 5 5"/>',
        send: '<path d="M12 19.500V5M6 11l6-6 6 6"/>',
        lock: '<rect x="5.500" y="10.500" width="13" height="9.500" rx="2"/><path d="M8.500 10.500V7.500a3.500 3.500 0 0 1 7 0v3"/>',
        bell: '<path d="M6 16.500V11a6 6 0 0 1 12 0v5.500l1.500 1.500h-15zM10 20.500h4"/>',
        silent: '<path d="M8 6.500a6 6 0 0 1 10 4.500v4M6 11v5.500L4.500 18H16M10 20.500h4M4 4l16 16"/>',
        clock: '<circle cx="12" cy="12" r="8.500"/><path d="M12 7v5l3.500 2"/>',
        keypad: '<path d="M6 6h.01M12 6h.01M18 6h.01M6 12h.01M12 12h.01M18 12h.01M6 18h.01M12 18h.01M18 18h.01"/>',
        backspace: '<path d="M9 6h10.5v12H9l-5.5-6z"/><path d="m12 9.5 5 5M17 9.5l-5 5"/>',
        incoming: '<path d="M18 6 7 17M7 9v8h8"/>',
        outgoing: '<path d="M6 18 17 7M9 7h8v8"/>',
        sort: '<path d="M7 5v14M4 16l3 3 3-3M13 6h7M13 12h5M13 18h3"/>',
    };
    const handlers = {};
    const resource = location.hostname.startsWith('cfx-nui-') || !window.GetParentResourceName
        ? location.hostname.replace('cfx-nui-', '') : window.GetParentResourceName();

    window.addEventListener('message', ({ data }) => {
        if (data && handlers[data.action]) handlers[data.action](data.data);
    });

    // Läuft die Seite als App im Handy (rp_phone), erfährt es, wann getippt wird und wann Esc kommt.
    if (window.name === 'rp_phone_app') {
        const tell = (action, data) => window.parent.postMessage({ action, data }, '*');
        document.documentElement.classList.add('in-phone');
        document.head.append(Object.assign(document.createElement('link'), { rel: 'stylesheet', href: 'https://cfx-nui-rp_phone/web/app.css' }));
        const isField = (node) => Boolean(node && node.matches('input:not([type=range]):not([type=checkbox]), textarea'));
        document.addEventListener('focusin', (event) => tell('appTyping', isField(event.target)));
        document.addEventListener('focusout', (event) => { if (!isField(event.relatedTarget)) tell('appTyping', false); });
        document.addEventListener('keydown', (event) => { if (event.key === 'Escape') tell('appEscape'); });
    }

    window.UI = {
        // Nachricht vom Client-Skript: SendNUIMessage({ action = 'open', data = {...} })
        on(action, fn) { handlers[action] = fn; },

        // Anfrage an das Client-Skript (RegisterNUICallback). Fehler: { ok: false, error: 'code' }
        async post(name, data = {}) {
            try {
                const res = await fetch(`https://${resource}/${name}`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify(data),
                });
                return await res.json();
            } catch {
                return { ok: false, error: 'internal_error' };
            }
        },

        // Element bauen: UI.el('button', { class: 'ui-btn', onclick: fn }, UI.icon('plus'), 'Text')
        // Texte landen immer als Text, nie als HTML.
        el(tag, props = {}, ...children) {
            const node = document.createElement(tag);
            for (const [key, value] of Object.entries(props)) {
                if (key.startsWith('on')) node.addEventListener(key.slice(2), value);
                else if (value === true) node.setAttribute(key, '');
                else if (value !== false && value != null) node.setAttribute(key, value);
            }
            node.append(...children.flat().filter((child) => child != null && child !== false));
            return node;
        },

        icon(name) {
            const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
            const attributes = {
                class: 'ui-icon', viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor',
                'stroke-width': 1.75, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': true,
            };
            for (const key in attributes) svg.setAttribute(key, attributes[key]);
            svg.innerHTML = ICONS[name] || '';
            return svg;
        },

        // Regler mit Beschriftung und Wert. Liefert das Element.
        // values: Liste der wählbaren Werte (sonst min, max, step) | arrows: Pfeile zum Durchschalten
        // format(wert, position, anzahl): Text rechts | colors: Liste [r, g, b], ein Eintrag je Wert
        slider({ label, values, min = 0, max = 1, step = 1, value, arrows, format, colors, onchange }) {
            const list = values;
            const first = list ? 0 : min;
            const last = list ? Math.max(0, list.length - 1) : max;
            const start = list ? Math.max(0, list.indexOf(value)) : value;
            const range = UI.el('input', { class: 'ui-range', type: 'range', min: first, max: last, step: list ? 1 : step, value: start, 'aria-label': label, disabled: first === last });
            const text = UI.el('span');
            const chip = colors && UI.el('span', { class: 'ui-slider__chip' });
            const rgb = (color) => `rgb(${color.join(',')})`;

            const current = () => (list ? list[Number(range.value)] : Number(range.value));
            const show = () => {
                const shown = format ? format(current(), Number(range.value) + 1, last + 1) : String(current());
                text.textContent = shown;
                range.setAttribute('aria-valuetext', shown);
                if (chip && colors[range.value]) chip.style.background = rgb(colors[range.value]);
            };
            const move = (delta) => {
                const next = Number(range.value) + delta;
                range.value = next > last ? first : next < first ? last : next;
                show();
                onchange(current());
            };
            range.addEventListener('input', () => { show(); onchange(current()); });
            if (colors && colors.length) {
                const part = 100 / colors.length;
                const stops = colors.map((color, i) => `${rgb(color)} ${i * part}% ${(i + 1) * part}%`);
                range.style.setProperty('--ui-track', `linear-gradient(to right, ${stops.join(',')})`);
            }
            const arrow = (name, title, delta) => arrows && UI.el('button', {
                class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': `${label}: ${title}`, disabled: first === last, onclick: () => move(delta),
            }, UI.icon(name));
            show();
            return UI.el('div', { class: 'ui-slider' },
                UI.el('div', { class: 'ui-slider__top' }, UI.el('span', {}, label), UI.el('span', { class: 'ui-slider__value' }, text, chip)),
                UI.el('div', { class: 'ui-slider__row' }, arrow('back', 'zurück', -1), range, arrow('next', 'weiter', 1)));
        },

        // Anzeige von 0 bis 100 mit Symbol. Liefert das Element, neuer Wert: meter.set(80, istKritisch)
        meter({ icon, label }) {
            const fill = UI.el('div', { class: 'ui-meter__fill' });
            const node = UI.el('div', { class: 'ui-meter', role: 'meter', 'aria-label': label, 'aria-valuemin': 0, 'aria-valuemax': 100 },
                UI.icon(icon), UI.el('div', { class: 'ui-meter__track' }, fill));
            node.set = (value, critical = false) => {
                fill.style.width = `${value}%`;
                node.setAttribute('aria-valuenow', value);
                node.classList.toggle('ui-meter--critical', critical);
            };
            return node;
        },

        money: (amount) => `${Number(amount).toLocaleString('de-DE')} $`,
        // '1998-04-12' wird '12.04.1998'
        date: (iso) => iso.split('-').reverse().join('.'),
    };
})();

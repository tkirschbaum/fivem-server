// Zusätzliche Linien-Symbole, gefüllte App-Symbole und das Wetterbild
const LINES = {
    star: '<path d="m12 3.800 2.500 5.200 5.700.8-4.100 4 1 5.700-5.100-2.700-5.100 2.700 1-5.700-4.100-4 5.700-.8z"/>',
    smile: '<circle cx="12" cy="12" r="8.500"/><path d="M8.500 14c.8 1.400 2 2.200 3.500 2.200s2.700-.8 3.500-2.200M9 9.500v.1M15 9.500v.1"/>',
    wrench: '<path d="M14.500 6.500a4.500 4.500 0 0 0-5.700 5.700L3.800 17.200a2.100 2.100 0 0 0 3 3l5-5a4.500 4.500 0 0 0 5.700-5.700l-2.700 2.700-2.700-.6-.6-2.700z"/>',
    taxi: '<path d="M4.500 17.500v-5l2-5h11l2 5v5zM4.500 12.500h15M9.500 7.500V5h5v2.500M6.500 17.500v2M17.500 17.500v2M7.800 15h.1M16.200 15h.1"/>',
    share: '<path d="M12 14.500v-10M8 8l4-4 4 4M6.500 11.500h-1V20h13v-8.500h-1"/>',
    image: '<rect x="3.500" y="5" width="17" height="14" rx="3"/><circle cx="9" cy="10" r="1.500"/><path d="m4 17 5-4 3.500 2.500L16 12l4.500 4"/>',
    note: '<path d="M9 17.500V6l10-2v11.500"/><circle cx="6.500" cy="17.500" r="2.500"/><circle cx="16.500" cy="15.500" r="2.500"/>',
    volume: '<path d="M4 9.500h3.500L12 5.500v13l-4.500-4H4zM15.500 9a4 4 0 0 1 0 6M18 6.500a7.500 7.500 0 0 1 0 11"/>',
    mask: '<path d="M3.500 11h17M6.500 11l1.300-5.500h8.400L17.500 11"/><circle cx="7.500" cy="16" r="2.800"/><circle cx="16.500" cy="16" r="2.800"/><path d="M10.300 15.500c1-.7 2.400-.7 3.400 0"/>',
    size: '<path d="M4 9V4h5M20 15v5h-5M4 4l6 6M20 20l-6-6"/>',
    frame: '<rect x="6.500" y="3" width="11" height="18" rx="3"/><path d="M10.500 5.800h3"/>',
    hangup: '<path d="M3.500 14.500c-.4-1.700.3-3.300 1.800-4.100a14 14 0 0 1 13.400 0c1.500.8 2.200 2.400 1.800 4.100l-.3 1.200-4.300-.9-.4-2.600a12 12 0 0 0-7 0l-.4 2.600-4.300.9z" fill="currentColor"/>',
    call: '<path d="M6.500 3.500h3l1.500 4-2 1.500a11 11 0 0 0 6 6l1.500-2 4 1.500v3a2 2 0 0 1-2 2A16 16 0 0 1 4.500 5.500a2 2 0 0 1 2-2z" fill="currentColor"/>',
};
LINES.keypad = [6, 12, 18].map((y) => [6, 12, 18].map((x) => `<circle cx="${x}" cy="${y}" r="1.100" fill="currentColor"/>`).join('')).join('');
function icon(name) {
    const svg = UI.icon(name);
    if (LINES[name]) svg.innerHTML = LINES[name];
    return svg;
}

const gear = Array.from({ length: 8 }, (_, i) => `<rect x="10.300" y="2.200" width="3.400" height="5" rx="1.100" transform="rotate(${i * 45} 12 12)"/>`).join('');
const GLYPHS = {
    phone: LINES.call.replace(' fill="currentColor"', ''),
    message: '<path d="M12 3.800c5 0 9 3.300 9 7.500s-4 7.500-9 7.500c-1 0-2-.1-2.900-.4-1 .9-2.700 1.800-4.700 1.900.8-.9 1.400-2 1.500-3.200C4 15.700 3 13.600 3 11.300c0-4.200 4-7.500 9-7.500z"/>',
    contacts: '<circle cx="12" cy="8" r="4.200"/><path d="M3.800 20.200c.5-4.400 3.900-6.700 8.200-6.700s7.700 2.300 8.200 6.700z"/>',
    bank: '<path d="M12 2.800 21 8v1.800H3V8zM5 11.300h2.600v6H5zM10.700 11.300h2.600v6h-2.600zM16.400 11.300H19v6h-2.600zM3 18.800h18v2.400H3z"/>',
    settings: `${gear}<path fill-rule="evenodd" d="M12 4.700a7.300 7.300 0 1 0 0 14.600 7.300 7.300 0 0 0 0-14.600zm0 4.300a3 3 0 1 1 0 6 3 3 0 0 1 0-6z"/>`,
    services: '<path d="M6 17v-4.500a6 6 0 0 1 12 0V17zM4 18.300h16v2.700H4zM11.100 1.800h1.800v2.700h-1.800zM3.200 5.100l1.300-1.300 1.900 1.900-1.300 1.300zM20.800 5.100l-1.300-1.300-1.900 1.900 1.300 1.300z"/>',
    shield: '<path d="M12 2.500 4 5.500v6c0 5 3.400 8.500 8 10 4.600-1.500 8-5 8-10v-6z"/>',
    key: '<path fill-rule="evenodd" d="M8 10.200a5.600 5.600 0 1 0 5.300 7.400h1.900l1.500-1.500 1.500 1.500h1.600l1.700-2.300-1.700-2.100h-6.500A5.600 5.600 0 0 0 8 10.200zm-1.600 4a1.600 1.600 0 1 1 0 3.200 1.600 1.600 0 0 1 0-3.200z" transform="translate(0 -3.800)"/>',
};
GLYPHS.home = '<path d="M12 2.800 2.800 10.600l1.300 1.600L5.500 11v9.200h4.700v-5.700h3.600v5.700h4.700V11l1.400 1.200 1.300-1.600z"/>';
function glyph(name) {
    if (!GLYPHS[name]) return icon(name || 'plus');
    const svg = UI.icon('');
    svg.setAttribute('fill', 'currentColor');
    svg.setAttribute('stroke', 'none');
    svg.innerHTML = GLYPHS[name];
    return svg;
}

// Wetter aus dem Spiel: clear, clouds, rain, thunder, fog, snow
function weatherArt(kind, night) {
    const svg = UI.icon('');
    svg.setAttribute('class', 'weather__art');
    svg.setAttribute('viewBox', '0 0 64 48');
    svg.setAttribute('stroke-width', '3');
    const light = night
        ? '<path d="M40 5a15 15 0 1 0 15 20A13 13 0 0 1 40 5z" fill="#fff3c9" stroke="none"/>'
        : `<g stroke="#ffd34f">${[0, 45, 90, 135, 180, 225, 270, 315].map((angle) => `<path d="M42 2.500v3.500" transform="rotate(${angle} 42 18)"/>`).join('')}</g><circle cx="42" cy="18" r="9.500" fill="#ffd34f" stroke="none"/>`;
    const cloud = (fill) => `<path d="M16 38a9 9 0 0 1-.6-18A13 13 0 0 1 40 17.500 10.300 10.300 0 0 1 42.500 38z" fill="${fill}" stroke="none"/>`;
    const drops = '<path d="M18 42l-2 4M28 42l-2 4M38 42l-2 4" stroke="#8fd0ff"/>';
    svg.innerHTML = {
        clear: light, clouds: light + cloud('#fff'), rain: cloud('#e6edf7') + drops, thunder: `${cloud('#c9d2e3')}<path d="M31 30l-6 9h6l-3 8 9-11h-6l3-6z" fill="#ffd34f" stroke="none"/>`,
        fog: `${cloud('#e9eef5')}<path d="M12 43h30M20 47h26" stroke="#ffffffaa"/>`, snow: `${cloud('#fff')}<path d="M18 44h.1M28 46h.1M38 44h.1" stroke="#fff" stroke-width="4"/>`,
    }[kind] || light;
    return svg;
}

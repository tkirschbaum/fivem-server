// Zeichnet ein Autobahnschild mit Leuchtpunkten. Benutzt von sign.html (im Spiel) und von der Vorschau im Polizeicomputer.
function drawSign(canvas, sign) {
    const W = canvas.width, H = canvas.height, c = canvas.getContext('2d');
    const amber = '#ffb52e', red = '#ff3b30';
    const symbol = sign?.symbol || 'none', lines = String(sign?.text || '').toUpperCase().split('\n').filter(Boolean).slice(0, 3);
    c.fillStyle = '#07080a';
    c.fillRect(0, 0, W, H);
    c.lineJoin = c.lineCap = 'round';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    const font = (size) => { c.font = `700 ${size}px 'RP Inter', 'Segoe UI', sans-serif`; };
    let left = 0;
    if (symbol !== 'none') {
        const r = H * 0.38, x = lines.length ? H * 0.5 : W / 2, y = H / 2;
        left = lines.length ? H * 0.96 : 0;
        c.lineWidth = H * 0.07;
        c.strokeStyle = red;
        c.beginPath();
        if (symbol === 'warn') {
            c.moveTo(x, y - r); c.lineTo(x + r * 1.05, y + r * 0.8); c.lineTo(x - r * 1.05, y + r * 0.8); c.closePath();
        } else c.arc(x, y, r, 0, Math.PI * 2);
        c.stroke();
        c.fillStyle = symbol === 'closed' ? red : amber;
        if (symbol === 'closed') c.fillRect(x - r * 0.6, y - r * 0.16, r * 1.2, r * 0.32);
        else {
            font(symbol === 'warn' ? H * 0.42 : symbol.length > 2 ? H * 0.32 : H * 0.42);
            c.fillText(symbol === 'warn' ? '!' : symbol, x, y + (symbol === 'warn' ? H * 0.06 : H * 0.02));
        }
    }
    if (lines.length) {
        const room = W - left - H * 0.16, middle = left + (W - left) / 2;
        let size = Math.min(H * 0.5, (H * 0.86) / lines.length);
        do { font(size); size -= 2; } while (size > 12 && Math.max(...lines.map((line) => c.measureText(line).width)) > room);
        const step = (size + 2) * 1.12;
        c.fillStyle = amber;
        lines.forEach((line, index) => c.fillText(line, middle, H / 2 + (index - (lines.length - 1) / 2) * step + H * 0.015));
    }
    if (H < 300) return; // in der kleinen Vorschau würde das Raster flimmern
    // Raster der Leuchtpunkte
    c.fillStyle = 'rgba(7, 8, 10, .55)';
    const dot = Math.max(3, Math.round(H / 64));
    for (let x = 0; x < W; x += dot) c.fillRect(x, 0, 1, H);
    for (let y = 0; y < H; y += dot) c.fillRect(0, y, W, 1);
}

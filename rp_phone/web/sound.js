// Alle Töne entstehen hier, es gibt keine Tondateien.
const Sound = (() => {
    let context;
    let loop = null; // { kind, timer, gain }
    const audio = () => {
        context = context || new AudioContext();
        if (context.state === 'suspended') context.resume();
        return context;
    };

    // notes: [Frequenz, Beginn, Dauer] in Sekunden
    function play(notes, volume, type = 'sine') {
        const ctx = audio();
        const master = ctx.createGain();
        master.gain.value = Math.min(1, volume) * 0.25;
        master.connect(ctx.destination);
        for (const [frequency, start, length] of notes) {
            const oscillator = ctx.createOscillator();
            const envelope = ctx.createGain();
            const at = ctx.currentTime + 0.02 + start;
            oscillator.type = type;
            oscillator.frequency.value = frequency;
            envelope.gain.setValueAtTime(0, at);
            envelope.gain.linearRampToValueAtTime(1, at + 0.012);
            envelope.gain.setValueAtTime(1, at + Math.max(0.013, length - 0.06));
            envelope.gain.linearRampToValueAtTime(0, at + length);
            oscillator.connect(envelope).connect(master);
            oscillator.start(at);
            oscillator.stop(at + length + 0.02);
        }
        return master;
    }

    const RINGS = [
        { every: 2800, type: 'triangle', notes: [[659, 0, .16], [784, .18, .16], [988, .36, .16], [784, .54, .16], [659, .72, .16], [988, .90, .34]] },
        { every: 3000, type: 'square', notes: [0, .1, .2, .3, .4, .5, .6, .7].flatMap((at) => [[1040, at, .05], [830, at + .05, .05]]) },
        { every: 3200, type: 'sine', notes: [[523, 0, .4], [659, .3, .4], [784, .6, .4], [1047, .9, .7]] },
        { every: 2600, type: 'sine', notes: [[784, 0, .14], [1047, .15, .14], [1319, .30, .14], [1047, .45, .14], [1568, .60, .30], [1319, .95, .14], [1047, 1.10, .30]] },
        { every: 3000, type: 'square', notes: [[440, 0, .09], [880, .1, .09], [440, .2, .09], [880, .3, .09], [523, .5, .09], [1047, .6, .09], [523, .7, .09], [1047, .8, .18]] },
        { every: 2400, type: 'sawtooth', notes: [[110, 0, .12], [110, .25, .12], [220, .38, .1], [131, .5, .12], [131, .75, .12], [262, .88, .1], [98, 1, .12], [98, 1.25, .12], [196, 1.38, .1], [147, 1.5, .3]] },
    ];

    function stop() {
        if (!loop) return;
        clearInterval(loop.timer);
        loop.gain?.disconnect();
        loop = null;
    }
    function repeat(kind, notes, volume, every, type) {
        stop();
        loop = { kind };
        const once = () => { loop.gain = play(notes, volume, type); };
        once();
        loop.timer = setInterval(once, every);
    }

    return {
        stop,
        ring(settings) {
            if (settings.silent || !settings.volume) return stop();
            const ring = RINGS[settings.ringtone - 1] || RINGS[0];
            repeat('ring', ring.notes, settings.volume / 100 * (['square', 'sawtooth'].includes(ring.type) ? .4 : 1), ring.every, ring.type);
        },
        sample(settings) {
            const ring = RINGS[settings.ringtone - 1] || RINGS[0];
            if (loop) return;
            play(ring.notes, settings.volume / 100 * (['square', 'sawtooth'].includes(ring.type) ? .4 : 1), ring.type);
        },
        dialing() { repeat('dial', [[425, 0, 1]], .25, 4000); },
        ended() { stop(); play([[425, 0, .18], [425, .32, .18], [425, .64, .18]], .25); },
        message(settings) { if (!settings.silent && settings.volume) play([[1175, 0, .09], [1568, .1, .2]], settings.volume / 100, 'sine'); },
    };
})();

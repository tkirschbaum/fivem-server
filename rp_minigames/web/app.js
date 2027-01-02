// Ablauf: Schritte nacheinander spielen, Leben zählen, Ergebnis melden
(() => {
    const S = Stage, $ = (id) => document.getElementById(id), { el } = UI;
    let run = null, frame = 0, noteTimer = 0; // run = { data, index, game, lives, scores, count, over }

    function note(text, good) {
        const node = $('note');
        node.textContent = text; node.className = `show ${good ? 'good' : 'bad'}`;
        clearTimeout(noteTimer); noteTimer = setTimeout(() => { node.className = good ? 'good' : 'bad'; }, 900);
    }
    function lives() { $('lives').replaceChildren(...Array.from({ length: run.game.lives || 0 }, (_, i) => el('i', { class: i < run.lives ? '' : 'lost' }))); }

    function stop() {
        cancelAnimationFrame(frame);
        run?.game?.end?.();
        S.hum(0, 0);
        run = null;
        $('game').hidden = true;
    }
    function finish(result) { stop(); UI.post('done', result); }

    const control = (mine) => ({
        win(score, count) {
            if (run !== mine || mine.over) return;
            mine.over = true; mine.scores.push(score ?? 1);
            if (count !== undefined) mine.count = count;
            S.play.good(); note('Geschafft', true);
            mine.game.end?.();
            setTimeout(() => { if (run !== mine) return; if (mine.index + 1 < mine.data.steps.length) { mine.index += 1; begin(mine); } else finish({ ok: true, scores: mine.scores, count: mine.count }); }, 650);
        },
        miss(text) {
            if (run !== mine || mine.over) return;
            S.play.bad(); note(text, false);
            mine.lives -= 1; lives();
            if (mine.lives > 0) return;
            mine.over = true;
            setTimeout(() => { if (run === mine) finish({ ok: false, failed: mine.index + 1, scores: mine.scores, count: mine.count }); }, 900);
        },
        count(value) { mine.count = value; },
        note, help: (text) => { $('help').textContent = text; },
        input: (data) => UI.post('input', data),
    });

    async function begin(mine) {
        const step = mine.data.steps[mine.index];
        mine.over = true; // bis die Bilder da sind
        const game = Games[step.game](control(mine), step);
        await S.ready(game.images || []);
        if (run !== mine) return;
        mine.game = game; mine.lives = game.lives || 0; mine.over = false;
        S.mouse.down = false;
        $('title').textContent = mine.data.title;
        $('step').textContent = step.text || '';
        $('step').hidden = !step.text;
        $('steps').replaceChildren(...(mine.data.steps.length > 1 ? mine.data.steps.map((_, i) => el('i', { class: i < mine.index ? 'done' : i === mine.index ? 'now' : '' })) : []));
        $('help').textContent = game.help;
        $('quit').textContent = game.partial ? 'Aufhören' : 'Abbrechen';
        $('canvas').className = game.cursor === false ? 'hide-cursor' : '';
        lives();
    }

    let last = 0;
    function loop(now) {
        frame = requestAnimationFrame(loop);
        const dt = Math.min(0.04, (now - last) / 1000); last = now;
        if (!run?.game) return;
        if (!run.over) run.game.update(dt);
        if (!run?.game) return;
        S.ctx.setTransform(S.canvas.width / S.W, 0, 0, S.canvas.height / S.H, 0, 0);
        S.ctx.clearRect(0, 0, S.W, S.H);
        run.game.draw();
    }

    UI.on('play', (data) => {
        stop();
        data.steps = Object.values(data.steps);
        const mine = { data, index: 0, scores: [], count: 0, over: true };
        run = mine;
        $('game').hidden = false; $('note').className = '';
        S.resize();
        begin(mine);
        last = performance.now(); frame = requestAnimationFrame(loop);
    });
    UI.on('state', (data) => run?.game?.state?.(data));
    UI.on('close', stop);

    S.canvas.addEventListener('pointerdown', (event) => { S.point(event); if (!run?.game || run.over || event.button !== 0) return; S.mouse.down = true; run.game.down?.(); });
    window.addEventListener('pointermove', (event) => { if (run) S.point(event); });
    window.addEventListener('pointerup', () => { if (!run) return; S.mouse.down = false; if (!run.over) run.game?.up?.(); });
    window.addEventListener('resize', () => { if (run) S.resize(); });
    S.canvas.addEventListener('wheel', (event) => run?.game?.wheel?.(event.deltaY < 0 ? 1 : -1), { passive: true });
    document.addEventListener('keydown', (event) => {
        if (!run) return;
        if (event.key === 'Escape') {
            if (run.over && run.game) return; if (run.game?.partial && run.count) finish({ ok: true, scores: [1], count: run.count }); else {
                // Wo Abbrechen teuer ist, erst beim zweiten Mal
                if (run.game?.confirm && !(performance.now() < run.sure)) { const mine = run; mine.sure = performance.now() + 4000; $('help').textContent = run.game.confirm; setTimeout(() => { if (run === mine) $('help').textContent = mine.game.help; }, 4000); return; }
                stop(); UI.post('cancel');
            }
            return;
        }
        if (!event.repeat) run.game?.key?.(event.code);
    });
    UI.post('ready');
})();

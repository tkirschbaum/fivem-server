const { el } = UI;

UI.on('hint', (data) => {
    const node = document.getElementById('hint');
    node.hidden = !data;
    if (!data) return;
    node.replaceChildren(...[
        data.status && el('span', { class: 'ui-muted' }, data.status),
        data.text && el('span', { class: 'key' }, data.key), data.text,
        data.cancel && el('span', { class: 'key' }, data.cancel), data.cancel && 'Abbrechen',
    ].filter(Boolean));
});

UI.post('ready');

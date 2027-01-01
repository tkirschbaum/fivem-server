const { el, icon } = UI;
const root = document.getElementById('window');

const GENDERS = { male: 'Männlich', female: 'Weiblich', diverse: 'Divers' };
const ERRORS = {
    invalid_firstname: 'Dieser Vorname geht nicht. Erlaubt sind Buchstaben, Leerzeichen, - und \'.',
    invalid_lastname: 'Dieser Nachname geht nicht. Erlaubt sind Buchstaben, Leerzeichen, - und \'.',
    invalid_birthdate: 'Dieses Geburtsdatum geht nicht. Prüfe Tag, Monat und Jahr.',
    invalid_gender: 'Wähle ein Geschlecht.',
    too_many_characters: 'Alle Plätze sind belegt. Lösche zuerst einen Charakter.',
    character_not_found: 'Diesen Charakter gibt es nicht mehr. Öffne die Liste neu.',
    database_error: 'Die Datenbank antwortet nicht. Versuche es gleich noch einmal.',
    timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    busy: 'Die letzte Eingabe läuft noch. Warte einen Moment.',
};
const errorText = (code) => ERRORS[code] || `Das hat nicht geklappt (${code}). Versuche es noch einmal.`;

let limits = {};
let characters = [];
let selectedId = null;
let previewed = {};
let pending = false; // eine Anfrage läuft, weitere Klicks zählen nicht

const selected = () => characters.find((character) => character.id === selectedId);

function render(title, subtitle, { back, body, footer }) {
    const header = el('header', { class: 'ui-header' },
        el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), subtitle && el('p', { class: 'ui-subtitle' }, subtitle)));
    if (back) {
        header.prepend(el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Zurück', onclick: back }, icon('back')));
    }
    root.replaceChildren(header, el('div', { class: 'ui-body' }, body), footer ? el('footer', { class: 'ui-footer' }, footer) : '');
}

const notice = (text) => el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, text);

function preview(target) {
    previewed = { id: target.id, gender: target.gender };
    UI.post('preview', previewed);
}

// Sperrt das Fenster, solange der Server arbeitet.
async function request(name, data) {
    if (pending) return null;
    pending = true;
    const buttons = [...root.querySelectorAll('button:not(:disabled)')];
    buttons.forEach((button) => { button.disabled = true; });
    const result = await UI.post(name, data);
    pending = false;
    buttons.forEach((button) => { button.disabled = false; });
    return result;
}

// Liste ----------------------------------------------------------------------

async function load(selectId) {
    render('Charaktere', 'Wird geladen', { body: [] });
    const result = await request('list');
    if (!result) return;
    if (!result.ok) {
        render('Charaktere', null, {
            body: notice(errorText(result.error)),
            footer: el('button', { class: 'ui-btn ui-btn--grow', onclick: () => load(selectId) }, icon('retry'), 'Erneut versuchen'),
        });
        return;
    }
    characters = Array.isArray(result.data) ? result.data : [];
    if (!characters.length) return showForm();
    selectedId = characters.some((character) => character.id === selectId) ? selectId : characters[0].id;
    showList();
}

function select(id) {
    if (pending || id === selectedId) return;
    selectedId = id;
    showList();
    root.querySelector('.ui-item[aria-pressed="true"]').focus();
}

function showList(error) {
    const current = selected();
    if (previewed.id !== current.id) preview(current);

    const items = characters.map((character) => el('li', {},
        el('button', { class: 'ui-item', type: 'button', 'aria-pressed': String(character.id === selectedId), onclick: () => select(character.id) },
            icon('user'),
            el('span', { class: 'ui-item__text' },
                el('span', { class: 'ui-item__title' }, `${character.firstname} ${character.lastname}`),
                el('span', { class: 'ui-item__sub' }, `Geboren am ${UI.date(character.birthdate)}`)))));
    if (characters.length < limits.maxCharacters) {
        items.push(el('li', {}, el('button', { class: 'ui-item ui-item--add', type: 'button', onclick: () => !pending && showForm() },
            icon('plus'), 'Neuer Charakter')));
    }

    const fact = (label, value) => el('div', {}, el('dt', {}, label), el('dd', {}, value));
    render('Charaktere', `${characters.length} von ${limits.maxCharacters} Plätzen belegt`, {
        body: [
            el('ul', { class: 'ui-list' }, items),
            el('dl', { class: 'ui-facts details' },
                fact('Geschlecht', GENDERS[current.gender]),
                fact('Bargeld', UI.money(current.cash)),
                fact('Bank', UI.money(current.bank))),
            error && el('div', { class: 'details' }, notice(error)),
        ],
        footer: [
            el('button', { class: 'ui-btn ui-btn--danger ui-btn--icon', type: 'button', 'aria-label': 'Charakter löschen', title: 'Charakter löschen', onclick: () => !pending && showDelete() }, icon('trash')),
            el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow', type: 'button', onclick: play }, icon('play'), 'Spielen'),
        ],
    });
}

async function play() {
    const result = await request('play', { id: selectedId });
    if (!result) return;
    if (!result.ok) return showList(errorText(result.error));
    pending = true; // bis das Fenster mit dem Spawn schließt
}

// Löschen --------------------------------------------------------------------

function showDelete(error) {
    const { id, firstname, lastname } = selected();
    render('Charakter löschen', null, {
        back: () => !pending && showList(),
        body: [
            el('p', {}, `${firstname} ${lastname} verschwindet mit Geld und Fortschritt aus deiner Liste. Du kannst das nicht selbst rückgängig machen.`),
            error && el('div', { class: 'details' }, notice(error)),
        ],
        footer: [
            el('button', { class: 'ui-btn ui-btn--grow', type: 'button', onclick: () => !pending && showList() }, 'Behalten'),
            el('button', {
                class: 'ui-btn ui-btn--danger ui-btn--grow', type: 'button',
                onclick: async () => {
                    const result = await request('delete', { id });
                    if (!result) return;
                    if (result.ok) load(); else showDelete(errorText(result.error));
                },
            }, icon('trash'), 'Löschen'),
        ],
    });
}

// Erstellen ------------------------------------------------------------------

function age(year, month, day) {
    const now = new Date();
    const before = now.getMonth() + 1 < month || (now.getMonth() + 1 === month && now.getDate() < day);
    return now.getFullYear() - year - (before ? 1 : 0);
}

function checkName(value) {
    const name = value.trim().replace(/\s+/g, ' ');
    if ([...name].length < limits.nameMin) return `Mindestens ${limits.nameMin} Buchstaben.`;
    if (!/^[A-Za-zÀ-ÖØ-öø-ɏ]+([ '-][A-Za-zÀ-ÖØ-öø-ɏ]+)*$/.test(name)) return 'Nur Buchstaben, Leerzeichen, - und \'.';
    return '';
}

// Liefert { iso, error, age }
function checkBirthdate(day, month, year) {
    if (!day || !month || year.length !== 4) return { error: 'Trage Tag, Monat und Jahr ein, zum Beispiel 12 04 1998.' };
    const [d, m, y] = [Number(day), Number(month), Number(year)];
    const date = new Date(Date.UTC(y, m - 1, d));
    if (date.getUTCFullYear() !== y || date.getUTCMonth() !== m - 1 || date.getUTCDate() !== d) return { error: 'Diesen Tag gibt es nicht.' };
    const years = age(y, m, d);
    if (years < limits.minAge) return { error: `Dein Charakter muss mindestens ${limits.minAge} Jahre alt sein.` };
    if (years > limits.maxAge) return { error: `Dein Charakter darf höchstens ${limits.maxAge} Jahre alt sein.` };
    return { iso: `${year}-${month.padStart(2, '0')}-${day.padStart(2, '0')}`, age: years };
}

function showForm() {
    let gender = 'male';
    const hasCharacters = characters.length > 0;
    const back = hasCharacters ? () => !pending && showList() : null;

    const input = (id, props) => el('input', { class: 'ui-input', id, autocomplete: 'off', spellcheck: 'false', ...props });
    const hint = (id, text = '') => el('p', { class: 'ui-hint', id }, text);
    const setHint = (node, inputs, text, isError) => {
        node.textContent = text;
        node.classList.toggle('ui-hint--error', isError);
        inputs.forEach((item) => item.setAttribute('aria-invalid', String(isError)));
    };

    const firstname = input('firstname', { maxlength: limits.nameMax, 'aria-describedby': 'firstname-hint' });
    const lastname = input('lastname', { maxlength: limits.nameMax, 'aria-describedby': 'lastname-hint' });
    const firstnameHint = hint('firstname-hint');
    const lastnameHint = hint('lastname-hint');

    const part = (id, label, placeholder, length) => input(id, { placeholder, maxlength: length, inputmode: 'numeric', 'aria-label': label, 'aria-describedby': 'birthdate-hint' });
    const parts = [part('day', 'Tag', 'TT', 2), part('month', 'Monat', 'MM', 2), part('year', 'Jahr', 'JJJJ', 4)];
    const ageText = `Zwischen ${limits.minAge} und ${limits.maxAge} Jahren.`;
    const birthdateHint = hint('birthdate-hint', ageText);
    const birthdate = () => checkBirthdate(...parts.map((item) => item.value));

    parts.forEach((item, index) => {
        item.addEventListener('input', () => {
            item.value = item.value.replace(/\D/g, '');
            if (item.value.length === item.maxLength && parts[index + 1]) parts[index + 1].focus();
            const complete = parts.every((other) => other.value) && parts[2].value.length === 4;
            const result = complete ? birthdate() : {};
            setHint(birthdateHint, parts, result.error || (result.iso ? `${result.age} Jahre alt.` : ageText), Boolean(result.error));
        });
        item.addEventListener('keydown', (event) => {
            if (event.key === 'Backspace' && !item.value && index) parts[index - 1].focus();
        });
    });
    [[firstname, firstnameHint], [lastname, lastnameHint]].forEach(([item, node]) => {
        item.addEventListener('input', () => setHint(node, [item], '', false));
    });

    const segment = el('div', { class: 'ui-segment', role: 'group', 'aria-labelledby': 'gender-label' },
        Object.entries(GENDERS).map(([value, label]) => el('button', {
            type: 'button', 'aria-pressed': String(value === gender),
            onclick: (event) => {
                if (pending || gender === value) return;
                gender = value;
                [...segment.children].forEach((button) => button.setAttribute('aria-pressed', String(button === event.currentTarget)));
                preview({ gender });
            },
        }, label)));

    const errorBox = el('div', { hidden: true });
    const form = el('form', {
        class: 'ui-form', id: 'create', novalidate: true,
        onsubmit: async (event) => {
            event.preventDefault();
            const date = birthdate();
            const errors = [checkName(firstname.value), checkName(lastname.value), date.error];
            setHint(firstnameHint, [firstname], errors[0], Boolean(errors[0]));
            setHint(lastnameHint, [lastname], errors[1], Boolean(errors[1]));
            if (date.error) setHint(birthdateHint, parts, date.error, true);
            const invalid = [firstname, lastname, parts[0]].find((_, index) => errors[index]);
            if (invalid) return invalid.focus();

            errorBox.hidden = true;
            const result = await request('create', { firstname: firstname.value, lastname: lastname.value, birthdate: date.iso, gender });
            if (!result) return;
            if (result.ok) {
                // Direkt weiter: Nach dem Laden öffnet sich der Editor für das Aussehen.
                const started = await request('play', { id: result.data });
                if (started && started.ok) pending = true;
                else load(result.data);
                return;
            }
            errorBox.replaceChildren(notice(errorText(result.error)));
            errorBox.hidden = false;
        },
    },
    el('div', { class: 'names' },
        el('div', { class: 'ui-field' }, el('label', { class: 'ui-label', for: 'firstname' }, 'Vorname'), firstname, firstnameHint),
        el('div', { class: 'ui-field' }, el('label', { class: 'ui-label', for: 'lastname' }, 'Nachname'), lastname, lastnameHint)),
    el('fieldset', { class: 'ui-field' }, el('legend', { class: 'ui-label', style: 'margin-bottom:.375rem' }, 'Geburtsdatum'),
        el('div', { class: 'birthdate' }, parts), birthdateHint),
    el('div', { class: 'ui-field' }, el('span', { class: 'ui-label', id: 'gender-label' }, 'Geschlecht'), segment),
    errorBox);

    render('Neuer Charakter', hasCharacters ? null : 'Wer möchtest du in Los Santos sein?', {
        back,
        body: form,
        footer: el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow', type: 'submit', form: 'create' }, icon('check'), 'Charakter erstellen'),
    });
    preview({ gender });
    firstname.focus();
}

window.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') root.querySelector('[aria-label="Zurück"]')?.click();
});

// Nachrichten vom Client-Skript ----------------------------------------------

UI.on('open', (data) => {
    limits = data;
    pending = false;
    previewed = {};
    root.hidden = false;
    load();
});
UI.on('close', () => {
    root.hidden = true;
    root.replaceChildren();
});
UI.on('refreshPreview', () => { if (previewed.gender) preview(previewed); });
UI.post('ready');

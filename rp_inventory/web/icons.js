// Bilder aller Items: web/items/<name>.webp. Andere Skripte (Shops usw.) binden diese Datei ein:
// <script src="https://cfx-nui-rp_inventory/web/icons.js"></script>, dann ItemIcons.get('water')
window.ItemIcons = {
    get(name) {
        const img = document.createElement('img');
        img.className = 'item-icon';
        img.alt = '';
        img.draggable = false;
        img.addEventListener('error', () => { img.style.visibility = 'hidden'; }, { once: true }); // Bild fehlt: Platz bleibt leer
        img.src = `https://cfx-nui-rp_inventory/web/items/${name}.webp`;
        return img;
    },
};

fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_shops'
description 'Supermarkt, Apotheke, Baumarkt, Waffenladen, Kleidung und Friseur mit Warenkorb, Karte und Bargeld'
version '1.4.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core', -- ab 1.2.0
    'rp_ui',
    'rp_characters',
    'rp_appearance', -- ab 1.2.0
    'rp_inventory', -- ab 1.10.0
    'rp_bank', -- ab 1.1.0
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/orders.lua',
    'server/main.lua',
    'server/studio.lua',
}

client_scripts {
    'client/clerks.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/logos/*.webp',
}

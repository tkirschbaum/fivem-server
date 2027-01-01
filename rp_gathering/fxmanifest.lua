fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_gathering'
description 'Freie Arbeit ohne Anstellung: Steinbruch mit Erzen und Erzankauf'
version '1.1.0'

dependencies {
    '/onesync',
    'rp_core', -- ab 1.2.0
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.8.0
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/main.lua',
    'server/work.lua',
    'server/prices.lua',
    'server/sale.lua',
}

client_scripts {
    'client/main.lua',
    'client/world.lua',
    'client/work.lua',
    'client/sale.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

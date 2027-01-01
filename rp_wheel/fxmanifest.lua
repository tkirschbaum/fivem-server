fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_wheel'
description 'Das Rad für alle Spieler: Person, Fahrzeug, Ich und der eigene Beruf'
version '1.0.0'

dependencies {
    '/onesync',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.13.0
    'rp_vehicles',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
    'client/animations.lua',
    'client/actions.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

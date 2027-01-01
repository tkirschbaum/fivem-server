fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_injuries'
description 'Verletzungen nach Körperteil, ihre Folgen und die Behandlung'
version '1.1.1'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.14.0
    'rp_jobs',
    'rp_wheel',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/store.lua',
    'server/main.lua',
    'server/treat.lua',
}

client_scripts {
    'client/main.lua',
    'client/hits.lua',
    'client/effects.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/games.js',
}

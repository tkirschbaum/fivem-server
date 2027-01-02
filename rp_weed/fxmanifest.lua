fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_weed'
description 'Hanf anbauen: Töpfe überall aufstellen, pflanzen, gießen, ernten und abpacken'
version '1.1.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.21.0
    'rp_minigames',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/plant.lua',
}

server_scripts {
    'server/base.lua',
    'server/pots.lua',
    'server/care.lua',
}

client_scripts {
    'client/main.lua',
    'client/pots.lua',
    'client/place.lua',
    'client/wheel.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

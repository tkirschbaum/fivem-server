fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_dealer'
description 'Autohaus: Fahrzeuge ansehen, vergleichen, Probe fahren, kaufen und verkaufen'
version '1.0.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory',
    'rp_vehicles',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/prices.lua',
}

server_scripts {
    'server/orders.lua',
    'server/testdrive.lua',
    'server/main.lua',
}

client_scripts {
    'client/showroom.lua',
    'client/testdrive.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

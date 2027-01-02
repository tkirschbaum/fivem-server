fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_vehicles'
description 'Eigene Fahrzeuge: Garagen, Schlüssel, Kofferraum, Tank und Abschlepphof'
version '1.5.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/catalog.lua',
}

server_scripts {
    'server/storage.lua',
    'server/vehicles.lua',
    'server/keys.lua',
    'server/garage.lua',
    'server/fuel.lua',
    'server/trunk.lua',
    'server/api.lua',
    'server/service.lua',
}

client_scripts {
    'client/world.lua',
    'client/drive.lua',
    'client/menu.lua',
    'client/interact.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

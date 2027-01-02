fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_inventory'
description 'Inventar: Taschen, Rucksack, Waffen, Kleidung und Bargeld als Items'
version '1.22.0'

dependencies {
    'oxmysql',
    'rp_core',
    'rp_ui',
    'rp_characters',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/items.lua',
}

server_scripts {
    'server/storage.lua',
    'server/inventory.lua',
    'server/drops.lua',
    'server/clothes.lua',
    'server/weapons.lua',
    'server/needs.lua',
    'server/use.lua',
    'server/actions.lua',
    'server/main.lua',
    'server/api.lua',
}

client_scripts {
    'client/main.lua',
    'client/weapons.lua',
    'client/use.lua',
    'client/world.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/icons.js',
    'web/app.js',
    'web/items/*.webp',
}

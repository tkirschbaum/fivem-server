fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_appearance'
description 'Aussehen: Gesicht, Haare und Kleidung je Charakter'
version '1.2.0'

dependencies {
    'oxmysql',
    'rp_core',
    'rp_ui',
}

shared_scripts {
    '@rp_core/import.lua',
    'config.lua',
    'shared/look.lua',
}

server_script 'server/main.lua'

client_scripts {
    'shared/outfits.lua',
    'client/ped.lua',
    'client/store.lua',
    'client/camera.lua',
    'client/editor.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

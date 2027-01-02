fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_characters'
description 'Charakterauswahl, Erstellung und Spawn'
version '1.3.1'

dependencies {
    'rp_core',
    'rp_ui',
}

shared_scripts {
    '@rp_core/import.lua',
    '@rp_core/shared/config.lua', -- Höchstzahl, Namenslänge und Alter gelten damit nur an einer Stelle
    'config.lua',
}

server_script 'server/main.lua'

client_scripts {
    'client/player.lua',
    'client/scene.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

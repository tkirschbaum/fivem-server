fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_bank'
description 'Bankfilialen, Geldautomaten, Bankkarten und Überweisungen'
version '1.2.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core', -- ab 1.2.0
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.3.0
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/accounts.lua',
    'server/main.lua',
    'server/api.lua',
}

client_script 'client/main.lua'

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

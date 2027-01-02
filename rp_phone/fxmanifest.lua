fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_phone'
description 'Handy mit Anrufen, Nachrichten, Kontakten, Bank und Schnittstelle für weitere Apps'
version '2.0.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core',
    'rp_ui', -- ab 1.5.0
    'rp_characters',
    'rp_inventory', -- ab 1.6.0
    'rp_bank', -- ab 1.2.0
    'rp_voice',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_scripts {
    'server/database.lua',
    'server/phones.lua',
    'server/sessions.lua',
    'server/services.lua',
    'server/messages.lua',
    'server/calls.lua',
    'server/bank.lua',
    'server/main.lua',
}

client_scripts {
    'client/animation.lua',
    'client/apps.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.css',
    'web/icons.js',
    'web/sound.js',
    'web/core.js',
    'web/apps.js',
    'web/main.js',
    'web/wallpapers/*.webp',
}

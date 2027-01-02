fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_mechanic'
description 'Werkstatt: Mechaniker als Beruf, Tuning und Reparatur, ohne Mechaniker im Dienst auch selbst'
version '1.0.0'

dependencies {
    '/onesync',
    'rp_core',
    'rp_ui',
    'rp_characters',
    'rp_inventory',
    'rp_vehicles', -- ab 1.5.0
    'rp_jobs', -- ab 1.4.0
    'rp_wheel',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/tuning.lua',
}

server_scripts {
    'server/base.lua',
    'server/work.lua',
    'server/station.lua',
    'server/calls.lua',
}

client_scripts {
    'client/main.lua',
    'client/camera.lua',
    'client/workshop.lua',
    'client/wheel.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

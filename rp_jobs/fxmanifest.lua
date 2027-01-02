fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_jobs'
description 'Berufe mit Rang, Dienst, Lohn, Rechten und Firmenkasse. Dazu Paketbote, Müllabfuhr, Taxi und Trucker'
version '1.4.0'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core', -- ab 1.2.0
    'rp_ui',
    'rp_characters',
    'rp_inventory', -- ab 1.7.0
    'rp_vehicles', -- ab 1.3.0
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/places.lua',
    'shared/haulage.lua',
}

server_scripts {
    'server/storage.lua',
    'server/jobs.lua',
    'server/company.lua',
    'server/shift.lua',
    'server/parcel.lua',
    'server/trash.lua',
    'server/taxi.lua',
    'server/truck.lua',
    'server/boss.lua',
    'server/main.lua',
    'server/api.lua',
}

client_scripts {
    'client/main.lua',
    'client/work.lua',
    'client/parcel.lua',
    'client/trash.lua',
    'client/taxi.lua',
    'client/yard.lua',
    'client/truck.lua',
    'client/wheel.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

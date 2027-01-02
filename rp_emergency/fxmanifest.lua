fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_emergency'
description 'Polizei und Medic: Dienst, Ausrüstung, Dienstwagen, Notrufe, Handschellen, Bußgelder, Gefängnis, Wiederbelebung'
version '1.12.1'

dependencies {
    '/onesync',
    'oxmysql',
    'rp_core', -- ab 1.2.0
    'rp_ui',
    'rp_characters', -- ab 1.3.0
    'rp_inventory', -- ab 1.21.0
    'rp_bank', -- ab 1.3.0
    'rp_wheel',
    'rp_vehicles', -- ab 1.4.0
    'rp_jobs', -- ab 1.3.0
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
    'shared/laws.lua',
}

server_scripts {
    'server/base.lua',
    'server/station.lua',
    'server/calls.lua',
    'server/panic.lua',
    'server/registry.lua',
    'server/evidence.lua',
    'server/records.lua',
    'server/mdt.lua',
    'server/tickets.lua',
    'server/payments.lua',
    'server/overview.lua',
    'server/signs.lua',
    'server/patients.lua',
    'server/cells.lua',
    'server/jail.lua',
    'server/police.lua',
    'server/medic.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
    'client/cells.lua',
    'client/station.lua',
    'client/police.lua',
    'client/wheel.lua',
    'client/mdt.lua',
    'client/medic.lua',
    'client/signs.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/mdt.js',
    'web/desk.js',
    'web/sign.js',
    'web/sign.html',
    'stream/rp_signs.ytyp',
}

-- Mast, Traverse und Tafel der Autobahnschilder
data_file 'DLC_ITYP_REQUEST' 'stream/rp_signs.ytyp'

fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_housing'
description 'Wohnungen und Häuser mit Lager, Kleiderschrank, Garage, Einbruch, Alarmanlage und Durchsuchung'
version '1.0.0'

dependencies { '/onesync', 'oxmysql', 'rp_core', 'rp_ui', 'rp_appearance', 'rp_characters', 'rp_inventory', 'rp_vehicles', 'rp_phone', 'rp_jobs', 'rp_emergency' }

shared_scripts { '@rp_core/import.lua', 'shared/config.lua', 'shared/places.lua' }

server_scripts {
    'server/base.lua',
    'server/homes.lua',
    'server/inside.lua',
    'server/deals.lua',
    'server/door.lua',
    'server/storage.lua',
    'server/crime.lua',
    'server/phone.lua',
    'server/admin.lua',
    'server/main.lua',
}

client_scripts { 'client/main.lua', 'client/inside.lua', 'client/world.lua', 'client/phone.lua' }

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/app.js', 'web/door.js', 'web/admin.js', 'web/lock.js', 'web/phone.html', 'web/phone.css', 'web/phone.js' }

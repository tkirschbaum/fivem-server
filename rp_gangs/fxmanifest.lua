fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_gangs'
description 'Fraktionen mit Mitgliedern, Rängen, Lager, Spinden und Tablet'
version '1.0.0'

dependencies { '/onesync', 'oxmysql', 'rp_core', 'rp_ui', 'rp_characters', 'rp_inventory', 'rp_wheel' }

shared_scripts { '@rp_core/import.lua', 'shared/config.lua' }

server_scripts {
    'server/base.lua',
    'server/factions.lua',
    'server/places.lua',
    'server/lockers.lua',
    'server/tablet.lua',
    'server/members.lua',
    'server/admin.lua',
    'server/main.lua',
}

client_scripts { 'client/main.lua', 'client/tablet.lua', 'client/places.lua', 'client/wheel.lua' }

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/app.js', 'web/map.js', 'web/pages.js', 'web/lock.js' }

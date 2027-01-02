fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_gangs'
description 'Fraktionen mit Mitgliedern, Rängen, Lager, Spinden, Gebieten, Laboren und Handy-App'
version '1.5.0'

dependencies { '/onesync', 'oxmysql', 'rp_core', 'rp_ui', 'rp_characters', 'rp_inventory', 'rp_minigames', 'rp_wheel', 'rp_phone' }

shared_scripts { '@rp_core/import.lua', 'shared/config.lua', 'shared/areas.lua', 'shared/labs.lua', 'shared/drugs.lua' }

server_scripts {
    'server/base.lua',
    'server/factions.lua',
    'server/places.lua',
    'server/lockers.lua',
    'server/areas.lua',
    'server/war.lua',
    'server/labs.lua',
    'server/drugs.lua',
    'server/field.lua',
    'server/trade.lua',
    'server/window.lua',
    'server/members.lua',
    'server/chat.lua',
    'server/admin.lua',
    'server/main.lua',
}

client_scripts { 'client/main.lua', 'client/window.lua', 'client/places.lua', 'client/phone.lua', 'client/fight.lua', 'client/labs.lua', 'client/drugs.lua', 'client/field.lua', 'client/wheel.lua' }

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/app.js', 'web/map.js', 'web/pages.js', 'web/lock.js', 'web/labs.js', 'web/phone.html', 'web/phone.css', 'web/phone.js' }

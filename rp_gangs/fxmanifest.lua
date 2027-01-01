fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_gangs'
description 'Persistente Fraktionen und Gang-Tablet'
version '0.1.0'

dependencies { '/onesync', 'oxmysql', 'rp_core', 'rp_ui', 'rp_characters', 'rp_inventory', 'rp_vehicles' }

shared_scripts { '@rp_core/import.lua', 'config/general.lua' }
client_scripts { 'bridge/client.lua', 'client/main.lua' }
server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/rules.lua',
    'bridge/server.lua',
    'server/database.lua',
    'server/security.lua',
    'server/members.lua',
    'server/progression.lua',
    'server/economy.lua',
    'server/garage.lua',
    'server/diplomacy.lua',
    'server/missions.lua',
    'server/territories.lua',
    'server/main.lua',
}

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/locales.js', 'web/app.js' }

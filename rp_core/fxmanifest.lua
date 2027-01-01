fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_core'
description 'Fundament des Roleplay-Servers: Spieler, Charaktere, Geld'
version '1.4.0'

dependencies {
    '/server:12913',
    'oxmysql',
}

shared_script 'shared/config.lua'

server_scripts {
    'server/util.lua',
    'server/database.lua',
    'server/migrations.lua',
    'server/players.lua',
    'server/characters.lua',
    'server/money.lua',
    'server/api.lua',
    'server/main.lua',
    'server/commands.lua',
}

client_scripts {
    'client/main.lua',
    'client/world.lua',
}

-- Andere Skripte binden '@rp_core/import.lua' ein, siehe README.md
files { 'import.lua' }

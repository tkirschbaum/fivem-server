fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_voice'
description 'Sprachreichweite und Gespräche über den Sprachchat von FiveM'
version '1.1.0'

dependencies {
    '/onesync',
    'rp_core',
}

shared_scripts {
    '@rp_core/import.lua',
    'shared/config.lua',
}

server_script 'server/main.lua'
client_script 'client/main.lua'

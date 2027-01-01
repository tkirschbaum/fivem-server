fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_hud'
description 'Anzeige im Spiel: Leben, Rüstung, Hunger, Durst, Straße, Geschwindigkeit und Tempolimit'
version '1.5.0'

dependencies {
    'rp_core',
    'rp_ui',
}

shared_script '@rp_core/import.lua'

client_scripts {
    'config.lua',
    'client/screen.lua',
    'client/road.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

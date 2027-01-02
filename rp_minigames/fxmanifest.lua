fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_minigames'
description 'Geschicklichkeitsspiele für Handarbeit: schneiden, schütten, rühren, pressen, kochen'
version '1.0.0'

dependency 'rp_ui'

client_script 'client/main.lua'

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/stage.js',
    'web/weed.js',
    'web/coke.js',
    'web/meth.js',
    'web/app.js',
    'web/img/*.webp',
}

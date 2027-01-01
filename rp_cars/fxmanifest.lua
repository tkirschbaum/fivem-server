fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_cars'
description 'Zusätzliche Fahrzeugmodelle'
version '1.0.0'

files { 'data/**/*.meta' }

data_file 'HANDLING_FILE' 'data/**/handling.meta'
data_file 'VEHICLE_METADATA_FILE' 'data/**/vehicles.meta'
data_file 'VEHICLE_VARIATION_FILE' 'data/**/carvariations.meta'

client_script 'names.lua'

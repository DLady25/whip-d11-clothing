fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'd11_photostudio'
author 'District 11 (D11)'
description 'Outfit photo studio for WHIP\'s character editor: pose, angle and a real photo of the character on the outfit\'s card'
version '1.1.0'
license 'MIT'

-- Opened by whip_core's editor (whip_core-creator-d11.patch): its "Outfit photo" button calls
-- https://d11_photostudio/open and waits for the studio to close. The camera is the editor's (whip_core's
-- CreatorCamera export, from the patch), the photo is whip_core's TakeScreenshot (the game only, no interface) and
-- the poses are WHIP's emote list (shared/emote_list.lua, loaded from whip_core, not copied). The photo is taken in
-- the SubUrban in Del Perro (Config.Spot), in a routing bucket of the player's own.
dependency 'whip_core'

shared_scripts {
    '@whip_core/shared/emote_list.lua',
    'config.lua',
}
client_script 'client.lua'
server_script 'server.lua'

ui_page 'web/index.html'
files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

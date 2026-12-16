fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'd11_stores'
author 'District 11 (D11)'
description 'Clothing store, barber, tattoo studio and plastic surgeon on WHIP\'s character editor, with prices and a settings page'
version '1.2.0'
license 'MIT'

-- Each store type opens WHIP's character editor on only the tabs it unlocks and charges for what changed.
-- whip_core 1.2.0 or newer: its own store checkout (EditAppearance), nothing to patch.
-- whip_core 1.0.1 / 1.1.x: the appearance-policy patch in whip_core-patches/ (a cart with a line per item).
-- Settings page: /whip -> Settings -> Clothing stores.
-- lib/bliplabel.lua: the stores' blips get their names in WHIP's pause-map legend (whip_core's SetBlipLabel;
-- on a whip_core without that export it does nothing).
dependency 'whip_core'

shared_scripts {
    '@whip_core/lib/satellite.lua',
    'config.lua',
    'settings.lua',
}
client_scripts {
    'lib/bliplabel.lua',   -- first: it wraps the blip natives client.lua uses
    'client.lua',
}
server_script 'server.lua'

whip_requires '1.0'

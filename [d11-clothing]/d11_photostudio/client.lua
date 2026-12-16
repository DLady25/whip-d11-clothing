-- Outfit photo studio. whip_core's editor opens it (NUI 'open') and waits for the answer: the photo picked, or
-- nothing. While the studio is open this page has the focus; the editor stays open underneath (the camera and the
-- character are the editor's) and hides itself.

local RES = GetCurrentResourceName()
-- Language: setr d11_locale en | pt-BR in server.cfg (default en), like the other D11 resources.
local LANG = GetConvar('d11_locale', 'en') == 'pt-BR' and 'pt-BR' or 'en'
local function L(en, pt) return LANG == 'pt-BR' and pt or en end

-- The spot and its command (config.lua). The 1.0 names (Config.Ponto, Config.ComandoPonto) still work.
local SPOT = Config.Spot or Config.Ponto
local SPOT_COMMAND = Config.SpotCommand or Config.ComandoPonto or 'photospot'

local isOpen = false
local outfitId = nil
local answer = nil      -- the editor's callback, answered when the studio closes

-- The poses: the categories of WHIP's emote list that make sense in a photo.
local CATEGORIES = {
    { key = 'poses', label = L('Standing', 'Paradas') },
    { key = 'gestures', label = L('Gestures', 'Gestos') },
    { key = 'dance', label = L('Dances', 'Danças') },
}
local LEFT_OUT = { 'sex' }   -- labels left out (sexual poses)

local poseList = nil
local function poses()
    if poseList then return poseList end
    local byKey, out = {}, {}
    for _, c in ipairs(CATEGORIES) do
        local cat = { key = c.key, label = c.label, poses = {} }
        byKey[c.key] = cat
        out[#out + 1] = cat
    end
    for _, e in ipairs((EmoteList or {}).emotes or {}) do
        local cat = byKey[e.category]
        local label = tostring(e.label or e.cmd)
        local ok = cat and (e.dict or e.scenario)
        for _, f in ipairs(LEFT_OUT) do if ok and label:lower():find(f, 1, true) then ok = false end end
        if ok then cat.poses[#cat.poses + 1] = { cmd = e.cmd, label = label, video = e.video } end
    end
    for _, c in ipairs(out) do table.sort(c.poses, function(a, b) return a.label < b.label end) end
    poseList = out
    return out
end

-- ============================================
-- The studio is the SubUrban (Config.Spot), in a routing bucket of the player's own; they go back where they were.
-- ============================================
local origin = nil      -- { coords, heading, frozen }
local going = false     -- the trip to the studio is still happening (the way back waits for it)

local function waitFade(out)
    local limit = GetGameTimer() + 1500
    while (out and not IsScreenFadedOut() or not out and not IsScreenFadedIn()) and GetGameTimer() < limit do Wait(0) end
end

local function moveTo(ped, x, y, z, h)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, h)
    local limit = GetGameTimer() + 4000
    while (not HasCollisionLoadedAroundEntity(ped)) and GetGameTimer() < limit do
        RequestCollisionAtCoord(x, y, z)
        Wait(0)
    end
end

local function goToStudio()
    local ped = PlayerPedId()
    origin = { coords = GetEntityCoords(ped), heading = GetEntityHeading(ped), frozen = IsEntityPositionFrozen(ped) }
    DoScreenFadeOut(300)
    waitFade(true)
    TriggerServerEvent('d11_photostudio:enter')
    FreezeEntityPosition(ped, false)
    moveTo(ped, SPOT.x, SPOT.y, SPOT.z, SPOT.w)
    -- The store's interior: wait for it (the game's stores are always on the map, they only need to load).
    local limit = GetGameTimer() + 3000
    while GetInteriorFromEntity(ped) == 0 and GetGameTimer() < limit do Wait(0) end
    local interior = GetInteriorFromEntity(ped)
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        while not IsInteriorReady(interior) and GetGameTimer() < limit do Wait(0) end
    end
    FreezeEntityPosition(ped, true)
    Wait(250)
    DoScreenFadeIn(400)
end

local function backFromStudio()
    local o = origin
    origin = nil
    local ped = PlayerPedId()
    DoScreenFadeOut(300)
    waitFade(true)
    FreezeEntityPosition(ped, false)
    if o then moveTo(ped, o.coords.x, o.coords.y, o.coords.z, o.heading) end
    TriggerServerEvent('d11_photostudio:leave')
    FreezeEntityPosition(ped, o and o.frozen or false)
    Wait(250)
    DoScreenFadeIn(400)
end

-- The editor's camera, through whip_core's CreatorCamera export (whip_core-creator-d11.patch): the studio's page
-- cannot reach the whip_core page's callbacks. lock, stage, preset, yaw, turn, pan, orbitX, zoom.
-- Declared BEFORE close() and 'open', which use it: a `local function` only exists from its own line down.
local function camera(o) return pcall(function() return exports.whip_core:CreatorCamera(o) end) end

local function close(photo)
    if not isOpen then return end
    isOpen = false
    pcall(function() exports.whip_core:CancelEmote() end)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    local cb = answer
    answer, outfitId = nil, nil
    camera({ lock = false })   -- the camera follows the character again
    -- The editor only comes back once the player is back where they were.
    CreateThread(function()
        while going do Wait(0) end
        if origin then backFromStudio() end
        if cb then cb({ ok = true, photo = photo }) end
    end)
end

-- The editor asks for the studio for a saved outfit. Answered only when the studio closes.
RegisterNUICallback('open', function(data, cb)
    local id = tonumber(data and data.id)
    if isOpen or not id then cb({ ok = false }) return end
    isOpen, outfitId, answer = true, math.floor(id), cb
    local name = type(data.name) == 'string' and data.name:sub(1, 40) or ''
    CreateThread(function()
        going = true
        goToStudio()
        going = false
        if not isOpen then return end   -- closed (died, logged out) on the way: close() already brings them back
        SendNUIMessage({ action = 'open', name = name, categories = poses(), lang = LANG })
        SetNuiFocus(true, true)
        -- The character in the centre, the camera locked in the world (turning moves only them), the whole body.
        camera({ stage = 0.0, lock = true, preset = 'body', yaw = 180.0 })
        SetTimeout(150, function() if isOpen then camera({ zoom = 5 }) end end)
    end)
end)

RegisterNUICallback('camera', function(data, cb)
    if isOpen and type(data) == 'table' then camera(data) end
    cb({ ok = true })
end)

-- Turn the character (the camera stays locked in the world: only they turn in front of the background).
RegisterNUICallback('turn', function(data, cb)
    local deg = tonumber(type(data) == 'table' and data.deg) or 0
    if isOpen and deg ~= 0 and deg > -90 and deg < 90 then
        local ped = PlayerPedId()
        SetEntityHeading(ped, (GetEntityHeading(ped) + deg) % 360.0)
    end
    cb({ ok = true })
end)

-- R: face the camera again (the studio spot's heading).
RegisterNUICallback('front', function(_, cb)
    if isOpen then SetEntityHeading(PlayerPedId(), SPOT.w + 0.0) end
    cb({ ok = true })
end)

RegisterNUICallback('pose', function(data, cb)
    local cmd = type(data) == 'table' and data.cmd
    local ok = false
    if type(cmd) == 'string' and cmd ~= '' then
        ok = pcall(function() exports.whip_core:PlayEmote(cmd) end)
    else
        ok = pcall(function() exports.whip_core:CancelEmote() end)
    end
    cb({ ok = ok })
end)

-- A picture of the screen, the game only (no page). The page crops the frame.
RegisterNUICallback('shoot', function(_, cb)
    CreateThread(function()
        local img, why = exports.whip_core:TakeScreenshot({ format = 'png' })
        cb({ ok = type(img) == 'string', shot = img or nil, why = why })
    end)
end)

RegisterNUICallback('save', function(data, cb)
    local photo = type(data) == 'table' and data.photo
    if not isOpen or type(photo) ~= 'string' or not photo:match('^data:image/webp;base64,') or #photo > 600000 then
        cb({ ok = false })
        return
    end
    TriggerLatentServerEvent('d11_photostudio:save', 400000, outfitId, photo)
    cb({ ok = true })
    close(photo)
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    close(nil)
end)

-- The outfits' photos, for the editor's cards: { [id] = data URL }. The editor asks when it opens.
local requests, nextId = {}, 0
RegisterNUICallback('photos', function(data, cb)
    local ids = {}
    for _, v in ipairs(type(data) == 'table' and type(data.ids) == 'table' and data.ids or {}) do
        local n = tonumber(v)
        if n and #ids < 50 then ids[#ids + 1] = math.floor(n) end
    end
    nextId = nextId + 1
    requests[nextId] = cb
    local mine = nextId
    TriggerServerEvent('d11_photostudio:request', mine, ids)
    SetTimeout(10000, function()
        if requests[mine] then requests[mine]({ photos = {} }); requests[mine] = nil end
    end)
end)

RegisterNetEvent('d11_photostudio:photos', function(id, photos)
    local cb = requests[id]
    requests[id] = nil
    if cb then cb({ photos = type(photos) == 'table' and photos or {} }) end
end)

-- Died, logged out or the resource stopped with the studio open: close without a photo.
AddEventHandler('whip_core:player:died', function() close(nil) end)
AddEventHandler('whip_core:player:logout', function() close(nil) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= RES or not isOpen then return end
    SetNuiFocus(false, false)
    local o, ped = origin, PlayerPedId()
    if o then
        FreezeEntityPosition(ped, o.frozen)
        SetEntityCoordsNoOffset(ped, o.coords.x, o.coords.y, o.coords.z, false, false, false)
        SetEntityHeading(ped, o.heading)
        TriggerServerEvent('d11_photostudio:leave')
    end
    DoScreenFadeIn(0)
end)

-- The current position as a vector4, to move Config.Spot (reads only).
RegisterCommand(SPOT_COMMAND, function()
    local ped = PlayerPedId()
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local txt = ('vector4(%.2f, %.2f, %.2f, %.1f)'):format(c.x, c.y, c.z, h)
    print('[d11_photostudio] Config.Spot = ' .. txt)
    TriggerEvent('chat:addMessage', { args = { SPOT_COMMAND, txt } })
end, false)

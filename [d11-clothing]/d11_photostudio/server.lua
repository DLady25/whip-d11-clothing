-- The outfits' photos, one per outfit of each character: photos/<character>_<outfit>.txt (the webp data URL).
local RES = GetCurrentResourceName()
local MAX = 600000

-- The spot and the routing buckets (config.lua). The 1.0 names (Config.Ponto, Config.DimensaoBase) still work.
local SPOT = Config.Spot or Config.Ponto
local BUCKET_BASE = tonumber(Config.BucketBase or Config.DimensaoBase) or 7000

local function characterOf(src)
    local ok, id = pcall(function() return exports.whip_core:GetCharId(src) end)
    if not ok or id == nil then return nil end
    id = tostring(id):gsub('[^%w_-]', '')
    return id ~= '' and id or nil
end

local function fileOf(char, outfit) return ('photos/%s_%d.txt'):format(char, outfit) end

local function validId(v) return type(v) == 'number' and v == math.floor(v) and v >= 0 and v <= 99999999 end

RegisterNetEvent('d11_photostudio:save', function(outfit, photo)
    local src = source
    local char = characterOf(src)
    if not char or not validId(outfit) then return end
    if type(photo) ~= 'string' or #photo > MAX or not photo:match('^data:image/webp;base64,[%w%+/=]+$') then
        print(('[d11_photostudio] photo refused from %s (format or size)'):format(src))
        return
    end
    if not SaveResourceFile(RES, fileOf(char, outfit), photo, -1) then
        print(('[d11_photostudio] could not save %s (does the photos folder exist?)'):format(fileOf(char, outfit)))
    end
end)

RegisterNetEvent('d11_photostudio:request', function(request, ids)
    local src = source
    local char = characterOf(src)
    local photos = {}
    if char and type(ids) == 'table' then
        for i, v in ipairs(ids) do
            if i > 50 then break end
            if validId(v) then
                local photo = LoadResourceFile(RES, fileOf(char, v))
                if photo and photo ~= '' then photos[tostring(v)] = photo end
            end
        end
    end
    TriggerLatentClientEvent('d11_photostudio:photos', src, 400000, request, photos)
end)

-- ============================================
-- The studio's routing bucket
-- ============================================
-- While taking the photo the player is in a bucket of their own (Config.BucketBase + id). So that this does not
-- become a way to walk the city unseen, whoever walks away from the studio goes back to the bucket they had.
local back = {}   -- [src] = the bucket they had
local FAR = 30.0

local function leave(src)
    local b = back[src]
    if b == nil then return end
    back[src] = nil
    SetPlayerRoutingBucket(src, b)
end

RegisterNetEvent('d11_photostudio:enter', function()
    local src = source
    if back[src] ~= nil then return end
    back[src] = GetPlayerRoutingBucket(src)
    local b = BUCKET_BASE + src
    SetRoutingBucketPopulationEnabled(b, false)
    SetPlayerRoutingBucket(src, b)
end)

RegisterNetEvent('d11_photostudio:leave', function() leave(source) end)
AddEventHandler('playerDropped', function() back[source] = nil end)

CreateThread(function()
    local spot = vector3(SPOT.x, SPOT.y, SPOT.z)
    while true do
        Wait(5000)
        for src in pairs(back) do
            local ped = GetPlayerPed(src)
            if ped == 0 or #(GetEntityCoords(ped) - spot) > FAR then
                print(('[d11_photostudio] %s walked away from the studio: back to their own routing bucket'):format(src))
                leave(src)
            end
        end
    end
end)

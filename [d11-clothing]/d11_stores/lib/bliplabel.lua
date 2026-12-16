-- D11 bliplabel (MIT; the same file as whip-d11-gopostal's lib/bliplabel.lua): the name of every blip of this
-- resource goes to WHIP's pause-map legend.
-- GTA can't return a blip's name, so whip_core only knows the ones a resource registers with
-- exports.whip_core:SetBlipLabel(blip, name). This file does it by itself: it keeps the text passed to
-- BeginTextCommandSetBlipName / AddTextComponent* / AddTextEntry and registers the name on EndTextCommandSetBlipName.
-- RemoveBlip drops it. Without whip_core (or without the export) it does nothing.

if rawget(_G, 'D11_BLIPLABEL') then return end
D11_BLIPLABEL = true

local entries = {}     -- AddTextEntry: key -> text (blips named by a text entry)
local pending = nil    -- the name being built: { key = 'STRING', parts = { ... } }

local function register(blip, label)
    if type(blip) ~= 'number' or blip == 0 or type(label) ~= 'string' or label == '' then return end
    if GetResourceState('whip_core') ~= 'started' then return end
    pcall(function() exports.whip_core:SetBlipLabel(blip, label) end)
end

local AddTextEntry_ = AddTextEntry
AddTextEntry = function(key, text, ...)
    if type(key) == 'string' then entries[key] = text end
    return AddTextEntry_(key, text, ...)
end

local Begin_ = BeginTextCommandSetBlipName
BeginTextCommandSetBlipName = function(key, ...)
    pending = { key = key, parts = {} }
    return Begin_(key, ...)
end

local function wrapComponent(name)
    local native = _G[name]
    if type(native) ~= 'function' then return end
    _G[name] = function(text, ...)
        if pending and type(text) == 'string' then pending.parts[#pending.parts + 1] = text end
        return native(text, ...)
    end
end
wrapComponent('AddTextComponentSubstringPlayerName')
wrapComponent('AddTextComponentString')
wrapComponent('AddTextComponentSubstringKeyboardDisplay')

local End_ = EndTextCommandSetBlipName
EndTextCommandSetBlipName = function(blip, ...)
    local p = pending
    pending = nil
    local r = End_(blip, ...)
    if p then
        local label = table.concat(p.parts)
        if label == '' and type(p.key) == 'string' and p.key ~= 'STRING' then
            label = entries[p.key] or GetLabelText(p.key)
            if label == 'NULL' then label = nil end
        end
        register(blip, label)
    end
    return r
end

local RemoveBlip_ = RemoveBlip
RemoveBlip = function(blip, ...)
    if type(blip) == 'number' and blip ~= 0 and GetResourceState('whip_core') == 'started' then
        pcall(function() exports.whip_core:SetBlipLabel(blip, nil) end)
    end
    return RemoveBlip_(blip, ...)
end

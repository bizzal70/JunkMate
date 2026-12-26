local addonName, ns = ...

-- What an item would disenchant into, and roughly what that's worth at the
-- auction house, for the tooltip. The materials follow the classic
-- disenchanting table: by the item's quality and level, green gear gives
-- mostly dust (weapons mostly essence) and now and then a shard, blue gear
-- a shard, purple gear several shards or a Nexus Crystal. The worth is the
-- average over those chances, priced from Auction.lua's prices.
--
-- Not yet checked against what disenchanting gives on Forever: the
-- tooltip says "about", and a material without an auction price leaves the
-- worth out rather than guess.

local DUST, ESSENCE, SHARD = "dust", "essence", "shard"

-- The materials, by item ID, with their English names for when the game
-- hasn't loaded the item yet.
local NAMES = {
    [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust",
    [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence",
    [10998] = "Lesser Astral Essence", [11082] = "Greater Astral Essence",
    [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
    [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence",
    [16202] = "Lesser Eternal Essence", [16203] = "Greater Eternal Essence",
    [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard",
    [11138] = "Small Glowing Shard", [11139] = "Large Glowing Shard",
    [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
    [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard",
    [20725] = "Nexus Crystal",
}

-- Green (uncommon) gear, by item level up to `upTo`: the dust, the essence
-- and the shard, each { itemID, fewest, most }, and the chances for armour
-- (dust, essence, shard) in percent. Weapons swap the dust and essence
-- chances.
-- Forever's own: each step comes 5 item levels later than the original
-- game's (Wowhead Forever's "disenchanted from" lists, 2026-12-26): green
-- armour of 16-20 gives 2-3 Strange Dust, not 4-6. Green weapons of 21-30
-- give Greater Magic Essence, and blue gear below 21 gives what green does.
local WEAPON_ESSENCE = { from = 21, upTo = 30, essence = { 10939, 1, 3 } }
local UNCOMMON = {
    { upTo = 15, dust = { 10940, 1, 2 }, essence = { 10938, 1, 2 }, chances = { 80, 20, 0 } },
    { upTo = 20, dust = { 10940, 2, 3 }, essence = { 10939, 1, 2 }, shard = { 10978, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 25, dust = { 10940, 4, 6 }, essence = { 10998, 1, 2 }, shard = { 10978, 1, 1 }, chances = { 75, 15, 10 } },
    { upTo = 30, dust = { 11083, 1, 2 }, essence = { 11082, 1, 2 }, shard = { 11084, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 35, dust = { 11083, 2, 5 }, essence = { 11134, 1, 2 }, shard = { 11138, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 40, dust = { 11137, 1, 2 }, essence = { 11135, 1, 2 }, shard = { 11139, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 45, dust = { 11137, 2, 5 }, essence = { 11174, 1, 2 }, shard = { 11177, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 50, dust = { 11176, 1, 2 }, essence = { 11175, 1, 2 }, shard = { 11178, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 55, dust = { 11176, 2, 5 }, essence = { 16202, 1, 2 }, shard = { 14343, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 60, dust = { 16204, 1, 2 }, essence = { 16203, 1, 2 }, shard = { 14344, 1, 1 }, chances = { 75, 20, 5 } },
    { upTo = 70, dust = { 16204, 2, 5 }, essence = { 16203, 2, 3 }, shard = { 14344, 1, 1 }, chances = { 75, 20, 5 } },
}

-- Blue (rare) gear: one shard, by item level.
local RARE = {
    { upTo = 25, shard = { 10978, 1, 1 } }, { upTo = 30, shard = { 11084, 1, 1 } },
    { upTo = 35, shard = { 11138, 1, 1 } }, { upTo = 40, shard = { 11139, 1, 1 } },
    { upTo = 45, shard = { 11177, 1, 1 } }, { upTo = 50, shard = { 11178, 1, 1 } },
    { upTo = 55, shard = { 14343, 1, 1 } }, { upTo = 65, shard = { 14344, 1, 1 } },
}

-- Purple (epic) gear: several shards, or Nexus Crystals from level 56.
local EPIC = {
    { upTo = 45, shard = { 11177, 2, 4 } }, { upTo = 50, shard = { 11178, 2, 4 } },
    { upTo = 55, shard = { 14343, 2, 4 } }, { upTo = 60, shard = { 20725, 1, 1 } },
    { upTo = 100, shard = { 20725, 1, 2 } },
}

-- Gear slots that can't be disenchanted, though the item is armour.
local NOT_DISENCHANTABLE = { INVTYPE_BODY = true, INVTYPE_TABARD = true }

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Row(rows, level)
    for _, row in ipairs(rows) do
        if level <= row.upTo then return row end
    end
end

function ns.MaterialName(itemID)
    if C_Item and C_Item.GetItemNameByID then
        local ok, name = pcall(C_Item.GetItemNameByID, itemID)
        if ok and Usable(name) and type(name) == "string" and name ~= "" then return name end
    end
    return NAMES[itemID] or ("item " .. itemID)
end

-- What an item disenchants into: a list of { itemID, fewest, most, chance
-- (0 to 1) }, most likely first; nil for an item that can't be
-- disenchanted (or that the game hasn't loaded yet).
function ns.DisenchantResults(itemID)
    if not (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfoInstant) then return nil end
    local okInstant, _, _, _, equipLoc, _, classID = pcall(C_Item.GetItemInfoInstant, itemID)
    if not okInstant or not (classID == 2 or classID == 4) then return nil end   -- weapons and armour only
    if Usable(equipLoc) and NOT_DISENCHANTABLE[equipLoc] then return nil end
    local info = { pcall(C_Item.GetItemInfo, itemID) }
    if not info[1] then return nil end
    local quality, level = info[4], info[5]
    if not (Usable(quality) and Usable(level)) or type(quality) ~= "number" or type(level) ~= "number" then return nil end
    local results = {}
    if quality == 3 and level <= 20 then quality = 2 end
    if quality == 2 then
        local row = Row(UNCOMMON, level)
        if not row then return nil end
        local dust, essence, shard = row.chances[1], row.chances[2], row.chances[3]
        if classID == 2 then dust, essence = essence, dust end
        results[#results + 1] = { row.dust[1], row.dust[2], row.dust[3], dust / 100, kind = DUST }
        local part = row.essence
        if classID == 2 and level >= WEAPON_ESSENCE.from and level <= WEAPON_ESSENCE.upTo then part = WEAPON_ESSENCE.essence end
        results[#results + 1] = { part[1], part[2], part[3], essence / 100, kind = ESSENCE }
        if row.shard and shard > 0 then
            results[#results + 1] = { row.shard[1], row.shard[2], row.shard[3], shard / 100, kind = SHARD }
        end
    elseif quality == 3 or quality == 4 then
        local row = Row(quality == 3 and RARE or EPIC, level)
        if not row then return nil end
        results[1] = { row.shard[1], row.shard[2], row.shard[3], 1, kind = SHARD }
    else
        return nil
    end
    table.sort(results, function(a, b) return a[4] > b[4] end)
    return results
end

-- The average auction worth of disenchanting one, in copper, or nil when a
-- likely material (better than one chance in ten) has no auction price yet.
function ns.DisenchantValue(itemID)
    local results = ns.DisenchantResults(itemID)
    if not results then return nil end
    local total = 0
    for _, result in ipairs(results) do
        local each = ns.AuctionPrice and ns.AuctionPrice(result[1])
        if each then
            total = total + result[4] * (result[2] + result[3]) / 2 * each
        elseif result[4] > 0.1 then
            return nil, results
        end
    end
    return total, results
end

-- "Strange Dust 2-3", "Nexus Crystal".
local function Amount(result)
    local name = ns.MaterialName(result[1])
    if result[2] == result[3] then
        return result[2] == 1 and name or (name .. " " .. result[2])
    end
    return ("%s %d-%d"):format(name, result[2], result[3])
end

-- The full list of what it turns into: "Strange Dust 4-6, sometimes
-- Lesser Astral Essence or Small Glimmering Shard".
function ns.DisenchantDetail(itemID)
    local results = ns.DisenchantResults(itemID)
    if not results then return nil end
    local parts = { Amount(results[1]) }
    if results[2] then
        local others = {}
        for i = 2, #results do others[#others + 1] = ns.MaterialName(results[i][1]) end
        parts[#parts + 1] = "sometimes " .. table.concat(others, " or ")
    end
    return table.concat(parts, ", ")
end

-- The tooltip line, kept short: a label naming the main material ("mostly
-- Strange Dust"), the worth for the right-hand side, and the worth in
-- copper (nil without prices); nil for an item that can't be disenchanted.
-- Holding Shift shows every material instead.
function ns.DisenchantLine(itemID)
    local value, results = ns.DisenchantValue(itemID)
    results = results or ns.DisenchantResults(itemID)
    if not results then return nil end
    local what
    if IsShiftKeyDown and IsShiftKeyDown() then
        what = ns.DisenchantDetail(itemID)
    else
        what = (results[2] and "mostly " or "") .. ns.MaterialName(results[1][1])
    end
    local label = "Disenchant  |cff999999" .. what .. "|r"
    if value then return label, "about " .. ns.MoneyText(value), value end
    return label, "|cff999999no price yet|r", nil
end

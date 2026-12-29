local addonName, ns = ...

-- Who uses which crafting materials, across all your characters:
--   * each character's professions are remembered when they log in (and
--     when they learn or drop one), in JunkMateDB.chars;
--   * the materials each profession uses are learned from its recipes when
--     any character opens that profession's window (JunkMateDB.reagentUse),
--     so it covers recipes you haven't learned yet too;
--   * until a profession's window has been opened once, the kind of
--     material stands in (cloth for tailors, herbs for alchemists...).
--   * materials a profession uses while levelling it (ores for smelting,
--     cloth for tailoring...) count for a character still below the skill
--     where that material stops being useful, even before they know the
--     recipes that use it (LEVELLING below).
-- Gathering professions (herbalism, skinning, fishing) use nothing; mining
-- uses ore, for smelting.

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Number(value)
    return Usable(value) and type(value) == "number" and value or nil
end
local function Text(value)
    return Usable(value) and type(value) == "string" and value ~= "" and value or nil
end

-- Mining stays: smelting ore into bars is how it levels.
local GATHER_LINES = { [182] = true, [393] = true, [356] = true }
local GATHER_NAMES = { Herbalism = true, Skinning = true, Fishing = true }

-- Crafting materials by kind (the item's subclass), when no recipe has
-- been read yet. English profession names: on other clients this part
-- stays quiet and only the recipes count.
local BY_KIND = {
    [1] = { "Engineering" }, [4] = { "Jewelcrafting" }, [5] = { "Tailoring", "First Aid" },
    [6] = { "Leatherworking" }, [7] = { "Blacksmithing", "Engineering", "Jewelcrafting" },
    [8] = { "Cooking" }, [9] = { "Alchemy", "Inscription" }, [12] = { "Enchanting" }, [16] = { "Inscription" },
}

-- What each profession uses while levelling it: itemID -> { profession =
-- the skill from which it's no longer needed to level }. A character below
-- that skill needs it, whether or not they know a recipe for it yet.
local LEVELLING = {}
local function Uses(profession, until_, ids)
    for _, id in ipairs(ids) do
        LEVELLING[id] = LEVELLING[id] or {}
        LEVELLING[id][profession] = math.max(LEVELLING[id][profession] or 0, until_)
    end
end
-- Cloth (tailoring, first aid; engineering uses some).
Uses("Tailoring", 125, { 2589 })            -- Linen Cloth
Uses("Tailoring", 175, { 2592, 2996 })      -- Wool Cloth, Bolt of Linen Cloth
Uses("Tailoring", 225, { 4306, 2997 })      -- Silk Cloth, Bolt of Woolen Cloth
Uses("Tailoring", 285, { 4338, 4305 })      -- Mageweave Cloth, Bolt of Silk Cloth
Uses("Tailoring", 300, { 14047, 14256, 4339, 14048 }) -- Runecloth, Felcloth, Bolts of Mageweave and Runecloth
Uses("First Aid", 115, { 2589 })
Uses("First Aid", 150, { 2592 })
Uses("First Aid", 210, { 4306 })
Uses("First Aid", 260, { 4338 })
Uses("First Aid", 300, { 14047 })
Uses("Engineering", 75, { 2589 })
Uses("Engineering", 150, { 2592 })
Uses("Engineering", 200, { 4306 })
Uses("Engineering", 260, { 4338 })
Uses("Engineering", 300, { 14047 })
-- Leather and hides (leatherworking).
Uses("Leatherworking", 100, { 2934, 783 })   -- Ruined Leather Scraps, Light Hide
Uses("Leatherworking", 125, { 2318 })        -- Light Leather
Uses("Leatherworking", 150, { 4232 })        -- Medium Hide
Uses("Leatherworking", 175, { 2319 })        -- Medium Leather
Uses("Leatherworking", 200, { 4235 })        -- Heavy Hide
Uses("Leatherworking", 225, { 4234 })        -- Heavy Leather
Uses("Leatherworking", 250, { 8169 })        -- Thick Hide
Uses("Leatherworking", 275, { 4304 })        -- Thick Leather
Uses("Leatherworking", 300, { 8170, 8171 })  -- Rugged Leather, Rugged Hide
-- Ore (mining: smelting).
Uses("Mining", 75, { 2770 })     -- Copper Ore
Uses("Mining", 115, { 2771 })    -- Tin Ore
Uses("Mining", 125, { 2775 })    -- Silver Ore
Uses("Mining", 175, { 2772 })    -- Iron Ore
Uses("Mining", 185, { 2776 })    -- Gold Ore
Uses("Mining", 225, { 3858 })    -- Mithril Ore
Uses("Mining", 250, { 7911 })    -- Truesilver Ore
Uses("Mining", 300, { 10620 })   -- Thorium Ore
-- Bars and stone (blacksmithing, engineering).
for _, profession in ipairs({ "Blacksmithing", "Engineering" }) do
    Uses(profession, 75, { 2835 })            -- Rough Stone
    Uses(profession, 125, { 2840 })           -- Copper Bar
    Uses(profession, 150, { 2836, 2842 })     -- Coarse Stone, Silver Bar
    Uses(profession, 175, { 2841 })           -- Bronze Bar
    Uses(profession, 200, { 2838 })           -- Heavy Stone
    Uses(profession, 215, { 3577 })           -- Gold Bar
    Uses(profession, 225, { 3575 })           -- Iron Bar
    Uses(profession, 250, { 3859, 7912 })     -- Steel Bar, Solid Stone
    Uses(profession, 275, { 3860 })           -- Mithril Bar
    Uses(profession, 300, { 6037, 12359, 12365 }) -- Truesilver Bar, Thorium Bar, Dense Stone
    -- Gems.
    Uses(profession, 150, { 818, 774 })       -- Tigerseye, Malachite
    Uses(profession, 175, { 1210 })           -- Shadowgem
    Uses(profession, 200, { 1206, 1705 })     -- Moss Agate, Lesser Moonstone
    Uses(profession, 250, { 1529, 3864 })     -- Jade, Citrine
    Uses(profession, 300, { 7909, 7910 })     -- Aquamarine, Star Ruby
end
-- Herbs (alchemy).
Uses("Alchemy", 60, { 2447, 765 })            -- Peacebloom, Silverleaf
Uses("Alchemy", 75, { 2449 })                 -- Earthroot
Uses("Alchemy", 135, { 785 })                 -- Mageroyal
Uses("Alchemy", 150, { 2450, 2452 })          -- Briarthorn, Swiftthistle
Uses("Alchemy", 165, { 2453, 3820 })          -- Bruiseweed, Stranglekelp
Uses("Alchemy", 185, { 3369 })                -- Grave Moss
Uses("Alchemy", 210, { 3355, 3356, 3357 })    -- Wild Steelbloom, Kingsblood, Liferoot
Uses("Alchemy", 230, { 3818, 3821 })          -- Fadeleaf, Goldthorn
Uses("Alchemy", 240, { 3358, 3819 })          -- Khadgar's Whisker, Wintersbite
Uses("Alchemy", 270, { 4625, 8831 })          -- Firebloom, Purple Lotus
Uses("Alchemy", 285, { 8836, 8838, 8839 })    -- Arthas' Tears, Sungrass, Blindweed
Uses("Alchemy", 300, { 8845, 8846, 13463, 13464, 13465, 13466, 13467, 13468 })
-- Enchanting materials.
Uses("Enchanting", 120, { 10938 })            -- Lesser Magic Essence
Uses("Enchanting", 150, { 10939 })            -- Greater Magic Essence
Uses("Enchanting", 160, { 10978 })            -- Small Glimmering Shard
Uses("Enchanting", 175, { 10940 })            -- Strange Dust
Uses("Enchanting", 200, { 10998 })            -- Lesser Astral Essence
Uses("Enchanting", 210, { 11083 })            -- Soul Dust
Uses("Enchanting", 225, { 11082, 11084 })     -- Greater Astral Essence, Large Glimmering Shard
Uses("Enchanting", 250, { 11134, 11138 })     -- Lesser Mystic Essence, Small Glowing Shard
Uses("Enchanting", 265, { 11135, 11137 })     -- Greater Mystic Essence, Vision Dust
Uses("Enchanting", 300, { 11139, 11174, 11175, 11176, 11177, 11178, 14343, 14344, 16202, 16203, 16204 })
-- Checked against every recipe of WoW Forever (28 Dec 2026): these are used by
-- a recipe learned later than the skill above.
Uses("Alchemy", 85, { 765 })
Uses("Alchemy", 150, { 2449 })
Uses("Alchemy", 180, { 2453 })
Uses("Alchemy", 190, { 3820 })
Uses("Alchemy", 240, { 3821 })
Uses("Alchemy", 265, { 3369 })
Uses("Alchemy", 280, { 3819, 4625 })
Uses("Alchemy", 300, { 8839 })
Uses("Blacksmithing", 155, { 818 })
Uses("Blacksmithing", 210, { 1210 })
Uses("Blacksmithing", 215, { 1206, 1705 })
Uses("Blacksmithing", 275, { 2842 })
Uses("Blacksmithing", 290, { 3577 })
Uses("Engineering", 100, { 2589 })
Uses("Engineering", 130, { 2840 })
Uses("Engineering", 175, { 2592 })
Uses("Engineering", 225, { 3577 })
Uses("Engineering", 230, { 774, 818 })
Uses("Engineering", 260, { 3864 })
Uses("Engineering", 300, { 3860 })
Uses("Tailoring", 250, { 2997 })
ns.LEVELLING = LEVELLING

-- Ore a miner smelts, and the bar it makes: wanted when the bar is, also once
-- smelting it teaches nothing any more.
local SMELTS = {
    [2770] = { 2840 }, [2771] = { 3576 }, [2772] = { 3575 }, [2775] = { 2842 },   -- copper, tin, iron, silver
    [2776] = { 3577 }, [3858] = { 3860 }, [7911] = { 6037 }, [10620] = { 12359 }, -- gold, mithril, truesilver, thorium
    [11370] = { 11371 }, [248815] = { 251291 }, [249426] = { 249726 },          -- dark iron, heavy thorium, azerothium
    [2840] = { 2841 }, [3576] = { 2841 }, [3575] = { 3859 },                      -- copper and tin into bronze, iron into steel
}
ns.SMELTS = SMELTS

-- The server number in a character's GUID ("Player-6928-01D85467"):
-- characters on the same realm share it.
local function ServerOf(key)
    return type(key) == "string" and key:match("^Player%-(%d+)%-") or nil
end
ns.ServerOf = ServerOf

-- The character playing now: key (their GUID, like AltGlance's; else
-- "Realm-Name"), name, realm name (nil when the game gives an empty one,
-- which Forever sometimes does) and server number.
function ns.MyCharacter()
    local name = Text(UnitName and UnitName("player"))
    if not name then return nil end
    local guid = UnitGUID and Text(UnitGUID("player"))
    local okRealm, realm = pcall(GetRealmName or function() end)
    realm = okRealm and Text(realm) or nil
    -- An empty realm name: the one remembered for this server (Core.lua).
    if not realm and ns.RealmName then
        local remembered = ns.RealmName()
        if remembered ~= "?" and not remembered:find("^Realm %d+$") then realm = remembered end
    end
    local key = guid or (realm and (realm .. "-" .. name))
    if not key then return nil end
    return key, name, realm, ServerOf(guid)
end

-- Whether a known character is on the realm you're playing on: by server
-- number when both have one, else by realm name.
function ns.OnMyRealm(record)
    local _, _, realm, server = ns.MyCharacter()
    local theirs = record.server or ServerOf(record.key)
    if server and theirs then return server == theirs end
    return realm ~= nil and record.realm == realm
end

-- Whether a known character counts: on your realm and your faction.
-- Nothing crosses realms or factions in Forever (no shared bank, and mail
-- doesn't cross factions), so the others are left out everywhere.
function ns.OnMySide(record)
    if not ns.OnMyRealm(record) then return false end
    local faction = Text(UnitFactionGroup and UnitFactionGroup("player"))
    return not (faction and record.faction and record.faction ~= faction)
end

function ns.RecordCharacter()
    local db = ns.db
    if not db then return end
    local key, name, realm, server = ns.MyCharacter()
    if not key then return end
    db.chars = type(db.chars) == "table" and db.chars or {}
    local record = db.chars[key] or {}
    record.name, record.realm, record.server = name, realm or record.realm, server or record.server
    -- Forever characters have a first and a last name, and first names
    -- aren't unique: mail goes to the full name ("First Last"), read
    -- the way AltGlance does.
    local full
    if GetUnitName then
        local okFull, text = pcall(GetUnitName, "player", true)
        full = okFull and Text(text) or nil
    end
    if not full and UnitName then
        local first, second = UnitName("player")
        if Text(first) and Text(second) then full = first .. " " .. second end
    end
    record.fullName = full or record.fullName
    record.faction = Text(UnitFactionGroup and UnitFactionGroup("player")) or record.faction
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e = pcall(GetProfessions)
        if ok then
            local list = {}
            for _, index in pairs({ a, b, c, d, e }) do
                local okInfo, profession, _, level, _, _, _, line = pcall(GetProfessionInfo, index)
                profession = okInfo and Text(profession)
                if profession and not GATHER_LINES[Number(line) or 0] and not GATHER_NAMES[profession] then
                    list[#list + 1] = { name = profession, level = Number(level) or 0 }
                end
            end
            table.sort(list, function(x, y) return x.name < y.name end)
            record.professions = list
        end
    end
    -- 2: Mining counts (smelting). Older records are missing it.
    record.profVersion = 2
    record.seen = time()
    -- Being played, so not deleted: never taken off by itself again.
    if type(db.absent) == "table" and db.absent[key] then db.absent[key], record.keep = nil, true end
    db.chars[key] = record
end

-- The profession whose window is open.
local function OpenProfession()
    local api = C_TradeSkillUI
    if api and api.GetBaseProfessionInfo then
        local ok, info = pcall(api.GetBaseProfessionInfo)
        if ok and type(info) == "table" and Text(info.professionName) then return info.professionName end
    end
    if GetTradeSkillLine then
        local ok, name = pcall(GetTradeSkillLine)
        if ok and Text(name) and name ~= "UNKNOWN" then return name end
    end
end

-- Going from one profession's window straight to another's, the game gives
-- the new one's name while it still lists the old one's recipes (seen in
-- saved data: 22 Leatherworking recipes under Cooking, noted a second
-- apart). So: does this list belong to another profession of yours? Only a
-- plain yes counts; an answer that says nothing changes nothing.
function ns.RecipesOfAnother(api, profession, ids)
    if type(api.GetProfessionInfoByRecipeID) ~= "function" or not (GetProfessions and GetProfessionInfo) then return false end
    local others, mine = {}, { [profession] = true }
    local found = { pcall(GetProfessions) }
    for index = 2, 8 do
        if found[index] then
            local ok, name, _, _, _, _, _, line = pcall(GetProfessionInfo, found[index])
            name, line = ok and Text(name), ok and Number(line)
            if name == profession then
                if line then mine[line] = true end
            elseif name then
                others[name] = true
                if line then others[line] = true end
            end
        end
    end
    local theirs, own = 0, 0
    for step = 0, 4 do
        local id = ids[1 + math.floor(step * (#ids - 1) / 4)]
        local ok, info = pcall(api.GetProfessionInfoByRecipeID, id)
        if ok and type(info) == "table" then
            local says = { Text(info.professionName) or false, Text(info.parentProfessionName) or false,
                Number(info.professionID) or false, Number(info.parentProfessionID) or false }
            local isMine, isOther = false, false
            for _, what in ipairs(says) do
                if what and mine[what] then isMine = true elseif what and others[what] then isOther = true end
            end
            if isMine then own = own + 1 elseif isOther then theirs = theirs + 1 end
        end
    end
    return theirs > own
end

-- The same list as another profession's, a moment ago: most likely still
-- that one's. (Three recipes or more: a short list can be alike.)
function ns.SameRecipes(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b or #a < 3 then return false end
    for index = 1, #a do if a[index] ~= b[index] then return false end end
    return true
end

-- Reads every recipe of the open profession window: which materials it
-- uses. A few recipes a frame, so a big profession never stalls the game.
local reading = false
local readThisSession = {}   -- profession -> the recipe IDs it was read from
local waits = 0              -- looks at a list that seems to be another profession's
local MAX_WAITS = 6
-- For the tests: as after logging in.
function ns.ForgetRead() readThisSession, waits, reading = {}, 0, false end
function ns.LearnReagents()
    local db = ns.db
    if reading or not db then return end
    -- Someone else's profession (a link, a guild's) or an NPC's isn't yours.
    for _, name in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        local ask = C_TradeSkillUI and C_TradeSkillUI[name]
        if type(ask) == "function" then
            local okAsk, answer = pcall(ask)
            if okAsk and Usable(answer) and answer then return end
        end
    end
    local profession = OpenProfession()
    if not profession or readThisSession[profession] then return end
    -- What still levels this character in this profession: the materials of
    -- the recipes they know that aren't grey yet. Read from the game, so it
    -- beats JunkMate's own levelling guide for them. Only started once the
    -- window has recipes in it (it can still be empty just after opening;
    -- the game says again when they arrive), so an empty read is never saved.
    local levels, later
    local noted, unreadable = {}, 0
    local function Begin(ids)
        readThisSession[profession] = ids or true
        db.reagentUse = type(db.reagentUse) == "table" and db.reagentUse or {}
        local myKey = ns.MyCharacter()
        local me = myKey and type(db.chars) == "table" and db.chars[myKey]
        if me then
            me.levelling = type(me.levelling) == "table" and me.levelling or {}
            levels = {}
            me.levelling[profession] = levels
            me.laterUse = type(me.laterUse) == "table" and me.laterUse or {}
            later = {}
            me.laterUse[profession] = later
        end
    end
    local function Later(itemID)
        itemID = Number(itemID)
        if later and itemID then later[itemID] = true end
    end
    local function Levels(itemID)
        itemID = Number(itemID)
        if levels and itemID then levels[itemID] = true end
    end
    local function Note(itemID)
        itemID = Number(itemID)
        if not itemID then return end
        noted[itemID] = true
        db.reagentUse[itemID] = db.reagentUse[itemID] or {}
        db.reagentUse[itemID][profession] = true
    end
    local api = C_TradeSkillUI
    if api and api.GetAllRecipeIDs and api.GetRecipeSchematic then
        local ok, ids = pcall(api.GetAllRecipeIDs)
        if ok and type(ids) == "table" and #ids > 0 then
            local another = ns.RecipesOfAnother(api, profession, ids)
            local sameAs
            for name, list in pairs(readThisSession) do
                if name ~= profession and ns.SameRecipes(list, ids) then sameAs = name end
            end
            if another or sameAs then
                waits = waits + 1
                if waits <= MAX_WAITS then
                    C_Timer.After(0.5, function() ns.Try("LearnReagents", ns.LearnReagents) end)
                    return
                end
                waits = 0
                if another then return end
                -- It stays the same: then it was the other one that was wrong.
                readThisSession[sameAs] = nil
            end
            waits = 0
            Begin(ids)
            reading = true
            local index = 0
            local function Step()
                for _ = 1, 25 do
                    index = index + 1
                    local recipeID = ids[index]
                    if not recipeID then
                        reading = false
                        -- Every recipe seen, learned or not: anything else
                        -- noted for this profession before was a mistake.
                        if unreadable == 0 then
                            for itemID, uses in pairs(db.reagentUse) do
                                if uses[profession] and not noted[itemID] then
                                    uses[profession] = nil
                                    if next(uses) == nil then db.reagentUse[itemID] = nil end
                                end
                            end
                        end
                        return
                    end
                    local okSchematic, schematic = pcall(api.GetRecipeSchematic, recipeID, false)
                    local stillLevels, notLearned = false, false
                    if api.GetRecipeInfo then
                        local okInfo, info = pcall(api.GetRecipeInfo, recipeID)
                        -- Known, and not grey (relativeDifficulty 3 is grey).
                        stillLevels = okInfo and type(info) == "table" and info.learned == true
                            and Number(info.relativeDifficulty) ~= nil and info.relativeDifficulty ~= 3
                        -- Not learned yet: what it takes is wanted later.
                        notLearned = okInfo and type(info) == "table" and info.learned == false
                    end
                    if not (okSchematic and type(schematic) == "table") then
                        unreadable = unreadable + 1
                    else
                        for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
                            for _, reagent in ipairs(type(slot.reagents) == "table" and slot.reagents or {}) do
                                Note(reagent.itemID)
                                if stillLevels then Levels(reagent.itemID) end
                                if notLearned then Later(reagent.itemID) end
                            end
                        end
                    end
                end
                C_Timer.After(0, Step)
            end
            Step()
            return
        end
    end
    -- The older profession window.
    if GetNumTradeSkills and GetTradeSkillNumReagents and GetTradeSkillReagentItemLink then
        local ok, count = pcall(GetNumTradeSkills)
        if (ok and Number(count) or 0) > 0 then Begin() end
        for index = 1, ok and Number(count) or 0 do
            local stillLevels = false
            if GetTradeSkillInfo then
                local okInfo, _, kind = pcall(GetTradeSkillInfo, index)
                stillLevels = okInfo and Text(kind) ~= nil and kind ~= "trivial" and kind ~= "header" and kind ~= "subheader"
            end
            local okReagents, reagents = pcall(GetTradeSkillNumReagents, index)
            for reagent = 1, okReagents and Number(reagents) or 0 do
                local okLink, link = pcall(GetTradeSkillReagentItemLink, index, reagent)
                link = okLink and Text(link)
                local itemID = link and tonumber(link:match("item:(%d+)"))
                Note(itemID)
                if stillLevels then Levels(itemID) end
            end
        end
    end
end

----------------------------------------------------------------------------
-- What AltGlance already knows, when it's installed: every character it
-- has seen (with their professions), and the recipes each one has opened.
-- JunkMate reads it as well as its own, so it knows your characters from
-- the start.
----------------------------------------------------------------------------

local function AltGlanceData()
    return type(AltGlanceDB) == "table" and AltGlanceDB or nil
end

-- Every character JunkMate or AltGlance knows: a list of { key
-- ("Realm-Name"), name, realm, faction, professions = { { name, level } } }.
function ns.AllCharacters()
    local list, seen = {}, {}
    local db = ns.db
    local alt = AltGlanceData()
    local altChars = alt and type(alt.chars) == "table" and alt.chars or {}
    local function AltProfessions(record)
        local professions = {}
        for _, profession in ipairs(type(record.professions) == "table" and record.professions or {}) do
            if Text(profession.name) and not GATHER_NAMES[profession.name] and not GATHER_LINES[Number(profession.line) or 0] then
                professions[#professions + 1] = { name = profession.name, level = Number(profession.level) or 0 }
            end
        end
        return professions
    end
    -- Characters forgotten in AltGlance (/alts forget) are dropped here too,
    -- unless they've been played since.
    local forgotten = alt and type(alt.forgotten) == "table" and alt.forgotten or {}
    if db and type(db.chars) == "table" then
        for key, record in pairs(db.chars) do
            local when = Number(forgotten[key])
            if when and (Number(record.seen) or 0) <= when then db.chars[key] = nil end
        end
    end
    local ownForgotten = db and type(db.forgotten) == "table" and db.forgotten or {}
    local altServers = {}
    for altKey in pairs(altChars) do
        local server = ServerOf(altKey)
        if server then altServers[server] = true end
    end
    -- Taken off by ns.CheckAccount: the game doesn't know them any more.
    local absent = db and type(db.absent) == "table" and db.absent or {}
    local function Absent(key)
        local when = Number(absent[key])
        local own, other = db.chars and db.chars[key] or {}, type(altChars[key]) == "table" and altChars[key] or {}
        return when ~= nil and math.max(Number(own.seen) or 0, Number(other.seen) or 0) <= when
    end
    local function Gone(key, record)
        local when = Number(ownForgotten[key])
        if when and (Number(record.seen) or 0) <= when then return true end
        if Absent(key) then return true end
        local server = ServerOf(key)
        return alt ~= nil and (record.profVersion or 0) < 2 and altChars[key] == nil and server ~= nil and altServers[server] == true
    end
    for key, record in pairs(db and type(db.chars) == "table" and db.chars or {}) do
        if record.name and Gone(key, record) then
            seen[key] = true
        elseif record.name then
            seen[key] = true
            local professions, stale = record.professions or {}, false
            local fromAltRecord = type(altChars[key]) == "table" and altChars[key]
            -- AltGlance saw them more recently: its professions are newer.
            if fromAltRecord and type(fromAltRecord.professions) == "table"
                    and (Number(fromAltRecord.seen) or 0) > (Number(record.seen) or 0) then
                local newer = AltProfessions(fromAltRecord)
                if #newer > 0 or #professions == 0 then
                    professions = newer
                    record = setmetatable({ profVersion = 2 }, { __index = record })
                end
            end
            -- Recorded before Mining counted: AltGlance's record fills it in
            -- if it has one; else it's out of date until they log in.
            if (record.profVersion or 0) < 2 then
                local fromAlt = type(altChars[key]) == "table" and altChars[key]
                if fromAlt and type(fromAlt.professions) == "table" then
                    local merged, have = {}, {}
                    for _, profession in ipairs(professions) do merged[#merged + 1] = profession; have[profession.name] = true end
                    for _, profession in ipairs(AltProfessions(fromAlt)) do
                        if not have[profession.name] then merged[#merged + 1] = profession end
                    end
                    professions = merged
                else
                    stale = true
                end
            end
            list[#list + 1] = { key = key, name = record.name, fullName = record.fullName, realm = record.realm,
                server = record.server or ServerOf(key), faction = record.faction, professions = professions,
                levelling = type(record.levelling) == "table" and record.levelling or nil,
                laterUse = type(record.laterUse) == "table" and record.laterUse or nil, stale = stale }
        end
    end
    for altKey, record in pairs(alt and type(alt.chars) == "table" and alt.chars or {}) do
        local name, realm = Text(record.name), Text(record.realm)
        local server = ServerOf(altKey)
        local key = server and altKey or (realm and name and (realm .. "-" .. name))
        local mine = Number(ownForgotten[altKey])
        if key and name and not seen[key] and not forgotten[altKey] and not Absent(altKey) and not (mine and (Number(record.seen) or 0) <= mine) then
            seen[key] = true
            local professions = AltProfessions(record)
            list[#list + 1] = { key = key, name = name, fullName = Text(record.fullName), realm = realm, server = server,
                faction = Text(record.faction), professions = professions }
        end
    end
    return list
end

-- Compares your characters on this realm and faction with the ones the game
-- says are on the account (Roster.lua): deleted ones are left out everywhere,
-- and ones it knows again come back. True when something changed.
function ns.CheckAccount()
    local db, me = ns.db, ns.MyCharacter()
    if not (db and me and ns.SweepAccount) then return false end
    db.absent = type(db.absent) == "table" and db.absent or {}
    db.known = type(db.known) == "table" and db.known or {}
    local alts = AltGlanceData() and type(AltGlanceDB.chars) == "table" and AltGlanceDB.chars or {}
    local people = {}
    local function Add(key, record, aside)
        if key == me or not key:find("^Player%-") or not ns.OnMySide(record) then return end
        local own, other = type(db.chars) == "table" and db.chars[key] or {}, type(alts[key]) == "table" and alts[key] or {}
        local full = Text(record.fullName) or Text(other.fullName)
        people[#people + 1] = { key = key, fullName = full or record.name, short = full == nil, keep = own.keep or other.keep, aside = aside,
            seen = math.max(Number(own.seen) or 0, Number(other.seen) or 0) }
    end
    for _, record in ipairs(ns.AllCharacters()) do Add(record.key, record) end
    for key in pairs(db.absent) do
        local record = type(db.chars) == "table" and db.chars[key]
        if type(record) == "table" and record.name then
            Add(key, { key = key, name = record.name, fullName = record.fullName, realm = record.realm, server = record.server, faction = record.faction }, true)
        end
    end
    local own = type(db.chars) == "table" and db.chars[me] or {}
    local changed
    changed, db.accountCheck = ns.SweepAccount(own.fullName, people, db.absent, db.known)
    if #ns.EraseGone(db, { "chars", "bankSnapshots", "ammoUsers" }) > 0 then changed = true end
    if changed and ns.TidyTodoChanged then ns.TidyTodoChanged(0.1) end
    return changed
end
function ns.CheckAccountSoon()
    if ns.AskAccount then ns.AskAccount(function() ns.Try("CheckAccount", ns.CheckAccount) end) end
end

-- The materials in AltGlance's recorded recipes: itemID -> { profession = true }.
local altUses, altUsesBuilt, altUsesAt
local function AltGlanceUses()
    local alt = AltGlanceData()
    if not alt or type(alt.recipes) ~= "table" then return nil end
    local now = GetTime and GetTime() or time()
    if altUsesBuilt == alt.recipes and altUses and now - (altUsesAt or 0) < 10 then return altUses end
    altUses, altUsesBuilt, altUsesAt = {}, alt.recipes, now
    local forgotten = type(alt.forgotten) == "table" and alt.forgotten or {}
    for key, byProfession in pairs(alt.recipes) do
        if forgotten[key] then byProfession = nil end
        for profession, book in pairs(type(byProfession) == "table" and byProfession or {}) do
            for _, recipe in ipairs(type(book) == "table" and type(book.list) == "table" and book.list or {}) do
                for _, reagent in ipairs(type(recipe.reagents) == "table" and recipe.reagents or {}) do
                    local id = Number(reagent.id)
                    if id then
                        altUses[id] = altUses[id] or {}
                        altUses[id][profession] = true
                    end
                end
            end
        end
    end
    return altUses
end

-- The professions whose recipes JunkMate has read in the game (every
-- recipe, learned or not). AltGlance's records add what a character's
-- learned recipes use, but they hold only those, so they can't show that
-- nothing else uses a material: they don't count as read here.
function ns.ProfessionsRead()
    local read = {}
    for _, uses in pairs(ns.db and type(ns.db.reagentUse) == "table" and ns.db.reagentUse or {}) do
        for name in pairs(uses) do read[name] = true end
    end
    return read
end

-- The professions that use an item: a set of names, and whether that comes
-- from recipes (true) or only from the kind of material (false).
-- Which professions use an item: profession -> true (a recipe uses it, at
-- any skill) or a number (needed for levelling below that skill). Second
-- result: whether it's known rather than guessed from its kind.
function ns.ProfessionsUsing(itemID)
    local db = ns.db
    local own = db and type(db.reagentUse) == "table" and db.reagentUse[itemID]
    local fromAlt = (AltGlanceUses() or {})[itemID]
    local levelling = LEVELLING[itemID]
    -- The recipe lists add what no window opened so far has shown. Third
    -- result: only those lists say so.
    local listed
    for name, items in pairs(ns.FIRST_USE or {}) do
        if items[itemID] then listed = listed or {}; listed[name] = true end
    end
    if own or fromAlt or levelling or listed then
        local set = {}
        for name in pairs(listed or {}) do set[name] = true end
        for name, until_ in pairs(levelling or {}) do set[name] = until_ end
        for name in pairs(own or {}) do set[name] = true end
        for name in pairs(fromAlt or {}) do set[name] = true end
        return set, true, not (own or fromAlt or levelling)
    end
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    local kinds = facts and facts.classID == 7 and BY_KIND[facts.subclassID]
    if not kinds then return nil end
    local set = {}
    for _, name in ipairs(kinds) do set[name] = true end
    return set, false
end

-- The reason given is the first profession that fits: "your Blacksmithing"
-- says more about a bar than "your Mining" (bronze is smelted from copper).
local function MiningLast(professions)
    local list, mining = {}, nil
    for _, profession in ipairs(professions or {}) do
        if profession.name == "Mining" then mining = profession else list[#list + 1] = profession end
    end
    list[#list + 1] = mining
    return list
end

-- Your characters on this realm whose professions use an item: a list of
-- { name, profession, me, mailable (same faction) }, you first.
function ns.WhoNeeds(itemID)
    local list = {}
    local using, known = ns.ProfessionsUsing(itemID)
    if not using then return list end
    -- Only guessed from the kind of material: said as a guess, never acted on.
    list.guessed = not known or nil
    local caps = LEVELLING[itemID] or {}
    local myKey = ns.MyCharacter()
    local faction = Text(UnitFactionGroup and UnitFactionGroup("player"))
    for _, record in ipairs(ns.AllCharacters()) do
        local key = record.key
        if ns.OnMySide(record) then
            for _, profession in ipairs(MiningLast(record.professions)) do
                local use = using[profession.name]
                local level = Number(profession.level) or 0
                -- The levelling guide: needed below the skill where it stops
                -- helping (the top materials always: crafting at the top).
                local cap = caps[profession.name]
                local byGuide = cap ~= nil and (level < cap or cap >= 300)
                -- What the game showed for this character: their recipes
                -- that aren't grey yet.
                local read = record.levelling and type(record.levelling[profession.name]) == "table" and record.levelling[profession.name]
                local now = read and read[itemID] == true
                -- A recipe of theirs not learned yet uses it.
                local laterList = record.laterUse and type(record.laterUse[profession.name]) == "table" and record.laterUse[profession.name]
                local later = laterList and laterList[itemID] == true and not now and not byGuide
                -- Read before JunkMate noted recipes still to learn (0.43): any
                -- recipe of theirs that uses it may be one of those, so it's kept.
                if read and not laterList and use == true and not now and not byGuide then later = "unsorted" end
                local needs
                if read then
                    needs = now or byGuide or later
                else
                    needs = use == true and cap == nil or byGuide
                end
                -- The first recipe that uses it takes more skill than they
                -- have: for later, not to be mailed now.
                local from = ns.FIRST_USE and ns.FIRST_USE[profession.name] and ns.FIRST_USE[profession.name][itemID]
                if needs and not now and not later then
                    if from and level > 0 and from > level then   -- 0: skill not known
                        later = "skill"
                    elseif not from and not read and not byGuide then
                        -- Their window was never opened, and no skill is known.
                        later = "unsorted"
                    end
                end
                if needs then
                    list[#list + 1] = { from = later == "skill" and from or nil, key = key, name = record.name, fullName = record.fullName, profession = profession.name, me = key == myKey,
                        mailable = key ~= myKey and faction ~= nil and record.faction == faction,
                        levelsNow = now or nil, later = later or nil,
                        levelling = (not now and use ~= true and byGuide and cap < 300) or nil, level = level,
                        upTo = cap }
                    break
                end
            end
        end
    end
    -- Ore: whoever can smelt it for bars they need themselves, or you, for
    -- bars another of your characters needs.
    if SMELTS[itemID] then
        local miners, has = {}, {}
        for _, record in ipairs(ns.AllCharacters()) do
            for _, profession in ipairs(ns.OnMySide(record) and record.professions or {}) do
                if profession.name == "Mining" then miners[record.key] = record end
            end
        end
        for _, need in ipairs(list) do has[need.key] = true end
        local wants, smelting = {}, {}
        for _, bar in ipairs(SMELTS[itemID]) do
            local bars = ns.WhoNeeds(bar)
            for _, need in ipairs(bars.guessed and {} or bars) do
                local to = need.profession == "Mining" and smelting or wants
                to[#to + 1] = need
            end
        end
        for _, need in ipairs(smelting) do wants[#wants + 1] = need end   -- crafters first
        for _, need in ipairs(wants) do
            local smelter = miners[need.key] and need.key or (myKey and miners[myKey] and myKey)
            if smelter and not has[smelter] then
                has[smelter] = true
                local record = miners[smelter]
                list[#list + 1] = { key = smelter, name = record.name, fullName = record.fullName, profession = need.profession, me = smelter == myKey,
                    mailable = smelter ~= myKey and faction ~= nil and record.faction == faction, later = need.later, from = need.from, level = need.level,
                    bars = true, barsFor = smelter ~= need.key and need.name or nil }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.me ~= b.me then return a.me end
        -- Who can use it now comes before who has a recipe still to learn.
        if not a.later ~= not b.later then return not a.later end
        return a.name < b.name
    end)
    return list
end

-- What JunkMate doesn't know yet, and who can fix it, on this realm and
-- side: { unread = { { profession, names = { ... } } }, stale = { names } }.
-- unread: a crafting profession whose window nobody has opened, with who has
-- it; stale: characters whose professions were recorded before Mining
-- counted (log in on them once).
local NOT_READ_NEEDED = { Cooking = true, ["First Aid"] = true, Mining = true }
-- Worked out once per plan (ns.HoldGaps around it), not once per item.
local gapsCache, gapsHeld = nil, 0
function ns.HoldGaps(on)
    gapsHeld = math.max(0, gapsHeld + (on and 1 or -1))
    if gapsHeld == 0 then gapsCache = nil end
end
function ns.KnowledgeGaps()
    if gapsHeld == 0 then return ns.ReadKnowledgeGaps() end
    gapsCache = gapsCache or ns.ReadKnowledgeGaps()
    return gapsCache
end
function ns.ReadKnowledgeGaps()
    local read = ns.ProfessionsRead()
    local unread, byProfession, stale = {}, {}, {}
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMySide(record) then
            if record.stale then stale[#stale + 1] = record.name end
            for _, profession in ipairs(record.professions or {}) do
                local name = profession.name
                if not read[name] and not NOT_READ_NEEDED[name] then
                    if not byProfession[name] then
                        byProfession[name] = { profession = name, names = {} }
                        unread[#unread + 1] = byProfession[name]
                    end
                    table.insert(byProfession[name].names, record.name)
                end
            end
        end
    end
    table.sort(unread, function(a, b) return a.profession < b.profession end)
    for _, entry in ipairs(unread) do table.sort(entry.names) end
    table.sort(stale)
    return { unread = unread, stale = stale }
end

-- "your Tailoring uses it", "Sylvie needs it (Tailoring)", or "none of
-- your characters uses it", for the tooltip and the bank tidy.
function ns.NeedText(itemID)
    local who = ns.WhoNeeds(itemID)
    local first = who[1]
    if first and who.guessed then
        local whose = first.me and ("your " .. first.profession) or ("%s's %s"):format(first.name, first.profession)
        return ("JunkMate guesses %s may use it (from what kind of material it is); kept until it knows"):format(whose), nil, true
    end
    if not first then
        -- Only said once this character's own professions are known: never
        -- call something unused on a guess.
        local myKey = ns.MyCharacter()
        local mine = false
        for _, record in ipairs(ns.AllCharacters()) do
            if record.key == myKey then mine = true end
        end
        if not mine then return nil end
        -- Not sure yet: nothing at all is known about what uses it while a
        -- crafter's window is unread, or it's ore while someone's
        -- professions haven't been seen since Mining counted.
        local gaps = ns.KnowledgeGaps()
        if not ns.ProfessionsUsing(itemID) and (#gaps.unread > 0 or #gaps.stale > 0) then
            return "JunkMate doesn't know yet whether your professions use it", nil, true
        end
        if (LEVELLING[itemID] or {}).Mining and #gaps.stale > 0 then
            return "kept until JunkMate has seen whether your characters mine", nil, true
        end
        -- Only sold on evidence: a recipe JunkMate has read, or its levelling
        -- guide. A material known to nothing (a Forever-only one, or for a
        -- profession none of your characters has) is kept.
        local _, known, listedOnly = ns.ProfessionsUsing(itemID)
        if known and listedOnly then
            return "none of your professions uses it; kept in case one you take up later does", nil, nil, true
        end
        if not known then
            return "no recipe JunkMate has seen uses it, so it's kept in case a profession you take up later does", nil, nil, true
        end
        return "none of your characters uses it", nil
    end
    if first.bars then
        if first.barsFor then return ("%s needs the bars you can smelt from it (%s)"):format(first.barsFor, first.profession), first end
        return ("%s %s the bars it smelts into"):format(first.me and ("your " .. first.profession) or ("%s's %s"):format(first.name, first.profession), "uses"), first
    end
    if first.later then
        local whose = first.me and ("your " .. first.profession) or ("%s's %s"):format(first.name, first.profession)
        if first.later == "skill" then
            return ("%s can use it from skill %d (now %d); kept until then"):format(whose, first.from, first.level or 0), first
        end
        if first.later == "unsorted" then
            return ("%s has recipes that use it; kept for those"):format(whose), first
        end
        return ("%s has recipes still to learn that use it; kept for those"):format(whose), first
    end
    if first.me and first.levelsNow then
        return ("your %s still levels with it (a recipe that isn't gray yet)"):format(first.profession), first
    end
    if first.levelsNow then
        local text = ("%s still levels %s with it"):format(first.name, first.profession)
        if who[2] then text = text .. (" and %d more"):format(#who - 1) end
        return text, first
    end
    if first.me then
        if first.levelling then return ("your %s needs it to level up (skill %d, useful until %d)"):format(first.profession, first.level, first.upTo), first end
        return ("your %s uses it"):format(first.profession), first
    end
    local text = first.levelling
        and ("%s needs it to level %s (skill %d, useful until %d)"):format(first.name, first.profession, first.level, first.upTo)
        or ("%s needs it (%s)"):format(first.name, first.profession)
    if who[2] then text = text .. (" and %d more"):format(#who - 1) end
    return text, first
end

-- /junkmate forget: a character you no longer have, by the start of their
-- name (on this realm). Their name, or nil and why not.
function ns.ForgetCharacter(text)
    text = (text or ""):lower():match("^%s*(.-)%s*$")
    if text == "" then return nil, "type part of their name" end
    local myKey = ns.MyCharacter()
    local found, many = nil, false
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMyRealm(record) and record.name and record.name:lower():sub(1, #text) == text then
            if found then many = true end
            found = found or record
        end
    end
    if not found then return nil, "nobody here called that" end
    if many then return nil, "more than one character starts with that; type more of the name" end
    if found.key == myKey then return nil, "that's the character you're playing" end
    local db = ns.db
    if type(db.chars) == "table" then db.chars[found.key] = nil end
    db.forgotten = type(db.forgotten) == "table" and db.forgotten or {}
    db.forgotten[found.key] = time()
    return found.name
end

-- For AltGlance's Send materials: which of this character's own professions
-- uses an item (now, to level, or for a recipe still to learn), so it isn't
-- mailed away; nil otherwise. One answer for both addons.
function JunkMate_OwnUse(itemID)
    if not (ns.db and type(itemID) == "number") then return nil end
    local ok, _, first = ns.Try("NeedText", ns.NeedText, itemID)
    if ok and type(first) == "table" and first.me then return first.profession end
    return nil
end

-- Whether Tidy up's "sell it" mark still holds: none of your characters
-- uses it, and JunkMate is sure of that.
function ns.MarkStillHolds(itemID)
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    if facts and (facts.quality or 0) >= 2 then return false end
    if ns.db and type(ns.db.scarce) == "table" and ns.db.scarce[itemID] then return false end
    local ok, text, first, unsure, kept = ns.Try("NeedText", ns.NeedText, itemID)
    -- Can't tell yet (this character's professions aren't known): kept as is.
    if not ok or text == nil then return true end
    return first == nil and not unsure and not kept
end

-- Before 0.57.1 a list could be noted under the wrong profession and stayed
-- there ("First Aid uses copper ore"). Once: worked out again from what each
-- character's own last look at a window said, which is replaced every time.
-- Two professions of one character with the very same materials: one of them
-- is wrong, so neither counts until its window is opened again.
function ns.CleanReagentUse()
    local db = ns.db
    if not db or db.reagentUseVersion == 2 then return end
    db.reagentUseVersion = 2
    if type(db.reagentUse) ~= "table" then return end
    local fresh = {}
    for _, record in pairs(type(db.chars) == "table" and db.chars or {}) do
        local sets, sizes = {}, {}
        for _, kind in ipairs({ "levelling", "laterUse" }) do
            for profession, items in pairs(type(record) == "table" and type(record[kind]) == "table" and record[kind] or {}) do
                sets[profession] = sets[profession] or {}
                for itemID in pairs(type(items) == "table" and items or {}) do sets[profession][itemID] = true end
            end
        end
        for profession, set in pairs(sets) do
            local n = 0
            for _ in pairs(set) do n = n + 1 end
            sizes[profession] = n
        end
        local wrong = {}
        for a, set in pairs(sets) do
            for b, other in pairs(sets) do
                if a ~= b and sizes[a] == sizes[b] and sizes[a] >= 5 then
                    local same = true
                    for itemID in pairs(set) do if not other[itemID] then same = false; break end end
                    if same then wrong[a] = true end
                end
            end
        end
        for profession, set in pairs(sets) do
            if wrong[profession] then
                if record.levelling then record.levelling[profession] = nil end
                if record.laterUse then record.laterUse[profession] = nil end
            else
                for itemID in pairs(set) do
                    fresh[itemID] = fresh[itemID] or {}
                    fresh[itemID][profession] = true
                end
            end
        end
    end
    db.reagentUse = fresh
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "PLAYER_LOGIN" then ns.Try("CleanReagentUse", ns.CleanReagentUse) end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
        C_Timer.After(0.5, function() ns.Try("LearnReagents", ns.LearnReagents) end)
    end
    if event == "BANKFRAME_OPENED" then ns.CheckAccountSoon() return end
    ns.Try("RecordCharacter", ns.RecordCharacter)
    -- The names on the account come a little after login.
    if event == "PLAYER_LOGIN" then C_Timer.After(10, ns.CheckAccountSoon) end
end)
for _, event in ipairs({ "PLAYER_LOGIN", "BANKFRAME_OPENED", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" }) do
    pcall(events.RegisterEvent, events, event)
end

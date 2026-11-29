local addonName, ns = ...

-- Who uses which crafting materials, across all your characters:
--   * each character's professions are remembered when they log in (and
--     when they learn or drop one), in JunkMateDB.chars;
--   * the materials each profession uses are learned from its recipes when
--     any character opens that profession's window (JunkMateDB.reagentUse),
--     so it covers recipes you haven't learned yet too;
--   * until a profession's window has been opened once, the kind of
--     material stands in (cloth for tailors, herbs for alchemists...).
-- Gathering professions (mining, herbalism, skinning, fishing) use nothing.

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Number(value)
    return Usable(value) and type(value) == "number" and value or nil
end
local function Text(value)
    return Usable(value) and type(value) == "string" and value ~= "" and value or nil
end

local GATHER_LINES = { [182] = true, [186] = true, [393] = true, [356] = true }
local GATHER_NAMES = { Herbalism = true, Mining = true, Skinning = true, Fishing = true }

-- Crafting materials by kind (the item's subclass), when no recipe has
-- been read yet. English profession names: on other clients this part
-- stays quiet and only the recipes count.
local BY_KIND = {
    [1] = { "Engineering" }, [4] = { "Jewelcrafting" }, [5] = { "Tailoring", "First Aid" },
    [6] = { "Leatherworking" }, [7] = { "Blacksmithing", "Engineering", "Jewelcrafting" },
    [8] = { "Cooking" }, [9] = { "Alchemy", "Inscription" }, [12] = { "Enchanting" }, [16] = { "Inscription" },
}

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
    -- aren't unique: mail goes to the full name ("Shannizz Wolfbane"), read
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
    record.seen = time()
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

-- Reads every recipe of the open profession window: which materials it
-- uses. A few recipes a frame, so a big profession never stalls the game.
local reading = false
local readThisSession = {}
function ns.LearnReagents()
    local db = ns.db
    if reading or not db then return end
    local profession = OpenProfession()
    if not profession or readThisSession[profession] then return end
    readThisSession[profession] = true
    db.reagentUse = type(db.reagentUse) == "table" and db.reagentUse or {}
    local function Note(itemID)
        itemID = Number(itemID)
        if not itemID then return end
        db.reagentUse[itemID] = db.reagentUse[itemID] or {}
        db.reagentUse[itemID][profession] = true
    end
    local api = C_TradeSkillUI
    if api and api.GetAllRecipeIDs and api.GetRecipeSchematic then
        local ok, ids = pcall(api.GetAllRecipeIDs)
        if ok and type(ids) == "table" and #ids > 0 then
            reading = true
            local index = 0
            local function Step()
                for _ = 1, 25 do
                    index = index + 1
                    local recipeID = ids[index]
                    if not recipeID then
                        reading = false
                        return
                    end
                    local okSchematic, schematic = pcall(api.GetRecipeSchematic, recipeID, false)
                    if okSchematic and type(schematic) == "table" then
                        for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
                            for _, reagent in ipairs(type(slot.reagents) == "table" and slot.reagents or {}) do
                                Note(reagent.itemID)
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
        for index = 1, ok and Number(count) or 0 do
            local okReagents, reagents = pcall(GetTradeSkillNumReagents, index)
            for reagent = 1, okReagents and Number(reagents) or 0 do
                local okLink, link = pcall(GetTradeSkillReagentItemLink, index, reagent)
                link = okLink and Text(link)
                Note(link and tonumber(link:match("item:(%d+)")))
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
    for key, record in pairs(db and type(db.chars) == "table" and db.chars or {}) do
        if record.name then
            seen[key] = true
            list[#list + 1] = { key = key, name = record.name, fullName = record.fullName, realm = record.realm,
                server = record.server or ServerOf(key), faction = record.faction, professions = record.professions or {} }
        end
    end
    local alt = AltGlanceData()
    for altKey, record in pairs(alt and type(alt.chars) == "table" and alt.chars or {}) do
        local name, realm = Text(record.name), Text(record.realm)
        local server = ServerOf(altKey)
        local key = server and altKey or (realm and name and (realm .. "-" .. name))
        if key and name and not seen[key] then
            seen[key] = true
            local professions = {}
            for _, profession in ipairs(type(record.professions) == "table" and record.professions or {}) do
                if Text(profession.name) and not GATHER_NAMES[profession.name] then
                    professions[#professions + 1] = { name = profession.name, level = Number(profession.level) or 0 }
                end
            end
            list[#list + 1] = { key = key, name = name, fullName = Text(record.fullName), realm = realm, server = server,
                faction = Text(record.faction), professions = professions }
        end
    end
    return list
end

-- The materials in AltGlance's recorded recipes: itemID -> { profession = true }.
local altUses, altUsesBuilt
local function AltGlanceUses()
    local alt = AltGlanceData()
    if not alt or type(alt.recipes) ~= "table" then return nil end
    if altUsesBuilt == alt.recipes then return altUses end
    altUses, altUsesBuilt = {}, alt.recipes
    for _, byProfession in pairs(alt.recipes) do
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

-- The professions whose recipes have been read (by JunkMate or AltGlance).
function ns.ProfessionsRead()
    local read = {}
    for _, uses in pairs(ns.db and type(ns.db.reagentUse) == "table" and ns.db.reagentUse or {}) do
        for name in pairs(uses) do read[name] = true end
    end
    for _, uses in pairs(AltGlanceUses() or {}) do
        for name in pairs(uses) do read[name] = true end
    end
    return read
end

-- The professions that use an item: a set of names, and whether that comes
-- from recipes (true) or only from the kind of material (false).
function ns.ProfessionsUsing(itemID)
    local db = ns.db
    local own = db and type(db.reagentUse) == "table" and db.reagentUse[itemID]
    local fromAlt = (AltGlanceUses() or {})[itemID]
    if own and fromAlt then
        local set = {}
        for name in pairs(own) do set[name] = true end
        for name in pairs(fromAlt) do set[name] = true end
        return set, true
    end
    local known = own or fromAlt
    if known then return known, true end
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    local kinds = facts and facts.classID == 7 and BY_KIND[facts.subclassID]
    if not kinds then return nil end
    local set = {}
    for _, name in ipairs(kinds) do set[name] = true end
    return set, false
end

-- Your characters on this realm whose professions use an item: a list of
-- { name, profession, me, mailable (same faction) }, you first.
function ns.WhoNeeds(itemID)
    local list = {}
    local using = ns.ProfessionsUsing(itemID)
    if not using then return list end
    local myKey = ns.MyCharacter()
    local faction = Text(UnitFactionGroup and UnitFactionGroup("player"))
    for _, record in ipairs(ns.AllCharacters()) do
        local key = record.key
        if ns.OnMySide(record) then
            for _, profession in ipairs(record.professions or {}) do
                if using[profession.name] then
                    list[#list + 1] = { name = record.name, fullName = record.fullName, profession = profession.name, me = key == myKey,
                        mailable = key ~= myKey and (not faction or not record.faction or record.faction == faction) }
                    break
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.me ~= b.me then return a.me end
        return a.name < b.name
    end)
    return list
end

-- "your Tailoring uses it", "Shannizz needs it (Tailoring)", or "none of
-- your characters uses it", for the tooltip and the bank tidy.
function ns.NeedText(itemID)
    local who = ns.WhoNeeds(itemID)
    local first = who[1]
    if not first then
        -- Only said once this character's own professions are known: never
        -- call something unused on a guess.
        local myKey = ns.MyCharacter()
        for _, record in ipairs(ns.AllCharacters()) do
            if record.key == myKey then return "none of your characters uses it", nil end
        end
        return nil
    end
    if first.me then return ("your %s uses it"):format(first.profession), first end
    local text = ("%s needs it (%s)"):format(first.name, first.profession)
    if who[2] then text = text .. (" and %d more"):format(#who - 1) end
    return text, first
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
        C_Timer.After(0.5, function() pcall(ns.LearnReagents) end)
    end
    pcall(ns.RecordCharacter)
end)
for _, event in ipairs({ "PLAYER_LOGIN", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" }) do
    pcall(events.RegisterEvent, events, event)
end

local addonName, ns = ...

-- The bank tidy: when the bank opens, JunkMate looks through your bags and
-- your bank together and plans where things should be:
--   * to the bank: crafting materials your own professions use, and recipes;
--   * into your bags, to mail: materials one of your alts on this realm
--     needs (at a mailbox, JunkMate fills the mail to them for you);
--   * into your bags, to sell: what clearly fetches more at the auction
--     house, what to disenchant (enchanters), and what a vendor should have
--     (grey junk, and materials none of your characters uses once the
--     auction house pays no more than a vendor; JunkMate sells those at
--     the next vendor).
-- A window lists the plan; nothing moves until you press Tidy now. Each
-- line can be unticked. Materials with no auction price yet, and anything
-- JunkMate isn't sure about, stay where they are.

local MOVE_INTERVAL = 0.2
local ROW_HEIGHT, ROWS, WIDTH = 20, 12, 470
local LABEL_WIDTH, MAX_TODO = 100, 10
local INFO_HEIGHT = 80       -- the "what JunkMate sees" part before its text is known
local FIRST_BAG, LAST_BAG = 0, 4

local GROUPS = {
    { key = "bank", title = "To the bank: your professions use these" },
    { key = "alt", title = "Into your bags, to mail to your alts" },
    { key = "auction", title = "Into your bags, to sell at the auction house" },
    { key = "disenchant", title = "Into your bags, to disenchant" },
    { key = "vendor", title = "To sell at a vendor" },
}
local ORDER = {}
for index, group in ipairs(GROUPS) do ORDER[group.key] = index end

-- One colour per thing to do: the to-do list's square, and the border on
-- those items in your bags and bank, match.
local COLORS = {
    alt = { 0.30, 0.62, 1.00 },        -- blue: mail to an alt
    auction = { 0.15, 0.90, 0.90 },    -- teal: sell at the auction house (not gold: that's the game's quest border)
    vendor = { 1.00, 0.32, 0.30 },     -- red: sell to a vendor
    disenchant = { 0.75, 0.45, 1.00 }, -- purple: disenchant
    bank = { 0.35, 0.90, 0.45 },       -- green: into the bank
}
ns.TIDY_COLORS = COLORS

-- A picture for each too, so nobody has to tell the colors apart: a chest,
-- an envelope, a gavel, a coin and a sparkle, drawn for JunkMate (art/).
local function Picture(group) return "Interface\\AddOns\\JunkMate\\art\\" .. group .. ".tga" end

-- The group's picture, for text.
function ns.Swatch(group)
    if not COLORS[group] then return "" end
    return "|T" .. Picture(group) .. ":16:16|t "
end

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Number(value)
    return Usable(value) and type(value) == "number" and value or nil
end

----------------------------------------------------------------------------
-- The plan
----------------------------------------------------------------------------

-- Where one item should go: group, why, worth (copper, for the whole
-- stack, or nil), and whether to mark it for sale at the next vendor.
-- What each gathering profession brings home (trade goods subclass):
-- leather for skinners, ore and stone for miners, herbs for herbalists.
local GATHERED = { Skinning = 6, Mining = 7, Herbalism = 9 }

-- Whether this character gathers the material itself: a skinner's leather
-- is gathered to sell at the auction house or to mail on, never to vendor
-- as "unused" because no crafter on this side uses it (0.51.1).
function ns.GathersIt(facts)
    if type(facts) ~= "table" or facts.classID ~= 7 then return false end
    local myKey = ns.MyCharacter and ns.MyCharacter()
    if not myKey or not ns.AllCharacters then return false end
    for _, record in ipairs(ns.AllCharacters()) do
        if record.key == myKey then
            for _, profession in ipairs(record.professions or {}) do
                if GATHERED[profession.name] == facts.subclassID then return true end
            end
        end
    end
    return false
end

local function Decide(item)
    local facts = item.facts
    if not facts or item.locked then return nil end
    -- What's in the reagent bag is never for a vendor, whatever the lists say.
    if item.inReagentBag and (item.tier or item.marked or item.always) then return nil end
    local db = ns.db
    local reason = item.reason or ""
    local count = item.count or 1
    local soulbound = item.bound == true
    if item.tier == 1 or item.marked or item.always or (item.tier and db.sellExtras and ns.IsExtraSale(item)) then
        return "vendor", item.detail or item.reason, facts.price * count
    end
    if reason:find("^worth more at the auction house") then
        local value = ns.MarketWorth(item.itemID, soulbound, item.link)
        return "auction", reason, value and value * count
    end
    if reason:find("^worth more disenchanted") then return "disenchant", reason end
    if reason == "a crafting material" then
        local text, first, unsure, kept = ns.NeedText(item.itemID)
        if first and first.me then return "bank", text, nil, nil, first end
        -- An alt's recipes still to learn: kept, not mailed yet.
        if first and first.later then return nil end
        if first and first.mailable then return "alt", text, nil, nil, first end
        if first or not text or kept then return nil end
        -- Not sure yet whether a character of yours uses it: kept, and the
        -- to-do list says how JunkMate can find out.
        if unsure then return "unsure", text end
        -- Scarce: kept, even when nobody uses it yet.
        if ns.IsScarce and ns.IsScarce(item) then return nil end
        -- What this character gathers itself is kept for the auction house
        -- or an alt, never sold to a vendor as unused.
        if ns.GathersIt(facts) then
            local more, kind, value = ns.WorthMoreElsewhere(item.itemID, soulbound, facts.price, item.link)
            if more and kind == "auction" then return "auction", "none of your characters uses it; " .. more, value * count end
            return nil
        end
        -- None of your characters uses it: the auction house, where it's known
        -- to fetch more; never a vendor.
        local more, kind, value = ns.WorthMoreElsewhere(item.itemID, soulbound, facts.price, item.link)
        if more and kind == "auction" then return "auction", "none of your characters uses it; " .. more, value * count end
        -- Never sold to a vendor: a crafting material isn't junk. Without an
        -- auction price yet, the auction house might pay: open it once.
        if ns.FreshAuctionPrice(item.itemID) then return nil end
        return "unpriced"
    end
    if reason == "a recipe" then return "bank", "a recipe" end
    if reason:find("^bind on equip") and not (ns.IsScarce and ns.IsScarce(item)) then
        local more, kind, value = ns.WorthMoreElsewhere(item.itemID, false, facts.price, item.link)
        if more and kind == "auction" then return "auction", "bind on equip; " .. more, value * count end
    end
    return nil
end

-- A crafting material sold at a vendor (0.51.0). Since 0.51.3 crafting
-- materials are never sold as junk, so this is always false; kept for
-- the callers.
function ns.IsUnusedMaterialSale(item)
    if type(item) ~= "table" or item.tier or item.reason ~= "a crafting material" then return false end
    local ok, group = pcall(Decide, item)
    return ok and group == "vendor" and (item.value or 0) > 0
end

-- What's in the reagent bag, marked as such: Tidy up, the mail and the
-- auction house look there too (0.56.1); selling at a vendor never does.
local function Reagents()
    local items = ns.ReagentBagItems()
    for _, item in ipairs(items) do item.inReagentBag = true end
    return items
end
-- The bags and the reagent bag.
local function Carried()
    local items = ns.BagItems()
    for _, item in ipairs(Reagents()) do items[#items + 1] = item end
    return items
end

-- The plan: a list of { item, group, why, worth, move ("toBank", "toBags"
-- or nil), mark, alt, on }, sorted by group. Only lines with something to
-- do: a move, or marking for sale. Also what it saw, for the top of the
-- window: { bankUsed, bankSlots, auction = { n, value }, vendor = { n,
-- value }, disenchant, alts = { name = n }, unpriced }, bags and bank
-- together, moves or not.
function ns.TidyPlan(snapshot)
    local containers = snapshot and {} or ns.BankContainers()
    local bankItems = snapshot and snapshot.items or ns.ContainerItems(containers)
    for _, item in ipairs(bankItems) do item.inBank = true end
    local stats = { bankUsed = #bankItems, bankSlots = 0, auction = { n = 0, value = 0 }, vendor = { n = 0, value = 0 },
        disenchant = 0, alts = {}, unpriced = 0, mine = {}, recipes = 0, bankOther = 0, bankAlt = 0, bankSell = 0,
        -- What each to-do is: names and counts, and how many are in the bank.
        names = { auction = {}, vendor = {}, disenchant = {}, alt = {} }, inBank = { auction = 0, vendor = 0, disenchant = 0, alt = {} } }
    for _, bag in ipairs(containers) do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        stats.bankSlots = stats.bankSlots + (ok and Number(count) or 0)
    end
    if snapshot then stats.bankSlots = snapshot.slots or #bankItems end
    local more = Reagents()
    for _, item in ipairs(bankItems) do more[#more + 1] = item end
    local survey = ns.Survey(true, more)
    local rows = {}
    for _, item in pairs(survey.bySlot) do
        local group, why, worth, mark, alt = Decide(item)
        local named = { item.facts and item.facts.name or ("item " .. item.itemID), item.count or 1 }
        if group == "auction" or group == "vendor" or group == "disenchant" then
            local names = stats.names[group]
            names[#names + 1] = named
            if item.inBank then stats.inBank[group] = stats.inBank[group] + 1 end
        elseif group == "alt" and alt then
            stats.names.alt[alt.name] = stats.names.alt[alt.name] or {}
            local names = stats.names.alt[alt.name]
            names[#names + 1] = named
            if item.inBank then stats.inBank.alt[alt.name] = (stats.inBank.alt[alt.name] or 0) + 1 end
        end
        if group == "auction" or group == "vendor" then
            stats[group].n, stats[group].value = stats[group].n + 1, stats[group].value + (worth or 0)
        elseif group == "disenchant" then
            stats.disenchant = stats.disenchant + 1
        elseif group == "alt" and alt then
            stats.alts[alt.name] = (stats.alts[alt.name] or 0) + 1
        elseif group == "unpriced" then
            stats.unpriced = stats.unpriced + 1
            group = nil
        elseif group == "unsure" then
            stats.unsure = stats.unsure or {}
            stats.unsure[#stats.unsure + 1] = named
            group = nil
        end
        -- What the bank holds, for the summary.
        if item.inBank then
            if group == "bank" and alt then
                stats.mine[alt.profession] = (stats.mine[alt.profession] or 0) + 1
            elseif group == "bank" then
                stats.recipes = stats.recipes + 1
            elseif group == "alt" then
                stats.bankAlt = stats.bankAlt + 1
            elseif group == "auction" or group == "vendor" or group == "disenchant" then
                stats.bankSell = stats.bankSell + 1
            elseif not group and not Decide(item) then
                stats.bankOther = stats.bankOther + 1
            end
        end
        if group then
            local move
            if group == "bank" then
                if not item.inBank then move = "toBank" end
            elseif item.inBank then
                move = "toBags"
            end
            local needsMark = mark and not (ns.db.sellMarked and ns.db.sellMarked[item.itemID])
            if move or needsMark then
                rows[#rows + 1] = { item = item, group = group, why = why, worth = worth, move = move,
                    mark = mark, alt = alt, on = true }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.group ~= b.group then return ORDER[a.group] < ORDER[b.group] end
        local an, bn = a.item.facts.name or "", b.item.facts.name or ""
        if an ~= bn then return an < bn end
        if a.item.bag ~= b.item.bag then return a.item.bag < b.item.bag end
        return a.item.slot < b.item.slot
    end)
    return rows, stats
end

-- The tidy's judgement of what's in your bags right now, anywhere (not
-- only at the bank): itemID -> { group, why }. The auction house and vendor
-- panels list what it says to sell there, as well as what the bank tidy set
-- aside.
function ns.BagPlan()
    local plan = {}
    local ok, survey = ns.Try("Survey", ns.Survey, true, Reagents())
    if not ok or type(survey) ~= "table" then return plan end
    for _, item in pairs(survey.bySlot or {}) do
        if not item.inBank and not plan[item.itemID] then
            local okDecide, group, why = ns.Try("Decide", Decide, item)
            if okDecide and group then plan[item.itemID] = { group = group, why = why } end
        end
    end
    return plan
end

local function FreeSlots(bags)
    local free = 0
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return 0 end
    for _, bag in ipairs(bags) do
        local ok, count = pcall(C_Container.GetContainerNumFreeSlots, bag)
        free = free + (ok and Number(count) or 0)
    end
    return free
end
local BAG_IDS = {}
for bag = FIRST_BAG, LAST_BAG do BAG_IDS[#BAG_IDS + 1] = bag end

local function Money(copper) return ns.MoneyText and ns.MoneyText(copper) or ns.Money(copper) end

-- Cooking, First Aid and Mining: nearly everyone has them (Mining counts
-- for smelting), so they're counted rather than listed per character.
local EVERYDAY = { Cooking = true, ["First Aid"] = true, Mining = true }

-- Every character JunkMate knows on this realm, for the hover: { name,
-- professions text, you }, you first.
function ns.TidyCharacters()
    local list, myKey = {}, ns.MyCharacter()
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMySide(record) then
            local names = {}
            for _, profession in ipairs(record.professions or {}) do
                names[#names + 1] = profession.level and profession.level > 0 and ("%s %d"):format(profession.name, profession.level) or profession.name
            end
            local crafts = {}
            for _, profession in ipairs(record.professions or {}) do
                if not EVERYDAY[profession.name] then
                    crafts[#crafts + 1] = profession.level and profession.level > 0 and ("%s %d"):format(profession.name, profession.level) or profession.name
                end
            end
            list[#list + 1] = { name = record.name, professions = #names > 0 and table.concat(names, ", ") or "no crafting professions",
                crafts = #crafts > 0 and table.concat(crafts, ", ") or nil, you = record.key == myKey }
        end
    end
    table.sort(list, function(a, b)
        if a.you ~= b.you then return a.you end
        return a.name < b.name
    end)
    return list
end

-- What JunkMate sees, in a few plain lines with advice: { text, r, g, b }.
-- What JunkMate sees, as a card: { space, spaceWarn, crafters, holds,
-- todo = { { text, r, g, b } } }. Short, scannable rows; advice is a
-- numbered to-do list, warnings in orange, good news in green.
function ns.TidySummary(stats, moves, marks, away)
    local WARN, GOOD, PLAIN = { 1, 0.7, 0.25 }, { 0.45, 0.9, 0.45 }, { 0.9, 0.9, 0.9 }
    local summary = { todo = {} }
    local function Todo(text, color, group)
        color = color or PLAIN
        summary.todo[#summary.todo + 1] = { (group and ns.Swatch(group) or "") .. text, color[1], color[2], color[3], group = group }
    end
    -- "Silk Cloth x8, Copper Ore x3 and 2 more", and where they are.
    local names, inBank = stats.names or {}, stats.inBank or { alt = {} }
    local function Which(list, banked)
        if not list or #list == 0 then return "" end
        local text = ": " .. ns.ItemNames(list, 4)
        if (banked or 0) > 0 then
            text = text .. (" (%d still in the bank: Tidy now takes %s out)"):format(banked, banked == 1 and "it" or "them")
        end
        return text
    end
    -- Space.
    local free = FreeSlots(BAG_IDS)
    local bankFree = stats.bankSlots - stats.bankUsed
    local tight = (stats.bankSlots > 0 and bankFree <= math.max(2, stats.bankSlots * 0.1)) or free <= 2
    summary.space = ("Bank %d / %d     Bags %d free"):format(stats.bankUsed, stats.bankSlots, free)
    summary.spaceWarn = tight
    -- Crafters on this realm (other realms don't matter in Forever).
    local here, professions = {}, {}
    local myKey = ns.MyCharacter()
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMySide(record) then
            here[#here + 1] = record
            for _, profession in ipairs(record.professions or {}) do professions[profession.name] = true end
        end
    end
    local crafters, everyday = {}, {}
    for _, record in ipairs(here) do
        local crafts = {}
        for _, profession in ipairs(record.professions or {}) do
            if EVERYDAY[profession.name] then
                everyday[profession.name] = (everyday[profession.name] or 0) + 1
            else
                crafts[#crafts + 1] = profession.name
            end
        end
        if #crafts > 0 then
            crafters[#crafters + 1] = { record.key == myKey, ("%s%s: %s"):format(record.name,
                record.key == myKey and " |cff999999(you)|r" or "", table.concat(crafts, ", ")) }
        end
    end
    table.sort(crafters, function(a, b)
        if a[1] ~= b[1] then return a[1] end
        return a[2] < b[2]
    end)
    local lines = {}
    for _, crafter in ipairs(crafters) do lines[#lines + 1] = crafter[2] end
    if #here <= 1 then
        summary.crafters = "Only you so far."
        Todo("Log in once on each of your other characters here, so JunkMate knows what they craft.", WARN)
    else
        -- One short line; who crafts what is on the hover.
        -- With a controller there is no hover: the names stand here instead.
        if #crafters > 0 and ns.PadHints.PadUI() then summary.crafters = table.concat(lines, "  /  ") else
        summary.crafters = (#crafters > 0 and ("%d characters, %d crafter%s"):format(#here, #crafters, #crafters == 1 and "" or "s")
            or ("%d characters, no crafters yet"):format(#here)) .. (ns.PadHints.PadUI() and "" or "  |cff999999(hover to see who crafts what)|r")
        end
    end
    -- What the bank holds.
    if stats.bankUsed == 0 then
        summary.holds = "Nothing yet."
    else
        local parts, mine = {}, {}
        for name, n in pairs(stats.mine) do mine[#mine + 1] = { name, n } end
        table.sort(mine, function(a, b) return a[2] > b[2] end)
        -- Plain words: what each stack is for.
        for _, entry in ipairs(mine) do parts[#parts + 1] = ("%d %s materials"):format(entry[2], entry[1]) end
        if stats.recipes > 0 then parts[#parts + 1] = ("%d recipe%s"):format(stats.recipes, stats.recipes == 1 and "" or "s") end
        local other = stats.bankUsed
        for _, entry in ipairs(mine) do other = other - entry[2] end
        other = other - stats.recipes - stats.bankAlt - stats.bankSell
        if stats.bankAlt > 0 then parts[#parts + 1] = ("%d for your alts"):format(stats.bankAlt) end
        if stats.bankSell > 0 then parts[#parts + 1] = ("%d to sell"):format(stats.bankSell) end
        if other > 0 then parts[#parts + 1] = ("%d other item%s"):format(other, other == 1 and "" or "s") end
        summary.holds = table.concat(parts, ", ") .. "."
    end
    -- To do.
    moves, marks = moves or 0, marks or 0
    if moves + marks > 0 then
        local parts = {}
        if moves > 0 then parts[#parts + 1] = ("%d move%s"):format(moves, moves == 1 and "" or "s") end
        if marks > 0 then parts[#parts + 1] = ("%d to mark for selling"):format(marks) end
        Todo(away and ("At the bank, press Tidy now: %s."):format(table.concat(parts, " and "))
            or ("Press Tidy now: %s, listed below."):format(table.concat(parts, " and ")), GOOD)
    end
    local alts = {}
    for name, n in pairs(stats.alts) do alts[#alts + 1] = { name, n } end
    table.sort(alts, function(a, b) return a[1] < b[1] end)
    for _, alt in ipairs(alts) do
        Todo(("Mail %s %d material%s%s. At a mailbox, press Send on JunkMate's panel."):format(alt[1], alt[2], alt[2] == 1 and "" or "s",
            Which(names.alt and names.alt[alt[1]], inBank.alt and inBank.alt[alt[1]])), nil, "alt")
    end
    if stats.auction.n > 0 then
        Todo(("Sell %d at the auction house (about %s)%s. There, press Sell on JunkMate's panel."):format(stats.auction.n,
            ns.Money(stats.auction.value), Which(names.auction, inBank.auction)), nil, "auction")
    end
    if stats.vendor.n > 0 then
        Todo(("Sell %d to a vendor (about %s)%s. At the next one, JunkMate sells them or lists them on its panel there."):format(stats.vendor.n,
            ns.Money(stats.vendor.value), Which(names.vendor, inBank.vendor)), nil, "vendor")
    end
    if stats.disenchant > 0 then
        Todo(("Disenchant %d%s."):format(stats.disenchant, Which(names.disenchant, inBank.disenchant)), nil, "disenchant")
    end
    -- What JunkMate doesn't know yet, as things to do, naming who.
    local gaps = ns.KnowledgeGaps()
    local function Names(list)
        if #list <= 1 then return list[1] or "" end
        return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
    end
    if stats.unsure and #stats.unsure > 0 then
        Todo(("Kept for now: %s. JunkMate doesn't know yet whether your characters use %s; the steps below tell it."):format(
            ns.ItemNames(stats.unsure, 4), #stats.unsure == 1 and "it" or "them"), WARN)
    end
    if #gaps.stale > 0 then
        Todo(("Log in once on %s, so JunkMate sees their current professions. %s"):format(Names(gaps.stale),
            #gaps.stale == 1 and ("Deleted them? Type /junkmate forget %s."):format(gaps.stale[1])
                or "Deleted one? Type /junkmate forget and their name."), WARN)
    end
    for _, entry in ipairs(gaps.unread) do
        Todo(("Open the %s window once on %s, so JunkMate learns exactly which materials it uses and which still level it."):format(
            entry.profession, Names(entry.names)), WARN)
    end
    if stats.unpriced > 0 then
        Todo(("Open the auction house once: %d stack%s of unused materials need%s a price."):format(
            stats.unpriced, stats.unpriced == 1 and "" or "s", stats.unpriced == 1 and "s" or ""), WARN)
    end
    if tight and moves == 0 then
        Todo("Space is tight: sell what you have most of, or buy a bank bag slot.", WARN)
    end
    -- Not a thing to do: done, so the minimap icon doesn't count it (it
    -- showed "1" with nothing to do, 2026-12-01).
    if #summary.todo == 0 then
        Todo("Nothing to do: everything is where it should be.", GOOD)
        summary.todo[1].done = true
    end
    return summary
end

-- The same as plain lines (for chat and tests).
function ns.TidyInsights(stats, moves, marks)
    local summary, lines = ns.TidySummary(stats, moves, marks), {}
    local function Add(text) lines[#lines + 1] = { (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " / ")), 0.9, 0.9, 0.9 } end
    Add("Space: " .. summary.space)
    Add("Crafters: " .. summary.crafters)
    Add("In your bank: " .. summary.holds)
    for index, item in ipairs(summary.todo) do Add(("To do %d: %s"):format(index, item[1])) end
    return lines
end

----------------------------------------------------------------------------
-- Doing it
----------------------------------------------------------------------------

local runner
function ns.TidyBusy() return runner ~= nil end

-- Whether an item belongs in the bags (for an alt's mail, or marked to
-- sell), so the bank's own topping up (Bank.lua) leaves it there.
local keepPlan, keepPlanAt
function ns.TidyKeepsInBags(itemID)
    local db = ns.db
    if db and type(db.sellMarked) == "table" and db.sellMarked[itemID] then return true end
    local who = ns.WhoNeeds and ns.WhoNeeds(itemID) or {}
    if not who.guessed and who[1] ~= nil and not who[1].me and who[1].mailable == true then return true end
    -- To sell or disenchant: it's wanted in the bags, not topped up into the bank.
    local now = GetTime and GetTime() or time()
    if not keepPlan or now - (keepPlanAt or 0) > 2 then keepPlan, keepPlanAt = ns.BagPlan(), now end
    local judged = keepPlan[itemID]
    return judged ~= nil and (judged.group == "auction" or judged.group == "vendor" or judged.group == "disenchant")
end

-- Makes the ticked moves one at a time (with the bank open, using an item
-- moves it between the bags and the bank), marks what's for sale, then
-- says what was done. onDone(summary) when finished.
function ns.RunTidy(rows, onDone)
    if runner or not ns.bankOpen then return false end
    if ns.Restacking and ns.Restacking() then
        ns.Print("One moment: JunkMate is still restacking the bank. Press Tidy now again in a second.")
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        ns.Print("Not in combat: Tidy up waits until the fight is over.")
        return false
    end
    local db = ns.db
    db.sellMarked = type(db.sellMarked) == "table" and db.sellMarked or {}
    local done = { toBank = 0, toBags = 0, marked = 0, alts = {}, full = nil }
    local list = {}
    for _, row in ipairs(rows) do
        if row.on then
            if row.mark then
                db.sellMarked[row.item.itemID] = true
                done.marked = done.marked + 1
            end
            -- Remembered for the vendor (ns.UpdateVendorPanel).
            if row.group == "vendor" then
                db.toVendor = type(db.toVendor) == "table" and db.toVendor or {}
                db.toVendor[row.item.itemID] = true
            end
            -- Remembered for the auction house (ns.UpdateAuctionPanel).
            if row.group == "auction" then
                db.toAuction = type(db.toAuction) == "table" and db.toAuction or {}
                db.toAuction[row.item.itemID] = true
            end
            if row.move then list[#list + 1] = row end
        end
    end
    local index = 0
    local function Finish()
        runner = nil
        if ns.InvalidateSurvey then ns.InvalidateSurvey() end
        local said = {}
        if done.toBank > 0 then said[#said + 1] = ("%d to the bank"):format(done.toBank) end
        if done.toBags > 0 then said[#said + 1] = ("%d into your bags"):format(done.toBags) end
        if done.marked > 0 then said[#said + 1] = ("%d marked to sell at the next vendor"):format(done.marked) end
        local alts = {}
        for name in pairs(done.alts) do alts[#alts + 1] = name end
        table.sort(alts)
        local text = #said > 0 and ("Tidy up: " .. table.concat(said, ", ") .. ".") or "Tidy up: nothing was moved."
        if #alts > 0 then text = text .. " Mail " .. table.concat(alts, ", ") .. " their materials from a mailbox: press Send on JunkMate's panel there." end
        if done.full then text = text .. " " .. done.full end
        ns.Print(text)
        if onDone then pcall(onDone, text) end
    end
    runner = C_Timer.NewTicker(MOVE_INTERVAL, function(ticker)
        index = index + 1
        local row = list[index]
        if not row or not ns.bankOpen or (InCombatLockdown and InCombatLockdown()) then
            ticker:Cancel()
            if row then done.full = "The bank closed before it was done; open it again to finish." end
            return Finish()
        end
        if CursorHasItem and CursorHasItem() then index = index - 1; return end
        local item = row.item
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if type(info) ~= "table" or info.itemID ~= item.itemID or info.isLocked then return end
        if row.move == "toBags" and FreeSlots(BAG_IDS) <= 0 then
            done.full = "Your bags are full, so the rest stayed in the bank."
            ticker:Cancel()
            return Finish()
        end
        if row.move == "toBank" and FreeSlots(ns.BankContainers()) <= 0 then
            done.full = "The bank is full, so the rest stayed in your bags."
            ticker:Cancel()
            return Finish()
        end
        C_Container.UseContainerItem(item.bag, item.slot)
        done[row.move] = done[row.move] + 1
        if row.group == "alt" and row.alt then done.alts[row.alt.name] = true end
    end)
    return true
end

----------------------------------------------------------------------------
-- The window
----------------------------------------------------------------------------

local window, rows, plan, offset, summary, goButton, card, emptyText, stats, listTop, infoHover, intro
local display = {}
local shownRows = ROWS

-- What Tidy now would do: moves, and marks for selling with no move.
local function Counts()
    local moves, marks, toBags = 0, 0, 0
    for _, row in ipairs(plan or {}) do
        if row.on then
            if row.move then
                moves = moves + 1
                if row.move == "toBags" then toBags = toBags + 1 end
            elseif row.mark then
                marks = marks + 1
            end
        end
    end
    return moves, marks, toBags
end

local function Refresh()
    if not window then return end
    -- The card: label on the left, what JunkMate sees on the right, each row
    -- as tall as its text; the plan goes under it and the window grows.
    local moveCount, markCount = Counts()
    local seen = ns.TidySummary(stats, moveCount, markCount)
    -- More to do than fits: the first ones, and how many more.
    if #seen.todo > MAX_TODO then
        local kept = {}
        for index = 1, MAX_TODO - 1 do kept[index] = seen.todo[index] end
        kept[MAX_TODO] = { ("+%d more once these are done."):format(#seen.todo - MAX_TODO + 1), 0.7, 0.7, 0.7 }
        seen.todo = kept
    end
    local y = -12
    local function Measure(text)
        text:SetHeight(1000)
        local height = math.max(14, math.ceil(tonumber((text:GetStringHeight())) or 14))
        text:SetHeight(height + 1)
        return height
    end
    local function Row(row, value, warn, divider)
        if divider then
            row.divider:ClearAllPoints()
            row.divider:SetPoint("TOPLEFT", card, "TOPLEFT", 10, y + 6)
            row.divider:Show()
        end
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", card, "TOPLEFT", 12, y)
        local top, height = y, 14
        if value then
            row.value:SetText(value)
            if warn then row.value:SetTextColor(1, 0.72, 0.3) else row.value:SetTextColor(1, 1, 1) end
            row.value:ClearAllPoints()
            row.value:SetPoint("TOPLEFT", card, "TOPLEFT", LABEL_WIDTH + 12, y)
            height = Measure(row.value)
        end
        y = y - height - 12
        return top, height
    end
    Row(card.space, seen.space, seen.spaceWarn, false)
    local craftersTop, craftersHeight = Row(card.crafters, seen.crafters, false, true)
    Row(card.holds, seen.holds, false, true)
    -- To do: each item on its own line, its number in a column of its own,
    -- so a long item wraps under its words, not under the number.
    Row(card.todo, nil, false, true)
    y = y + 14 + 12
    for index = 1, MAX_TODO do
        local item, line = seen.todo[index], card.todoLines[index]
        if item then
            line.number:SetText(#seen.todo > 1 and (index .. ".") or "")
            line.text:SetText(item[1])
            line.number:SetTextColor(item[2], item[3], item[4])
            line.text:SetTextColor(item[2], item[3], item[4])
            line.number:ClearAllPoints()
            line.number:SetPoint("TOPLEFT", card, "TOPLEFT", LABEL_WIDTH + 12, y)
            line.text:ClearAllPoints()
            line.text:SetPoint("TOPLEFT", card, "TOPLEFT", LABEL_WIDTH + (#seen.todo > 1 and 30 or 12), y)
            line.number:Show(); line.text:Show()
            y = y - Measure(line.text) - 6
        else
            line.number:Hide(); line.text:Hide()
        end
    end
    y = y - 6
    local cardHeight = -y
    card:SetHeight(cardHeight)
    infoHover:ClearAllPoints()
    infoHover:SetPoint("TOPLEFT", card, "TOPLEFT", 0, craftersTop + 4)
    infoHover:SetHeight(craftersHeight + 8)
    listTop:ClearAllPoints()
    listTop:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -(40 + cardHeight + 8))
    -- The rows start under the hint, however many lines it wraps to (two
    -- on a handheld's larger text, where it ran into the first heading).
    intro:SetText("Untick what you don't want; " .. (ns.PadHints.PadUI() and "land on" or "hover")
        .. " one for why. Colored borders mark the items in your bags and bank.")
    intro:SetHeight(1000)
    local introHeight = math.max(12, math.ceil(tonumber((intro:GetStringHeight())) or 12))
    intro:SetHeight(introHeight + 1)
    local rowsTop = math.max(26, 8 + introHeight + 8)
    for i, line in ipairs(rows) do
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", listTop, "TOPLEFT", 12, -rowsTop - (i - 1) * ROW_HEIGHT)
    end
    -- As many plan rows as the screen has room for (a handheld's is short).
    local fixed = 40 + cardHeight + 8 + rowsTop + 76
    local screen = Number(UIParent and UIParent.GetHeight and UIParent:GetHeight())
    if not screen or screen < 400 then screen = 768 end
    shownRows = math.max(4, math.min(ROWS, math.floor((screen - 24 - fixed) / ROW_HEIGHT)))
    window:SetHeight(fixed + shownRows * ROW_HEIGHT)
    emptyText:SetShown(#(plan or {}) == 0)
    display = {}
    local counts, worth = {}, {}
    for _, row in ipairs(plan or {}) do
        counts[row.group] = (counts[row.group] or 0) + 1
        worth[row.group] = (worth[row.group] or 0) + (row.on and row.worth or 0)
    end
    local current
    for _, row in ipairs(plan or {}) do
        if row.group ~= current then
            current = row.group
            local title = GROUPS[ORDER[current]].title
            if (worth[current] or 0) > 0 then title = title .. "  |cffffffff(about " .. Money(worth[current]) .. ")|r" end
            display[#display + 1] = { header = title .. "  |cff999999" .. counts[current] .. "|r" }
        end
        display[#display + 1] = row
    end
    offset = math.max(0, math.min(offset or 0, #display - shownRows))
    for i = 1, ROWS do
        local line, entry = rows[i], i <= shownRows and display[i + offset] or nil
        line.entry = entry
        if not entry then
            line:Hide()
        elseif entry.header then
            line.box:Hide(); line.icon:Hide(); line.right:SetText("")
            line.name:ClearAllPoints()
            line.name:SetPoint("LEFT", 4, 0)
            line.name:SetPoint("RIGHT", -4, 0)
            line.name:SetText(entry.header)
            line.name:SetTextColor(0.85, 0.63, 0.40)
            line:Show()
        else
            local item = entry.item
            line.box:Show(); line.icon:Show()
            line.tick:SetShown(entry.on)
            line.icon:SetTexture(item.icon or 134400)
            line.name:ClearAllPoints()
            line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
            line.name:SetPoint("RIGHT", -110, 0)
            local name = item.facts.name or ("item " .. item.itemID)
            line.name:SetText(name .. ((item.count or 1) > 1 and ("  x" .. item.count) or ""))
            if entry.on then line.name:SetTextColor(1, 1, 1) else line.name:SetTextColor(0.5, 0.5, 0.5) end
            local right
            if entry.group == "alt" and entry.alt then right = "for " .. entry.alt.name
            elseif entry.worth and entry.worth > 0 then right = Money(entry.worth)
            elseif entry.move == "toBank" then right = "|cff999999to the bank|r" end
            line.right:SetText(right or "")
            line:Show()
        end
    end
    local moves, marks, toBags = Counts()
    local free = FreeSlots(BAG_IDS)
    summary:SetText(("%d to move%s. Your bags have %d free slot%s%s."):format(moves,
        marks > 0 and (", %d to mark for selling"):format(marks) or "", free, free == 1 and "" or "s",
        toBags > free and (" |cffff8040(not enough for all %d coming out of the bank)|r"):format(toBags) or ""))
    goButton:SetAlpha((ns.TidyBusy() or moves + marks == 0) and 0.4 or 1)
end
ns.RefreshTidyWindow = Refresh

local function Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 22)
    ns.Fill(button, 1, 1, 1, 0.07)
    ns.Outline(button, 0.45)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.10)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateWindow()
    window = CreateFrame("Frame", "JunkMateTidy", UIParent)
    window:SetSize(WIDTH, 56 + INFO_HEIGHT + 8 + 26 + ROWS * ROW_HEIGHT + 76)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:EnableMouseWheel(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    ns.Fill(window, 0.05, 0.05, 0.06, 0.97)
    ns.Outline(window, 0.55)
    tinsert(UISpecialFrames, "JunkMateTidy")
    if ns.CloseWithPadB then ns.CloseWithPadB(window) end

    local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("JunkMate: Tidy up")
    local close = CreateFrame("Button", nil, window)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -2, -2)
    local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
    closeHover:SetAllPoints()
    closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close:SetScript("OnClick", function() window:Hide() end)

    -- What JunkMate sees: a card of labelled rows (filled in by Refresh).
    card = CreateFrame("Frame", nil, window)
    card:SetPoint("TOPLEFT", 12, -40)
    card:SetSize(WIDTH - 24, INFO_HEIGHT)
    -- Dark and neutral, so white text and the gold labels read clearly.
    ns.Fill(card, 0.08, 0.08, 0.09, 0.98)
    ns.Outline(card, 0.25)
    local valueWidth = WIDTH - 24 - LABEL_WIDTH - 24
    for _, key in ipairs({ "space", "crafters", "holds", "todo" }) do
        local row = {}
        row.label = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.label:SetText(({ space = "Space", crafters = "Crafters", holds = "In your bank", todo = "To do" })[key])
        row.label:SetTextColor(0.85, 0.68, 0.42)
        row.label:SetJustifyH("LEFT")
        row.value = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.value:SetWidth(valueWidth)
        row.value:SetJustifyH("LEFT")
        row.value:SetJustifyV("TOP")
        row.value:SetSpacing(3)
        row.divider = card:CreateTexture(nil, "ARTWORK")
        row.divider:SetColorTexture(1, 1, 1, 0.08)
        row.divider:SetSize(WIDTH - 24 - 20, 1)
        row.divider:Hide()
        card[key] = row
    end
    card.todoLines = {}
    for index = 1, MAX_TODO do
        local line = {}
        line.number = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line.text:SetWidth(valueWidth - 18)
        line.text:SetJustifyH("LEFT")
        line.text:SetJustifyV("TOP")
        line.text:SetSpacing(3)
        card.todoLines[index] = line
    end
    -- Hovering the crafters lists every character here and their professions.
    infoHover = CreateFrame("Frame", nil, card)
    infoHover:SetWidth(WIDTH - 24)
    infoHover:SetHeight(20)
    infoHover:EnableMouse(true)
    infoHover:SetScript("OnEnter", function(self)
        if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
        GameTooltip:AddLine("Who crafts what", 1, 0.82, 0.2)
        local list, any = ns.TidyCharacters(), false
        for _, character in ipairs(list) do
            if character.crafts then
                any = true
                GameTooltip:AddDoubleLine(character.name .. (character.you and "  |cff999999(you)|r" or ""), character.crafts, 1, 1, 1, 1, 0.9, 0.6)
            end
        end
        if not any then GameTooltip:AddLine("Nobody here crafts yet.", 0.7, 0.7, 0.7) end
        if #list > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Everyone on this realm and faction", 1, 0.82, 0.2)
            for _, character in ipairs(list) do
                GameTooltip:AddDoubleLine(character.name .. (character.you and "  |cff999999(you)|r" or ""), character.professions, 1, 1, 1, 0.75, 0.75, 0.75)
            end
        end
        GameTooltip:Show()
    end)
    infoHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Everything below moves down as the text above grows (Refresh).
    listTop = CreateFrame("Frame", nil, window)
    listTop:SetSize(WIDTH, 1)
    listTop:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -(56 + INFO_HEIGHT))
    local divider = window:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(0.85, 0.63, 0.40, 0.35)
    divider:SetSize(WIDTH - 24, 1)
    divider:SetPoint("TOPLEFT", listTop, "TOPLEFT", 12, 0)
    intro = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    intro:SetPoint("TOPLEFT", listTop, "TOPLEFT", 14, -8)
    intro:SetWidth(WIDTH - 28)
    intro:SetJustifyH("LEFT")
    emptyText = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("TOPLEFT", listTop, "TOPLEFT", 30, -60)
    emptyText:SetWidth(WIDTH - 60)
    emptyText:SetText("Nothing to move right now.")
    emptyText:Hide()

    rows = {}
    for i = 1, ROWS do
        local line = CreateFrame("Button", nil, window)
        line:SetSize(WIDTH - 24, ROW_HEIGHT)
        line:SetPoint("TOPLEFT", listTop, "TOPLEFT", 12, -26 - (i - 1) * ROW_HEIGHT)
        local hover = line:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.06)
        line.box = CreateFrame("Frame", nil, line)
        line.box:SetSize(12, 12)
        line.box:SetPoint("LEFT", 4, 0)
        ns.Fill(line.box, 0, 0, 0, 0.5)
        ns.Outline(line.box, 0.7)
        line.tick = line.box:CreateTexture(nil, "ARTWORK")
        line.tick:SetPoint("TOPLEFT", 2, -2)
        line.tick:SetPoint("BOTTOMRIGHT", -2, 2)
        line.tick:SetColorTexture(0.85, 0.63, 0.40, 1)
        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(16, 16)
        line.icon:SetPoint("LEFT", line.box, "RIGHT", 6, 0)
        line.name = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
        line.name:SetPoint("RIGHT", -110, 0)
        line.name:SetJustifyH("LEFT")
        line.name:SetWordWrap(false)
        line.right = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line.right:SetPoint("RIGHT", -4, 0)
        line:SetScript("OnClick", function(self)
            local entry = self.entry
            if entry and not entry.header then
                entry.on = not entry.on
                Refresh()
            end
        end)
        line:SetScript("OnEnter", function(self)
            local entry = self.entry
            if not entry or entry.header then return end
            if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
            local item = entry.item
            local ok = item.link and pcall(GameTooltip.SetHyperlink, GameTooltip, item.link)
            if not ok then GameTooltip:SetText(item.facts.name or "item", 1, 1, 1) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Tidy up: " .. (entry.why or ""), 0.4, 0.9, 0.4, true)
            local where = entry.move == "toBank" and "Goes from your bags to the bank."
                or entry.move == "toBags" and "Comes out of the bank into your bags."
                or "Stays in your bags."
            if entry.mark then where = where .. " Sold at the next vendor." end
            GameTooltip:AddLine(where, 1, 1, 1, true)
            GameTooltip:AddLine(entry.on and "Click to leave it out." or "Left out: click to put it back.", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        line:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = line
    end
    window:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, (offset or 0) - delta * 3)
        Refresh()
    end)

    summary = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("BOTTOMLEFT", 14, 42)
    summary:SetWidth(WIDTH - 28)
    summary:SetJustifyH("LEFT")

    goButton = Button(window, "Tidy now", 110, function()
        if ns.TidyBusy() then return end
        if ns.RunTidy(plan, function()
            plan, stats = ns.TidyPlan()
            Refresh()
        end) then Refresh() end
    end)
    goButton:SetPoint("BOTTOMRIGHT", -14, 12)
    if ns.DPad then ns.DPad.Go(goButton) end
    local later = Button(window, "Not now", 90, function() window:Hide() end)
    later:SetPoint("RIGHT", goButton, "LEFT", -8, 0)
end

-- Opens the plan beside the bank (byHand: from /junkmate tidy, so it says
-- something when there's nothing to do).
function ns.ShowTidy(byHand)
    if not ns.bankOpen then
        if byHand then ns.Print("Open your bank first.") end
        return false
    end
    plan, stats = ns.TidyPlan()
    if ns.UpdateTidyButton then ns.UpdateTidyButton(#plan) end
    -- Shown even with nothing to move: it says what it saw and suggests
    -- what to do, rather than staying silent.
    if not window then CreateWindow() end
    offset = 0
    window:ClearAllPoints()
    if BankFrame and BankFrame.IsShown and BankFrame:IsShown() then
        window:SetPoint("TOPLEFT", BankFrame, "TOPRIGHT", 8, 0)
    else
        window:SetPoint("CENTER")
    end
    -- With the bank, by itself: not before the button that opened it is up.
    if not byHand and not window:IsShown() and ns.DPad and ns.DPad.Wait then ns.DPad.Wait(window, 0.4) end
    window:Show()
    Refresh()
    return true
end

function ns.TidyWindow() return window end

-- Makes the plan again and updates the open window where it is (after the
-- bank's restacking has moved things).
function ns.ReplanTidy()
    if not (window and window:IsShown() and ns.bankOpen) or ns.TidyBusy() then return false end
    plan, stats = ns.TidyPlan()
    if ns.UpdateTidyButton then ns.UpdateTidyButton(#plan) end
    Refresh()
    return true
end
function ns.CurrentTidyPlan() return plan end

----------------------------------------------------------------------------
-- At a mailbox: fill the mail to an alt with the materials they need
----------------------------------------------------------------------------

----------------------------------------------------------------------------
-- Placing a side panel so it's always on screen: under the panel it docks to
-- when there's room (big screens), else beside it (handhelds, high UI
-- scale), and never past the screen's edge.
----------------------------------------------------------------------------

local function Number(frame, method)
    if not (frame and frame[method]) then return nil end
    local ok, value = pcall(frame[method], frame)
    return ok and tonumber(value) or nil
end

-- Drag a side panel to put it where you like; it stays there (per panel)
-- until /junkmate panels reset.
function ns.MakePanelMovable(panel)
    if panel.jmMovable then return end
    panel.jmMovable = true
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local name = self.GetName and self:GetName()
        local point, _, relative, x, y = self:GetPoint()
        if name and point and ns.db then
            ns.db.panelPoints = type(ns.db.panelPoints) == "table" and ns.db.panelPoints or {}
            ns.db.panelPoints[name] = { point, relative, x, y }
        end
    end)
end

-- Where it went: "below", "beside", "fallback", or "moved" (where you dragged it).
function ns.DockPanel(panel, dock, fallback)
    panel:ClearAllPoints()
    if panel.SetClampedToScreen then pcall(panel.SetClampedToScreen, panel, true) end
    ns.MakePanelMovable(panel)
    local name = panel.GetName and panel:GetName()
    local saved = name and ns.db and type(ns.db.panelPoints) == "table" and ns.db.panelPoints[name]
    if type(saved) == "table" and saved[1] then
        panel:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        return "moved"
    end
    if dock then
        local dockScale = Number(dock, "GetEffectiveScale") or 1
        local scale = Number(panel, "GetEffectiveScale") or 1
        local height, width = Number(panel, "GetHeight") or 0, Number(panel, "GetWidth") or 0
        local bottom, right = Number(dock, "GetBottom"), Number(dock, "GetRight")
        local screenRight = (Number(UIParent, "GetRight") or 0) * (Number(UIParent, "GetEffectiveScale") or 1)
        if bottom and bottom * dockScale - (height + 6) * scale >= 4 then
            panel:SetPoint("TOPLEFT", dock, "BOTTOMLEFT", 0, -6)
            return "below"
        end
        if right and screenRight > 0 and right * dockScale + (width + 8) * scale <= screenRight then
            panel:SetPoint("TOPLEFT", dock, "TOPRIGHT", 8, 0)
            return "beside"
        end
        if not bottom then
            panel:SetPoint("TOPLEFT", dock, "BOTTOMLEFT", 0, -6)
            return "below"
        end
        -- No room under or beside it: as low as the screen allows, beside.
        panel:SetPoint("TOPLEFT", dock, "TOPRIGHT", 8, 0)
        return "beside"
    end
    panel:SetPoint("TOPLEFT", fallback, "TOPRIGHT", 8, 0)
    return "fallback"
end

local mailPanel, mailLines = nil, {}
local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12

-- Materials in your bags that an alt on this realm needs: a list of
-- { name, profession, items = { bag items } }, by name.
function ns.MailForAlts()
    local byName, list = {}, {}
    for _, item in ipairs(Carried()) do
        local facts = ns.ItemFacts(item.itemID)
        if facts and facts.classID == 7 and not item.locked and item.bound ~= true and not ns.IsKept(item.itemID) then
            local who = ns.WhoNeeds(item.itemID)
            if not (who[1] and who[1].me) then
                for _, need in ipairs(who) do
                    -- Only for recipes they still have to learn: kept, as Tidy up says.
                    if need.mailable and not need.later and not who.guessed then
                        local id = need.fullName or need.name
                        local entry = byName[id]
                        if not entry then
                            entry = { name = need.name, fullName = need.fullName, profession = need.profession, items = {} }
                            byName[id] = entry
                            list[#list + 1] = entry
                        end
                        entry.items[#entry.items + 1] = item
                        break
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- For BagMate's Tidy up tab: the plan and what it saw; running it; whether
-- things are being moved now; and whether an item is wanted in the bags.
function JunkMate_BankTidy()
    if not (ns.db and ns.bankOpen) then return nil end
    local ok, rows, seen = ns.Try("TidyPlan", ns.TidyPlan)
    if not ok or type(rows) ~= "table" then return nil end
    local moves, marks = 0, 0
    for _, row in ipairs(rows) do
        if row.move then moves = moves + 1 elseif row.mark then marks = marks + 1 end
        for _, group in ipairs(GROUPS) do if group.key == row.group then row.title = group.title end end
    end
    local okSummary, summary = ns.Try("TidySummary", ns.TidySummary, seen, moves, marks)
    if not okSummary then summary = { todo = {} } end
    return { rows = rows, todo = summary.todo, space = summary.space, spaceWarn = summary.spaceWarn }
end
function JunkMate_RunBankTidy(rows, onDone)
    if not ns.db then return false end
    return ns.RunTidy(rows, onDone)
end
function JunkMate_BankBusy()
    return ns.TidyBusy() or (ns.Restacking and ns.Restacking()) or false
end
function JunkMate_KeepInBags(itemID)
    if not ns.db then return false end
    local ok, keep = ns.Try("TidyKeepsInBags", ns.TidyKeepsInBags, itemID)
    return ok and keep and true or false
end

-- For MailMate's Quick send: the same list.
function JunkMate_MailForAlts()
    if not ns.db then return nil end
    local ok, list = ns.Try("MailForAlts", ns.MailForAlts)
    return ok and list or nil
end

-- Sends one mail of an alt's materials, the way AltGlance does on Forever
-- (proven there): from this button's own click, attach up to 12 stacks and
-- send it to the alt's full name. Nothing is typed into the game's mail
-- boxes and its tabs aren't clicked: in Forever that marks the mail window
-- as touched by an addon, and the game's own Send is then blocked. Open the
-- Send Mail tab first; press again for the next mail.
local function Attached()
    local count = 0
    if not GetSendMailItem then return 0 end
    for index = 1, MAX_ATTACH do
        local ok, name = pcall(GetSendMailItem, index)
        if ok and name then count = count + 1 end
    end
    return count
end

function ns.SendMailTo(entry)
    local ready, hint = ns.MailSendReady()
    if not ready then
        ns.Print(hint)
        return false
    end
    if Attached() > 0 then
        ns.Print("This mail already has items on it: send or clear it with the mailbox's own buttons, then press Send again.")
        return false
    end
    local to = entry.fullName or entry.name
    local attached = 0
    for _, item in ipairs(entry.items) do
        if attached >= MAX_ATTACH then break end
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if type(info) == "table" and info.itemID == item.itemID and not info.isLocked and not ns.IsKept(item.itemID) then
            if ClearCursor then ClearCursor() end
            C_Container.PickupContainerItem(item.bag, item.slot)
            ClickSendMailItemButton(attached + 1)
            if CursorHasItem and CursorHasItem() then
                ClearCursor()
            else
                attached = attached + 1
            end
        end
    end
    if attached == 0 then
        ns.Print("The game wouldn't put the materials on a mail.")
        return false
    end
    local okPrice, price = pcall(GetSendMailPrice or function() return 0 end)
    if okPrice and type(price) == "number" and GetMoney and price > GetMoney() then
        if ClearSendMail then pcall(ClearSendMail) end
        ns.Print(("Not enough money for the postage (%s)."):format(ns.Money(price)))
        return false
    end
    SendMail(to, entry.profession .. " materials", "")
    local left = #entry.items - attached
    ns.Print(("Sent %d stack%s to %s for their %s.%s"):format(attached, attached == 1 and "" or "s", to, entry.profession,
        left > 0 and (" %d more: press Send again."):format(left) or ""))
    return true
end

-- Whether the mailbox is open: shown, and not closed since (walking away,
-- or another window such as the bank, a vendor or the auction house).
function ns.MailOpen()
    local mail = MailFrame
    return ns.mailOpen ~= false and mail ~= nil and mail.IsVisible ~= nil and mail:IsVisible() == true
end

local function UpdateMailPanel()
    -- MailMate's window has the same on its Quick send tab.
    if MailMateHouse and MailMateHouse.IsShown and MailMateHouse:IsShown() then
        if mailPanel then mailPanel:Hide() end
        return
    end
    local mail = MailFrame
    if not ns.MailOpen() then
        if mailPanel then mailPanel:Hide() end
        return
    end
    local list = ns.MailForAlts()
    if #list == 0 then
        if mailPanel then mailPanel:Hide() end
        return
    end
    if not mailPanel then
        mailPanel = CreateFrame("Frame", "JunkMateMailHelp", UIParent)
        mailPanel:SetFrameStrata("HIGH")
        ns.Fill(mailPanel, 0.05, 0.05, 0.06, 0.95)
        ns.Outline(mailPanel, 0.55)
        local title = mailPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 10, -8)
        title:SetText("JunkMate: for your alts")
        -- What to do, on its own line under the title.
        mailPanel.how = mailPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        mailPanel.how:SetPoint("TOPLEFT", 10, -26)
        mailPanel.how:SetJustifyH("LEFT")
        mailPanel.title = title
        -- Keeps the Send buttons honest as you switch tabs: they only work
        -- on the Send Mail tab and out of combat, so a press can never land
        -- where the game would block it.
        local waited = 0
        mailPanel:SetScript("OnUpdate", function(self, elapsed)
            waited = waited + elapsed
            if waited < 0.25 then return end
            waited = 0
            -- Gone with the mailbox, even when the game doesn't say it closed.
            if not ns.MailOpen() then self:Hide(); return end
            if ns.UpdateMailButtons then ns.Try("UpdateMailButtons", ns.UpdateMailButtons) end
        end)
    end
    -- AltGlance's "Send materials" panel sits beside the mailbox too: dock
    -- to it (under it, or beside it on a small screen), as wide as it.
    local altGlance = AltGlanceMailPanel
    if not (altGlance and altGlance.IsShown and altGlance:IsShown()) then altGlance = nil end
    local width = 280
    if altGlance and altGlance.GetWidth then
        width = math.max(width, tonumber((altGlance:GetWidth())) or width)
    end
    -- The hint can wrap: the rows start under however tall it is.
    ns.UpdateMailButtons(true)
    mailPanel.how:SetWidth(width - 20)
    local hintHeight = math.max(12, math.ceil(tonumber((mailPanel.how:GetStringHeight())) or 12))
    local top = 26 + hintHeight + 8
    mailPanel:SetSize(width, top + #list * 26 + 6)
    ns.DockPanel(mailPanel, altGlance, mail)
    for i, entry in ipairs(list) do
        local line = mailLines[i]
        if not line then
            line = CreateFrame("Frame", nil, mailPanel)
            line:SetSize(width - 20, 24)
            line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            line.text:SetPoint("LEFT", 0, 0)
            line.text:SetPoint("RIGHT", -76, 0)
            line.text:SetJustifyH("LEFT")
            -- One line per alt, never wrapped into the next row; hover for
            -- the whole of it.
            line.text:SetWordWrap(false)
            line:EnableMouse(true)
            line:SetScript("OnEnter", function(self)
                if not self.entry then return end
                if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
                GameTooltip:AddLine(self.entry.fullName or self.entry.name)
                GameTooltip:AddLine(("%d item%s for their %s."):format(#self.entry.items, #self.entry.items == 1 and "" or "s",
                    self.entry.profession), 1, 1, 1, true)
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() GameTooltip:Hide() end)
            line.button = Button(line, "Send", 70, function() if line.entry then ns.SendMailTo(line.entry) end end)
            line.button:SetPoint("RIGHT")
            mailLines[i] = line
        end
        line:SetWidth(width - 20)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", mailPanel, "TOPLEFT", 10, -top - (i - 1) * 26)
        line.entry = entry
        line.text:SetText(("%s  |cffbbbbbb%s, %d|r"):format(entry.name, entry.profession, #entry.items))
        line:Show()
    end
    for i = #list + 1, #mailLines do mailLines[i]:Hide() end
    mailPanel:Show()
    ns.UpdateMailButtons()
end
ns.UpdateMailPanel = UpdateMailPanel

-- Whether Send can be pressed now: on the Send Mail tab, out of combat.
function ns.MailSendReady()
    if InCombatLockdown and InCombatLockdown() then return false, "Not in combat: send once the fight is over." end
    if not (SendMailFrame and SendMailFrame.IsShown and SendMailFrame:IsShown()) then
        return false, "Open the Send Mail tab, then press Send."
    end
    return true, "Press Send: JunkMate attaches up to 12 stacks and sends it."
end

-- Greys the Send buttons out (and stops them) until a press is safe.
function ns.UpdateMailButtons(evenHidden)
    if not mailPanel or not (evenHidden or mailPanel:IsShown()) then return end
    local ready, hint = ns.MailSendReady()
    mailPanel.how:SetText(hint)
    if ready then mailPanel.how:SetTextColor(0.85, 0.85, 0.85) else mailPanel.how:SetTextColor(1, 0.75, 0.3) end
    for _, line in ipairs(mailLines) do
        if line.button then
            line.button:SetAlpha(ready and 1 or 0.4)
            if ready then line.button:Enable() else line.button:Disable() end
        end
    end
end
function ns.MailPanel() return mailPanel end

----------------------------------------------------------------------------

-- A button under the bank window: the plan any time, and how many moves
-- it has (so it's clear the tidy looked, even with nothing to do).
-- Runs the plan, saying so in chat if something goes wrong (never silently).
local function SafeShow(byHand)
    local ok, problem = ns.Try("ShowTidy", ns.ShowTidy, byHand)
    if not ok then ns.Print("The bank tidy couldn't make its plan: " .. tostring(problem)) end
end

local tidyButton
function ns.UpdateTidyButton(count)
    local bank = BankFrame
    if not (bank and bank.IsShown and bank:IsShown()) then
        if tidyButton then tidyButton:Hide() end
        return
    end
    if not tidyButton then
        -- Solid and gold-edged, so it stands out under the bank.
        tidyButton = CreateFrame("Button", "JunkMateTidyButton", UIParent)
        tidyButton:SetSize(160, 24)
        ns.Fill(tidyButton, 0.16, 0.12, 0.08, 1)
        ns.Outline(tidyButton, 0.9)
        local glow = tidyButton:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints()
        glow:SetColorTexture(1, 0.82, 0.4, 0.18)
        tidyButton.label = tidyButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tidyButton.label:SetPoint("CENTER")
        tidyButton:SetScript("OnClick", function() SafeShow(true) end)
        tidyButton:SetFrameStrata("HIGH")
        tidyButton:SetScript("OnEnter", function(self)
            if not ns.PadHints.Own(self, "ANCHOR_BOTTOM") then return end
            GameTooltip:AddLine("JunkMate: Tidy up", 1, 0.82, 0.2)
            GameTooltip:AddLine("What should go to the bank, what to sell, and what to mail your alts. Nothing moves until you press Tidy now.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        tidyButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    tidyButton:ClearAllPoints()
    tidyButton:SetPoint("TOPRIGHT", bank, "BOTTOMRIGHT", 0, -4)
    tidyButton.label:SetText(count and count > 0 and ("JunkMate: tidy (%d)"):format(count) or "JunkMate: tidy")
    tidyButton:Show()
end
function ns.TidyButton() return tidyButton end

----------------------------------------------------------------------------
-- At the auction house: what the bank tidy took out to sell there
----------------------------------------------------------------------------

local auctionPanel, auctionLines = nil, {}

-- What's in your bags that the bank tidy set aside for the auction house:
-- a list of { itemID, name, count (in the bags), each (usual price), bag,
-- slot (the first stack) }. What's no longer anywhere (sold, posted) is
-- forgotten.
function ns.AuctionToSell()
    local db = ns.db
    if not db then return {} end
    local wanted = type(db.toAuction) == "table" and db.toAuction or {}
    local bagPlan = ns.BagPlan()
    local byID, list = {}, {}
    local inBags = {}
    for _, item in ipairs(Carried()) do
        inBags[item.itemID] = true
        local judged = bagPlan[item.itemID]
        -- What Tidy up says now: a keep, a new need or "not sure" takes it off.
        if judged and judged.group == "auction" and not item.locked then
            local entry = byID[item.itemID]
            if not entry then
                local facts = ns.ItemFacts(item.itemID)
                entry = { itemID = item.itemID, name = facts and facts.name or ("item " .. item.itemID), count = 0,
                    each = ns.AuctionPrice and (ns.AuctionPrice(item.itemID, item.link)), link = item.link, bag = item.bag, slot = item.slot, icon = item.icon,
                    why = judged and judged.why }
                byID[item.itemID] = entry
                list[#list + 1] = entry
            end
            entry.count = entry.count + (item.count or 1)
        end
    end
    -- In the bags but no longer for the auction house, or gone from the bags
    -- and the bank too (posted or sold): forgotten.
    for itemID in pairs(wanted) do
        if inBags[itemID] and not byID[itemID] then
            wanted[itemID] = nil
        elseif not byID[itemID] and C_Item and C_Item.GetItemCount then
            local ok, total = pcall(C_Item.GetItemCount, itemID, true)
            if ok and tonumber(total) == 0 then wanted[itemID] = nil end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Puts one stack on the cursor, to drop into the auction house's sell
-- slot (the older auction house takes it straight in). Never posts anything.
-- Never AuctionHouseFrame:SetPostItem: an addon calling it taints the
-- game's auction window, and closing it afterwards gets "JunkMate has been
-- blocked from an action only available to the Blizzard UI" (Legion Go,
-- 2026-12-01). The cursor is the game's own, so nothing is tainted.
function ns.PutInSellSlot(entry)
    local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
    if type(info) ~= "table" or info.itemID ~= entry.itemID then
        -- Moved since the list was made: find it again.
        for _, item in ipairs(Carried()) do
            if item.itemID == entry.itemID and not item.locked then entry.bag, entry.slot = item.bag, item.slot break end
        end
    end
    if ClearCursor and CursorHasItem and CursorHasItem() then pcall(ClearCursor) end
    if ClickAuctionSellItemButton and C_Container.PickupContainerItem then
        C_Container.PickupContainerItem(entry.bag, entry.slot)
        if pcall(ClickAuctionSellItemButton) and not (CursorHasItem and CursorHasItem()) then
            ns.PriceWhenPlaced(entry)
            return "slot"
        end
    elseif C_Container.PickupContainerItem then
        C_Container.PickupContainerItem(entry.bag, entry.slot)
    end
    ns.PriceWhenPlaced(entry)
    ns.Print(("%s is on your cursor: click the auction house's sell slot to put it there."):format(entry.name))
    return "cursor"
end

----------------------------------------------------------------------------
-- Pricing what you sell, when AuctionMate isn't installed (it does this
-- when it is): the same rule as AuctionMate,
-- 1 copper under the lowest listing, or the same as the lowest when that
-- listing is yours. Never posts anything.
----------------------------------------------------------------------------

-- Whether AuctionMate is installed and switched on (it prices then).
function ns.AuctionMateLoaded()
    if type(AuctionMateDB) == "table" and AuctionMateDB.enabled == false then return false end
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "AuctionMate")
        if ok and loaded then return true end
    end
    return type(AuctionMateDB) == "table"
end

function ns.PricesItself()
    -- With Auctionator but not AuctionMate, JunkMate still prices the game's
    -- own sell window, falling back to Auctionator's price (ns.AuctionPrice).
    return ns.db and ns.db.autoPrice ~= false and not ns.AuctionMateLoaded()
end

-- The price to post at, given the lowest listing (copper each).
function ns.UndercutPrice(lowest, own)
    if type(lowest) ~= "number" or lowest <= 0 then return nil end
    if own then return lowest end
    return math.max(1, lowest - 1)
end

-- The lowest listing in the game's answer for an item: copper each, and
-- whether it's yours. Stackable goods by unit price, others by buyout.
local function LiveLowest(itemID, itemKey, link)
    local api, cheapest, own = C_AuctionHouse, nil, false
    local version = ns.VersionKey(itemID, link)
    if not api then return nil end
    if api.GetNumCommoditySearchResults and api.GetCommoditySearchResultInfo then
        local okCount, count = pcall(api.GetNumCommoditySearchResults, itemID)
        for i = 1, okCount and math.min(tonumber(count) or 0, 50) or 0 do
            local ok, info = pcall(api.GetCommoditySearchResultInfo, itemID, i)
            if ok and type(info) == "table" and type(info.unitPrice) == "number" and info.unitPrice > 0
                    and (not cheapest or info.unitPrice < cheapest) then
                cheapest, own = info.unitPrice, info.containsOwnerItem and true or false
            end
        end
    end
    if itemKey and api.GetNumItemSearchResults and api.GetItemSearchResultInfo then
        local okCount, count = pcall(api.GetNumItemSearchResults, itemKey)
        for i = 1, okCount and math.min(tonumber(count) or 0, 50) or 0 do
            local ok, info = pcall(api.GetItemSearchResultInfo, itemKey, i)
            local each = ok and type(info) == "table" and info.buyoutAmount
            -- With a random ending: only the same ending's listings.
            if version and each and ns.VersionKey(itemID, info.itemLink) ~= version then each = nil end
            if type(each) == "number" and each > 0 and (not cheapest or each < cheapest) then
                cheapest, own = each, (info.containsOwnerItem or info.containsAccountItem) and true or false
            end
        end
    end
    return cheapest, own
end

-- Types a price (copper each) into whichever sell window the game shows:
-- the modern one, else the classic one. Whether it took.
local function TypePrice(copper)
    local house = AuctionHouseFrame
    for _, key in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
        local frame = house and house[key]
        if frame and frame.IsShown and frame:IsShown() then
            local input = frame.PriceInput or (frame.GetPriceInput and frame:GetPriceInput())
            if input and input.SetAmount and pcall(input.SetAmount, input, copper) then
                for _, method in ipairs({ "UpdateTotalPrice", "UpdatePostState" }) do
                    if frame[method] then pcall(frame[method], frame) end
                end
                return true
            end
        end
    end
    if MoneyInputFrame_SetCopper and BuyoutPrice then
        return pcall(MoneyInputFrame_SetCopper, BuyoutPrice, copper)
    end
    return false
end

local pending       -- the item just placed, waiting for the game's answer

-- Prices what was put in the slot with JunkMate's Sell: from the game's
-- live answer when it comes (in a moment), else from the lowest price at
-- JunkMate's last read. Always says the price in chat, so you can check it
-- or type it yourself if the window wouldn't take it.
function ns.PriceWhenPlaced(entry)
    if not ns.PricesItself() then return end
    pending = { itemID = entry.itemID, name = entry.name, link = entry.link, done = false }
    local mine = pending
    C_Timer.After(1.5, function()
        if pending ~= mine or mine.done then return end
        mine.done = true
        local each = ns.FreshAuctionPrice and ns.FreshAuctionPrice(entry.itemID, entry.link)
        ns.ApplyPrice(entry.itemID, entry.name, each, false,
            ns.AuctionatorLoaded() and "Auctionator's price" or "the lowest at JunkMate's last read")
    end)
end

function ns.ApplyPrice(itemID, name, lowest, own, from)
    local price = ns.UndercutPrice(lowest, own)
    if not price then
        ns.Print(("No price known for %s yet: search for it here and JunkMate will know next time."):format(name or "it"))
        return false
    end
    local typed = TypePrice(price)
    local why = own and ("the same as your own lowest listing, %s"):format(ns.Money(lowest))
        or ("1c under %s, %s"):format(from, ns.Money(lowest))
    local vendor = ns.SellPrice and ns.SellPrice(itemID)
    local warn = (type(vendor) == "number" and vendor > 0 and price * (1 - (ns.AH_CUT or 0.05)) < vendor)
        and (" |cffff6060A vendor pays more (%s each).|r"):format(ns.Money(vendor)) or ""
    if typed then
        ns.Print(("Priced %s at %s each (%s).%s"):format(name or "it", ns.Money(price), why, warn))
    else
        ns.Print(("JunkMate's price for %s: %s each (%s). Type it into the buyout price.%s"):format(name or "it", ns.Money(price), why, warn))
    end
    return typed, price
end

do
    local answers = CreateFrame("Frame")
    for _, event in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
        pcall(answers.RegisterEvent, answers, event)
    end
    answers:SetScript("OnEvent", function(_, event, arg)
        local mine = pending
        if not mine or mine.done or not ns.PricesItself() then return end
        local itemID, itemKey = arg, nil
        if event == "ITEM_SEARCH_RESULTS_UPDATED" then itemKey, itemID = arg, type(arg) == "table" and arg.itemID end
        if itemID ~= mine.itemID then return end
        local lowest, own = LiveLowest(itemID, itemKey, mine.link)
        if not lowest then return end
        mine.done = true
        -- After the game's own default price, which it sets on the same answer.
        C_Timer.After(0.1, function() ns.ApplyPrice(mine.itemID, mine.name, lowest, own, "the lowest listing") end)
    end)
end

function ns.UpdateAuctionPanel()
    local house = AuctionHouseFrame or AuctionFrame
    if not (house and house.IsShown and house:IsShown()) then
        if auctionPanel then auctionPanel:Hide() end
        return
    end
    local list = ns.AuctionToSell()
    if #list == 0 then
        if auctionPanel then auctionPanel:Hide() end
        return
    end
    if not auctionPanel then
        auctionPanel = CreateFrame("Frame", "JunkMateAuctionHelp", UIParent)
        -- Above your bags, which the auction house opens where this docks
        -- on a handheld's screen (it went under them, 2026-12-01).
        auctionPanel:SetFrameStrata("DIALOG")
        ns.Fill(auctionPanel, 0.08, 0.08, 0.09, 0.97)
        ns.Outline(auctionPanel, 0.55)
        local title = auctionPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 10, -8)
        title:SetText("JunkMate: to sell here")
        local hint = auctionPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 10, -26)
        hint:SetWidth(310)
        hint:SetJustifyH("LEFT")
        hint:SetTextColor(0.8, 0.8, 0.8)
        hint:SetText("What JunkMate's tidy says fetches more here. Sell picks it up: click the sell slot, then post it.")
        auctionPanel.hint = hint
    end
    -- Docked to AuctionMate's window when it's open (under it, or beside it
    -- on a small screen), else beside the auction house.
    local dock
    for _, name in ipairs({ "AuctionMateShopping", "AuctionMateMine" }) do
        local frame = _G[name]
        if frame and frame.IsShown and frame:IsShown() then dock = frame end
    end
    local shown = math.min(#list, 10)
    local hintHeight = math.max(12, math.ceil(tonumber((auctionPanel.hint:GetStringHeight())) or 12))
    local top = 26 + hintHeight + 8
    auctionPanel:SetSize(330, top + shown * 24 + 6)
    ns.DockPanel(auctionPanel, dock, house)
    for i = 1, shown do
        local entry, line = list[i], auctionLines[i]
        if not line then
            line = CreateFrame("Frame", nil, auctionPanel)
            line:SetSize(310, 22)
            line.icon = line:CreateTexture(nil, "ARTWORK")
            line.icon:SetSize(18, 18)
            line.icon:SetPoint("LEFT", 0, 0)
            line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            line.text:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
            line.text:SetPoint("RIGHT", -64, 0)
            line.text:SetJustifyH("LEFT")
            line.text:SetWordWrap(false)
            line.button = Button(line, "Sell", 56, function() if line.entry then ns.PutInSellSlot(line.entry) end end)
            line.button:SetPoint("RIGHT")
            auctionLines[i] = line
        end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", auctionPanel, "TOPLEFT", 10, -top - (i - 1) * 24)
        line.entry = entry
        line.icon:SetTexture(entry.icon or 134400)
        line.text:SetText(("%s  x%d%s"):format(entry.name, entry.count,
            entry.each and ("  |cffbbbbbblowest seen %s each|r"):format(ns.Money(entry.each)) or ""))
        line:Show()
    end
    for i = shown + 1, #auctionLines do auctionLines[i]:Hide() end
    auctionPanel:Show()
end
function ns.AuctionPanel() return auctionPanel end

----------------------------------------------------------------------------
-- At a vendor: what the bank tidy said to sell there, if it's still in
-- your bags (JunkMate's own selling leaves some: Shift held, selling junk
-- or extras switched off, or more than the 12 the Buyback tab can hold)
----------------------------------------------------------------------------

local vendorPanel, vendorLines = nil, {}
local VENDOR_ROWS, MAX_SELL_ALL = 10, 12
local sellAllTicker

-- Whether the bank tidy said to sell this at a vendor.
local function ForVendor(itemID)
    local db = ns.db
    return (type(db.toVendor) == "table" and db.toVendor[itemID])
        or (type(db.sellMarked) == "table" and db.sellMarked[itemID]) or false
end

-- What's in your bags that the bank tidy said to sell at a vendor: a list
-- of { itemID, name, count, value (copper, all of them), stacks = { {bag,
-- slot, count} } }, and how many more of them are still in the bank.
-- What's gone from the bags and the bank (sold) is forgotten.
function ns.VendorToSell()
    local db = ns.db
    if not db then return {}, 0 end
    local byID, list = {}, {}
    local bagPlan = ns.BagPlan()
    local inBags = {}
    for _, item in ipairs(ns.BagItems()) do
        local judged = bagPlan[item.itemID]
        inBags[item.itemID] = true
        -- What Tidy up says now: a keep, a new need or "not sure" takes it off.
        if not item.locked and judged and judged.group == "vendor" then
            local each = ns.SellPrice and ns.SellPrice(item.itemID) or 0
            if type(each) == "number" and each > 0 then
                local entry = byID[item.itemID]
                if not entry then
                    local facts = ns.ItemFacts(item.itemID)
                    entry = { itemID = item.itemID, name = facts and facts.name or ("item " .. item.itemID), count = 0,
                        value = 0, each = each, icon = item.icon, stacks = {}, why = judged and judged.why }
                    byID[item.itemID] = entry
                    list[#list + 1] = entry
                end
                entry.count = entry.count + (item.count or 1)
                entry.value = entry.value + each * (item.count or 1)
                entry.stacks[#entry.stacks + 1] = { bag = item.bag, slot = item.slot, count = item.count or 1 }
            end
        end
    end
    -- In the bank still, or gone (sold): only the bank tidy's own list is
    -- forgotten; "marked to sell" stays, so it's sold whenever you get more.
    local inBank = 0
    if C_Item and C_Item.GetItemCount then
        local seen = {}
        for _, set in ipairs({ db.toVendor, db.sellMarked }) do
            for itemID in pairs(type(set) == "table" and set or {}) do
                if not seen[itemID] then
                    seen[itemID] = true
                    local okAll, all = pcall(C_Item.GetItemCount, itemID, true)
                    local okBags, bags = pcall(C_Item.GetItemCount, itemID, false)
                    all, bags = okAll and tonumber(all) or nil, okBags and tonumber(bags) or 0
                    if (all == 0 or (inBags[itemID] and not byID[itemID])) and type(db.toVendor) == "table" then
                        db.toVendor[itemID] = nil
                    end
                    if all and all > bags then inBank = inBank + 1 end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list, inBank
end

-- Sells one item's stacks (a click at the vendor, as if each were
-- right-clicked); how many stacks.
local function SellEntry(entry)
    if not ns.merchantOpen then return 0 end
    local sold = 0
    for _, stack in ipairs(entry.stacks) do
        local info = C_Container.GetContainerItemInfo(stack.bag, stack.slot)
        if type(info) == "table" and info.itemID == entry.itemID and not info.isLocked then
            C_Container.UseContainerItem(stack.bag, stack.slot)
            sold = sold + 1
        end
    end
    return sold
end
ns.SellVendorEntry = SellEntry

-- Sells everything on the list, a stack at a time, up to the 12 the
-- Buyback tab holds, so any of it can still be bought back.
function ns.SellAllForVendor()
    if sellAllTicker or not ns.merchantOpen then return 0 end
    local queue = {}
    for _, entry in ipairs((ns.VendorToSell())) do
        for _, stack in ipairs(entry.stacks) do
            if #queue < MAX_SELL_ALL then queue[#queue + 1] = { itemID = entry.itemID, name = entry.name, bag = stack.bag, slot = stack.slot, each = entry.each, count = stack.count } end
        end
    end
    if #queue == 0 then return 0 end
    local index, sold, earned, names = 0, 0, 0, {}
    sellAllTicker = C_Timer.NewTicker(0.2, function(ticker)
        index = index + 1
        local stack = queue[index]
        if not stack or not ns.merchantOpen then
            ticker:Cancel()
            sellAllTicker = nil
            if sold > 0 then
                ns.Print(("Sold as the tidy suggested: %s (%s). Changed your mind? They're on the vendor's Buyback tab."):format(
                    ns.ItemNames(names), ns.Money(earned)))
            end
            ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel)
            return
        end
        local info = C_Container.GetContainerItemInfo(stack.bag, stack.slot)
        if type(info) == "table" and info.itemID == stack.itemID and not info.isLocked then
            C_Container.UseContainerItem(stack.bag, stack.slot)
            sold, earned = sold + 1, earned + stack.each * stack.count
            names[#names + 1] = { stack.name, stack.count }
        end
    end)
    return #queue
end

-- Takes an item off the list for good: it's kept, and not sold.
local function KeepEntry(entry)
    local db = ns.db
    if type(db.toVendor) == "table" then db.toVendor[entry.itemID] = nil end
    if type(db.sellMarked) == "table" then db.sellMarked[entry.itemID] = nil end
    -- On the keep list, so the tidy never suggests selling it again.
    db.keep = type(db.keep) == "table" and db.keep or {}
    db.keep[entry.itemID] = true
    if ns.InvalidateSurvey then ns.InvalidateSurvey() end
    ns.Print(("JunkMate will keep %s: it's on your keep list now (/junkmate keep shows the list)."):format(entry.name))
    if ns.LeaveAlwaysSell then ns.LeaveAlwaysSell(entry.itemID) end
    ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel)
end
ns.KeepVendorEntry = KeepEntry

local function SmallButton(parent, text, width, onClick)
    local button = Button(parent, text, width, onClick)
    button:SetHeight(20)
    button.label:SetFontObject("GameFontHighlightSmall")
    return button
end

function ns.UpdateVendorPanel()
    local merchant = MerchantFrame
    if not (ns.merchantOpen and merchant and merchant.IsShown and merchant:IsShown()) then
        if vendorPanel then vendorPanel:Hide() end
        return
    end
    local list, inBank = ns.VendorToSell()
    if #list == 0 and inBank == 0 then
        if vendorPanel then vendorPanel:Hide() end
        return
    end
    if not vendorPanel then
        vendorPanel = CreateFrame("Frame", "JunkMateVendorHelp", UIParent)
        vendorPanel:Hide()
        vendorPanel:SetFrameStrata("HIGH")
        ns.Fill(vendorPanel, 0.08, 0.08, 0.09, 0.97)
        ns.Outline(vendorPanel, 0.55)
        local title = vendorPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 10, -8)
        title:SetText("JunkMate: to sell here")
        vendorPanel.hint = vendorPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        vendorPanel.hint:SetPoint("TOPLEFT", 10, -26)
        vendorPanel.hint:SetWidth(310)
        vendorPanel.hint:SetJustifyH("LEFT")
        vendorPanel.hint:SetTextColor(0.8, 0.8, 0.8)
        vendorPanel.hint:SetText("Tidy up says to sell these. Sell sells all of that item; Keep keeps it for good. Anything sold is on the Buyback tab.")
        vendorPanel.footer = vendorPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        vendorPanel.footer:SetWidth(200)
        vendorPanel.footer:SetJustifyH("LEFT")
        vendorPanel.footer:SetTextColor(1, 0.82, 0.35)
        vendorPanel.sellAll = Button(vendorPanel, "Sell all", 90, function() ns.SellAllForVendor() end)
        vendorPanel.sellAll:SetPoint("BOTTOMRIGHT", -10, 8)
        if ns.DPad then ns.DPad.Go(vendorPanel.sellAll) end
        vendorPanel.sellAll:SetScript("OnEnter", function(self)
            if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
            GameTooltip:AddLine("Sell all")
            GameTooltip:AddLine(("Sells everything listed, up to %d stacks a press: the Buyback tab holds the last %d sold, so any of it can be bought back."):format(MAX_SELL_ALL, MAX_SELL_ALL), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        vendorPanel.sellAll:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local shown = math.min(#list, VENDOR_ROWS)
    local hintHeight = math.max(12, math.ceil(tonumber((vendorPanel.hint:GetStringHeight())) or 12))
    local top = 26 + hintHeight + 8
    local total = 0
    for _, entry in ipairs(list) do total = total + entry.value end
    local notes = {}
    if #list > VENDOR_ROWS then notes[#notes + 1] = ("%d more after these."):format(#list - VENDOR_ROWS) end
    if inBank > 0 then
        notes[#notes + 1] = ("%d %s still in your bank: take %s out next time you're there."):format(inBank,
            inBank == 1 and "item is" or "items are", inBank == 1 and "it" or "them")
    end
    if #list > 0 then table.insert(notes, 1, ("All of it: about %s."):format(ns.Money(total))) end
    vendorPanel.footer:SetText(table.concat(notes, " "))
    local footerHeight = math.max(20, math.ceil(tonumber((vendorPanel.footer:GetStringHeight())) or 12))
    vendorPanel:SetSize(330, top + shown * 24 + 8 + footerHeight + 10)
    vendorPanel.footer:ClearAllPoints()
    vendorPanel.footer:SetPoint("TOPLEFT", vendorPanel, "TOPLEFT", 10, -(top + shown * 24 + 8))
    if #list > 0 then vendorPanel.sellAll:Show() else vendorPanel.sellAll:Hide() end
    ns.DockPanel(vendorPanel, nil, merchant)
    for i = 1, shown do
        local entry, line = list[i], vendorLines[i]
        if not line then
            line = CreateFrame("Frame", nil, vendorPanel)
            line:SetSize(310, 22)
            line:EnableMouse(true)
            line.icon = line:CreateTexture(nil, "ARTWORK")
            line.icon:SetSize(18, 18)
            line.icon:SetPoint("LEFT", 0, 0)
            line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            line.text:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
            line.text:SetPoint("RIGHT", -118, 0)
            line.text:SetJustifyH("LEFT")
            line.text:SetWordWrap(false)
            line.keep = SmallButton(line, "Keep", 46, function() if line.entry then KeepEntry(line.entry) end end)
            line.keep:SetPoint("RIGHT")
            line.sell = SmallButton(line, "Sell", 50, function()
                if line.entry and SellEntry(line.entry) > 0 then
                    ns.Print(("Sold as the tidy suggested: %s x%d (%s)."):format(line.entry.name, line.entry.count, ns.Money(line.entry.value)))
                end
            end)
            line.sell:SetPoint("RIGHT", line.keep, "LEFT", -18, 0)
            line:SetScript("OnEnter", function(self)
                if not self.entry then return end
                if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
                if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.entry.itemID)
                else GameTooltip:AddLine(self.entry.name) end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(("JunkMate: sell it (%s for all %d)."):format(ns.Money(self.entry.value), self.entry.count), 1, 0.82, 0.35, true)
                if self.entry.why then GameTooltip:AddLine("Why: " .. self.entry.why, 0.85, 0.85, 0.85, true) end
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() GameTooltip:Hide() end)
            vendorLines[i] = line
        end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", vendorPanel, "TOPLEFT", 10, -top - (i - 1) * 24)
        line.entry = entry
        line.icon:SetTexture(entry.icon or 134400)
        line.text:SetText(("%s  x%d  |cffbbbbbb%s|r"):format(entry.name, entry.count, ns.Money(entry.value)))
        line:Show()
    end
    for i = shown + 1, #vendorLines do vendorLines[i]:Hide() end
    -- Y is Sell all here: not while you're pressing buttons at the vendor.
    if not vendorPanel:IsShown() and ns.DPad and ns.DPad.Wait then ns.DPad.Wait(vendorPanel, 1) end
    vendorPanel:Show()
end
function ns.VendorPanel() return vendorPanel end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    -- Another window opening means the mailbox has closed.
    if event == "AUCTION_HOUSE_SHOW" or event == "MERCHANT_SHOW" or event == "BANKFRAME_OPENED" then
        ns.mailOpen = false
        if mailPanel then mailPanel:Hide() end
    end
    if event == "AUCTION_HOUSE_SHOW" then
        -- Placed again whenever AuctionMate's window opens, closes or moves.
        for _, name in ipairs({ "AuctionMateShopping", "AuctionMateMine" }) do
            local frame = _G[name]
            if frame and frame.HookScript and not frame.jmDockHooked then
                frame.jmDockHooked = true
                local function Again() C_Timer.After(0, function() ns.Try("UpdateAuctionPanel", ns.UpdateAuctionPanel) end) end
                pcall(frame.HookScript, frame, "OnShow", Again)
                pcall(frame.HookScript, frame, "OnHide", Again)
                pcall(frame.HookScript, frame, "OnDragStop", Again)
            end
        end
        -- After AuctionMate's window has placed itself.
        C_Timer.After(0.4, function() ns.Try("UpdateAuctionPanel", ns.UpdateAuctionPanel) end)
        C_Timer.After(1.2, function() ns.Try("UpdateAuctionPanel", ns.UpdateAuctionPanel) end)
        return
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if auctionPanel then auctionPanel:Hide() end
        return
    elseif event == "MERCHANT_SHOW" then
        -- Once JunkMate's own selling at the vendor has finished (it starts
        -- a second in), so the list is only what's left; at once with
        -- Shift held (or the skip key pressed), when JunkMate sells nothing.
        if ns.SkipThisTime() then
            C_Timer.After(0.2, function() ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel) end)
            return
        end
        local tries = 0
        local function WhenSold()
            tries = tries + 1
            if not ns.merchantOpen then return end
            if ns.SellingExtras and ns.SellingExtras() and tries < 20 then
                C_Timer.After(0.5, WhenSold)
                return
            end
            ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel)
        end
        C_Timer.After(1.4, WhenSold)
        return
    elseif event == "MERCHANT_CLOSED" then
        if vendorPanel then vendorPanel:Hide() end
        return
    end
    if event == "BANKFRAME_OPENED" then
        -- Opens with the bank (the next frame, once the bank window is up
        -- to sit beside), then brings itself up to date in place once the
        -- bank's own restacking (Bank.lua) has finished.
        local skip = ns.db.bankPlan == false or ns.SkipThisTime()
        C_Timer.After(0, function()
            if not ns.bankOpen then return end
            -- BagMate's window has the same on its Tidy up tab.
            if BagMateHouse and BagMateHouse.IsShown and BagMateHouse:IsShown() then return end
            ns.Try("UpdateTidyButton", ns.UpdateTidyButton)
            if not skip then SafeShow(false) end
        end)
        if skip then return end
        local tries = 0
        local function Again()
            tries = tries + 1
            if not ns.bankOpen then return end
            if (ns.Restacking and ns.Restacking()) and tries < 60 then
                C_Timer.After(0.5, Again)
                return
            end
            local ok, problem = ns.Try("ReplanTidy", ns.ReplanTidy)
            if not ok then ns.Print("The bank tidy couldn't make its plan: " .. tostring(problem)) end
        end
        C_Timer.After(0.8, Again)
    elseif event == "BANKFRAME_CLOSED" then
        if window then window:Hide() end
        if tidyButton then tidyButton:Hide() end
    elseif event == "MAIL_SHOW" then
        ns.mailOpen = true
        C_Timer.After(0.3, function() ns.Try("UpdateMailPanel", UpdateMailPanel) end)
        -- Again once AltGlance's panel has placed itself.
        C_Timer.After(1.2, function() ns.Try("UpdateMailPanel", UpdateMailPanel) end)
    elseif event == "MAIL_CLOSED" then
        ns.mailOpen = false
        if mailPanel then mailPanel:Hide() end
    elseif event == "BAG_UPDATE_DELAYED" then
        -- Once things settle (selling or mailing changes the bags several
        -- times a second), not once per change.
        if window and window:IsShown() and ns.bankOpen then
            ns.Soon("ReplanTidy", 0.6, ns.ReplanTidy)
        end
        if (mailPanel and mailPanel:IsShown()) or (auctionPanel and auctionPanel:IsShown())
                or (vendorPanel and vendorPanel:IsShown()) then
            ns.Soon("UpdateTidyPanels", 0.3, function()
                if mailPanel and mailPanel:IsShown() then ns.Try("UpdateMailPanel", UpdateMailPanel) end
                if auctionPanel and auctionPanel:IsShown() then ns.Try("UpdateAuctionPanel", ns.UpdateAuctionPanel) end
                if vendorPanel and vendorPanel:IsShown() then ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel) end
            end)
        end
    end
end)
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "BAG_UPDATE_DELAYED",
        "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
    pcall(events.RegisterEvent, events, event)
end

----------------------------------------------------------------------------
-- Coloured borders on the items each to-do is about (db.tidyBorders), in
-- your bags anywhere and in the bank while it's open: blue to mail to an
-- alt, teal for the auction house, red for a vendor, purple to disenchant,
-- green into the bank. In the bank, only what should come out is marked.
----------------------------------------------------------------------------

local slotGroups = {}
local bordered = {}

-- bag:slot -> group, for everything the tidy has a job for.
function ns.SlotGroups()
    local map = {}
    local bankItems
    if ns.bankOpen then
        bankItems = ns.ContainerItems(ns.BankContainers())
        for _, item in ipairs(bankItems) do item.inBank = true end
    end
    local more = Reagents()
    for _, item in ipairs(bankItems or {}) do more[#more + 1] = item end
    local ok, survey = ns.Try("Survey", ns.Survey, true, more)
    if not ok or type(survey) ~= "table" then return map end
    for key, item in pairs(survey.bySlot or {}) do
        local okDecide, group = ns.Try("Decide", Decide, item)
        if okDecide and group and COLORS[group] and not (item.inBank and group == "bank") then map[key] = group end
    end
    -- A look with the bank's items isn't kept (ns.Survey), so the
    -- bags-only judgement everything else reads is untouched.
    return map
end

local function ButtonBagSlot(button)
    -- The bank's tabbed panel names its slots itself.
    if button.GetBankTabID and button.GetContainerSlotID then
        local okBag, tab = pcall(button.GetBankTabID, button)
        local okSlot, tabSlot = pcall(button.GetContainerSlotID, button)
        if okBag and okSlot and type(tab) == "number" and type(tabSlot) == "number" then return tab, tabSlot end
    end
    local slot = button.GetID and button:GetID()
    local name = button.GetName and button:GetName()
    -- The bank's own slots are always the bank container, whatever their
    -- parent frame says.
    if type(name) == "string" and name:find("^BankFrameItem%d+$") and type(slot) == "number" and slot >= 1 then
        return BANK_CONTAINER or -1, slot
    end
    local bag
    if button.GetBagID then
        local ok, id = pcall(button.GetBagID, button)
        if ok then bag = id end
    end
    if bag == nil and button.GetParent then
        local parent = button:GetParent()
        if parent and parent.GetID then bag = parent:GetID() end
    end
    if type(bag) == "number" and type(slot) == "number" and slot >= 1 then return bag, slot end
end

-- The item buttons on screen: the bags (one by one, or all in one) and the bank.
local bankWalk, bankWalkAt
local function ItemButtons()
    local list = {}
    local function Add(button)
        if button and button.IsShown and button:IsShown() then list[#list + 1] = button end
    end
    for index = 1, 13 do
        local frame = _G["ContainerFrame" .. index]
        if frame and frame.IsShown and frame:IsShown() then
            for slot = 1, 40 do Add(_G["ContainerFrame" .. index .. "Item" .. slot]) end
        end
    end
    local unseenBank = BagMateHouse and BagMateHouse.IsShown and BagMateHouse:IsShown()
    for _, name in ipairs({ "ContainerFrameCombinedBags", "BankPanel", "AccountBankPanel" }) do
        local frame = _G[name]
        if frame and not (unseenBank and name ~= "ContainerFrameCombinedBags") and frame.IsShown and frame:IsShown() and frame.EnumerateValidItems then
            pcall(function() for _, button in frame:EnumerateValidItems() do Add(button) end end)
        end
    end
    -- With BagMate's window the game's is open but not seen: nothing to mark.
    if BankFrame and BankFrame.IsShown and BankFrame:IsShown() and not unseenBank then
        for slot = 1, 40 do Add(_G["BankFrameItem" .. slot]) end
        -- Whatever else the bank window holds that looks like an item slot
        -- (bank windows differ between game versions), looked for again
        -- every two seconds at most.
        local now = GetTime and GetTime() or time()
        if bankWalk and now - bankWalkAt < 2 then
            for _, button in ipairs(bankWalk) do Add(button) end
            return list
        end
        local before = #list
        local seen = {}
        for _, button in ipairs(list) do seen[button] = true end
        local function Walk(frame, depth)
            if depth > 4 or not (frame and frame.GetChildren) then return end
            for _, child in ipairs({ frame:GetChildren() }) do
                if child.IsShown and child:IsShown() then
                    local isItem = child.GetBagID or child.GetBankTabID
                        or (child.GetObjectType and child:GetObjectType() == "ItemButton")
                    if isItem and not seen[child] then
                        seen[child] = true
                        list[#list + 1] = child
                    elseif not isItem then
                        Walk(child, depth + 1)
                    end
                end
            end
        end
        ns.Try("Walk", Walk, BankFrame, 1)
        bankWalk, bankWalkAt = {}, now
        for index = before + 1, #list do bankWalk[#bankWalk + 1] = list[index] end
    end
    return list
end

-- What the borders can see, for "/junkmate tidy borders check".
function ns.TidyBorderCheck()
    local buttons = ItemButtons()
    local mapped, marked, bankMarked = 0, 0, 0
    for _, button in ipairs(buttons) do
        local bag, slot = ButtonBagSlot(button)
        if bag then
            mapped = mapped + 1
            if slotGroups[bag .. ":" .. slot] then marked = marked + 1 end
        end
    end
    for key in pairs(slotGroups) do
        local bag = tonumber(key:match("^(-?%d+):"))
        if bag and (bag < 0 or bag > 5) then bankMarked = bankMarked + 1 end
    end
    return { buttons = #buttons, mapped = mapped, marked = marked, bankMarked = bankMarked,
        bankOpen = ns.bankOpen and true or false }
end

local function Border(button)
    if button.jmBorder then return button.jmBorder end
    local border = CreateFrame("Frame", nil, button)
    border:SetAllPoints()
    border:SetFrameLevel((button.GetFrameLevel and button:GetFrameLevel() or 1) + 5)
    border.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = border:CreateTexture(nil, "OVERLAY")
        edge:SetColorTexture(1, 1, 1, 1)
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT", border, side .. "LEFT", 0, 0)
            edge:SetPoint(side .. "RIGHT", border, side .. "RIGHT", 0, 0)
            edge:SetHeight(2)
        else
            edge:SetPoint("TOP" .. side, border, "TOP" .. side, 0, 0)
            edge:SetPoint("BOTTOM" .. side, border, "BOTTOM" .. side, 0, 0)
            edge:SetWidth(2)
        end
        border.edges[#border.edges + 1] = edge
    end
    -- Bottom left: the count is bottom right, the padlock top right and the
    -- upgrade mark top left.
    border.picture = border:CreateTexture(nil, "OVERLAY", nil, 2)
    border.picture:SetSize(17, 17)
    border.picture:SetPoint("BOTTOMLEFT", 1, 1)
    button.jmBorder = border
    return border
end

-- Puts the borders on what's shown now; how many.
function ns.ApplyTidyBorders()
    for button in pairs(bordered) do
        if button.jmBorder then button.jmBorder:Hide() end
        bordered[button] = nil
    end
    if not (ns.db and ns.db.tidyBorders ~= false) then return 0 end
    local count = 0
    for _, button in ipairs(ItemButtons()) do
        local bag, slot = ButtonBagSlot(button)
        local group = bag and slotGroups[bag .. ":" .. slot]
        local color = group and COLORS[group]
        if color then
            local border = Border(button)
            for _, edge in ipairs(border.edges) do edge:SetVertexColor(color[1], color[2], color[3], 1) end
            border.picture:SetTexture(Picture(group))
            border:Show()
            bordered[button] = true
            count = count + 1
        end
    end
    return count
end

-- A green arrow (the game's own) on gear in the bags and bank that would be
-- an upgrade for the character being played (db.upgradeMarks). SwiftQuest does the judging (spec, talents, the gear
-- worn); without it, nothing is marked.
local upgraded = {}
function ns.ApplyUpgradeMarks(buttons)
    for button in pairs(upgraded) do
        if button.jmUpgrade then button.jmUpgrade:Hide() end
        upgraded[button] = nil
    end
    if not (ns.db and ns.db.upgradeMarks ~= false and type(SwiftQuest_IsUpgrade) == "function") then return 0 end
    if not (C_Container and C_Container.GetContainerItemLink) then return 0 end
    local count = 0
    for _, button in ipairs(buttons or ItemButtons()) do
        local bag, slot = ButtonBagSlot(button)
        local ok, link = false, nil
        if bag then ok, link = pcall(C_Container.GetContainerItemLink, bag, slot) end
        if ok and link and SwiftQuest_IsUpgrade(link) then
            if not button.jmUpgrade then
                -- In a frame of its own, over the colored border.
                local mark = CreateFrame("Frame", nil, button)
                mark:SetSize(18, 20)
                mark:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
                mark:SetFrameLevel((button.GetFrameLevel and button:GetFrameLevel() or 1) + 6)
                mark.arrow = mark:CreateTexture(nil, "OVERLAY")
                mark.arrow:SetAllPoints()
                mark.arrow:SetAtlas("bags-greenarrow")
                button.jmUpgrade = mark
            end
            button.jmUpgrade:Show()
            upgraded[button] = true
            count = count + 1
        end
    end
    return count
end

-- For BagMate (1.7.0+), which marks upgrades in its bank window: is the
-- option on?
function JunkMate_MarksUpgrades()
    return (ns.db and ns.db.upgradeMarks ~= false) and true or false
end

-- A padlock on what you keep (Keep.lua), in the bags and the bank.
local keptMarks = {}
function ns.ApplyKeepMarks(buttons)
    for button in pairs(keptMarks) do
        if button.jmKept then button.jmKept:Hide() end
        keptMarks[button] = nil
    end
    if not (ns.db and type(ns.db.keep) == "table" and next(ns.db.keep) ~= nil) then return 0 end
    local count = 0
    for _, button in ipairs(buttons or ItemButtons()) do
        local bag, slot = ButtonBagSlot(button)
        local ok, info = false, nil
        if bag then ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot) end
        if ok and type(info) == "table" and ns.IsKept(info.itemID) then
            if not button.jmKept then
                -- In a frame of its own, over the coloured border.
                local mark = CreateFrame("Frame", nil, button)
                mark:SetSize(18, 18)
                mark:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
                mark:SetFrameLevel((button.GetFrameLevel and button:GetFrameLevel() or 1) + 6)
                ns.DrawPadlock(mark)
                button.jmKept = mark
            end
            button.jmKept:Show()
            keptMarks[button] = true
            count = count + 1
        end
    end
    return count
end

-- For BagMate's colour key and item tooltips (BagMate 1.3.0+): the tidy's
-- border on a bag slot, while the borders are on. Returns the job's key,
-- its colour (r, g, b), a short name and what to do, or nil.
local BORDER_NAME = { bank = "Bank", alt = "Mail to alt", auction = "Auction", disenchant = "Disenchant", vendor = "Vendor" }
local BORDER_WHY = {
    bank = "put it in the bank: your professions use it",
    alt = "mail it to an alt who uses it",
    auction = "sell it at the auction house",
    disenchant = "disenchant it",
    vendor = "sell it to a vendor",
}
function JunkMate_TidyBorder(bag, slot)
    if not (ns.db and ns.db.tidyBorders ~= false) or bag == nil or slot == nil then return nil end
    local group = slotGroups[bag .. ":" .. slot]
    local c = group and COLORS[group]
    if not c then return nil end
    return group, c[1], c[2], c[3], BORDER_NAME[group], BORDER_WHY[group], Picture(group)
end

function ns.RefreshTidyBorders()
    bankWalk = nil
    ns.Try("ApplyUpgradeMarks", ns.ApplyUpgradeMarks)
    ns.Try("ApplyKeepMarks", ns.ApplyKeepMarks)
    if ns.db and ns.db.tidyBorders ~= false then
        slotGroups = ns.SlotGroups()
    else
        slotGroups = {}
    end
    return ns.ApplyTidyBorders()
end

do
    -- Work it out again when the bags or bank change; put the borders back
    -- every half second while a bag or the bank is open (bag windows redraw
    -- their buttons as they open and scroll).
    local watch = CreateFrame("Frame")
    local stale, waited = true, 0
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
            "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "AUCTION_HOUSE_CLOSED", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(watch.RegisterEvent, watch, event)
    end
    watch:SetScript("OnEvent", function() stale = true; bankWalk = nil end)
    local lastCount, sinceDrawn = -1, 0
    watch:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 0.5 then return end
        sinceDrawn = sinceDrawn + waited
        waited = 0
        if not ns.db then return end
        local buttons = ItemButtons()
        if #buttons == 0 and not next(bordered) and not next(upgraded) and not next(keptMarks) then lastCount = 0; return end
        -- Not worked out again mid-fight (for a hunter the bags change with
        -- every shot); the borders already drawn stay until it ends.
        local fighting = InCombatLockdown and InCombatLockdown()
        local changed = (stale and not fighting) or #buttons ~= lastCount
        if stale and not fighting then
            stale = false
            local ok, groups = ns.Try("SlotGroups", ns.SlotGroups)
            slotGroups = ok and groups or {}
        end
        -- Redrawn when something changed, and every two seconds anyway
        -- (bag windows reuse their buttons as they scroll).
        if changed or sinceDrawn >= 2 then
            lastCount, sinceDrawn = #buttons, 0
            ns.Try("ApplyTidyBorders", ns.ApplyTidyBorders)
            ns.Try("ApplyUpgradeMarks", ns.ApplyUpgradeMarks, buttons)
            ns.Try("ApplyKeepMarks", ns.ApplyKeepMarks, buttons)
        end
    end)
end

do
    local guard = CreateFrame("Frame")
    local waited = 0
    local function Open(frame) return frame ~= nil and frame.IsVisible ~= nil and frame:IsVisible() == true end
    guard:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 0.5 then return end
        waited = 0
        local auction, vendor = ns.AuctionPanel and ns.AuctionPanel(), ns.VendorPanel and ns.VendorPanel()
        if auction and auction:IsShown() and not Open(AuctionHouseFrame) then auction:Hide() end
        if vendor and vendor:IsShown() and not Open(MerchantFrame) then vendor:Hide() end
    end)
end

-- The plans ask who needs what item by item: what JunkMate doesn't know yet
-- is worked out once for each of them.
for _, name in ipairs({ "TidyPlan", "BagPlan", "SlotGroups" }) do
    local plain = ns[name]
    ns[name] = function(...)
        if ns.HoldGaps then ns.HoldGaps(true) end
        local results = { pcall(plain, ...) }
        if ns.HoldGaps then ns.HoldGaps(false) end
        if not results[1] then error(results[2], 0) end
        return (table.unpack or unpack)(results, 2)
    end
end

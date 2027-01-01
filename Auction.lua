local addonName, ns = ...

-- Auction prices on item tooltips, under the vendor price, so deciding
-- between vendoring, auctioning, crafting with or disenchanting an item
-- takes one look.
--
-- Where the prices come from: the auction house itself. When it opens,
-- JunkMate asks the game for every listing at once (C_AuctionHouse.
-- ReplicateItems, which the game allows once every 15 minutes) and keeps
-- the lowest buyout per item. Every search you make there is noted too.
-- Prices are kept per realm and faction, with the day they were seen, so a
-- tooltip can say how old a price is.
--
-- With Auctionator installed, JunkMate stands aside: it reads nothing at
-- the auction house (no second full read sharing the game's 15-minute
-- limit, no second copy of the prices), takes its prices from Auctionator,
-- and leaves the auction and disenchant lines on tooltips to Auctionator,
-- adding only its "Worth most" line.

local SCAN_WAIT = 15 * 60   -- the game's limit between full reads
local BUDGET_MS = 6         -- reading listings stops for the frame after this long, so it never stalls the game
local AH_CUT = 0.05         -- the auction house keeps 5% of a sale
ns.AH_CUT = AH_CUT
local FRESH = 30 * 86400    -- older auction prices are shown, but never acted on

-- One rule for "clearly more", used by the tooltip's Best line and by what
-- JunkMate sells or offers to destroy, so the two never disagree: a quarter
-- as much again, and at least 50 copper more each (rough prices; small
-- differences aren't worth a trip).
function ns.ClearlyMore(a, b)
    return type(a) == "number" and type(b) == "number" and a >= b * 1.25 and a - b >= 50
end

local scanning, reading = false, false

-- How far a full read has got, for other addons to show (AuctionMate's
-- window does): reading, done and total listings, and when the last one
-- finished with how many items.
JunkMateScan = { reading = false, done = 0, total = nil, finished = nil, items = nil, wait = SCAN_WAIT }
local quietRead = false

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- Gear with a random ending ("of Magic", "of the Bear") shares one item ID,
-- but each ending is its own thing with its own price. On Forever the ending
-- is the link's bonus number (after the count of them, the 13th and 14th
-- parts). Its price is kept under "itemID:bonus", beside the item ID's own
-- (the lowest of any ending). Nil for anything without an ending.
local NOT_ENDINGS = { ["3524"] = true }   -- on named dungeon gear; always the same
function ns.VersionKey(itemID, link)
    if type(itemID) ~= "number" or not Usable(link) or type(link) ~= "string" then return nil end
    local parts, body = {}, link:match("item:([%-%d:]+)")
    if not body then return nil end
    for part in (body .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = part end
    if tonumber(parts[1]) ~= itemID then return nil end
    for i = 14, 13 + math.min(tonumber(parts[13]) or 0, 8) do
        if parts[i] and parts[i] ~= "" and not NOT_ENDINGS[parts[i]] then return itemID .. ":" .. parts[i] end
    end
end

-- The full read: a listing's ending, for green to purple gear only (nothing
-- else has one, and asking costs a little time for every listing).
local gearIDs = {}
function ns.ListingVersion(index, itemID, quality)
    if not (Usable(quality) and type(quality) == "number" and quality >= 2 and quality <= 4) then return nil end
    if not C_AuctionHouse.GetReplicateItemLink then return nil end
    if gearIDs[itemID] == nil then
        local classID
        if C_Item and C_Item.GetItemInfoInstant then
            local ok, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, itemID)
            classID = ok and class or nil
        end
        gearIDs[itemID] = classID == nil or classID == 2 or classID == 4
    end
    if not gearIDs[itemID] then return nil end
    local ok, link = pcall(C_AuctionHouse.GetReplicateItemLink, index)
    local read = ok and Usable(link) and type(link) == "string"
    return read and ns.VersionKey(itemID, link) or nil, read
end

-- The prices for this realm and faction (each faction has its own auction
-- house): { prices = { [itemID] = copper each }, seen = { [itemID] = time },
-- lastScan = time }.
function ns.AuctionStore()
    local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
    local key = ns.RealmName() .. "-" .. tostring(Usable(faction) and faction or "?")
    ns.db.auction = type(ns.db.auction) == "table" and ns.db.auction or {}
    local store = ns.db.auction[key]
    if type(store) ~= "table" then
        store = { prices = {}, seen = {} }
        ns.db.auction[key] = store
    end
    store.prices, store.seen = store.prices or {}, store.seen or {}
    return store
end

-- Keeps the saved prices from growing forever: prices nobody has seen for
-- 90 days go (anything over 30 days is never acted on anyway), and so do
-- stores filed under an empty realm name (before 0.29.3; never read again).
-- Returns how many prices went.
local FORGET = 90 * 86400
function ns.PruneAuctionStore(now)
    if not (ns.db and type(ns.db.auction) == "table") then return 0 end
    now = now or time()
    local gone = 0
    for key, store in pairs(ns.db.auction) do
        if type(key) == "string" and key:sub(1, 1) == "-" or type(store) ~= "table" then
            if type(store) == "table" and type(store.prices) == "table" then
                for _ in pairs(store.prices) do gone = gone + 1 end
            end
            ns.db.auction[key] = nil
        else
            local prices, seen = store.prices, store.seen
            if type(prices) == "table" and type(seen) == "table" then
                for itemID, when in pairs(seen) do
                    if type(when) == "number" and now - when > FORGET then
                        seen[itemID] = nil
                        if prices[itemID] ~= nil then prices[itemID], gone = nil, gone + 1 end
                    end
                end
            end
        end
    end
    return gone
end

-- A read that got only part of the list sees some things only at a silly
-- price: Linen Cloth at 25 gold, 30 Dec 2026, from a read of 900 items where
-- the one before had over 4,000. So each store knows how many items a whole
-- read has (usualItems), and a read of less than half that is a short one.
local SHORT, ENOUGH = 0.5, 200
local RECENT = 7 * 86400     -- how long a price stands up to a short read
local SHORT_IN_A_ROW = 3     -- after this many, the auction house really is that empty

-- Before 0.58.3 nothing was noted: what was saved in the same second came
-- from one read. When the last read was a short one, its prices go (once);
-- the next visit to the auction house brings them back. Returns how many.
function ns.DropShortRead(store)
    if type(store) ~= "table" or store.usualItems or type(store.seen) ~= "table" or type(store.prices) ~= "table" then return 0 end
    local batches, most, last, lastAt = {}, 0, 0, nil
    for itemID, when in pairs(store.seen) do
        if type(itemID) == "number" and type(when) == "number" then batches[when] = (batches[when] or 0) + 1 end
    end
    local scan = type(store.lastScan) == "number" and store.lastScan or nil
    for when, count in pairs(batches) do
        if count > most then most = count end
        if scan and when >= scan and when <= scan + 120 and count > last then last, lastAt = count, when end
    end
    if most < ENOUGH then return 0 end
    store.usualItems = most
    local gone = 0
    if lastAt and last >= 50 and last < most * SHORT then
        for itemID, when in pairs(store.seen) do
            if when == lastAt then
                if store.prices[itemID] ~= nil then gone = gone + 1 end
                store.prices[itemID], store.seen[itemID] = nil, nil
            end
        end
    end
    return gone
end

do
    local login = CreateFrame("Frame")
    login:RegisterEvent("PLAYER_LOGIN")
    login:SetScript("OnEvent", function()
        ns.Try("PruneAuctionStore", ns.PruneAuctionStore)
        for _, store in pairs(ns.db and type(ns.db.auction) == "table" and ns.db.auction or {}) do
            ns.Try("DropShortRead", ns.DropShortRead, store)
        end
    end)
end

-- Notes one price seen just now: the lowest for that item in this look.
-- `low` gathers a full read before it's kept.
local function Note(low, itemID, each)
    if not itemID or type(each) ~= "number" or each <= 0 then return end
    if not low[itemID] or each < low[itemID] then low[itemID] = each end
end

-- `short`: only part of the list was read, so a price seen in the last week
-- stays when this one is higher (the cheaper ones may be in the part missed).
local function Keep(low, short)
    local store, now, count = ns.AuctionStore(), time(), 0
    local changed = false
    for itemID, each in pairs(low) do
        each = math.floor(each + 0.5)
        local old, seen = store.prices[itemID], store.seen[itemID]
        if not (short and old and seen and now - seen < RECENT and each > old) then
            if old ~= each then changed = true end
            store.prices[itemID], store.seen[itemID] = each, now
        end
        if type(itemID) == "number" then count = count + 1 end   -- an ending isn't another item
    end
    -- What JunkMate says about your bags rests on these prices: look again.
    if changed and ns.InvalidateSurvey then ns.InvalidateSurvey() end
    return count
end

-- Whether a full read of `low` is a short one. `part`: known to be cut off.
local function IsShort(low, part)
    local store, count = ns.AuctionStore(), 0
    for itemID in pairs(low) do if type(itemID) == "number" then count = count + 1 end end
    if part then return true end
    local usual = tonumber(store.usualItems)
    if usual and usual >= ENOUGH and count < usual * SHORT then
        store.shortReads = (tonumber(store.shortReads) or 0) + 1
        if store.shortReads < SHORT_IN_A_ROW then return true end
    end
    store.usualItems, store.shortReads = count, nil
    return false
end

-- One listing, as the game's GetReplicateItemInfo and the older
-- GetAuctionItemInfo both give it: count is the 3rd value, the buyout the
-- 10th, the item ID the 17th.
local function Listing(...)
    local count, buyout, itemID = select(3, ...), select(10, ...), select(17, ...)
    if not (Usable(count) and Usable(buyout) and Usable(itemID)) then return end
    if type(count) ~= "number" or count < 1 or type(buyout) ~= "number" or buyout <= 0 then return end
    return itemID, buyout / count
end

-- Whether the auction house is open.
function ns.AuctionOpen()
    for _, name in ipairs({ "AuctionHouseFrame", "AuctionFrame" }) do
        local frame = _G[name]
        if frame and frame.IsShown and frame:IsShown() then return true end
    end
    return ns.auctionOpen and true or false
end

function ns.AuctionatorLoaded()
    return type(Auctionator) == "table" and type(Auctionator.API) == "table" and type(Auctionator.API.v1) == "table"
end

-- Reads every listing the game sent after ReplicateItems, a chunk a frame.
local function Clock()
    return debugprofilestop and debugprofilestop() or (GetTime and GetTime() * 1000) or 0
end

local function ReadReplicate(part)
    local total = C_AuctionHouse.GetNumReplicateItems()
    if not Usable(total) or type(total) ~= "number" then scanning, reading = false, false; JunkMateScan.reading = false; return end
    local low, index = {}, 0
    local links, noLinks = 0, 0
    local get = C_AuctionHouse.GetReplicateItemInfo
    JunkMateScan.reading, JunkMateScan.done, JunkMateScan.total = true, 0, total
    local function Step()
        local started = Clock()
        while index < total do
            -- count is the 3rd value, the buyout the 10th, the item ID the 17th;
            -- read straight off the call, with no function made per listing.
            local ok, _, _, count, quality, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = pcall(get, index)
            if ok and type(count) == "number" and count > 0 and type(buyout) == "number" and buyout > 0
                    and Usable(count) and Usable(buyout) and Usable(itemID) then
                Note(low, itemID, buyout / count)
                local version, read = ns.ListingVersion(index, itemID, quality)
                if version then Note(low, version, buyout / count) end
                if read then links = links + 1 elseif read == false then noLinks = noLinks + 1 end
            end
            index = index + 1
            if index % 50 == 0 and Clock() - started > BUDGET_MS then break end
        end
        -- More came while it was reading: on to those too. Less: the game
        -- took the list away (the auction house was closed).
        local there = C_AuctionHouse.GetNumReplicateItems()
        if Usable(there) and type(there) == "number" then
            if there > total then total = there elseif there < total then part, total = true, math.min(total, index) end
        end
        JunkMateScan.done, JunkMateScan.total = index, total
        if index < total then
            C_Timer.After(0, Step)
        else
            scanning, reading = false, false
            local short = IsShort(low, part)
            local count = Keep(low, short)
            -- How many pieces of gear the game gave a link for, so a price
            -- missing for an ending can be explained.
            ns.AuctionStore().gearLinks = { read = links, missing = noLinks }
            JunkMateScan.reading, JunkMateScan.finished, JunkMateScan.items = false, time(), count
            if not quietRead then
                ns.Print(short and ("Auction prices read: only %d items this time, so prices that looked higher were left as they were."):format(count)
                    or ("Auction prices read: %d items. Their tooltips now show them."):format(count))
            end
            quietRead = false
        end
    end
    Step()
end

-- The game may send the list in parts, and says so after the first. Read once
-- no more has come for two seconds; after half a minute, what there is.
local LOOK_EVERY, STILL, LOOKS = 0.5, 4, 60
local arrived = false        -- the game said something changed since the last look
local function WaitForAll()
    local last, still, looks = -1, 0, 0
    local function Done(part)
        if not ns.Try("ReadReplicate", ReadReplicate, part) then scanning, reading = false, false; JunkMateScan.reading = false end
    end
    local function Look()
        local total = C_AuctionHouse.GetNumReplicateItems()
        total = Usable(total) and type(total) == "number" and total or 0
        looks = looks + 1
        if total < last then
            -- Taken away before it was read: nothing to go by.
            scanning, reading = false, false
            JunkMateScan.reading = false
            return
        end
        still = (total == last and not arrived) and still + 1 or 0
        last, arrived = total, false
        if still >= STILL and (total > 0 or looks >= LOOKS / 3) then Done(false)
        elseif looks >= LOOKS then Done(true)
        else C_Timer.After(LOOK_EVERY, Look) end
    end
    Look()
end

-- Asks the game for every listing. `auto` when the auction house just
-- opened, which says less; `quiet` for the reads that follow every 15
-- minutes while it stays open, which say nothing in chat.
function ns.ScanAuctions(auto, quiet)
    if ns.AuctionatorLoaded() then
        if not auto then ns.Print("Auctionator is installed, so JunkMate uses its prices: use Auctionator's Full Scan button (its tab at the auction house).") end
        return false
    end
    if not ns.AuctionOpen() then
        ns.Print("Open the auction house first; JunkMate reads its prices there.")
        return false
    end
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems and C_AuctionHouse.GetNumReplicateItems) then
        if not auto then ns.Print("This auction house can't be read all at once; JunkMate notes the prices of what you search for instead.") end
        return false
    end
    local store = ns.AuctionStore()
    -- A read the game never answered doesn't block the next one for good.
    if scanning and time() - (store.lastScan or 0) > 120 then scanning = false end
    local wait = (store.lastScan or 0) + SCAN_WAIT - time()
    if scanning or wait > 0 then
        if not auto then
            ns.Print(scanning and "Already reading the auction house." or
                ("The game allows one full read every 15 minutes; the next in %d min. Searches still update prices."):format(math.ceil(wait / 60)))
        end
        return false
    end
    if not pcall(C_AuctionHouse.ReplicateItems) then
        ns.Print("The auction house didn't answer; searches still update prices.")
        return false
    end
    store.lastScan, scanning = time(), true
    JunkMateScan.reading, JunkMateScan.done, JunkMateScan.total = true, 0, nil
    quietRead = quiet and true or false
    if not quiet then ns.Print("Reading auction prices...") end
    return true
end

-- For AuctionMate's window: read now, saying why not when it can't.
JunkMateScan.Read = function() return ns.ScanAuctions(false) end

-- While the auction house stays open, read it again as soon as the game
-- allows (every 15 minutes), so prices never go stale while you shop.
local reread = CreateFrame("Frame")
reread:Hide()
ns.rereadFrame = reread
do
    local waited = 0
    reread:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 5 then return end
        waited = 0
        if ns.db and ns.db.auctionScan and not ns.AuctionatorLoaded() and ns.AuctionOpen() then
            ns.Try("ScanAuctions", ns.ScanAuctions, true, true)
        end
    end)
end

-- Searches made at the auction house: each result's lowest price.
local function NoteBrowse()
    if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return end
    local low = {}
    for _, result in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
        local key, price = result.itemKey, result.minPrice
        if type(key) == "table" and Usable(key.itemID) and Usable(price) then Note(low, key.itemID, price) end
    end
    Keep(low)
end

-- A look at one item's listings: the lowest price of each ending among them.
local function NoteItemSearch(itemKey)
    local api = C_AuctionHouse
    if type(itemKey) ~= "table" or not (api and api.GetNumItemSearchResults and api.GetItemSearchResultInfo) then return end
    local okCount, count = pcall(api.GetNumItemSearchResults, itemKey)
    local low = {}
    for i = 1, okCount and math.min(tonumber(count) or 0, 100) or 0 do
        local ok, info = pcall(api.GetItemSearchResultInfo, itemKey, i)
        if ok and type(info) == "table" then
            local version = ns.VersionKey(itemKey.itemID, info.itemLink)
            if version and Usable(info.buyoutAmount) then Note(low, version, info.buyoutAmount) end
        end
    end
    Keep(low)
end

-- The older auction house: the page of results on screen.
local function NoteList()
    if not (GetNumAuctionItems and GetAuctionItemInfo) then return end
    local shown = GetNumAuctionItems("list")
    if not Usable(shown) or type(shown) ~= "number" then return end
    local low = {}
    for i = 1, shown do
        local ok, itemID, each = pcall(function() return Listing(GetAuctionItemInfo("list", i)) end)
        if ok then Note(low, itemID, each) end
    end
    Keep(low)
end

-- An item's auction price: copper each, how many seconds ago it was seen
-- (nil when unknown), and where it came from ("JunkMate" or "Auctionator").
local function OwnPrice(itemID)
    local store = ns.AuctionStore()
    local price = store.prices[itemID]
    if price then
        local seen = store.seen[itemID]
        return price, seen and math.max(0, time() - seen), "JunkMate"
    end
end

-- With a link to gear with a random ending: that ending's price. Not seen
-- yet: nil three times, then the lowest of any other ending and its age.
function ns.AuctionPrice(itemID, link)
    -- Without Auctionator, JunkMate's own prices.
    if not ns.AuctionatorLoaded() then
        local version = ns.VersionKey(itemID, link)
        if not version then return OwnPrice(itemID) end
        local each, age, source = OwnPrice(version)
        if each then return each, age, source end
        local other, otherAge = OwnPrice(itemID)
        return nil, nil, nil, other, otherAge
    end
    -- With it, Auctionator's (kept fresh by its scans), then any JunkMate
    -- read before Auctionator was installed.
    if Auctionator.API.v1.GetAuctionPriceByItemID then
        local ok, value = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, addonName, itemID)
        if ok and Usable(value) and type(value) == "number" and value > 0 then
            local age
            if Auctionator.API.v1.GetAuctionAgeByItemID then
                local ok2, days = pcall(Auctionator.API.v1.GetAuctionAgeByItemID, addonName, itemID)
                if ok2 and type(days) == "number" then age = days * 86400 end
            end
            return value, age, "Auctionator"
        end
    end
    return OwnPrice(itemID)
end

-- "today", "yesterday", "5 days ago".
function ns.Ago(seconds)
    if not seconds then return nil end
    local days = math.floor(seconds / 86400)
    if days < 1 then return "today" end
    if days == 1 then return "yesterday" end
    return days .. " days ago"
end

-- The auction line for an item and a stack of `count`, as a label (with
-- how old the price is) and a value for the right-hand side, or nil when no
-- price is known.
function ns.AuctionLines(itemID, count, link)
    local each, age, source, other, otherAge = ns.AuctionPrice(itemID, link)
    if not each and other then
        local when = ns.Ago(otherAge)
        return "Auction  |cff999999other versions" .. (when and ", " .. when or "") .. "|r", "from " .. ns.MoneyText(other)
    end
    if not each then return nil end
    local value = ns.MoneyText(each) .. " each"
    if type(count) == "number" and count > 1 then
        value = value .. (", %d for %s"):format(count, ns.MoneyText(each * count))
    end
    local when = ns.Ago(age)
    local note = when and (source == "Auctionator" and (when .. ", Auctionator") or when) or (source == "Auctionator" and "Auctionator")
    return "Auction" .. (note and ("  |cff999999" .. note .. "|r") or ""), value
end

-- Whether this character can disenchant (knows Enchanting's Disenchant).
function ns.CanDisenchant()
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, 13262)
        if ok and known then return true end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, "Disenchant")
        if ok and type(info) == "table" then return true end
    end
    return false
end

-- Whether the tooltip says the item is soulbound (it can't be auctioned).
local function Soulbound(data)
    if type(data) ~= "table" or type(data.lines) ~= "table" or type(ITEM_SOULBOUND) ~= "string" then return false end
    for _, line in ipairs(data.lines) do
        if type(line) == "table" and Usable(line.leftText) and line.leftText == ITEM_SOULBOUND then return true end
    end
    return false
end
ns.TooltipSoulbound = Soulbound

-- An auction price recent enough to act on (30 days): each and its age,
-- or nil.
function ns.FreshAuctionPrice(itemID, link)
    local each, age = ns.AuctionPrice(itemID, link)
    if each and (not age or age <= FRESH) then return each, age end
end
-- The same, for the author's other addons (CraftingMate's Disenchant page).
function JunkMate_AuctionPrice(itemID, link)
    if ns.db then return ns.FreshAuctionPrice(itemID, link) end
end

-- What one of an item fetches other than from a vendor: the better of the
-- auction house after its cut (not for a soulbound item) and disenchanting
-- (only when this character can). Value and "auction" or "disenchant".
function ns.MarketWorth(itemID, soulbound, link)
    local best, kind
    local each = not soulbound and ns.FreshAuctionPrice(itemID, link)
    if each then best, kind = each * (1 - AH_CUT), "auction" end
    if ns.CanDisenchant() and ns.DisenchantValue then
        local value = ns.DisenchantValue(itemID)
        if value and value > 0 and (not best or value > best) then best, kind = value, "disenchant" end
    end
    return best, kind
end

-- Why JunkMate won't sell something that's clearly worth more elsewhere,
-- with the numbers: "worth more at the auction house (about 18s, a vendor
-- pays 1s 57c)"; nil when it isn't.
function ns.WorthMoreElsewhere(itemID, soulbound, vendorEach, link)
    local value, kind = ns.MarketWorth(itemID, soulbound, link)
    vendorEach = vendorEach or 0
    if not value or not ns.ClearlyMore(value, vendorEach) then return nil end
    local where = kind == "auction" and "at the auction house" or "disenchanted"
    return ("worth more %s (about %s; a vendor pays %s)"):format(where, ns.Money(value), ns.Money(vendorEach)), kind, value
end

-- Which pays most for one of an item: a vendor, the auction house (after
-- its cut; not for soulbound items) or disenchanting. The verdict and the
-- worth, or nil with fewer than two known, or when nothing is clearly more
-- than the next best (ns.ClearlyMore: the same rule JunkMate sells by).
function ns.BestUse(itemID, soulbound, disenchantValue, link)
    -- This ending's auction price isn't known, only that others are listed:
    -- nothing can be called best.
    if not soulbound and ns.db.auctionTooltip and select(4, ns.AuctionPrice(itemID, link)) then return nil end
    local options = {}
    local vendor = ns.SellPrice and ns.SellPrice(itemID)
    if vendor and vendor > 0 then options[#options + 1] = { vendor, "sell to a vendor" } end
    local each = not soulbound and ns.db.auctionTooltip and ns.FreshAuctionPrice(itemID, link)
    if each then options[#options + 1] = { each * (1 - AH_CUT), "sell at the auction house", "  |cff999999(after its 5% cut)|r" } end
    if disenchantValue and disenchantValue > 0 then
        options[#options + 1] = { disenchantValue, "disenchant it",
            not ns.CanDisenchant() and "  |cff999999(needs an enchanter)|r" or nil }
    end
    if #options < 2 then return nil end
    table.sort(options, function(a, b) return a[1] > b[1] end)
    if not ns.ClearlyMore(options[1][1], options[2][1]) then return nil end
    return "Best: " .. options[1][2] .. (options[1][3] or ""), options[1][1]
end

-- The link of what a tooltip shows, or nil.
local function TooltipLink(tooltip, data)
    if Usable(data.hyperlink) then return data.hyperlink end
    if not tooltip.GetItem then return nil end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    return ok and Usable(link) and link or nil
end

function ns.AddAuctionPrice(tooltip, data)
    if not ns.db then return end
    local itemID = data and data.id
    if not Usable(itemID) or type(itemID) ~= "number" then return end
    local added, disenchantValue = false, nil
    local link = TooltipLink(tooltip, data)
    -- Auctionator puts its own auction and disenchant lines on tooltips.
    local auctionator = ns.AuctionatorLoaded()
    -- Label on the left, worth on the right (like the game's own lines),
    -- then one short verdict: the tooltip stays narrow.
    if ns.db.auctionTooltip and not auctionator then
        local label, value = ns.AuctionLines(itemID, ns.TooltipStackCount(tooltip), link)
        if label then tooltip:AddDoubleLine(label, value, 1, 0.82, 0.4, 1, 1, 1); added = true end
    end
    if ns.db.disenchantTooltip and ns.DisenchantLine then
        if auctionator then
            disenchantValue = ns.DisenchantValue(itemID)
        else
            local label, value, worth = ns.DisenchantLine(itemID)
            if label then tooltip:AddDoubleLine(label, value, 0.75, 0.6, 1, 1, 1, 1); added = true; disenchantValue = worth end
        end
    end
    -- Not on something you're looking to buy in AuctionMate's window.
    local okBuying, buying = pcall(AuctionMate_Buying or error, tooltip)
    if (ns.db.auctionTooltip or ns.db.disenchantTooltip) and not (okBuying and buying) then
        local best, worth = ns.BestUse(itemID, Soulbound(data), disenchantValue, link)
        if best then tooltip:AddDoubleLine(best, "about " .. ns.MoneyText(worth), 0.4, 0.9, 0.4, 1, 1, 1); added = true end
    end
    if added then tooltip:Show() end
end

-- How many items have a price here, and when the last full read was.
function ns.AuctionSummary()
    local store, count = ns.AuctionStore(), 0
    for itemID in pairs(store.prices) do if type(itemID) == "number" then count = count + 1 end end
    return count, store.lastScan
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
        "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_ITEM_LIST_UPDATE", "ITEM_SEARCH_RESULTS_UPDATED" }) do
    -- An event this client doesn't have would throw.
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, arg)
    if not ns.db then return end
    -- With Auctionator, it does the reading; nothing here.
    if ns.AuctionatorLoaded() then
        if event == "AUCTION_HOUSE_SHOW" then ns.auctionOpen = true elseif event == "AUCTION_HOUSE_CLOSED" then ns.auctionOpen = false end
        return
    end
    if event == "AUCTION_HOUSE_SHOW" then
        ns.auctionOpen = true
        reread:Show()
        if ns.db.auctionScan then
            C_Timer.After(1, function() ns.Try("ScanAuctions", ns.ScanAuctions, true) end)
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.auctionOpen = false
        reread:Hide()
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        -- The game can say this more than once for one read: read it once,
        -- when all of it is there.
        arrived = true
        if scanning and not reading then
            reading = true
            if not ns.Try("WaitForAll", WaitForAll) then scanning, reading = false, false; JunkMateScan.reading = false end
        end
    elseif event == "AUCTION_ITEM_LIST_UPDATE" then
        ns.Try("NoteList", NoteList)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        ns.Try("NoteItemSearch", NoteItemSearch, arg)
    else
        ns.Try("NoteBrowse", NoteBrowse)
    end
end)

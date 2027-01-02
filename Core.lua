local addonName, ns = ...

-- When a vendor window opens: sell the junk in the bags and repair worn
-- gear, then say in chat what that earned and cost. Holding Shift while
-- opening the vendor (or the skip key pressed first) skips both.
--
-- Selling uses the game's own "Sell All Junk" rules (grey items), so what
-- counts as junk is exactly what that button would sell. Where the client
-- has no such function, grey items with a sale value are sold one by one.

-- How long after selling the money is read again to see what it earned.
local REPORT_SECONDS = 1.0
-- Pause between items when selling one by one, so the game keeps up.
local SELL_INTERVAL = 0.15
-- The backpack and the four bag slots.
local FIRST_BAG, LAST_BAG = 0, 4
local JUNK_QUALITY = 0

-- Runs fn once, `delay` seconds after the first call for `key`, however
-- many calls come in between (the bags change many times a second while
-- looting, and with every shot for a hunter). notInFight: if a fight is on
-- when it's due, it waits for the fight to end.
local soonPending, soonAfterFight = {}, {}
local peace = CreateFrame("Frame")
pcall(peace.RegisterEvent, peace, "PLAYER_REGEN_ENABLED")
peace:SetScript("OnEvent", function()
    local due = soonAfterFight
    soonAfterFight = {}
    for key, fn in pairs(due) do ns.Try(key, fn) end
end)
local soonPeaceful = {}
local function RunSoon(key)
    local run = soonPending[key]
    soonPending[key] = nil
    if not run then return end
    if soonPeaceful[key] and InCombatLockdown and InCombatLockdown() then
        soonAfterFight[key] = run
    else
        ns.Try(key, run)
    end
end
function ns.Soon(key, delay, fn, notInFight)
    soonPeaceful[key] = notInFight and true or nil
    if soonPending[key] then soonPending[key] = fn; return end
    soonPending[key] = fn
    C_Timer.After(delay, function() RunSoon(key) end)
end
-- Everything waiting, now (for the tests).
function ns.FlushSoon()
    local keys = {}
    for key in pairs(soonPending) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do RunSoon(key) end
end

local defaults = {
    sellJunk = true,
    repair = true,
    -- Whether to say in chat what was sold and repaired.
    report = true,
    -- Whether to warn when gear is wearing out, and below what percentage.
    durabilityWarn = true,
    durabilityLevel = 25,
    -- Whether to warn when the bags are nearly full, and at how many free slots.
    bagWarn = true,
    bagLevel = 4,
    -- Vendor price on item tooltips (Price.lua).
    priceTooltip = true,
    -- Auction prices on item tooltips, and reading the auction house's
    -- prices when it opens (Auction.lua).
    auctionTooltip = true,
    auctionScan = true,
    -- What an item disenchants into, and its worth (Disenchant.lua).
    disenchantTooltip = true,
    -- The minimap button (MinimapButton.lua), and where on the rim it sits.
    minimapButton = true,
    minimapAngle = 1.9,
    -- Making room when loot will not fit (Room.lua), restacking when the
    -- bags get nearly full, and items never to offer.
    makeRoom = true,
    restack = true,
    keep = {},
    -- Items you named to sell at every vendor, grey or not (AlwaysSell.lua).
    alwaysSell = {},
    -- At the bank: restack it and top up its stacks from the bags (Bank.lua).
    bankTidy = true,
    -- At a vendor, also sell outgrown food and gear you can't use; and say
    -- on tooltips what JunkMate does with an item (Room.lua).
    sellExtras = true,
    whyTooltip = true,
    -- Open clams and other "Right Click to Open" items when the bags get
    -- nearly full (Open.lua).
    openContainers = true,
    -- While gear is worn: the minimap's repair tracking on, and the nearest
    -- remembered repairer on the worn-gear line (Repair.lua).
    repairTracking = true,
    repairGuide = true,
    -- With junk to sell: name the nearest remembered vendor (Vendor.lua).
    vendorGuide = true,
    -- The worn-gear line on screen (Durability.lua), apart from its warning.
    wornBanner = true,
    -- The junk line on screen (Vendor.lua): off unless switched on; the
    -- coin on the minimap button shows junk either way.
    junkBanner = false,
    -- While carrying junk: vendors on the minimap (tracking, and a coin on
    -- each vendor JunkMate knows) (Vendor.lua, Repair.lua).
    vendorMinimap = true,
    -- Running low on ammo (Ammo.lua): the warning, below how many, and its
    -- line on screen.
    ammoWarn = true,
    ammoLevel = 200,
    ammoBanner = true,
    -- At the bank: plan where things should be, between bags and bank, and
    -- show it to be done with one button (Tidy.lua).
    bankPlan = true,
    -- Price what you put up for sale (1c under the lowest) when AuctionMate
    -- isn't installed to do it (Tidy.lua).
    autoPrice = true,
    -- Coloured borders on the items the tidy has a job for (Tidy.lua).
    tidyBorders = true,
    upgradeMarks = true,
    -- The Tidy up to-do icon on the minimap (TidyTodo.lua).
    tidyIcon = true,
    -- A banker whose only choice is the bank opens it straight away (Bank.lua).
    skipBanker = true,
}

-- Once, for a new install: what JunkMate does by itself, and where to change it.
function ns.Welcome()
    if not ns.db or ns.db.welcomed then return false end
    ns.db.welcomed = true
    ns.Print("Sells your gray junk and repairs at vendors, warns when gear wears out or bags fill up, and offers to make room for loot. Selling outgrown food and gear you can't use too is off. JunkMate's button on the minimap (or /junkmate) shows how to use it and lets you change it all.")
    return true
end
do
    local login = CreateFrame("Frame")
    login:RegisterEvent("PLAYER_LOGIN")
    login:SetScript("OnEvent", function() ns.Try("Welcome", ns.Welcome) end)
end

-- Names in the game's Key Bindings window (Bindings.xml).
BINDING_HEADER_JUNKMATE = "JunkMate"
BINDING_NAME_JUNKMATE_DESTROY = "Make room: destroy the offered item"
BINDING_NAME_JUNKMATE_UNPIN = "Remove the map pin"
BINDING_NAME_JUNKMATE_SKIPNEXT = "Skip JunkMate at the next vendor or bank"

function ns.Print(msg)
    print("|cffd9a066JunkMate|r: " .. tostring(msg))
end

-- Leaving a vendor or the bank alone this once: Shift held while it opens,
-- or, since Shift can't be held on a controller, the "skip the next one"
-- key binding (or /junkmate skip) pressed beforehand. Every place that
-- would act at a vendor or the bank asks here.
ns.skipNext = false
function ns.SkipThisTime()
    if IsShiftKeyDown and IsShiftKeyDown() then return true end
    return ns.skipNext and true or false
end

-- The key binding: arms the skip, or cancels it if pressed again.
function JunkMate_SkipNext()
    ns.skipNext = not ns.skipNext
    ns.Print(ns.skipNext and "The next vendor or bank you open is left alone: no selling, repairing or tidying. Press again to cancel."
        or "Canceled: JunkMate works at the next vendor or bank as usual.")
end

-- Used up by the next vendor or bank. It is cleared a moment later, once
-- every part of JunkMate that acts there has seen it.
do
    local skipWatch = CreateFrame("Frame")
    pcall(skipWatch.RegisterEvent, skipWatch, "MERCHANT_SHOW")
    pcall(skipWatch.RegisterEvent, skipWatch, "BANKFRAME_OPENED")
    skipWatch:SetScript("OnEvent", function(_, event)
        if not ns.skipNext then return end
        ns.Print(event == "MERCHANT_SHOW" and "Skipped this vendor, as you asked: nothing sold or repaired."
            or "Skipped this bank visit, as you asked: nothing restacked or tidied.")
        C_Timer.After(0, function() ns.skipNext = false end)
    end)
end

-- A value the client may withhold cannot be compared or added up.
local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- The controller's B button (PAD2) closes a window, as Escape does: while
-- the window is shown, B is bound to closing it, and it gets its usual job
-- back once the window hides. When a fight starts B is handed back at once,
-- and borrowed again once the fight is over.
local padWindows = {}
local padFrame = CreateFrame("Frame")
local inFight, lootOpen = false, false
-- hidden: it has just gone from the screen, by itself or with everything else.
local function PadApply(window, hidden)
    if not (SetOverrideBinding and ClearOverrideBindings) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    ClearOverrideBindings(window)
    -- While the loot window is open B is the loot window's (closing it), as
    -- in AltGlance and GatherLog; it is borrowed again once looting ends.
    local pad = ns.DPad
    local seen
    if hidden then seen = false elseif window.IsVisible then seen = window:IsVisible() else seen = window:IsShown() end
    if pad and pad.Waiting and pad.Waiting(window) then seen = false end
    if seen and not inFight and not (lootOpen and not window.padWhileLooting) then
        SetOverrideBinding(window, true, "PAD2", "CLICK " .. window.padClose:GetName() .. ":LeftButton")
        for key, button in pairs(window.padKeys or {}) do
            SetOverrideBinding(window, true, key, "CLICK " .. button .. ":LeftButton")
        end
    end
end

padFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- A fight is starting: B goes back to its usual job now, the last
        -- moment the game allows a change, even with a window still open.
        inFight = true
        for _, window in ipairs(padWindows) do
            if ClearOverrideBindings then pcall(ClearOverrideBindings, window) end
        end
    elseif event == "LOOT_OPENED" or event == "LOOT_CLOSED" then
        lootOpen = event == "LOOT_OPENED"
        for _, window in ipairs(padWindows) do ns.Try("PadApply", PadApply, window) end
    else
        inFight = false
        for _, window in ipairs(padWindows) do
            -- Once your thumbs have stopped.
            if ns.DPad and ns.DPad.Wait and window:IsShown() then ns.DPad.Wait(window, 1) end
            ns.Try("PadApply", PadApply, window)
        end
    end
end)
pcall(padFrame.RegisterEvent, padFrame, "PLAYER_REGEN_DISABLED")
pcall(padFrame.RegisterEvent, padFrame, "PLAYER_REGEN_ENABLED")
pcall(padFrame.RegisterEvent, padFrame, "LOOT_OPENED")
pcall(padFrame.RegisterEvent, padFrame, "LOOT_CLOSED")

-- `keys` (optional) gives more controller buttons a job while the window is
-- shown: { PAD1 = "NameOfButtonToClick" }.
function ns.CloseWithPadB(window, keys)
    -- An invisible button for the binding to press: never placed on screen,
    -- and not clickable with the mouse.
    local close = CreateFrame("Button", window:GetName() .. "PadClose", UIParent)
    close:EnableMouse(false)
    close:SetScript("OnClick", function() window:Hide() end)
    window.padClose = close
    -- Anything but a table is ignored: the shared ErrorLog.lua passes the
    -- window's name here, and pairs() on that logged an error every time
    -- the error-copy window opened.
    if type(keys) ~= "table" then keys = nil end
    window.padKeys = keys
    padWindows[#padWindows + 1] = window
    window:HookScript("OnShow", function(self) ns.Try("PadApply", PadApply, self) end)
    window:HookScript("OnHide", function(self) ns.Try("PadApply", PadApply, self, true) end)
    window.padTake = function() ns.Try("PadApply", PadApply, window) end
    -- The controller's cursor goes into the window too (DPad.lua), unless
    -- the D-pad has jobs of its own there.
    local own = false
    for key in pairs(type(keys) == "table" and keys or {}) do
        if tostring(key):find("^PADD") then own = true end
    end
    if ns.DPad and not own then ns.DPad.Window(window) end
end

-- 12345 copper -> "1g 23s 45c"
-- This realm's name, worked out the same way in all the author's addons
-- (AltGlance's way, which holds up on Forever): the game's GetRealmName,
-- or, when Forever gives an empty one, the name last seen for this server
-- (the number in the character's GUID), from `memory`, JunkMate's or
-- AltGlance's records; "Realm <number>" if none has seen it yet.
local function RealmName(memory)
    local guid = UnitGUID and UnitGUID("player")
    local server = type(guid) == "string" and guid:match("^Player%-(%d+)%-") or nil
    local ok, name = pcall(GetRealmName or function() end)
    if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then
        if server and type(memory) == "table" then memory[server] = name end
        return name
    end
    if not server then return "?" end
    if type(memory) == "table" and memory[server] then return memory[server] end
    local junk = type(JunkMateDB) == "table" and type(JunkMateDB.realmNames) == "table" and JunkMateDB.realmNames[server]
    if type(junk) == "string" then return junk end
    local auction = type(AuctionMateDB) == "table" and type(AuctionMateDB.realmNames) == "table" and AuctionMateDB.realmNames[server]
    if type(auction) == "string" then return auction end
    -- AltGlance's records: the name most of this server's characters have
    -- (its own rule, so one stray name can't win).
    local alts = type(AltGlanceDB) == "table" and type(AltGlanceDB.chars) == "table" and AltGlanceDB.chars or {}
    local votes, best, most = {}, nil, 0
    for key, record in pairs(alts) do
        if type(key) == "string" and key:match("^Player%-(%d+)%-") == server and type(record) == "table"
                and type(record.realm) == "string" and record.realm ~= "" then
            local realm = record.realm
            votes[realm] = (votes[realm] or 0) + 1
            if votes[realm] > most or (votes[realm] == most and realm < best) then best, most = realm, votes[realm] end
        end
    end
    if best then return best end
    return "Realm " .. server
end
function ns.RealmName()
    if not ns.db then return RealmName(nil) end
    ns.db.realmNames = type(ns.db.realmNames) == "table" and ns.db.realmNames or {}
    return RealmName(ns.db.realmNames)
end

function ns.Money(copper)
    copper = math.floor(copper + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local rest = copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
    return table.concat(parts, " ")
end

local function CurrentMoney()
    local money = GetMoney()
    return Usable(money) and money or nil
end

---------------------------------------------------------------------------
-- Repair
---------------------------------------------------------------------------

-- Repairs everything if this vendor can, it is needed, and the character
-- can afford it. Returns what it cost, or nil if nothing was repaired.
-- `afterSelling` only changes the wording when the money is short: the
-- junk money is already counted, so say so.
local function Repair(afterSelling)
    local canRepairHere = CanMerchantRepair()
    if not Usable(canRepairHere) or not canRepairHere then return end
    local cost, needed = GetRepairAllCost()
    if not Usable(cost) or not Usable(needed) or not needed or cost <= 0 then return end
    local money = CurrentMoney()
    if not money then return end
    if money < cost then
        ns.Print(("Repairs would cost %s, which is more than you are carrying%s."):format(ns.Money(cost),
            afterSelling and ", even after selling the junk" or ""))
        return
    end
    RepairAllItems()
    return cost
end

---------------------------------------------------------------------------
-- Selling junk
---------------------------------------------------------------------------

local sellTicker

-- Greys JunkMate keeps: on the keep list, or clearly worth more elsewhere
-- (Room.lua says which). "bag:slot" -> true.
local function KeptGreys()
    local kept = {}
    -- The keep list, straight from the bags: those stay even when the look
    -- through the bags below goes wrong.
    for bag = FIRST_BAG, LAST_BAG do
        local count = C_Container.GetContainerNumSlots(bag)
        for slot = 1, (Usable(count) and count or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if Usable(info) and type(info) == "table" and info.quality == JUNK_QUALITY and ns.IsKept(info.itemID) then
                kept[bag .. ":" .. slot] = true
            end
        end
    end
    -- A grey in the reagent bag is a crafting material, never sold: the
    -- game's "sell all" isn't used then, and one by one skips that bag.
    for _, item in ipairs(ns.ReagentBagItems()) do
        if item.quality == JUNK_QUALITY then kept[item.bag .. ":" .. item.slot] = true end
    end
    local ok, survey = pcall(function() return ns.Survey and ns.Survey(true) end)
    if not ok or not survey then return kept end
    for key, item in pairs(survey.bySlot) do
        if (item.quality == JUNK_QUALITY or (item.facts and item.facts.quality == JUNK_QUALITY)) and not item.tier and item.reason then
            kept[key] = true
        end
    end
    return kept
end

-- The grey items in the bags that a vendor will pay for, but not the ones
-- JunkMate keeps.
local function JunkSlots(kept)
    local slots = {}
    for bag = FIRST_BAG, LAST_BAG do
        local count = C_Container.GetContainerNumSlots(bag)
        for slot = 1, (Usable(count) and count or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if Usable(info) and type(info) == "table" and Usable(info.quality) and info.quality == JUNK_QUALITY
                and not info.hasNoValue and not info.isLocked and not (kept and kept[bag .. ":" .. slot]) then
                slots[#slots + 1] = { bag, slot }
            end
        end
    end
    return slots
end

-- How many items are in those slots: two teeth in one stack are two.
local function ItemsIn(slots)
    local items = 0
    for _, entry in ipairs(slots) do
        local info = C_Container.GetContainerItemInfo(entry[1], entry[2])
        local stack = Usable(info) and type(info) == "table" and info.stackCount
        items = items + (Usable(stack) and tonumber(stack) or 1)
    end
    return items
end

-- Sells the junk. Returns how many items were (or are being) sold, and
-- how many slots they fill when they go one slot at a time (so the money
-- takes longer to arrive).
local function SellJunk()
    local merchant = C_MerchantFrame
    -- The game's "sell all junk" sells every grey; with one to keep, sell
    -- the rest one by one instead.
    local kept = KeptGreys()
    if next(kept) == nil and merchant and merchant.SellAllJunkItems and merchant.GetNumJunkItems then
        local enabled = not merchant.IsSellAllJunkEnabled or merchant.IsSellAllJunkEnabled()
        local count = merchant.GetNumJunkItems()
        if not Usable(enabled) or not enabled or not Usable(count) or count <= 0 then return 0 end
        -- The game's own number counts slots.
        local items = math.max(count, ItemsIn(JunkSlots(kept)))
        merchant.SellAllJunkItems()
        return items
    end

    -- No built-in, or a grey to keep: one item at a time, as if each were
    -- right-clicked.
    local slots = JunkSlots(kept)
    if #slots == 0 then return 0 end
    local items = ItemsIn(slots)
    local index = 0
    if sellTicker then sellTicker:Cancel() end
    sellTicker = C_Timer.NewTicker(SELL_INTERVAL, function(ticker)
        index = index + 1
        local entry = slots[index]
        if not entry or not ns.merchantOpen then
            ticker:Cancel()
            return
        end
        -- Check again: the bags may have changed since the list was made,
        -- and right-clicking anything but junk here would sell it.
        local info = C_Container.GetContainerItemInfo(entry[1], entry[2])
        if Usable(info) and type(info) == "table" and info.quality == JUNK_QUALITY and not info.hasNoValue and not info.isLocked
                and not kept[entry[1] .. ":" .. entry[2]] then
            C_Container.UseContainerItem(entry[1], entry[2])
        end
    end)
    return items, #slots
end

---------------------------------------------------------------------------

local function OnMerchantShow()
    ns.merchantOpen = true
    local db = ns.db
    -- Shift held (or the skip key pressed): leave everything as it is this time.
    if ns.SkipThisTime() then return end

    -- Sell first, then repair: the junk money can pay for the repairs of a
    -- character who is short on gold. With nothing sold, repair at once.
    local before = CurrentMoney()
    local sold, oneByOne = 0, nil
    if db.sellJunk then sold, oneByOne = SellJunk() end
    local repairCost = (db.repair and sold == 0) and Repair() or nil

    -- The money arrives a moment after the items go, so look again shortly
    -- (longer when selling one at a time); repair once it is in, then sell
    -- the extras (outgrown food, gear you can't use), if any.
    local wait = REPORT_SECONDS
    if oneByOne then wait = wait + oneByOne * SELL_INTERVAL end
    C_Timer.After(wait, function()
        local afterSale = CurrentMoney()
        if db.repair and sold > 0 and ns.merchantOpen then
            local ok, cost = ns.Try("Repair", Repair, true)
            if ok then repairCost = cost end
        end
        if ns.SellExtras then ns.Try("SellExtras", ns.SellExtras) end
        if not db.report or (sold == 0 and not repairCost) then return end
        local text
        if sold > 0 then
            local earned = before and afterSale and (afterSale - before) or nil
            local items = ("%d junk item%s"):format(sold, sold == 1 and "" or "s")
            if earned and earned > 0 then items = items .. " for " .. ns.Money(earned) end
            text = repairCost and ("Sold %s, then repaired for %s."):format(items, ns.Money(repairCost))
                or ("Sold %s."):format(items)
        else
            text = ("Repaired for %s."):format(ns.Money(repairCost))
        end
        ns.Print(text)
    end)
end

local function OnMerchantClosed()
    ns.merchantOpen = false
    if sellTicker then
        sellTicker:Cancel()
        sellTicker = nil
    end
end

local function Describe()
    local db = ns.db
    local doing = {}
    if db.sellJunk then doing[#doing + 1] = "sells junk" end
    if db.repair then doing[#doing + 1] = "repairs" end
    if #doing == 0 then
        return "At a vendor it does nothing."
    end
    return ("At a vendor it %s%s."):format(table.concat(doing, " and "),
        db.report and ", and says what it did" or ", silently")
end

-- What /junkmate help shows: the commands most players use. Every setting is
-- also a row in the options window, so that comes first.
function ns.ShortHelp()
    local lines = {
        "/junkmate - open the options (every setting is there, and How to use)",
        "/junkmate tidy - Tidy up: what goes to the bank, what to sell, what to mail your alts",
        "/junkmate room - offer the cheapest thing to destroy to free a slot",
        "/junkmate grays - offer to destroy every gray item at once",
        "/junkmate vendor - the nearest vendor you've used, with a map pin",
        "/junkmate repairer - the nearest repairer you've used, with a map pin",
        "/junkmate open - open clams and other things that open",
        "/junkmate sell <item> - always sell it at vendors, gray or not (shift-click the item into chat; again takes it off)",
    }
    -- Shift can't be held on a controller: those players get the skip command.
    if ns.PadUsed and ns.PadUsed() then
        lines[#lines + 1] = "/junkmate skip - leave the next vendor or bank alone (also a key binding)"
    else
        lines[#lines + 1] = "Hold Shift while opening a vendor (or the bank) to skip it that time."
    end
    lines[#lines + 1] = "/junkmate help all - every command"
    return lines
end

SLASH_JUNKMATE1 = "/junkmate"
SLASH_JUNKMATE2 = "/jmate"
SlashCmdList.JUNKMATE = function(msg)
    local command = (msg or ""):lower():match("^%s*(%S*)")
    if command == "" or command == "options" then
        ns.ToggleOptions()
        return
    elseif command == "how" or command == "howto" then
        ns.ShowHowTo(ns.OptionsShown() and JunkMateOptions or nil)
        return
    elseif command == "junk" then
        ns.db.sellJunk = not ns.db.sellJunk
    elseif command == "repair" then
        ns.db.repair = not ns.db.repair
    elseif command == "report" then
        ns.db.report = not ns.db.report
    elseif command == "price" then
        ns.db.priceTooltip = not ns.db.priceTooltip
        ns.Print("Vendor prices on item tooltips are " .. (ns.db.priceTooltip and "on." or "off."))
        ns.RefreshOptions()
        return
    elseif command == "auction" or command == "ah" then
        ns.db.auctionTooltip = not ns.db.auctionTooltip
        ns.Print("Auction prices on item tooltips are " .. (ns.db.auctionTooltip and "on." or "off."))
        ns.RefreshOptions()
        return
    elseif command == "disenchant" or command == "de" then
        ns.db.disenchantTooltip = not ns.db.disenchantTooltip
        ns.Print("Disenchant values on item tooltips are " .. (ns.db.disenchantTooltip and "on." or "off."))
        ns.RefreshOptions()
        return
    elseif command == "scan" then
        local count, last = ns.AuctionSummary()
        ns.Print(("%d items have an auction price here%s."):format(count,
            last and (", last full read " .. ns.Ago(time() - last)) or ""))
        ns.ScanAuctions()
        return
    elseif command == "button" then
        ns.db.minimapButton = not ns.db.minimapButton
        ns.UpdateMinimapButton()
        ns.Print("Minimap button " .. (ns.db.minimapButton and "shown." or "hidden."))
        ns.RefreshOptions()
        return
    elseif command == "bags" then
        ns.db.bagWarn = not ns.db.bagWarn
        ns.Try("UpdateBags", ns.UpdateBags)
        ns.Print("The bags-nearly-full warning is " .. (ns.db.bagWarn and ("on, at %d free slots or fewer."):format(ns.db.bagLevel) or "off."))
        ns.RefreshOptions()
        return
    elseif command == "room" then
        if (msg or ""):lower():find("reset", 1, true) then
            ns.db.roomPoint = nil
            ns.PlaceRoomWindow()
            ns.Print("The make-room window is back in its place on the left.")
            return
        end
        ns.MakeRoomCommand()
        return
    elseif command == "bank" then
        ns.TidyBank(true)
        return
    elseif command == "tidy" then
        local rest = (msg or ""):lower():match("^%s*%S+%s*(.-)%s*$") or ""
        if rest == "off" or rest == "on" then
            ns.db.bankPlan = rest == "on"
            ns.Print("The Tidy up window is " .. (ns.db.bankPlan and "on: it opens beside the bank." or "off. /junkmate tidy still shows it."))
            ns.RefreshOptions()
        elseif rest == "icon" then
            ns.db.tidyIcon = ns.db.tidyIcon == false
            ns.Print("The Tidy up icon on the minimap is " .. (ns.db.tidyIcon and "on: hover it for the to-do list." or "off."))
            ns.Try("UpdateTidyIcon", ns.UpdateTidyIcon)
            ns.RefreshOptions()
        elseif rest == "todo" or rest == "list" then
            ns.Try("ToggleTidyTodo", ns.ToggleTidyTodo)
        elseif rest == "borders check" then
            ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders)
            local c = ns.TidyBorderCheck()
            ns.Print(("Borders: %d item slots on screen, %d understood, %d colored. The tidy has jobs for %d bank slots%s."):format(
                c.buttons, c.mapped, c.marked, c.bankMarked, c.bankOpen and "" or " (open the bank to see them)"))
            if c.buttons > 0 and c.mapped < c.buttons then
                ns.Print("Some slots weren't understood: a screenshot of this line with the bank open helps fix it.")
            end
        elseif rest == "upgrades" then
            ns.db.upgradeMarks = ns.db.upgradeMarks == false
            ns.Print("A green arrow on upgrades in your bags and bank is " .. (ns.db.upgradeMarks
                and (type(SwiftQuest_IsUpgrade) == "function" and "on." or "on (it needs SwiftQuest, which judges what's an upgrade).")
                or "off."))
            ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders)
        elseif rest == "borders" then
            ns.db.tidyBorders = ns.db.tidyBorders == false
            ns.Print("Colored borders on the tidy's items are " .. (ns.db.tidyBorders
                and "on: blue to mail an alt, teal for the auction house, red for a vendor, purple to disenchant, green into the bank."
                or "off."))
            ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders)
        elseif rest == "clear" then
            ns.db.sellMarked = nil
            ns.Print("Nothing is marked to sell any more.")
        else
            local ok, problem = ns.Try("ShowTidy", ns.ShowTidy, true)
            if not ok then ns.Print("Tidy up couldn't make its plan: " .. tostring(problem)) end
        end
        return
    elseif command == "restack" then
        ns.RestackCommand()
        return
    elseif command == "open" then
        local rest = (msg or ""):lower():match("^%s*%S+%s*(.-)%s*$") or ""
        if rest == "banner" then
            ns.db.openBanner = ns.db.openBanner == false
            ns.Print("The line to open clams and the like is " .. (ns.db.openBanner and "on." or "off. /junkmate open still opens them."))
            ns.Try("UpdateOpenBanner", ns.UpdateOpenBanner)
        elseif rest == "reset" then
            ns.ResetOpenBanner()
            ns.Print("The open line is back in its place near the top of the screen.")
        else
            ns.OpenContainers(true)
        end
        return
    elseif command == "greys" or command == "grays" then
        ns.GreysCommand()
        return
    elseif command == "unpin" then
        ns.ClearMapPin()
        return
    elseif command == "skip" then
        JunkMate_SkipNext()
        return
    elseif command == "learn" then
        ns.LearnTargetCommand()
        return
    elseif command == "junkbanner" then
        if (msg or ""):lower():find("reset", 1, true) then
            ns.ResetJunkBanner()
            ns.Print("The junk line is back in its place near the top of the screen.")
        else
            ns.db.junkBanner = not ns.db.junkBanner
            ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp)
            ns.Print("The junk line on screen is " .. (ns.db.junkBanner and "on." or "off. The coin on the minimap button still shows junk to sell."))
        end
        ns.RefreshOptions()
        return
    elseif command == "banner" then
        if (msg or ""):lower():find("reset", 1, true) then
            ns.ResetBanner()
            ns.Print("The worn-gear line is back at the top of the screen.")
        else
            ns.db.wornBanner = not ns.db.wornBanner
            ns.Try("UpdateDurability", ns.UpdateDurability)
            ns.Print("The worn-gear line on screen is " .. (ns.db.wornBanner and "on." or "off. The hammer on the minimap button still shows worn gear."))
        end
        ns.RefreshOptions()
        return
    elseif command == "vendor" or command == "vendors" then
        local count = 0
        for _ in pairs(ns.db.vendors or {}) do count = count + 1 end
        local record, distance = ns.NearestVendor()
        ns.Print(("JunkMate knows %d vendor%s.%s"):format(count, count == 1 and "" or "s",
            record and (" Nearest: " .. ns.DescribeSpot(record, distance) .. ".") or ""))
        if record then ns.PinNearestVendor() end
        return
    elseif command == "repairer" or command == "repairers" then
        local count = 0
        for _ in pairs(ns.db.repairers or {}) do count = count + 1 end
        local text = ns.NearestRepairText and ns.NearestRepairText()
        ns.Print(("JunkMate knows %d repairer%s.%s"):format(count, count == 1 and "" or "s", text and (" " .. text .. ".") or ""))
        if text then ns.PinNearestRepairer() end
        return
    elseif command == "destroyed" then
        if #ns.destroyed == 0 then
            ns.Print("Nothing destroyed this session.")
        end
        for _, entry in ipairs(ns.destroyed) do
            ns.Print(("Destroyed %s%s (worth %s)."):format(entry.link, entry.count > 1 and (" x%d"):format(entry.count) or "", ns.Money(entry.value)))
        end
        return
    elseif command == "sell" then
        ns.AlwaysSellCommand((msg or ""):match("^%s*%S+%s*(.-)%s*$") or "")
        return
    elseif command == "keep" and not (msg or ""):lower():find("clear", 1, true) and not (msg or ""):lower():find("list", 1, true) then
        ns.ShowKeep()
        return
    elseif command == "keep" then
        if (msg or ""):lower():find("clear", 1, true) then
            ns.db.keep = {}
            if ns.InvalidateSurvey then ns.InvalidateSurvey() end
            ns.Print("The keep list is empty again.")
            return
        end
        local any = false
        for itemID in pairs(ns.db.keep) do
            local facts = ns.ItemFacts(itemID)
            ns.Print("Kept: " .. (facts and (facts.link or facts.name) or ("item " .. itemID)))
            any = true
        end
        if not any then ns.Print("Nothing on the keep list. /junkmate keep opens the page to add items.") end
        return
    elseif command == "banker" and ns.BagMateBanker() ~= nil then
        ns.SayBankerInBagMate()
        return
    elseif command == "banker" then
        ns.db.skipBanker = ns.db.skipBanker == false
        ns.Print(ns.db.skipBanker and "Bankers open your bank straight away (hold Shift to talk to them instead)."
            or "Bankers show their chat first, as usual.")
        return
    elseif command == "ammo" then
        local rest = (msg or ""):lower():match("^%s*%S+%s*(.-)%s*$") or ""
        local level = tonumber(rest)
        if level and level >= 1 then
            ns.db.ammoLevel, ns.db.ammoWarn = math.floor(level), true
            ns.Print(("The ammo warning is on, below %d."):format(ns.db.ammoLevel))
        elseif rest == "reset" then
            ns.ResetAmmoBanner()
            ns.Print("The ammo line is back in its place near the top of the screen.")
        elseif rest == "banner" then
            ns.db.ammoBanner = ns.db.ammoBanner == false
            ns.Print("The ammo line on screen is " .. (ns.db.ammoBanner and "on." or "off. The arrow on the minimap button still shows low ammo."))
        elseif rest == "pin" then
            if not ns.ammo then ns.Print("Your ammo isn't low.") else ns.Try("PinNearestAmmoSeller", ns.PinNearestAmmoSeller) end
        else
            ns.db.ammoWarn = not ns.db.ammoWarn
            ns.Print("The low-ammo warning is " .. (ns.db.ammoWarn and ("on, below %d."):format(ns.db.ammoLevel or 200) or "off."))
        end
        ns.Try("UpdateAmmo", ns.UpdateAmmo)
        ns.RefreshOptions()
        return
    elseif command == "worn" then
        ns.db.durabilityWarn = not ns.db.durabilityWarn
        ns.UpdateDurability()
        ns.Print("The worn-gear warning is " .. (ns.db.durabilityWarn and ("on, below %d%%."):format(ns.db.durabilityLevel) or "off."))
        ns.RefreshOptions()
        return
    elseif command == "scarce" then
        local list = {}
        for itemID, entry in pairs(type(ns.db.scarce) == "table" and ns.db.scarce or {}) do
            list[#list + 1] = { name = type(entry) == "table" and entry.name or ("item " .. itemID), line = type(entry) == "table" and entry.line }
        end
        table.sort(list, function(a, b) return a.name < b.name end)
        if #list == 0 then
            ns.Print("No Scarce items met yet. JunkMate notices them in your bags (their tooltip says Scarce) and never sells them.")
        else
            local names = {}
            for _, entry in ipairs(list) do names[#names + 1] = entry.name end
            ns.Print(("Scarce items met so far (%d), always kept: %s."):format(#list, table.concat(names, ", ")))
        end
        return
    elseif command == "forget" then
        local rest = (msg or ""):match("^%s*%S+%s*(.-)%s*$") or ""
        local name, problem = ns.ForgetCharacter(rest)
        if name then
            ns.Print(("Forgot %s: Tidy up no longer counts them or asks you to log in on them."):format(name))
            if ns.TidyTodoChanged then ns.TidyTodoChanged(0.1) end
        else
            ns.Print("Nobody forgotten: " .. problem .. ". Type the start of their name after it, like: /junkmate forget Alex")
        end
        return
    elseif command == "panels" then
        ns.db.panelPoints = nil
        ns.Print("JunkMate's panels at the mailbox, auction house and vendor dock beside those windows again.")
        return
    elseif command == "autoprice" then
        ns.db.autoPrice = ns.db.autoPrice == false
        ns.Print("Pricing what you put up at the auction house is " .. (ns.db.autoPrice
            and (ns.AuctionMateLoaded() and "on, but AuctionMate is on and does it." or "on: 1 copper under the lowest listing.")
            or "off: the game's own price is left."))
        ns.RefreshOptions()
        return
    elseif command ~= "help" and command ~= "?" then
        ns.Print(("There's no /junkmate %s. Type /junkmate help for the list, or /junkmate for the options."):format(command))
        return
    else
        -- The everyday few first; "help all" for the whole list (33 lines
        -- was too many to read in chat).
        local rest = (msg or ""):lower():match("^%s*%S+%s*(.-)%s*$") or ""
        if rest ~= "all" then
            for _, line in ipairs(ns.ShortHelp()) do ns.Print(line) end
            return
        end
        ns.Print("/junkmate - open the options")
        ns.Print("/junkmate junk - sell gray items when a vendor opens, on or off")
        ns.Print("/junkmate repair - repair when a vendor who can opens, on or off")
        ns.Print("/junkmate report - say in chat what was sold and repaired, on or off")
        ns.Print("/junkmate worn - warn when gear is wearing out, on or off")
        ns.Print("/junkmate banner - the worn-gear line on screen, on or off (banner reset puts it back)")
        ns.Print("/junkmate junkbanner - the junk-to-sell line on screen, on or off (junkbanner reset puts it back)")
        ns.Print("/junkmate bags - warn when your bags are nearly full, on or off")
        ns.Print("/junkmate ammo - warn when ammo runs low, on or off (ammo 300 sets the level; ammo banner, ammo reset, ammo pin)")
        ns.Print("/junkmate price - vendor prices on item tooltips, on or off")
        ns.Print("/junkmate auction - auction prices on item tooltips, on or off")
        ns.Print("/junkmate disenchant - what gear disenchants into, and its worth, on tooltips, on or off")
        ns.Print("/junkmate scan - read the open auction house's prices now (the game allows once every 15 minutes)")
        ns.Print("/junkmate button - show or hide the minimap button")
        ns.Print("/junkmate room - offer the cheapest thing to destroy to free a slot, even for loot worth less (room reset puts the window back)")
        ns.Print("/junkmate grays - offer to destroy every gray item at once")
        ns.Print("/junkmate restack - put partial stacks together")
        ns.Print("/junkmate open - open clams and other things that open (open banner: the click-to-open line on or off; open reset puts it back)")
        ns.Print("/junkmate repairer - the nearest repairer you've used, with a map pin")
        ns.Print("/junkmate vendor - the nearest vendor you've used, with a map pin")
        ns.Print("/junkmate learn - learn your target as a vendor, and say why if not")
        ns.Print("/junkmate unpin - remove the map pin (also a key binding)")
        ns.Print("/junkmate bank - restack the open bank now (partial stacks put together, bag materials topped up)")
        ns.Print("/junkmate banker - open the bank straight away when you talk to a banker, on or off (Shift to talk instead)")
        ns.Print("/junkmate tidy - Tidy up: what goes to the bank, what to sell, what to mail your alts (tidy on/off: the window at the bank; tidy borders: the colored item borders on/off; tidy borders check: what the borders can see; tidy upgrades: the green arrow on upgrades on/off; tidy clear unmarks)")
        ns.Print("/junkmate tidy icon - the Tidy up to-do icon on the minimap, on or off (tidy todo: keep the list on screen)")
        ns.Print("/junkmate forget <name> - a character you no longer have")
        ns.Print("/junkmate scarce - the Scarce items met so far (never sold)")
        ns.Print("/junkmate panels reset - put the mailbox, auction house and vendor panels back beside their windows (drag one to move it)")
        ns.Print("/junkmate autoprice - price what you put up at the auction house when AuctionMate isn't on, on or off")
        ns.Print("/junkmate how - How to use JunkMate, on one short page")
        ns.Print("/junkmate keep - choose items never to sell, mail or destroy (keep list says them, keep clear empties it)")
        ns.Print("/junkmate sell <item> - always sell an item at vendors, gray or not; again takes it off (sell: the list window; sell list: in chat; sell clear empties it)")
        ns.Print("/junkmate destroyed - what was destroyed this session")
        ns.Print("Hold Shift while opening a vendor (or the bank) to skip it that time.")
        ns.Print("/junkmate skip - leave the next vendor or bank alone, for a controller (also a key binding)")
        return
    end
    ns.Print(Describe())
    ns.RefreshOptions()
end

-- Entry in the minimap's addon list.
function JunkMate_OnAddonCompartmentClick()
    ns.ToggleOptions()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "ADDON_LOADED" then
        if loaded ~= addonName then return end
        local newInstall = JunkMateDB == nil
        JunkMateDB = JunkMateDB or {}
        for key, value in pairs(defaults) do
            if JunkMateDB[key] == nil then
                JunkMateDB[key] = value
            end
        end
        -- A new install sells grey junk only: selling outgrown food and gear
        -- you can't use as well would surprise someone who didn't ask. It's
        -- one tick in the options. Players who had JunkMate keep theirs.
        if newInstall then JunkMateDB.sellExtras = false end
        -- And gets "How to use" once, before the options (HowTo.lua).
        if newInstall then JunkMateDB.howToDue = true end
        if JunkMateDB.welcomed == nil then JunkMateDB.welcomed = not newInstall end
        ns.db = JunkMateDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif not ns.db then
        return
    elseif event == "MERCHANT_SHOW" then
        -- This runs on its own with the player's bags and money, so a
        -- surprise from the game must not leave an error on screen.
        local ok, problem = ns.Try("OnMerchantShow", OnMerchantShow)
        if not ok then
            ns.Print("Something went wrong at this vendor, so nothing more was done: " .. tostring(problem))
        end
    else
        OnMerchantClosed()
    end
end)

-- Whether a controller is being used: one has been since logging in (the
-- game sends GAME_PAD_ACTIVE_CHANGED), or it was the last input used on this
-- computer (saved as lastPad, since the game doesn't say at login). Controller
-- button hints show only then; mouse players see mouse wording.
ns.padUsed = false
function ns.PadUsed()
    if ns.padUsed then return true end
    return ns.db ~= nil and ns.db.lastPad == true
end
do
    local padWatch = CreateFrame("Frame")
    pcall(padWatch.RegisterEvent, padWatch, "GAME_PAD_ACTIVE_CHANGED")
    padWatch:SetScript("OnEvent", function(_, _, active)
        if active then ns.padUsed = true end
        if ns.db then ns.db.lastPad = active and true or false end
        if ns.OnPadChanged then ns.Try("OnPadChanged", ns.OnPadChanged) end
    end)
end

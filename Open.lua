local addonName, ns = ...

-- Opening clams and other "Right Click to Open" items, which frees bag
-- space: nine clams become one stack of clam meat and the odd pearl.
--
-- Runs on its own when the bags get down to the warning level, with
-- /junkmate open, and from the "open" line on screen, which shows whenever
-- there's something to open. Where the game only opens things on a click
-- (it doesn't let addons open them by themselves), each click on that line
-- opens one. One item at a time: open it, take everything in it,
-- then the next. Never in a fight, never while a loot window is already
-- open, and never while a vendor, bank, mailbox, trade or auction window
-- is open, because there "opening" an item would sell, bank, mail or trade
-- it instead. Locked boxes are left alone. It stops if the bags are full,
-- since what is inside would have nowhere to go.

-- Pause between items, so each one's loot is taken before the next.
local OPEN_INTERVAL = 0.5
-- How long to wait for one item's loot window before giving up.
local MAX_WAITS = 16
-- Opening on its own (at the warning) at most this often, in seconds.
local AUTO_OPEN_GAP = 15

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- Windows where using an item does something else with it.
local BUSY_WINDOWS = {
    "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "AuctionFrame", "AuctionHouseFrame",
    "GuildBankFrame", "SendMailFrame",
}

function ns.OpenBlocked()
    if InCombatLockdown and InCombatLockdown() then return "in a fight" end
    if ns.merchantOpen or ns.bankOpen then return "at a vendor or the bank" end
    for _, name in ipairs(BUSY_WINDOWS) do
        local frame = _G[name]
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then return "with that window open" end
    end
    if GetNumLootItems and (tonumber(GetNumLootItems()) or 0) > 0 then return "while looting" end
end

-- A locked box says "Locked" on its tooltip; opening it needs a key or a rogue.
local function IsLockedBox(bag, slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    local word = LOCKED or "Locked"
    for _, line in ipairs(data.lines) do
        if Usable(line.leftText) and line.leftText == word then return true end
    end
    return false
end

-- Every item in the bags that opens, and isn't locked.
function ns.Openables()
    local list = {}
    for _, item in ipairs(ns.BagItems()) do
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if type(info) == "table" and info.hasLoot and not info.isLocked and not IsLockedBox(item.bag, item.slot) then
            list[#list + 1] = item
        end
    end
    return list
end

local function FreeSlots()
    local ok, free = ns.Try("FreeBagSlots", ns.FreeBagSlots)
    return ok and free or 0
end

local openTicker
ns.openingNow = false
-- Set once the game has ignored JunkMate opening something by itself: from
-- then on, this session, it's one per click on the "open" line.
ns.openNeedsClick = false
local lootSeen = false

-- Opens one item now (from a click or a typed command, which the game
-- always allows). Whether it was used.
local function OpenOne(item)
    local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
    if type(info) ~= "table" or info.itemID ~= item.itemID or not info.hasLoot or info.isLocked then return false end
    ns.openingNow, lootSeen = true, false
    C_Container.UseContainerItem(item.bag, item.slot)
    return true
end
ns.OpenOne = OpenOne

function ns.Opening()
    return openTicker ~= nil
end

-- Opens everything that opens, one at a time. byHand: from /junkmate open,
-- so it says why when it can't. Returns whether it started.
function ns.OpenContainers(byHand)
    if openTicker or (ns.Restacking and ns.Restacking()) then return true end
    local blocked = ns.OpenBlocked()
    if blocked then
        if byHand then ns.Print("JunkMate won't open things " .. blocked .. ".") end
        return false
    end
    local list = ns.Openables()
    if #list == 0 then
        if byHand then ns.Print("Nothing in your bags to open.") end
        return false
    end
    if FreeSlots() == 0 then
        if byHand then ns.Print("Your bags are full, so what's inside would have nowhere to go. Free one slot first.") end
        return false
    end
    local before = FreeSlots()
    local index, opened, waits = 0, 0, 0
    if byHand and ns.openNeedsClick then
        -- One now (typing the command counts as a click), the rest on the line.
        if OpenOne(list[1]) then ns.Print("Opened one: the game wants a click for each here, so use the open line for the rest.") end
        return true
    end
    local last          -- the item just opened, and its count, to check it went
    local function Finish(why)
        if openTicker then openTicker:Cancel() end
        openTicker, ns.openingNow = nil, false
        if opened > 0 then
            local gained = FreeSlots() - before
            ns.Print(("Opened %d item%s%s.%s"):format(opened, opened == 1 and "" or "s",
                gained > 0 and (" (%d bag slot%s freed)"):format(gained, gained == 1 and "" or "s") or "",
                why and (" Stopped: " .. why .. ".") or ""))
        end
    end
    openTicker = C_Timer.NewTicker(OPEN_INTERVAL, function()
        -- The last item's loot still on screen: wait for it to be taken.
        if GetNumLootItems and (tonumber(GetNumLootItems()) or 0) > 0 then
            waits = waits + 1
            if waits >= MAX_WAITS then Finish("its loot wasn't taken") end
            return
        end
        waits = 0
        -- The last one is still there, untouched, and no loot came: the game
        -- ignored it (it only opens things on a click here). Say so once, and
        -- leave it to the "open" line.
        if last then
            local info = C_Container.GetContainerItemInfo(last.bag, last.slot)
            local untouched = not lootSeen and type(info) == "table" and info.itemID == last.itemID
                and (info.stackCount or 1) == last.count
            if untouched then
                last.checks = (last.checks or 0) + 1
                if last.checks < 3 then return end
                opened = opened - 1
                ns.openNeedsClick = true
                Finish()
                ns.Print("The game only opens things like clams on a click here, so JunkMate can't open them by itself: click the \"Click to open\" line on screen, once for each.")
                ns.Try("UpdateOpenBanner", ns.UpdateOpenBanner)
                return
            end
            last = nil
        end
        local blockedNow = ns.OpenBlocked()
        if blockedNow then return Finish(blockedNow) end
        if FreeSlots() == 0 then return Finish("your bags are full") end
        index = index + 1
        local item = list[index]
        if not item then return Finish() end
        -- Still the same item, and still something that opens.
        local count = (function()
            local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
            return type(info) == "table" and (info.stackCount or 1) or 1
        end)()
        if OpenOne(item) then
            opened = opened + 1
            last = { bag = item.bag, slot = item.slot, itemID = item.itemID, count = count }
        end
    end)
    return true
end

-- At the warning: open things if there are any. Returns true while it does,
-- so the warning waits to see how much room it made.
local lastAuto
function ns.AutoOpen()
    if openTicker then return true end
    if not (ns.db and ns.db.openContainers) or ns.openNeedsClick then return false end
    local now = GetTime()
    if lastAuto and now - lastAuto < AUTO_OPEN_GAP then return false end
    if ns.OpenBlocked() or FreeSlots() == 0 or #ns.Openables() == 0 then return false end
    lastAuto = now
    return ns.OpenContainers(false)
end

-- Take everything in an item JunkMate just opened, even with auto loot off.
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "LOOT_READY" or event == "LOOT_OPENED" then
        if not ns.openingNow then return end
        ns.openingNow, lootSeen = false, true
        for slot = 1, (tonumber(GetNumLootItems and GetNumLootItems()) or 0) do
            if LootSlot then pcall(LootSlot, slot) end
        end
    end
end)
for _, event in ipairs({ "LOOT_READY", "LOOT_OPENED" }) do
    pcall(events.RegisterEvent, events, event)
end

----------------------------------------------------------------------------
-- The "open" line on screen: whenever there's something in the bags that
-- opens (clams and the like), click it to open them and free the space.
-- One click opens one where the game insists on a click each; else it
-- opens them all. Drag to move; right-click hides it until there's
-- something new to open. db.openBanner switches it off.
----------------------------------------------------------------------------

local OPEN_TOP = -240
local notice = CreateFrame("Button", "JunkMateOpenNotice", UIParent)
notice:SetSize(280, 26)
notice:SetPoint("TOP", UIParent, "TOP", 0, OPEN_TOP)
notice:SetMovable(true)
notice:SetClampedToScreen(true)
notice:RegisterForDrag("LeftButton")
notice:RegisterForClicks("LeftButtonUp", "RightButtonUp")
notice:Hide()
ns.openNotice = notice
do
    local background = notice:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.6)
    local hover = notice:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
end
notice.icon = notice:CreateTexture(nil, "ARTWORK")
notice.icon:SetSize(18, 18)
notice.icon:SetPoint("LEFT", 5, 0)
notice.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
notice.text = notice:CreateFontString(nil, "OVERLAY", "GameFontNormal")
notice.text:SetPoint("LEFT", notice.icon, "RIGHT", 6, 0)
notice.text:SetPoint("RIGHT", -6, 0)
notice.text:SetJustifyH("LEFT")
notice.text:SetWordWrap(false)

local dismissed       -- how many there were when it was hidden with a right-click
local dragged = false
notice:SetScript("OnDragStart", function(self) dragged = true self:StartMoving() end)
notice:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    if ns.db then ns.db.openNoticePosition = { point, relativePoint, x, y } end
end)

-- A click on the line: open the first now (a click always may), then the
-- rest by themselves unless the game wants a click for each.
function ns.OpenFromClick()
    local blocked = ns.OpenBlocked()
    if blocked then ns.Print("JunkMate won't open things " .. blocked .. ".") return false end
    if FreeSlots() == 0 then
        ns.Print("Your bags are full, so what's inside would have nowhere to go. Free one slot first.")
        return false
    end
    local list = ns.Openables()
    if not list[1] or not OpenOne(list[1]) then return false end
    if not ns.openNeedsClick and #list > 1 then
        C_Timer.After(OPEN_INTERVAL + 0.3, function()
            if not ns.openNeedsClick then ns.OpenContainers(false) end
        end)
    end
    return true
end

notice:SetScript("OnClick", function(_, button)
    if dragged then dragged = false return end
    if button == "RightButton" then
        dismissed = #ns.Openables()
        notice:Hide()
        return
    end
    ns.OpenFromClick()
end)
notice:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("JunkMate: things to open", 1, 0.82, 0.2)
    GameTooltip:AddLine(ns.openNeedsClick and "Click to open the next one (the game wants a click for each)."
        or "Click to open them all, freeing bag space.", 1, 1, 1, true)
    GameTooltip:AddLine("Drag to move it. Right-click hides it until there's something new. /junkmate open banner switches it off.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end)
notice:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.ResetOpenBanner()
    if ns.db then ns.db.openNoticePosition = nil end
    notice:ClearAllPoints()
    notice:SetPoint("TOP", UIParent, "TOP", 0, OPEN_TOP)
end

local placed = false
function ns.UpdateOpenBanner()
    local db = ns.db
    if not db then return end
    if not placed then
        placed = true
        local saved = db.openNoticePosition
        if type(saved) == "table" and saved[1] then
            notice:ClearAllPoints()
            notice:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        end
    end
    local list = (db.openContainers and db.openBanner ~= false and not openTicker and not ns.OpenBlocked()) and ns.Openables() or {}
    if #list == 0 then
        dismissed = nil
        notice:Hide()
        return
    end
    if dismissed and #list <= dismissed then notice:Hide() return end
    dismissed = nil
    local facts = ns.ItemFacts(list[1].itemID)
    local name = facts and facts.name or "something"
    local more = #list > 1 and (" and %d more"):format(#list - 1) or ""
    notice.icon:SetTexture(list[1].icon or (facts and facts.icon) or 134400)
    notice.text:SetText(("Click to open %s%s"):format(name, more))
    notice:Show()
end

do
    local watch = CreateFrame("Frame")
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
            "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
            "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "LOOT_CLOSED" }) do
        pcall(watch.RegisterEvent, watch, event)
    end
    watch:SetScript("OnEvent", function()
        -- A moment later, once the window or loot has settled.
        C_Timer.After(0.3, function() ns.Try("UpdateOpenBanner", ns.UpdateOpenBanner) end)
    end)
end

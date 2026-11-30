local addonName, ns = ...

-- Running low on ammo, and where to get more. For a character with a bow,
-- crossbow or gun who carries the ammo for it:
--   * below the warning level (200 by default) an arrow or bullet shows on
--     the minimap button (yellow; red and pulsing below 50 or when out), its
--     tooltip says how many are left and names the nearest seller, chat
--     says so once, and a line on screen (like the worn-gear line) says so
--     until you restock (click it for a map pin);
--   * a map pin goes on the nearest vendor JunkMate knows who sells that
--     kind of ammo, and comes off again once you've restocked. A pin you
--     placed yourself is never moved; one of JunkMate's you remove stays off
--     until the next time you run low.
-- Sellers are learned when you open their shop (what they sell is read from
-- it), so JunkMate only knows the ones you have visited.

local CRITICAL = 50
local RANGED_SLOT = INVSLOT_RANGED or 18
local PROJECTILE = 6                                   -- item class: ammo
local AMMO_OF = { [2] = 2, [18] = 2, [3] = 3 }         -- bow, crossbow -> arrows (2); gun -> bullets (3)
local WORD = { [2] = "arrows", [3] = "bullets" }
local ICON = { [2] = "Interface\\Icons\\INV_Ammo_Arrow_02", [3] = "Interface\\Icons\\INV_Ammo_Bullet_02" }
ns.AMMO_LEVELS = { 100, 200, 400 }

local warnedAt   -- the level the chat line was said at, this spell of running low

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Number(value)
    return Usable(value) and type(value) == "number" and value or nil
end

local function Instant(itemID)
    if not (C_Item and C_Item.GetItemInfoInstant) then return end
    local ok, _, _, _, _, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, itemID)
    if ok then return Number(classID), Number(subclassID) end
end

-- This character, as Professions.lua knows them (by GUID).
local function CharacterKey()
    local key = ns.MyCharacter and ns.MyCharacter()
    if key then return key end
    local name = UnitName and UnitName("player")
    return tostring(Usable(name) and name or "?") .. "-" .. ns.RealmName()
end

-- The kind of ammo your ranged weapon shoots (2 arrows, 3 bullets), or nil
-- with no bow, crossbow or gun.
function ns.AmmoKind()
    if not GetInventoryItemID then return nil end
    local ok, itemID = pcall(GetInventoryItemID, "player", RANGED_SLOT)
    if not ok or not Number(itemID) then return nil end
    local classID, subclassID = Instant(itemID)
    if classID ~= 2 then return nil end
    return AMMO_OF[subclassID]
end

-- How many of that kind of ammo are in your bags (quivers included).
function ns.AmmoCount(kind)
    local total = 0
    if not (kind and C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return total end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local okSlots, slots = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, okSlots and Number(slots) or 0 do
            local okInfo, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if okInfo and type(info) == "table" and Number(info.itemID) then
                local classID, subclassID = Instant(info.itemID)
                if classID == PROJECTILE and subclassID == kind then total = total + (Number(info.stackCount) or 1) end
            end
        end
    end
    return total
end

-- The ammo state: nil when there's nothing to say, else { kind, count,
-- word, critical }. Only for a character who has carried that ammo before,
-- so a client where ranged weapons need no ammo never warns.
function ns.AmmoState()
    local db = ns.db
    if not (db and db.ammoWarn) then return nil end
    local kind = ns.AmmoKind()
    if not kind then return nil end
    local count = ns.AmmoCount(kind)
    db.ammoUsers = db.ammoUsers or {}
    local key = CharacterKey()
    if count > 0 then db.ammoUsers[key] = true end
    if not db.ammoUsers[key] or count >= (db.ammoLevel or 200) then return nil end
    return { kind = kind, count = count, word = WORD[kind], icon = ICON[kind], critical = count < CRITICAL }
end

----------------------------------------------------------------------------
-- Sellers, learned at their shop
----------------------------------------------------------------------------

-- At a shop: which kinds of ammo it sells, onto the vendor's record (made
-- by Repair.lua when the shop opens), and into db.ammoVendors.
function ns.LearnAmmoSeller()
    local db = ns.db
    if not (db and GetMerchantNumItems) then return end
    local name = UnitName and UnitName("npc")
    if not (Usable(name) and type(name) == "string" and name ~= "") then return end
    local kinds = {}
    local okCount, count = pcall(GetMerchantNumItems)
    for index = 1, okCount and Number(count) or 0 do
        local itemID
        if GetMerchantItemID then
            local ok, id = pcall(GetMerchantItemID, index)
            if ok then itemID = Number(id) end
        end
        if not itemID and GetMerchantItemLink then
            local ok, link = pcall(GetMerchantItemLink, index)
            if ok and Usable(link) and type(link) == "string" then itemID = tonumber(link:match("item:(%d+)")) end
        end
        if itemID then
            local classID, subclassID = Instant(itemID)
            if classID == PROJECTILE and WORD[subclassID] then kinds[subclassID] = true end
        end
    end
    db.ammoVendors = db.ammoVendors or {}
    -- The vendor's own record, as Repair.lua remembered it just now.
    local record, recordKey
    for key, vendor in pairs(db.vendors or {}) do
        if vendor.name == name and (not record or (vendor.seen or 0) > (record.seen or 0)) then record, recordKey = vendor, key end
    end
    if not record then return end
    if next(kinds) then
        db.ammoVendors[recordKey] = { name = record.name, map = record.map, x = record.x, y = record.y,
            faction = record.faction, seen = record.seen, kinds = kinds }
    else
        db.ammoVendors[recordKey] = nil
    end
end

-- The nearest seller of this kind of ammo: record and distance in yards.
function ns.NearestAmmoSeller(kind)
    local db = ns.db
    if not (db and db.ammoVendors) then return end
    local sellers = {}
    for key, record in pairs(db.ammoVendors) do
        if record.kinds and record.kinds[kind] then sellers[key] = record end
    end
    return ns.NearestOf(sellers)
end

function ns.NearestAmmoText(state)
    state = state or ns.ammo
    if not state then return end
    local record, distance = ns.NearestAmmoSeller(state.kind)
    if record then return "Nearest ammo: " .. ns.DescribeSpot(record, distance) end
    return "No ammo vendor known yet: open the shop of one that sells " .. state.word .. " (General Goods, a Bowyer or a Gunsmith) and JunkMate remembers them."
end

function ns.PinNearestAmmoSeller()
    local state = ns.ammo
    if not state then return false end
    local record = ns.NearestAmmoSeller(state.kind)
    if not record then
        ns.Print(ns.NearestAmmoText(state))
        return false
    end
    -- Saved like the pin JunkMate places by itself, so it comes off once
    -- you've restocked (ns.UpdateAmmoWaypoint).
    local placed = ns.PinRecord(record, "who sells your " .. state.word)
    if placed and ns.db then ns.db.ammoWaypoint, ns.db.ammoPinDismissed, ns.db.vendorWaypoint = placed, nil, nil end
    return true
end

----------------------------------------------------------------------------
-- The map pin while low (db.ammoWaypoint = { name, map, x, y })
----------------------------------------------------------------------------

local function PinParts(point)
    if type(point) ~= "table" then return end
    if point.uiMapID and point.position then
        local x, y = point.position:GetXY()
        return point.uiMapID, x, y
    end
    return point[1], point[2], point[3]
end

local function PinIsOurs()
    local ours = ns.db and ns.db.ammoWaypoint
    if not ours or not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then return false end
    local map, x, y = PinParts(C_Map.GetUserWaypoint())
    return map == ours.map and type(x) == "number" and math.abs(x - ours.x) < 0.002 and math.abs(y - ours.y) < 0.002
end

function ns.UpdateAmmoWaypoint(state)
    local db = ns.db
    if not (db and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return end
    local ours = db.ammoWaypoint
    -- Our pin gone, though we didn't remove it: you took it off.
    if ours and not PinIsOurs() then
        if not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then db.ammoPinDismissed = ours.name end
        db.ammoWaypoint, ours = nil, nil
    end
    local record = state and ns.NearestAmmoSeller(state.kind)
    if not record then
        if ours then
            C_Map.ClearUserWaypoint()
            if ns.TomTomClear then ns.TomTomClear() end
        end
        db.ammoWaypoint = nil
        if not state then db.ammoPinDismissed = nil end
        return
    end
    if ours and ours.name == record.name and ours.vendorMap == record.map then return end
    if record.name == db.ammoPinDismissed then return end
    -- Running out of ammo matters more than junk: JunkMate's vendor pin
    -- makes way. Your own pin stays where you put it.
    if not ours and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then
        if db.vendorWaypoint then db.vendorWaypoint = nil else return end
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(record.map) then return end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(record.map, record.x, record.y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    if ns.TomTomPoint then ns.TomTomPoint(record.map, record.x, record.y, record.name) end
    local map, x, y = record.map, record.x, record.y
    if C_Map.GetUserWaypoint then
        local ok, point = pcall(C_Map.GetUserWaypoint)
        local okParts, pMap, pX, pY = ns.Try("PinParts", PinParts, point)
        if ok and okParts and type(pMap) == "number" and type(pX) == "number" and type(pY) == "number" then
            map, x, y = pMap, pX, pY
        end
    end
    db.ammoWaypoint = { name = record.name, vendorMap = record.map, map = map, x = x, y = y }
end

----------------------------------------------------------------------------
-- The ammo line on screen (db.ammoBanner), like the worn-gear line
----------------------------------------------------------------------------

local BANNER_TOP = -210
local notice = CreateFrame("Frame", "JunkMateAmmoNotice", UIParent)
notice:SetSize(260, 26)
notice:SetPoint("TOP", UIParent, "TOP", 0, BANNER_TOP)
notice:SetMovable(true)
notice:SetClampedToScreen(true)
notice:EnableMouse(true)
notice:RegisterForDrag("LeftButton")
notice:Hide()
ns.ammoNotice = notice
local background = notice:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0, 0, 0, 0.55)
local noticeIcon = notice:CreateTexture(nil, "ARTWORK")
noticeIcon:SetSize(18, 18)
noticeIcon:SetPoint("LEFT", 5, 0)
noticeIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local text = notice:CreateFontString(nil, "OVERLAY", "GameFontNormal")
text:SetPoint("LEFT", noticeIcon, "RIGHT", 6, 0)
ns.ammoNoticeText = text

local dragged = false
notice:SetScript("OnDragStart", function(self)
    dragged = true
    self:StartMoving()
end)
notice:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    if ns.db then ns.db.ammoNoticePosition = { point, relativePoint, x, y } end
end)
notice:SetScript("OnMouseUp", function(_, button)
    if dragged then dragged = false return end
    if button == "LeftButton" then ns.Try("PinNearestAmmoSeller", ns.PinNearestAmmoSeller) end
end)
notice:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("JunkMate: ammo running low", 1, 0.82, 0.2)
    GameTooltip:AddLine("Drag to move it. Click: map pin on the nearest ammo vendor.", 1, 1, 1, true)
    GameTooltip:AddLine("/junkmate ammo banner hides it; /junkmate ammo reset puts it back.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end)
notice:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.ResetAmmoBanner()
    if ns.db then ns.db.ammoNoticePosition = nil end
    notice:ClearAllPoints()
    notice:SetPoint("TOP", UIParent, "TOP", 0, BANNER_TOP)
end

local placed = false
local function UpdateBanner(state)
    local db = ns.db
    if not placed then
        placed = true
        local saved = db.ammoNoticePosition
        if type(saved) == "table" and saved[1] then
            notice:ClearAllPoints()
            notice:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        end
    end
    if not state or db.ammoBanner == false or ns.merchantOpen then
        notice:Hide()
        return
    end
    local record, distance = ns.NearestAmmoSeller(state.kind)
    local line = state.count == 0 and ("Out of %s!"):format(state.word) or ("Low on %s: %d left"):format(state.word, state.count)
    if record then line = line .. "  |cffffffff" .. ns.DescribeSpot(record, distance) .. " (click for a map pin)|r" end
    text:SetText(line)
    if state.critical then text:SetTextColor(1, 0.25, 0.25) else text:SetTextColor(1, 0.65, 0.2) end
    noticeIcon:SetTexture(state.icon)
    notice:SetWidth(math.max(260, (tonumber(text:GetStringWidth() or 0) or 0) + 44))
    notice:Show()
end

----------------------------------------------------------------------------

-- Checks the ammo and updates the minimap button, the chat line and the pin.
function ns.UpdateAmmo()
    if not ns.db then return end
    local state = ns.AmmoState()
    local before = ns.ammo
    ns.ammo = state
    if (before and before.count) ~= (state and state.count) or (before == nil) ~= (state == nil) then
        if ns.UpdateMinimapButton then ns.Try("UpdateMinimapButton", ns.UpdateMinimapButton) end
    end
    if not state then
        warnedAt = nil
    elseif warnedAt == nil or (state.critical and warnedAt ~= "critical") then
        warnedAt = state.critical and "critical" or "low"
        local where = ns.NearestAmmoText(state)
        if state.count == 0 then
            ns.Print(("You're out of %s! %s"):format(state.word, where))
        else
            ns.Print(("Running low on %s: %d left. %s"):format(state.word, state.count, where))
        end
    end
    ns.Try("UpdateAmmoWaypoint", ns.UpdateAmmoWaypoint, state)
    UpdateBanner(state)
end

do
    local frame = CreateFrame("Frame")
    local pending = false
    local function Soon()
        if pending then return end
        pending = true
        -- Shooting changes the bags with every shot: look once a second at most.
        C_Timer.After(1, function() pending = false; ns.Try("UpdateAmmo", ns.UpdateAmmo) end)
    end
    frame:SetScript("OnEvent", function(_, event)
        if not ns.db then return end
        if event == "MERCHANT_SHOW" then
            -- After Repair.lua has remembered the vendor.
            C_Timer.After(0, function() ns.Try("LearnAmmoSeller", ns.LearnAmmoSeller) end)
        elseif event == "PLAYER_LOGIN" or event == "PLAYER_EQUIPMENT_CHANGED" then
            ns.Try("UpdateAmmo", ns.UpdateAmmo)
        else
            Soon()
        end
    end)
    for _, event in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "MERCHANT_SHOW" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    -- While low: the nearest seller changes as you travel.
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(5, function() if ns.ammo then ns.Try("UpdateAmmo", ns.UpdateAmmo) end end)
    end
end

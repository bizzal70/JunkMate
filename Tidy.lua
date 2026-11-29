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
local ROW_HEIGHT, ROWS, WIDTH = 20, 12, 430
local INFO_HEIGHT = 80       -- the "what JunkMate sees" part before its text is known
local FIRST_BAG, LAST_BAG = 0, 4

local GROUPS = {
    { key = "bank", title = "To the bank: your professions use these" },
    { key = "alt", title = "Into your bags, to mail to your alts" },
    { key = "auction", title = "Into your bags, to sell at the auction house" },
    { key = "disenchant", title = "Into your bags, to disenchant" },
    { key = "vendor", title = "To sell at a vendor (JunkMate sells them there)" },
}
local ORDER = {}
for index, group in ipairs(GROUPS) do ORDER[group.key] = index end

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
local function Decide(item)
    local facts = item.facts
    if not facts or item.locked then return nil end
    local db = ns.db
    local reason = item.reason or ""
    local count = item.count or 1
    local soulbound = item.bound == true
    if item.tier == 1 or item.marked or (item.tier and db.sellExtras and ns.IsExtraSale(item)) then
        return "vendor", item.detail or item.reason, facts.price * count
    end
    if reason:find("^worth more at the auction house") then
        local value = ns.MarketWorth(item.itemID, soulbound)
        return "auction", reason, value and value * count
    end
    if reason:find("^worth more disenchanted") then return "disenchant", reason end
    if reason == "a crafting material" then
        local text, first = ns.NeedText(item.itemID)
        if first and first.me then return "bank", text, nil, nil, first end
        if first and first.mailable then return "alt", text, nil, nil, first end
        if first or not text then return nil end
        -- None of your characters uses it: sell it, where it's known to fetch more.
        local more, kind, value = ns.WorthMoreElsewhere(item.itemID, soulbound, facts.price)
        if more and kind == "auction" then return "auction", "none of your characters uses it; " .. more, value * count end
        if facts.price > 0 and ns.FreshAuctionPrice(item.itemID) then
            return "vendor", "none of your characters uses it, and the auction house pays no more than a vendor",
                facts.price * count, true
        end
        return "unpriced"
    end
    if reason == "a recipe" then return "bank", "a recipe" end
    if reason:find("^bind on equip") then
        local more, kind, value = ns.WorthMoreElsewhere(item.itemID, false, facts.price)
        if more and kind == "auction" then return "auction", "bind on equip; " .. more, value * count end
    end
    return nil
end

-- The plan: a list of { item, group, why, worth, move ("toBank", "toBags"
-- or nil), mark, alt, on }, sorted by group. Only lines with something to
-- do: a move, or marking for sale. Also what it saw, for the top of the
-- window: { bankUsed, bankSlots, auction = { n, value }, vendor = { n,
-- value }, disenchant, alts = { name = n }, unpriced }, bags and bank
-- together, moves or not.
function ns.TidyPlan()
    local containers = ns.BankContainers()
    local bankItems = ns.ContainerItems(containers)
    for _, item in ipairs(bankItems) do item.inBank = true end
    local stats = { bankUsed = #bankItems, bankSlots = 0, auction = { n = 0, value = 0 }, vendor = { n = 0, value = 0 },
        disenchant = 0, alts = {}, unpriced = 0, mine = {}, recipes = 0, bankOther = 0 }
    for _, bag in ipairs(containers) do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        stats.bankSlots = stats.bankSlots + (ok and Number(count) or 0)
    end
    local survey = ns.Survey(true, bankItems)
    local rows = {}
    for _, item in pairs(survey.bySlot) do
        local group, why, worth, mark, alt = Decide(item)
        if group == "auction" or group == "vendor" then
            stats[group].n, stats[group].value = stats[group].n + 1, stats[group].value + (worth or 0)
        elseif group == "disenchant" then
            stats.disenchant = stats.disenchant + 1
        elseif group == "alt" and alt then
            stats.alts[alt.name] = (stats.alts[alt.name] or 0) + 1
        elseif group == "unpriced" then
            stats.unpriced = stats.unpriced + 1
            group = nil
        end
        -- What the bank holds, for the summary.
        if item.inBank then
            if group == "bank" and alt then
                stats.mine[alt.profession] = (stats.mine[alt.profession] or 0) + 1
            elseif group == "bank" then
                stats.recipes = stats.recipes + 1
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

-- Cooking and First Aid: nearly everyone has them, so they're counted
-- rather than listed per character.
local EVERYDAY = { Cooking = true, ["First Aid"] = true }

-- Every character JunkMate knows on this realm, for the hover: { name,
-- professions text, you }, you first.
function ns.TidyCharacters()
    local list, myKey = {}, ns.MyCharacter()
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMyRealm(record) then
            local names = {}
            for _, profession in ipairs(record.professions or {}) do
                names[#names + 1] = profession.level and profession.level > 0 and ("%s %d"):format(profession.name, profession.level) or profession.name
            end
            list[#list + 1] = { name = record.name, professions = #names > 0 and table.concat(names, ", ") or "no professions", you = record.key == myKey }
        end
    end
    table.sort(list, function(a, b)
        if a.you ~= b.you then return a.you end
        return a.name < b.name
    end)
    return list
end

-- What JunkMate sees, in a few plain lines with advice: { text, r, g, b }.
function ns.TidyInsights(stats, moves)
    local lines = {}
    local function Add(text, r, g, b) lines[#lines + 1] = { text, r or 0.85, g or 0.85, b or 0.85 } end
    local WARN, GOOD = { 1, 0.75, 0.3 }, { 0.45, 0.9, 0.45 }
    local db = ns.db
    -- Space.
    local free = FreeSlots(BAG_IDS)
    local bankFree = stats.bankSlots - stats.bankUsed
    local tight = (stats.bankSlots > 0 and bankFree <= math.max(2, stats.bankSlots * 0.1)) or free <= 2
    local space = ("Bank: %d of %d slots used.  Bags: %d free."):format(stats.bankUsed, stats.bankSlots, free)
    if tight then Add(space, WARN[1], WARN[2], WARN[3]) else Add(space) end
    -- Who JunkMate knows here, and what it still has to learn.
    -- Your characters here, summed up by what matters for materials: who
    -- crafts what. Cooking and First Aid (which nearly everyone has) are a
    -- count. The full list is on the hover (ns.TidyCharacters).
    local here, professions, elsewhere = {}, {}, 0
    local myKey = ns.MyCharacter()
    for _, record in ipairs(ns.AllCharacters()) do
        if ns.OnMyRealm(record) then
            here[#here + 1] = record
            for _, profession in ipairs(record.professions or {}) do professions[profession.name] = true end
        else
            elsewhere = elsewhere + 1
        end
    end
    local away = elsewhere > 0 and (" (%d more on other realms)"):format(elsewhere) or ""
    if #here <= 1 then
        Add(("Only this character is known on this realm%s. Log in once on each of your others here, so JunkMate knows what they craft (banks and mail don't cross realms)."):format(away),
            WARN[1], WARN[2], WARN[3])
    else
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
                crafters[#crafters + 1] = ("%s (%s%s)"):format(record.name, record.key == myKey and "you: " or "", table.concat(crafts, ", "))
            end
        end
        table.sort(crafters)
        local text = ("Characters here: %d%s. "):format(#here, away)
        text = text .. (#crafters > 0 and ("Crafters: " .. table.concat(crafters, ", ") .. ".") or "None crafts yet beyond cooking or first aid.")
        local common = {}
        for name, n in pairs(everyday) do common[#common + 1] = ("%s %s"):format(name, n == #here and "all" or (n .. " of " .. #here)) end
        table.sort(common)
        if #common > 0 then text = text .. " " .. table.concat(common, ", ") .. "." end
        Add(text .. " |cff999999(hover for everyone)|r")
    end
    local read = ns.ProfessionsRead()
    local unread = {}
    for name in pairs(professions) do if not read[name] then unread[#unread + 1] = name end end
    table.sort(unread)
    if #unread > 0 then
        Add(("Open the %s window once (on whoever has it): JunkMate then knows exactly which materials it uses. Until then it goes by the kind of material."):format(
            table.concat(unread, ", ")), WARN[1], WARN[2], WARN[3])
    end
    -- Worth.
    local sell = {}
    if stats.auction.n > 0 then sell[#sell + 1] = ("%d for the auction house (about %s)"):format(stats.auction.n, Money(stats.auction.value)) end
    if stats.vendor.n > 0 then sell[#sell + 1] = ("%d for a vendor (about %s)"):format(stats.vendor.n, Money(stats.vendor.value)) end
    if stats.disenchant > 0 then sell[#sell + 1] = ("%d to disenchant"):format(stats.disenchant) end
    if #sell > 0 then Add("To sell: " .. table.concat(sell, ", ") .. ".") end
    local alts = {}
    for name, n in pairs(stats.alts) do alts[#alts + 1] = ("%s %d"):format(name, n) end
    table.sort(alts)
    if #alts > 0 then Add("For your alts: " .. table.concat(alts, ", ") .. " (mail them; JunkMate fills the mail at a mailbox).") end
    if stats.unpriced > 0 then
        Add(("%d stack%s of materials none of your characters uses %s no auction price yet. Open the auction house once and JunkMate can judge them."):format(
            stats.unpriced, stats.unpriced == 1 and "" or "s", stats.unpriced == 1 and "has" or "have"), WARN[1], WARN[2], WARN[3])
    end
    -- What's in the bank, so a full bank is explained.
    if stats.bankUsed > 0 then
        local parts, mine = {}, {}
        for name, n in pairs(stats.mine) do mine[#mine + 1] = ("%s %d"):format(name, n) end
        table.sort(mine)
        if #mine > 0 then parts[#parts + 1] = "materials your professions use (" .. table.concat(mine, ", ") .. ")" end
        if stats.recipes > 0 then parts[#parts + 1] = ("%d recipe%s"):format(stats.recipes, stats.recipes == 1 and "" or "s") end
        if stats.bankOther > 0 then parts[#parts + 1] = ("%d other thing%s JunkMate leaves where it is"):format(
            stats.bankOther, stats.bankOther == 1 and "" or "s") end
        if #parts > 0 then Add(("In your bank (%d stacks): %s."):format(stats.bankUsed, table.concat(parts, "; "))) end
    end
    if (moves or 0) == 0 then
        if tight then
            Add("Nothing to move right now, but space is tight, and JunkMate found nothing it's sure is worth selling or mailing. To free room: sell what you have most of, or buy a bank bag slot.",
                WARN[1], WARN[2], WARN[3])
        else
            Add("Nothing to move right now: everything is where it should be.", GOOD[1], GOOD[2], GOOD[3])
        end
    end
    return lines
end

----------------------------------------------------------------------------
-- Doing it
----------------------------------------------------------------------------

local runner
function ns.TidyBusy() return runner ~= nil end

-- Whether an item belongs in the bags (for an alt's mail, or marked to
-- sell), so the bank's own topping up (Bank.lua) leaves it there.
function ns.TidyKeepsInBags(itemID)
    local db = ns.db
    if db and type(db.sellMarked) == "table" and db.sellMarked[itemID] then return true end
    local who = ns.WhoNeeds and ns.WhoNeeds(itemID) or {}
    return who[1] ~= nil and not who[1].me and who[1].mailable == true
end

-- Makes the ticked moves one at a time (with the bank open, using an item
-- moves it between the bags and the bank), marks what's for sale, then
-- says what was done. onDone(summary) when finished.
function ns.RunTidy(rows, onDone)
    if runner or not ns.bankOpen then return false end
    if InCombatLockdown and InCombatLockdown() then
        ns.Print("Not in combat: the bank tidy waits until the fight is over.")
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
        local text = #said > 0 and ("Bank tidy: " .. table.concat(said, ", ") .. ".") or "Bank tidy: nothing was moved."
        if #alts > 0 then text = text .. " Mail " .. table.concat(alts, ", ") .. " their materials from a mailbox: JunkMate fills the mail for you." end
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

local window, rows, plan, offset, summary, goButton, info, emptyText, stats, listTop, infoHover
local display = {}

local function Refresh()
    if not window then return end
    local lines = {}
    for _, line in ipairs(ns.TidyInsights(stats, #(plan or {}))) do
        lines[#lines + 1] = ("|cff%02x%02x%02x- %s|r"):format(line[2] * 255, line[3] * 255, line[4] * 255, line[1])
    end
    info:SetText(table.concat(lines, "\n"))
    -- The "what JunkMate sees" part is as tall as its text; the plan goes
    -- under it, and the window grows to fit.
    info:SetHeight(1000)
    local infoHeight = math.max(40, math.ceil(tonumber((info:GetStringHeight())) or 80))
    info:SetHeight(infoHeight + 2)
    infoHover:SetHeight(infoHeight + 2)
    listTop:ClearAllPoints()
    listTop:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -(56 + infoHeight + 8))
    window:SetHeight(56 + infoHeight + 8 + 26 + ROWS * ROW_HEIGHT + 56)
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
    offset = math.max(0, math.min(offset or 0, #display - ROWS))
    for i = 1, ROWS do
        local line, entry = rows[i], display[i + offset]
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
    local moves, toBags = 0, 0
    for _, row in ipairs(plan or {}) do
        if row.on and row.move then
            moves = moves + 1
            if row.move == "toBags" then toBags = toBags + 1 end
        end
    end
    local free = FreeSlots(BAG_IDS)
    summary:SetText(("%d to move. Your bags have %d free slot%s%s."):format(moves, free, free == 1 and "" or "s",
        toBags > free and (" |cffff8040(not enough for all %d coming out of the bank)|r"):format(toBags) or ""))
    goButton:SetAlpha((ns.TidyBusy() or moves == 0) and 0.4 or 1)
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
    window:SetSize(WIDTH, 56 + INFO_HEIGHT + 8 + 26 + ROWS * ROW_HEIGHT + 56)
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
    title:SetText("JunkMate: bank tidy")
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

    -- What JunkMate sees, and what it suggests.
    local seen = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    seen:SetPoint("TOPLEFT", 14, -38)
    seen:SetText("What JunkMate sees")
    info = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", 14, -56)
    info:SetWidth(WIDTH - 28)
    info:SetJustifyH("LEFT")
    info:SetJustifyV("TOP")
    info:SetSpacing(2)
    -- Hovering it lists every character here and their professions.
    infoHover = CreateFrame("Frame", nil, window)
    infoHover:SetPoint("TOPLEFT", info, "TOPLEFT")
    infoHover:SetWidth(WIDTH - 28)
    infoHover:SetHeight(INFO_HEIGHT)
    infoHover:EnableMouse(true)
    infoHover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Your characters on this realm", 1, 0.82, 0.2)
        local list = ns.TidyCharacters()
        for _, character in ipairs(list) do
            GameTooltip:AddDoubleLine(character.name .. (character.you and "  |cff999999(you)|r" or ""), character.professions, 1, 1, 1, 0.8, 0.8, 0.8)
        end
        if #list == 0 then GameTooltip:AddLine("None known yet.", 0.7, 0.7, 0.7) end
        GameTooltip:AddLine("Banks and mail don't cross realms, so only these count here.", 0.6, 0.6, 0.6, true)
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
    local intro = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    intro:SetPoint("TOPLEFT", listTop, "TOPLEFT", 14, -8)
    intro:SetWidth(WIDTH - 28)
    intro:SetJustifyH("LEFT")
    intro:SetText("The plan: nothing moves until you press Tidy now. Click a line to leave it out; hover it for why.")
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
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local item = entry.item
            local ok = item.link and pcall(GameTooltip.SetHyperlink, GameTooltip, item.link)
            if not ok then GameTooltip:SetText(item.facts.name or "item", 1, 1, 1) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Bank tidy: " .. (entry.why or ""), 0.4, 0.9, 0.4, true)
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
    summary:SetPoint("BOTTOMLEFT", 14, 40)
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
    window:Show()
    Refresh()
    return true
end

function ns.TidyWindow() return window end
function ns.CurrentTidyPlan() return plan end

----------------------------------------------------------------------------
-- At a mailbox: fill the mail to an alt with the materials they need
----------------------------------------------------------------------------

local mailPanel, mailLines = nil, {}
local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12

-- Materials in your bags that an alt on this realm needs: a list of
-- { name, profession, items = { bag items } }, by name.
function ns.MailForAlts()
    local byName, list = {}, {}
    for _, item in ipairs(ns.BagItems()) do
        local facts = ns.ItemFacts(item.itemID)
        if facts and facts.classID == 7 and not item.locked and item.bound ~= true then
            local who = ns.WhoNeeds(item.itemID)
            if not (who[1] and who[1].me) then
                for _, need in ipairs(who) do
                    if need.mailable then
                        local entry = byName[need.name]
                        if not entry then
                            entry = { name = need.name, profession = need.profession, items = {} }
                            byName[need.name] = entry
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

-- Switches to the Send Mail tab, fills in the alt's name and a subject, and
-- attaches their materials (up to the game's 12). You press Send.
function ns.FillMailFor(entry)
    if not (SendMailNameEditBox and SendMailNameEditBox.SetText) then
        ns.Print("The mail window isn't open.")
        return false
    end
    if MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2)
    elseif MailFrameTab2 and MailFrameTab2.Click then pcall(MailFrameTab2.Click, MailFrameTab2) end
    SendMailNameEditBox:SetText(entry.name)
    if SendMailSubjectEditBox and SendMailSubjectEditBox.SetText then
        SendMailSubjectEditBox:SetText(entry.profession .. " materials")
    end
    local items, index = entry.items, 0
    local count = math.min(#items, MAX_ATTACH)
    C_Timer.NewTicker(0.15, function(ticker)
        index = index + 1
        local item = items[index]
        if not item or index > count then
            ticker:Cancel()
            ns.Print(("Mail to %s filled with %d item%s for their %s. Check it, then press Send.%s"):format(entry.name, count,
                count == 1 and "" or "s", entry.profession,
                #items > count and (" %d more need another mail."):format(#items - count) or ""))
            return
        end
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if type(info) == "table" and info.itemID == item.itemID and not info.isLocked then
            if ClickSendMailItemButton and C_Container.PickupContainerItem then
                C_Container.PickupContainerItem(item.bag, item.slot)
                pcall(ClickSendMailItemButton, index)
                if CursorHasItem and CursorHasItem() and ClearCursor then ClearCursor() end
            else
                C_Container.UseContainerItem(item.bag, item.slot)
            end
        end
    end)
    return true
end

local function UpdateMailPanel()
    local mail = MailFrame
    if not (mail and mail.IsShown and mail:IsShown()) then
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
        mailPanel.title = title
    end
    mailPanel:ClearAllPoints()
    -- AltGlance's "Send materials" panel sits beside the mailbox too: go
    -- under it rather than on top of it.
    local altGlance = AltGlanceMailPanel
    if altGlance and altGlance.IsShown and altGlance:IsShown() then
        mailPanel:SetPoint("TOPLEFT", altGlance, "BOTTOMLEFT", 0, -6)
    else
        mailPanel:SetPoint("TOPLEFT", mail, "TOPRIGHT", 8, 0)
    end
    mailPanel:SetSize(250, 34 + #list * 26)
    for i, entry in ipairs(list) do
        local line = mailLines[i]
        if not line then
            line = CreateFrame("Frame", nil, mailPanel)
            line:SetSize(230, 24)
            line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            line.text:SetPoint("LEFT", 0, 0)
            line.text:SetPoint("RIGHT", -76, 0)
            line.text:SetJustifyH("LEFT")
            line.button = Button(line, "Fill mail", 70, function() if line.entry then ns.FillMailFor(line.entry) end end)
            line.button:SetPoint("RIGHT")
            mailLines[i] = line
        end
        line:SetPoint("TOPLEFT", mailPanel, "TOPLEFT", 10, -28 - (i - 1) * 26)
        line.entry = entry
        line.text:SetText(("%s (%s): %d item%s"):format(entry.name, entry.profession, #entry.items, #entry.items == 1 and "" or "s"))
        line:Show()
    end
    for i = #list + 1, #mailLines do mailLines[i]:Hide() end
    mailPanel:Show()
end
ns.UpdateMailPanel = UpdateMailPanel
function ns.MailPanel() return mailPanel end

----------------------------------------------------------------------------

-- A button under the bank window: the plan any time, and how many moves
-- it has (so it's clear the tidy looked, even with nothing to do).
-- Runs the plan, saying so in chat if something goes wrong (never silently).
local function SafeShow(byHand)
    local ok, problem = pcall(ns.ShowTidy, byHand)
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
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("JunkMate: bank tidy", 1, 0.82, 0.2)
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

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "BANKFRAME_OPENED" then
        pcall(ns.UpdateTidyButton)
        if ns.db.bankPlan == false or (IsShiftKeyDown and IsShiftKeyDown()) then return end
        -- After the bank's own restacking (Bank.lua) has finished, however
        -- long a big bank takes.
        local tries = 0
        local function Try()
            tries = tries + 1
            if not ns.bankOpen then return end
            if (ns.Restacking and ns.Restacking()) and tries < 60 then
                C_Timer.After(0.5, Try)
                return
            end
            SafeShow(false)
        end
        C_Timer.After(1, Try)
    elseif event == "BANKFRAME_CLOSED" then
        if window then window:Hide() end
        if tidyButton then tidyButton:Hide() end
    elseif event == "MAIL_SHOW" then
        C_Timer.After(0.3, function() pcall(UpdateMailPanel) end)
        -- Again once AltGlance's panel has placed itself.
        C_Timer.After(1.2, function() pcall(UpdateMailPanel) end)
    elseif event == "MAIL_CLOSED" then
        if mailPanel then mailPanel:Hide() end
    elseif event == "BAG_UPDATE_DELAYED" then
        if mailPanel and mailPanel:IsShown() then pcall(UpdateMailPanel) end
    end
end)
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "BAG_UPDATE_DELAYED" }) do
    pcall(events.RegisterEvent, events, event)
end

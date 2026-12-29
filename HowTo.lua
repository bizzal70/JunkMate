local addonName, ns = ...

-- "How to use": one short page, up to five steps, each a picture, what you
-- do and what happens then. The same file in each of the author's addons
-- that has one; the steps are the addon's own:
--   ns.HOWTO = {
--     title = "How to use X",
--     back = "How to use, at the top of the options, brings this back.",
--     steps = function() return { { icon =, head =, text = }, ... } end,
--     extra = { text = "Open the Y page", press = function(options) end },
--   }
-- A new player gets it once by itself, the first time the options open;
-- anyone else from the options' "How to use" button.

local WIDTH, PAD, ICON, MOST = 600, 16, 36, 5

local page
local backTo                 -- the options it was opened from: they come back after

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

local function Words(frame, font)
    local text = frame:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    return text
end

local function Height(text, least)
    local ok, height = pcall(text.GetStringHeight, text)
    return math.max(least, ok and tonumber(height) or 0)
end

-- Used by the options windows too, for their "How to use".
function ns.HowToButton(parent, words, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    ns.Fill(button, 1, 1, 1, 0.07)
    ns.Outline(button, 0.45)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.12)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(words)
    button.padDoes = words
    return button
end

local function Create()
    local about = ns.HOWTO
    page = CreateFrame("Frame", addonName .. "HowTo", UIParent)
    page:SetFrameStrata("HIGH")
    page:SetToplevel(true)
    page:SetClampedToScreen(true)
    page:EnableMouse(true)
    page:SetPoint("CENTER")
    page:SetWidth(WIDTH)
    page:Hide()
    ns.Fill(page, 0.05, 0.05, 0.06, 0.97)
    ns.Outline(page, 0.55)
    tinsert(UISpecialFrames, addonName .. "HowTo")
    page.title = Words(page, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", PAD, -PAD)
    page.title:SetText(about.title)

    -- Made first: the controller's cursor starts on it.
    local done = ns.HowToButton(page, "Got it", 130, 30)
    done:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    done:SetScript("OnClick", function() page:Hide() end)
    if ns.DPad and ns.DPad.Go then ns.DPad.Go(done) end
    page.done = done
    if about.extra then
        local extra = ns.HowToButton(page, about.extra.text, 190, 30)
        extra:SetPoint("RIGHT", done, "LEFT", -10, 0)
        extra:SetScript("OnClick", function()
            local options = backTo
            backTo = nil
            page:Hide()
            about.extra.press(options)
        end)
        page.extra = extra
    end
    page.back = Words(page, "GameFontDisable")
    page.back:SetPoint("BOTTOMLEFT", PAD, PAD + 30 + 10)
    page.back:SetWidth(WIDTH - PAD * 2)
    page.back:SetText(about.back or "")

    page.steps = {}
    for index = 1, MOST do
        local step = {}
        step.icon = page:CreateTexture(nil, "ARTWORK")
        step.icon:SetSize(ICON, ICON)
        step.head = Words(page, "GameFontNormal")
        step.text = Words(page, "GameFontHighlight")
        step.text:SetWidth(WIDTH - PAD * 2 - ICON - 12)
        step.text:SetWordWrap(true)
        page.steps[index] = step
    end
    ns.CloseWithPadB(page)
    page:HookScript("OnHide", function()
        if page:IsShown() then return end      -- the whole screen hidden (Alt+Z): it stays
        local options = backTo
        backTo = nil
        if options and ns.ToggleOptions and not (ns.OptionsShown and ns.OptionsShown()) then ns.ToggleOptions() end
    end)
    ns.howToPage = page
end

-- `options`: the options window it was opened from, which steps aside until
-- this one closes. False when it couldn't be shown.
function ns.ShowHowTo(options)
    if not ns.HOWTO then return false end
    if Fighting() then ns.Print("Not in a fight: open How to use when it's over.") return false end
    if not page then Create() end
    if options then
        if options:IsShown() then options:Hide() end
        backTo = options
    end
    local steps = ns.HOWTO.steps()
    local y = -48
    for index, line in ipairs(page.steps) do
        local step = steps[index]
        line.icon:SetShown(step ~= nil)
        line.head:SetText(step and step.head or "")
        line.text:SetText(step and step.text or "")
        if step then
            line.icon:SetTexture(step.icon)
            line.icon:SetPoint("TOPLEFT", PAD, y - 2)
            line.head:SetPoint("TOPLEFT", PAD + ICON + 12, y)
            line.text:SetPoint("TOPLEFT", PAD + ICON + 12, y - 18)
            y = y - math.max(ICON + 4, 18 + Height(line.text, 14)) - 12
        end
    end
    page:SetHeight(-y + PAD + 30 + 10 + 16 + 8)
    -- Fits any screen, a handheld's too.
    pcall(function()
        page:SetScale(math.min(1.25, UIParent:GetWidth() * 0.94 / page:GetWidth(), UIParent:GetHeight() * 0.8 / page:GetHeight()))
    end)
    page:Show()
    return true
end

-- The first time a new player opens the options: this page first. True when
-- it is shown (the options follow it).
function ns.HowToFirst(options)
    if not (ns.db and ns.db.howToDue) or Fighting() then return false end
    ns.db.howToDue = nil
    return ns.ShowHowTo(options)
end

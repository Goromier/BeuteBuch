-- BeuteBuch – Fenster für das Bietsystem (Leiter-Fenster und Bietfenster)

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local A = BB.Auction
local AUI = {}
BB.AuctionUI = AUI

local leader, bidder
local MAX_BID_ROWS = 10

local function itemIcon(itemID)
    local icon = itemID and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    return icon or 134400 -- Fragezeichen
end

local function classColored(name)
    local p = BB.db.players[name]
    local class = p and p.class
    local c = class and ((C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    local short = BB:Short(name)
    if c and c.WrapTextInColorCode then return c:WrapTextInColorCode(short) end
    return short
end

local function makeItemHeader(f)
    local icon = CreateFrame("Button", nil, f)
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 16, -32)
    icon.tex = icon:CreateTexture(nil, "ARTWORK")
    icon.tex:SetAllPoints()
    icon:SetScript("OnEnter", function(self)
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.icon = icon

    local name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
    name:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    f.itemName = name

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetJustifyH("LEFT")
    f.sub = sub

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(10, 14)
    bar:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -10)
    bar:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.2, 0.6, 1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.5)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    f.bar = bar
end

local function setItem(f, link, itemID)
    f.icon.link = link
    f.icon.tex:SetTexture(itemIcon(itemID))
    f.itemName:SetText(link or "?")
end

local function setBar(f, left, total)
    left = math.max(0, left)
    f.bar:SetMinMaxValues(0, math.max(1, total))
    f.bar:SetValue(left)
    if left <= 10 then f.bar:SetStatusBarColor(1, 0.35, 0.2) else f.bar:SetStatusBarColor(0.2, 0.6, 1) end
    f.bar.text:SetText((L["%d Sek."]):format(math.ceil(left)))
end

local function baseFrame(name, w, h, titleText)
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local title = f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not f.TitleText then title:SetPoint("TOP", 0, -5) end
    title:SetText(titleText)
    f:Hide()
    return f
end

----------------------------------------------------------------------
-- Leiter-Fenster
----------------------------------------------------------------------

local function createLeader()
    leader = baseFrame("BeuteBuchAuctionFrame", 360, 380, L["BeuteBuch – Versteigerung leiten"])
    leader:SetPoint("CENTER", -220, 40)
    makeItemHeader(leader)

    local h1 = leader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h1:SetPoint("TOPLEFT", 18, -112)
    h1:SetText(L["#   Spieler"])
    local h2 = leader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h2:SetPoint("TOPLEFT", 190, -112)
    h2:SetText(L["Gebot"])
    local h3 = leader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h3:SetPoint("TOPLEFT", 245, -112)
    h3:SetText(L["Punkte"])
    local h4 = leader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h4:SetPoint("TOPLEFT", 302, -112)
    h4:SetText("Items")

    leader.rows = {}
    for i = 1, MAX_BID_ROWS do
        local y = -130 - (i - 1) * 18
        local row = {}
        row.name = leader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("TOPLEFT", 18, y)
        row.amount = leader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.amount:SetPoint("TOPLEFT", 190, y)
        row.points = leader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.points:SetPoint("TOPLEFT", 245, y)
        row.items = leader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.items:SetPoint("TOPLEFT", 302, y)
        leader.rows[i] = row
    end

    leader.info = leader:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    leader.info:SetPoint("BOTTOMLEFT", 18, 44)
    leader.info:SetPoint("RIGHT", leader, "RIGHT", -16, 0)
    leader.info:SetJustifyH("LEFT")

    local finish = CreateFrame("Button", nil, leader, "UIPanelButtonTemplate")
    finish:SetSize(105, 22)
    finish:SetPoint("BOTTOMLEFT", 14, 14)
    finish:SetText(L["Jetzt beenden"])
    finish:SetScript("OnClick", function() A:Finish() end)
    leader.finish = finish

    local extend = CreateFrame("Button", nil, leader, "UIPanelButtonTemplate")
    extend:SetSize(105, 22)
    extend:SetPoint("LEFT", finish, "RIGHT", 6, 0)
    extend:SetText(L["+15 Sek."])
    extend:SetScript("OnClick", function() A:Extend(15) end)
    leader.extend = extend

    local cancel = CreateFrame("Button", nil, leader, "UIPanelButtonTemplate")
    cancel:SetSize(105, 22)
    cancel:SetPoint("LEFT", extend, "RIGHT", 6, 0)
    cancel:SetText(L["Abbrechen"])
    cancel:SetScript("OnClick", function()
        if A.current then A:Cancel() else leader:Hide() end
    end)
    leader.cancel = cancel
end

function AUI:ShowLeader()
    if not leader then createLeader() end
    leader:Show()
    self:RefreshLeader()
end

function AUI:HideLeader()
    if leader then leader:Hide() end
end

function AUI:RefreshLeader()
    if not leader or not leader:IsShown() then return end
    local c = A.current or A.last
    if not c then leader:Hide() return end
    local running = A.current ~= nil

    setItem(leader, c.link, c.itemID)
    local count, passes = 0, 0
    for _ in pairs(c.bids) do count = count + 1 end
    for _ in pairs(c.passes) do passes = passes + 1 end
    leader.sub:SetText((L["Mindestgebot %d · %s · %s"]):format(c.minBid,
        c.mode == "zweit" and L["Zweitpreis +1"] or L["Höchstgebot zahlt"],
        c.open and L["offen"] or L["verdeckt"]))

    if running then
        setBar(leader, c.endsAt - GetTime(), c.duration)
        leader.info:SetText((L["%d Gebote · %d gepasst · Flüster-Gebote: %s"]):format(count, passes,
            BB.db.settings.whisperBids and L["an"] or L["aus"]))
        leader.finish:Enable(); leader.extend:Enable()
        leader.cancel:SetText(L["Abbrechen"])
    else
        leader.bar:SetMinMaxValues(0, 1); leader.bar:SetValue(0)
        leader.bar.text:SetText(L["Beendet"])
        if c.winner then
            leader.info:SetText((L["|cff40ff40%s gewinnt für %d Punkte|r – im Verlauf eingetragen."]):format(BB:Short(c.winner), c.price))
        else
            leader.info:SetText(L["Keine Gebote – Gegenstand bleibt offen."])
        end
        leader.finish:Disable(); leader.extend:Disable()
        leader.cancel:SetText(L["Schließen"])
    end

    local ranking = c.ranking or A:Ranking()
    for i = 1, MAX_BID_ROWS do
        local row, e = leader.rows[i], ranking[i]
        if e then
            local mark = (i == 1) and "|cffffd100" or ""
            row.name:SetText(("%s%d.|r  %s"):format(mark, i, classColored(e.name)))
            row.amount:SetText(mark .. e.amount .. "|r")
            row.points:SetText(e.points)
            row.items:SetText(e.items)
        else
            row.name:SetText(i == 1 and L["|cff777777Noch keine Gebote …|r"] or "")
            row.amount:SetText(""); row.points:SetText(""); row.items:SetText("")
        end
    end
end

----------------------------------------------------------------------
-- Bietfenster (für alle Mitspieler)
----------------------------------------------------------------------

local function createBidder()
    bidder = baseFrame("BeuteBuchBidFrame", 360, 260, L["BeuteBuch – Mitbieten"])
    bidder:SetPoint("CENTER", 200, 60)
    makeItemHeader(bidder)

    bidder.points = bidder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bidder.points:SetPoint("TOPLEFT", 18, -112)
    bidder.high = bidder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bidder.high:SetPoint("TOPLEFT", bidder.points, "BOTTOMLEFT", 0, -6)

    local label = bidder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", 18, -160)
    label:SetText(L["Dein Gebot:"])

    local eb = CreateFrame("EditBox", nil, bidder, "InputBoxTemplate")
    eb:SetSize(70, 22)
    eb:SetPoint("LEFT", label, "RIGHT", 12, 0)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(6)
    eb:SetScript("OnEnterPressed", function(self) A:SendBid(tonumber(self:GetText())); self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    bidder.edit = eb

    local bid = CreateFrame("Button", nil, bidder, "UIPanelButtonTemplate")
    bid:SetSize(64, 22)
    bid:SetPoint("LEFT", eb, "RIGHT", 8, 0)
    bid:SetText(L["Bieten"])
    bid:SetScript("OnClick", function() A:SendBid(tonumber(eb:GetText())); eb:ClearFocus() end)
    bidder.bidBtn = bid

    local pass = CreateFrame("Button", nil, bidder, "UIPanelButtonTemplate")
    pass:SetSize(64, 22)
    pass:SetPoint("LEFT", bid, "RIGHT", 4, 0)
    pass:SetText(L["Passen"])
    pass:SetScript("OnClick", function() A:SendPass() end)
    bidder.passBtn = pass

    bidder.mine = bidder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bidder.mine:SetPoint("TOPLEFT", 18, -192)
    bidder.status = bidder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bidder.status:SetPoint("TOPLEFT", bidder.mine, "BOTTOMLEFT", 0, -6)
    bidder.status:SetPoint("RIGHT", bidder, "RIGHT", -16, 0)
    bidder.status:SetJustifyH("LEFT")

    bidder:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + elapsed
        if self.acc < 0.2 then return end
        self.acc = 0
        local r = A.remote
        if r and not r.ended then setBar(self, r.endsAt - GetTime(), r.duration) end
    end)
end

function AUI:ShowBidder()
    if not bidder then createBidder() end
    if self.hideTimer then self.hideTimer:Cancel(); self.hideTimer = nil end
    bidder.edit:SetText("")
    bidder:Show()
    self:RefreshBidder()
    PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959)
end

function AUI:HideBidder()
    if bidder then bidder:Hide() end
end

function AUI:HideBidderLater(seconds)
    if self.hideTimer then self.hideTimer:Cancel() end
    self.hideTimer = C_Timer.NewTimer(seconds, function() AUI.hideTimer = nil; AUI:HideBidder() end)
end

function AUI:RefreshBidder()
    if not bidder or not bidder:IsShown() then return end
    local r = A.remote
    if not r then bidder:Hide() return end
    setItem(bidder, r.link, r.itemID)
    bidder.sub:SetText((L["Leitung: %s · Mindestgebot %d"]):format(BB:Short(r.master), r.minBid))
    bidder.points:SetText((L["Deine Punkte: |cff40ff40%s|r"]):format(r.points and tostring(r.points) or "?"))
    if r.open then
        bidder.high:SetText(r.high and (L["Höchstgebot: |cffffd100%d|r (%s)"]):format(r.high, BB:Short(r.highName)) or L["Höchstgebot: –"])
    else
        bidder.high:SetText(L["|cff999999Verdeckte Gebote – niemand sieht dein Gebot.|r"])
    end
    if r.myBid == false then
        bidder.mine:SetText(L["Du hast gepasst."])
    elseif r.myBid then
        bidder.mine:SetText((L["Dein aktuelles Gebot: |cffffd100%d|r"]):format(r.myBid))
    else
        bidder.mine:SetText(L["Noch kein Gebot abgegeben."])
    end
    local st = r.status or ""
    if r.statusOk == false and not r.ended then st = "|cffff4040" .. st .. "|r" end
    bidder.status:SetText(st)

    if r.ended then
        bidder.bar:SetMinMaxValues(0, 1); bidder.bar:SetValue(0)
        bidder.bar.text:SetText(L["Beendet"])
        bidder.bidBtn:Disable(); bidder.passBtn:Disable(); bidder.edit:Disable()
    else
        setBar(bidder, r.endsAt - GetTime(), r.duration)
        bidder.bidBtn:Enable(); bidder.passBtn:Enable(); bidder.edit:Enable()
    end
end

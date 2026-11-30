-- BeuteBuch – Bietsystem
-- Der Raidleiter (oder ein Assistent) versteigert einen Gegenstand. Mitspieler bieten Punkte
-- über das BeuteBuch-Fenster oder – ohne Addon – per Flüstern ("25" oder "passe").

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local A = {}
BB.Auction = A

local PREFIX = "BeuteBuch"
local PENDING_TIME = 900 -- Sekunden, in denen die echte Loot-Meldung zum Gewinner noch zugeordnet wird

A.current = nil -- Versteigerung, die ICH leite
A.remote  = nil -- Versteigerung, bei der ich mitbiete (kann auch meine eigene sein)
A.pending = {}  -- ["Name-Realm#itemID"] = Zeitpunkt

local isSecret = BB.isSecret

----------------------------------------------------------------------
-- Hilfen
----------------------------------------------------------------------

local function me()
    return BB:FullName(UnitName("player"))
end

local function groupChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
        return "INSTANCE_CHAT"
    elseif IsInRaid() then
        return "RAID"
    elseif IsInGroup() then
        return "PARTY"
    end
end

local function send(msg, target)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if target then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "WHISPER", target)
    else
        local ch = groupChannel()
        if ch then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, ch) end
    end
end

local function announce(msg, warning)
    local ch = groupChannel()
    if not ch then BB:Print(msg) return end
    if warning and IsInRaid() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ch = "RAID_WARNING"
    end
    local ok = pcall(SendChatMessage, msg, ch)
    if not ok then BB:Print(msg) end
end

local function whisper(msg, target)
    if target == me() then BB:Print(msg) return end
    pcall(SendChatMessage, "[BeuteBuch] " .. msg, "WHISPER", nil, target)
end

local function plainName(link)
    return link and (link:match("|h%[(.-)%]|h") or link) or "?"
end

-- Nur Raidleiter / Assistenten (bzw. Gruppenleiter) dürfen Versteigerungen starten
local function isOfficer(fullName)
    if fullName == me() then return true end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name, rank = GetRaidRosterInfo(i)
            if name and not isSecret(name) and BB:FullName(name) == fullName then
                return (rank or 0) >= 1
            end
        end
        return false
    end
    return UnitIsGroupLeader(BB:Short(fullName)) and true or false
end

function A:PointsOf(name)
    local p = BB.db.players[name]
    return p and p.points or BB.db.settings.startPoints, p and p.items or 0
end

----------------------------------------------------------------------
-- Leiter-Seite
----------------------------------------------------------------------

-- link: Gegenstandslink; ctx (optional): { entry = Loot-Eintrag, boss = Name, raidId = Zahl }
function A:Start(link, ctx)
    if self.current then BB:Print(L["Es läuft bereits eine Versteigerung – erst /bb ende oder /bb abbrechen."]) return end
    if not link or not link:find("|Hitem:") then
        BB:Print(L["Benutzung: /bb bieten [Gegenstand] – Gegenstand per Shift-Klick einfügen."])
        return
    end
    if IsInGroup() and not isOfficer(me()) then
        BB:Print(L["Nur Raidleiter oder Assistenten können Versteigerungen starten."])
        return
    end
    if not BB:CanEdit(true) then return end
    local s = BB.db.settings
    ctx = ctx or {}
    local c = {
        id = tostring(time()) .. tostring(math.random(100, 999)),
        link = link, itemID = BB:ItemIDFromLink(link),
        entry = ctx.entry, boss = ctx.boss, raidId = ctx.raidId,
        minBid = s.minBid, duration = s.bidDuration, endsAt = GetTime() + s.bidDuration,
        bids = {}, passes = {}, warned = false, mode = s.bidMode, open = s.openBids,
    }
    self.current = c

    local how = s.whisperBids and L[" Flüstere mir dein Gebot (nur die Zahl) oder nutze BeuteBuch."] or L[" Biete über BeuteBuch."]
    announce((L["Versteigerung: %s – Mindestgebot %d, %d Sek.%s"]):format(link, c.minBid, c.duration, how), true)

    -- Allen Addon-Nutzern das Bietfenster öffnen und ihren Punktestand mitschicken
    send(table.concat({ "START", c.id, c.minBid, c.duration, c.mode, c.open and 1 or 0, link }, "\t"))
    for _, m in ipairs(BB:GetRoster()) do
        if m.name ~= me() then
            send(("POINTS\t%s\t%d"):format(c.id, (self:PointsOf(m.name))), m.name)
        end
    end
    if not IsInGroup() then
        self:OnRemoteStart(me(), c.id, c.minBid, c.duration, c.mode, c.open, link)
    end

    self.ticker = C_Timer.NewTicker(1, function() A:Tick() end)
    if BB.AuctionUI then BB.AuctionUI:ShowLeader() end
end

function A:Tick()
    local c = self.current
    if not c then return end
    local left = c.endsAt - GetTime()
    if left <= 10.5 and not c.warned and c.duration > 12 then
        c.warned = true
        local hi = self:Ranking()[1]
        if c.open and hi then
            announce((L["Noch 10 Sekunden für %s! Höchstgebot: %d (%s)"]):format(c.link, hi.amount, BB:Short(hi.name)))
        else
            announce((L["Noch 10 Sekunden für %s!"]):format(c.link))
        end
    end
    if left <= 0 then
        self:Finish()
        return
    end
    if BB.AuctionUI then BB.AuctionUI:RefreshLeader() end
end

function A:Extend(seconds)
    local c = self.current
    if not c then return end
    c.endsAt = math.max(c.endsAt, GetTime()) + seconds
    c.duration = c.duration + seconds
    c.warned = false
    send(("EXTEND\t%s\t%d"):format(c.id, math.ceil(c.endsAt - GetTime())))
    if not IsInGroup() then self:OnRemoteExtend(c.id, math.ceil(c.endsAt - GetTime())) end
    announce((L["%s: +%d Sekunden."]):format(plainName(c.link), seconds))
end

function A:PlaceBid(name, amount)
    local c = self.current
    if not c then return false, L["Gerade läuft keine Versteigerung."] end
    name = BB:FullName(name)
    amount = tonumber(amount)
    if not name or not amount then return false, L["Ungültiges Gebot."] end
    amount = math.floor(amount)
    if IsInGroup() and not BB:RosterSet()[name] then return false, L["Nur Gruppenmitglieder können bieten."] end
    if amount < c.minBid then return false, (L["Das Mindestgebot ist %d."]):format(c.minBid) end
    local pts = self:PointsOf(name)
    if not BB.db.settings.allowNegative and amount > pts then
        return false, (L["Du hast nur %d Punkte."]):format(pts)
    end
    c.bids[name] = amount
    c.passes[name] = nil
    if c.open then
        local hi = self:Ranking()[1]
        if hi then
            send(("HIGH\t%s\t%d\t%s"):format(c.id, hi.amount, hi.name))
            if not IsInGroup() then self:OnRemoteHigh(c.id, hi.amount, hi.name) end
        end
    end
    if BB.AuctionUI then BB.AuctionUI:RefreshLeader() end
    return true, (L["Gebot %d für %s angenommen. Du kannst bis zum Ende erhöhen oder senken."]):format(amount, plainName(c.link))
end

function A:PlacePass(name)
    local c = self.current
    if not c then return false, L["Gerade läuft keine Versteigerung."] end
    name = BB:FullName(name)
    c.bids[name] = nil
    c.passes[name] = true
    if BB.AuctionUI then BB.AuctionUI:RefreshLeader() end
    return true, (L["Du passt bei %s."]):format(plainName(c.link))
end

-- Sortiert: höchstes Gebot, dann weniger erhaltene Items, dann Würfelwurf
function A:Ranking()
    local c = self.current or self.last
    local list = {}
    if not c then return list end
    c.rolls = c.rolls or {}
    for name, amount in pairs(c.bids) do
        c.rolls[name] = c.rolls[name] or math.random(1, 100)
        local pts, items = self:PointsOf(name)
        list[#list + 1] = { name = name, amount = amount, points = pts, items = items, roll = c.rolls[name] }
    end
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        if a.items ~= b.items then return a.items < b.items end
        if a.roll ~= b.roll then return a.roll > b.roll end
        return a.name < b.name
    end)
    return list
end

function A:Finish()
    local c = self.current
    if not c then BB:Print(L["Es läuft keine Versteigerung."]) return end
    if self.ticker then self.ticker:Cancel(); self.ticker = nil end

    local ranking = self:Ranking()
    local winner = ranking[1]
    c.ranking = ranking
    self.last = c
    self.current = nil

    if not winner then
        announce((L["Keine Gebote für %s – der Gegenstand bleibt offen."]):format(c.link))
        send(("END\t%s\t\t0"):format(c.id))
        if not IsInGroup() then self:OnRemoteEnd(c.id, nil, 0) end
        if BB.AuctionUI then BB.AuctionUI:RefreshLeader() end
        return
    end

    local price = winner.amount
    if c.mode == "zweit" then
        local second = ranking[2]
        price = second and math.min(winner.amount, second.amount + 1) or c.minBid
    end
    c.winner, c.price = winner.name, price

    local tie = ranking[2] and ranking[2].amount == winner.amount
    local extra = ""
    if tie then
        extra = (ranking[2].items ~= winner.items) and L[" (Gleichstand – weniger Items gewinnt)"]
            or (L[" (Gleichstand – Würfelwurf %d gegen %d)"]):format(winner.roll, ranking[2].roll)
    end
    announce((L["%s gewinnt %s für %d Punkte!%s"]):format(BB:Short(winner.name), c.link, price, extra), true)

    -- Eintragen
    if c.entry then
        BB:SetLootPlayer(c.entry, winner.name)
        BB:SetLootCost(c.entry, price)
        c.entry.auction = true
    else
        BB:RecordLoot(winner.name, c.link, nil, { cost = price, force = true, boss = c.boss, raidId = c.raidId })
        self.pending[winner.name .. "#" .. (c.itemID or 0)] = time()
    end

    send(("END\t%s\t%s\t%d"):format(c.id, winner.name, price))
    if not IsInGroup() then self:OnRemoteEnd(c.id, winner.name, price) end
    if BB.AuctionUI then BB.AuctionUI:RefreshLeader() end
end

function A:Cancel()
    local c = self.current
    if not c then BB:Print(L["Es läuft keine Versteigerung."]) return end
    if self.ticker then self.ticker:Cancel(); self.ticker = nil end
    self.current = nil
    announce((L["Versteigerung von %s abgebrochen."]):format(c.link))
    send("CANCEL\t" .. c.id)
    if not IsInGroup() then self:OnRemoteCancel(c.id) end
    if BB.AuctionUI then BB.AuctionUI:HideLeader() end
end

function A:ConsumePending(player, itemID)
    local key = player .. "#" .. itemID
    local t = self.pending[key]
    if t and (time() - t) < PENDING_TIME then
        self.pending[key] = nil
        return true
    end
    self.pending[key] = nil
    return false
end

----------------------------------------------------------------------
-- Bieter-Seite
----------------------------------------------------------------------

function A:OnRemoteStart(master, id, minBid, duration, mode, open, link)
    self.remote = {
        id = id, master = master, link = link, itemID = BB:ItemIDFromLink(link),
        minBid = tonumber(minBid) or 0, duration = tonumber(duration) or 30,
        endsAt = GetTime() + (tonumber(duration) or 30), mode = mode,
        open = (open == true or open == "1"), myBid = nil, status = nil,
    }
    if master == me() then self.remote.points = (self:PointsOf(me())) end
    if BB.AuctionUI then BB.AuctionUI:ShowBidder() end
end

function A:OnRemoteExtend(id, secondsLeft)
    local r = self.remote
    if not r or r.id ~= id then return end
    r.endsAt = GetTime() + (tonumber(secondsLeft) or 0)
    r.duration = math.max(r.duration, tonumber(secondsLeft) or 0)
    if BB.AuctionUI then BB.AuctionUI:RefreshBidder() end
end

function A:OnRemoteHigh(id, amount, name)
    local r = self.remote
    if not r or r.id ~= id then return end
    r.high, r.highName = tonumber(amount), name
    if BB.AuctionUI then BB.AuctionUI:RefreshBidder() end
end

function A:OnRemoteAck(id, ok, text)
    local r = self.remote
    if not r or r.id ~= id then return end
    r.status = text
    r.statusOk = ok
    if ok and r.pendingBid ~= nil then r.myBid = r.pendingBid end
    r.pendingBid = nil
    if BB.AuctionUI then BB.AuctionUI:RefreshBidder() end
end

function A:OnRemoteEnd(id, winner, price)
    local r = self.remote
    if not r or r.id ~= id then return end
    r.ended = true
    if winner and winner ~= "" then
        r.status = (winner == me()) and (L["|cff40ff40Gewonnen! Du zahlst %d Punkte.|r"]):format(price)
            or (L["%s gewinnt für %d Punkte."]):format(BB:Short(winner), price)
    else
        r.status = L["Keine Gebote – Gegenstand bleibt offen."]
    end
    if BB.AuctionUI then BB.AuctionUI:RefreshBidder(); BB.AuctionUI:HideBidderLater(6) end
end

function A:OnRemoteCancel(id)
    local r = self.remote
    if not r or r.id ~= id then return end
    self.remote = nil
    if BB.AuctionUI then BB.AuctionUI:HideBidder() end
end

function A:SendBid(amount)
    local r = self.remote
    amount = tonumber(amount)
    if not r or r.ended then BB:Print(L["Gerade läuft keine Versteigerung."]) return end
    if not amount then BB:Print(L["Benutzung: /bb gebot <Zahl>"]) return end
    amount = math.floor(amount)
    r.pendingBid = amount
    if r.master == me() then
        local ok, text = self:PlaceBid(me(), amount)
        self:OnRemoteAck(r.id, ok, text)
    else
        send(("BID\t%s\t%d"):format(r.id, amount), r.master)
        r.status = L["Gebot gesendet …"]
        if BB.AuctionUI then BB.AuctionUI:RefreshBidder() end
    end
end

function A:SendPass()
    local r = self.remote
    if not r or r.ended then BB:Print(L["Gerade läuft keine Versteigerung."]) return end
    r.pendingBid = false
    if r.master == me() then
        local ok, text = self:PlacePass(me())
        self:OnRemoteAck(r.id, ok, text)
        r.myBid = nil
    else
        send("PASS\t" .. r.id, r.master)
        r.myBid = nil
    end
end

----------------------------------------------------------------------
-- Nachrichten
----------------------------------------------------------------------

function A:OnAddonMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or isSecret(msg) or isSecret(sender) then return end
    sender = BB:FullName(sender)
    if not sender then return end
    local cmd, a1, a2, a3, a4, a5, a6 = strsplit("\t", msg)

    if cmd == "START" then
        if isOfficer(sender) then self:OnRemoteStart(sender, a1, a2, a3, a4, a5, a6) end
    elseif cmd == "POINTS" then
        if self.remote and self.remote.id == a1 and self.remote.master == sender then
            self.remote.points = tonumber(a2)
            if BB.AuctionUI then BB.AuctionUI:RefreshBidder() end
        end
    elseif cmd == "HIGH" then
        if self.remote and self.remote.master == sender then self:OnRemoteHigh(a1, a2, a3) end
    elseif cmd == "EXTEND" then
        if self.remote and self.remote.master == sender then self:OnRemoteExtend(a1, a2) end
    elseif cmd == "ACK" then
        if self.remote and self.remote.master == sender then self:OnRemoteAck(a1, a2 == "1", a3) end
    elseif cmd == "END" then
        if self.remote and self.remote.master == sender then self:OnRemoteEnd(a1, a2, tonumber(a3) or 0) end
    elseif cmd == "CANCEL" then
        if self.remote and self.remote.master == sender then self:OnRemoteCancel(a1) end
    elseif cmd == "BID" or cmd == "PASS" then
        local c = self.current
        if not c or c.id ~= a1 or sender == me() then return end
        local ok, text
        if cmd == "BID" then ok, text = self:PlaceBid(sender, a2) else ok, text = self:PlacePass(sender) end
        send(("ACK\t%s\t%s\t%s"):format(a1, ok and "1" or "0", text or ""), sender)
    end
end

function A:OnWhisper(text, sender)
    local c = self.current
    if not c or not BB.db.settings.whisperBids then return end
    if isSecret(text) or isSecret(sender) then return end
    sender = BB:FullName(sender)
    local lower = text:lower()
    local amount = lower:match("^%s*(%d+)%s*$")
    local ok, reply
    if amount then
        ok, reply = self:PlaceBid(sender, amount)
    elseif lower:match("^%s*pass") then
        ok, reply = self:PlacePass(sender)
    else
        return
    end
    whisper(reply, sender)
end

----------------------------------------------------------------------
-- Test (allein spielbar)
----------------------------------------------------------------------

function A:RunTest()
    if IsInGroup() then BB:Print(L["Die Probe-Versteigerung funktioniert nur allein (ohne Gruppe)."]) return end
    local link = L["|cffa335ee|Hitem:19019::::::::60:::::|h[Testgegenstand]|h|r"]
    BB:GetPlayer(me(), select(2, UnitClass("player")))
    self:Start(link)
    if self.current then
        -- Zwei erfundene Mitbieter, damit die Rangliste etwas zeigt
        local realm = GetNormalizedRealmName() or "Realm"
        local p1 = BB:GetPlayer("Testkrieger-" .. realm, "WARRIOR")
        local p2 = BB:GetPlayer("Testmagierin-" .. realm, "MAGE")
        if p1.points < 30 then p1.points = 30 end
        if p2.points < 30 then p2.points = 30 end
        self.current.bids["Testkrieger-" .. realm] = 12
        self.current.bids["Testmagierin-" .. realm] = 18
        BB:Print(L["Probe läuft: Biete im Fenster mit. Die Testspieler kannst du danach im Punkte-Reiter sehen."])
    end
end

----------------------------------------------------------------------
-- Ereignisse
----------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        end
        ev:RegisterEvent("CHAT_MSG_ADDON")
        ev:RegisterEvent("CHAT_MSG_WHISPER")
    elseif event == "CHAT_MSG_ADDON" then
        A:OnAddonMessage(...)
    elseif event == "CHAT_MSG_WHISPER" then
        local text, sender = ...
        A:OnWhisper(text, sender)
    end
end)

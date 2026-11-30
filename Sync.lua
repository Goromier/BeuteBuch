-- BeuteBuch – Synchronisierung
-- Eine Person "führt" das BeuteBuch (Standard: der Raidleiter, oder wer /bb leiten nutzt).
-- Alle anderen mit BeuteBuch erhalten automatisch eine schreibgeschützte Kopie.
--
-- Protokoll (Addon-Nachrichten, Felder mit Tab getrennt, jede Nachricht beginnt mit "<op> <dataId> <version>"):
--   AUTH  ich führe das Buch (explicit 0/1)          WHO   wer führt?
--   REQ   bitte schick mir den Stand (full 0/1)      F1/F9 Beginn/Ende eines Vollabgleichs
--   P     Punktestände (mehrere Spieler gepackt)     L     Loot-Eintrag      X  Loot gelöscht
--   B     Boss-Kill                                  D     Boss-Drop
--   R     Raidabend (Name, Notiz)                    A     Raid-Statistik pro Spieler (gepackt)
--   M     Metadaten (letzter Punkteverfall)
-- Gilde (Kanal GUILD):
--   GHELLO  mein Gilden-Stand (dataId, version, guildData 0/1)    GHAVE  ich habe einen neueren Stand für dich
-- Sonstiges: VER / VERR  Addon-Versionsabfrage

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local S = {}
BB.Sync = S

local PREFIX = "BeuteBuchS"
local MAX_LEN = 250
local RECENT_LOOT = 80          -- so viele Loot-Einträge schickt ein normaler Vollabgleich mit
local isSecret = BB.isSecret

S.authority = nil   -- "Name-Realm" der führenden Person (nil = allein / niemand)
S.explicit = false  -- wurde die Führung per /bb leiten übernommen?
S.queue = {}
S.dirtyPlayers, S.dirtyLoot, S.dirtyBosses, S.deleted, S.dirtyRaids = {}, {}, {}, {}, {}
S.dirtyMeta = false
S.guildSeen = {}      -- Gildenmitglieder, von denen wir auf dem Gildenkanal gehört haben
S.guildOffers = nil   -- gesammelte GHAVE-Antworten
S.guildWarned = {}

----------------------------------------------------------------------
-- Hilfen
----------------------------------------------------------------------

local function me() return BB:FullName(UnitName("player")) end

local function db() return BB.db.sync end

local function randomId()
    local chars = "abcdefghijkmnpqrstuvwxyz23456789"
    local t = {}
    for i = 1, 6 do
        local n = math.random(1, #chars)
        t[i] = chars:sub(n, n)
    end
    return table.concat(t)
end

local function groupChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local function isOfficer(fullName)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name, rank = GetRaidRosterInfo(i)
            if name and not isSecret(name) and BB:FullName(name) == fullName then return (rank or 0) >= 1 end
        end
        return false
    end
    if fullName == me() then return UnitIsGroupLeader("player") end
    return UnitIsGroupLeader(BB:Short(fullName)) and true or false
end

local function amLeader()
    return IsInGroup() and UnitIsGroupLeader("player")
end

function S:Init()
    local d = db()
    if not d.dataId then d.dataId = randomId() end
    d.version = d.version or 0
    d.counter = d.counter or 0
    d.backups = d.backups or {}
    for _, e in ipairs(BB.db.loot) do
        if not e.uid then e.uid = self:NewUid() end
    end
    for _, r in ipairs(BB.db.raids) do
        for i, b in ipairs(r.bosses) do b.index = i end
        if not r.stats then self:BuildRaidStats(r) end
    end
end

-- Für Raids aus älteren Versionen: Statistik aus Boss-Kills und Loot nachträglich berechnen
function S:BuildRaidStats(raid)
    local s = BB.db.settings
    raid.stats = {}
    local function st(name)
        raid.stats[name] = raid.stats[name] or { bosses = 0, earned = 0, spent = 0, items = 0 }
        return raid.stats[name]
    end
    for _, boss in ipairs(raid.bosses) do
        local pts = boss.points or ((s.autoBossPoints and s.bossPoints) or 0)
        for _, name in ipairs(boss.members or {}) do
            local t = st(name)
            t.bosses = t.bosses + 1
            t.earned = t.earned + pts
        end
    end
    for _, e in ipairs(BB.db.loot) do
        if e.raidId == raid.id and e.player then
            local t = st(e.player)
            t.items = t.items + 1
            t.spent = t.spent + (e.cost or 0)
        end
    end
end

function S:NewUid()
    local d = db()
    d.counter = (d.counter or 0) + 1
    return d.dataId .. "-" .. d.counter
end

----------------------------------------------------------------------
-- Rolle
----------------------------------------------------------------------

function S:IsAuthority()
    return self.authority == me()
end

-- Mitspieler mit Kopie: jemand anderes führt und ist noch in der Gruppe
function S:IsFollower()
    if not IsInGroup() or not self.authority or self.authority == me() then return false end
    return BB:RosterSet()[self.authority] ~= nil
end

local function isGuildOfficer()
    if C_GuildInfo and C_GuildInfo.CanEditOfficerNote then return C_GuildInfo.CanEditOfficerNote() and true or false end
    if CanEditOfficerNote then return CanEditOfficerNote() and true or false end
    return false
end
S.IsGuildOfficer = isGuildOfficer

-- Gildenmodus eingeschaltet und in einer Gilde?
function S:GuildActive()
    return BB.db.settings.guildSync and IsInGuild() and true or false
end

-- Ist mein Datenstand das gemeinsame Gilden-BeuteBuch?
function S:IsGuildBook()
    return self:GuildActive() and db().guildData and true or false
end

function S:StatusText()
    local d = db()
    if not IsInGroup() then
        if self:IsGuildBook() then return (L["|cff40c0ffGilden-Buch|r · v%d"]):format(d.version) end
        if self:GuildActive() then return (L["Gilde: sucht Gilden-Buch … · v%d"]):format(d.version) end
        return (L["allein · v%d"]):format(d.version)
    end
    if self:IsAuthority() then return (L["|cff40ff40du führst|r · v%d"]):format(d.version) end
    if self:IsFollower() then
        local busy = self.receivingFull and L[" · lädt …"] or ""
        return (L["Kopie von %s · v%d%s"]):format(BB:Short(self.authority), d.version, busy)
    end
    return (L["niemand führt · v%d"]):format(d.version)
end

function S:Claim(explicit)
    if IsInGroup() and not isOfficer(me()) then
        BB:Print(L["Nur Raidleiter oder Assistenten können das BeuteBuch führen."])
        return
    end
    self.authority = me()
    self.explicit = explicit and true or false
    self:Send(("AUTH\t%s\t%d\t%d"):format(db().dataId, db().version, self.explicit and 1 or 0))
    BB:Print(L["Du führst jetzt das BeuteBuch. Alle mit BeuteBuch erhalten deinen Stand."])
    C_Timer.After(3, function() BB:CheckDecay() end)
    BB:Refresh()
end

function S:OnRosterChanged()
    if not IsInGroup() then
        if self.authority and self.authority ~= me() and not self:IsGuildBook() then
            BB:Print(L["Gruppe verlassen – du arbeitest wieder mit deiner eigenen Liste."])
        end
        local wasInGroup = self.authority ~= nil
        self.authority, self.explicit = nil, false
        if wasInGroup then C_Timer.After(5, function() S:GuildHello() end) end
        BB:Refresh()
        return
    end
    -- Führende Person nicht mehr da?
    if self.authority and not BB:RosterSet()[self.authority] then
        BB:Print((L["%s hat die Gruppe verlassen."]):format(BB:Short(self.authority)))
        self.authority, self.explicit = nil, false
    end
    if not self.authority and not self.whoPending then
        self.whoPending = true
        self:Send("WHO\t" .. db().dataId .. "\t" .. db().version)
        -- Kurz auf eine Antwort warten; meldet sich niemand, übernimmt der Raidleiter automatisch.
        C_Timer.After(3, function()
            S.whoPending = nil
            if IsInGroup() and not S.authority and amLeader() then S:Claim(false) end
        end)
    end
    BB:Refresh()
end

----------------------------------------------------------------------
-- Sende-Warteschlange (WoW drosselt Addon-Nachrichten)
----------------------------------------------------------------------

function S:Send(msg, target)
    if #msg > 255 then return end
    self.queue[#self.queue + 1] = { msg = msg, target = target, tries = 0 }
    if not self.pumping then
        self.pumping = true
        C_Timer.After(0, function() S:Pump() end)
    end
end

function S:Pump()
    local item = self.queue[1]
    if not item then self.pumping = false return end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then wipe(self.queue); self.pumping = false return end

    local channel, target
    if item.target == "GUILD" then
        channel = IsInGuild() and "GUILD" or nil
    elseif item.target then
        channel, target = "WHISPER", item.target
    else
        channel = groupChannel()
    end
    if not channel then table.remove(self.queue, 1); C_Timer.After(0, function() S:Pump() end) return end

    local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, item.msg, channel, target)
    local failed = (not ok) or res == false or (type(res) == "number" and res ~= 0)
    if failed and item.tries < 8 then
        item.tries = item.tries + 1
        C_Timer.After(1.5, function() S:Pump() end) -- gedrosselt: kurz warten und erneut versuchen
        return
    end
    table.remove(self.queue, 1)
    C_Timer.After(0.25, function() S:Pump() end)
end

----------------------------------------------------------------------
-- Änderungen sammeln und senden (nur wer führt bzw. allein spielt)
----------------------------------------------------------------------

function S:MarkPlayer(name) if name then self.dirtyPlayers[name] = true; self:ScheduleFlush() end end
function S:MarkLoot(entry) if entry then self.dirtyLoot[entry] = true; self:ScheduleFlush() end end
function S:MarkBoss(raid, boss) if raid and boss then self.dirtyBosses[boss] = raid; self:ScheduleFlush() end end
function S:MarkRaid(raid) if raid then self.dirtyRaids[raid] = true; self:ScheduleFlush() end end
function S:MarkMeta() self.dirtyMeta = true; self:ScheduleFlush() end
function S:MarkDeleted(uid) if uid then self.deleted[#self.deleted + 1] = uid; self:ScheduleFlush() end end

function S:ScheduleFlush()
    if self.flushPending then return end
    self.flushPending = true
    C_Timer.After(1, function() S.flushPending = nil; S:Flush() end)
end

local function playerRecord(name, p)
    return table.concat({ name, p.points or 0, p.items or 0, p.bosses or 0, p.class or "", p.lastItem or 0 }, ",")
end

-- Packt mehrere Spieler in möglichst wenige Nachrichten
function S:SendPlayers(names, d, version, target)
    local head = ("P\t%s\t%d"):format(d, version)
    local parts, len = {}, #head
    for _, name in ipairs(names) do
        local p = BB.db.players[name]
        if p then
            local rec = playerRecord(name, p)
            if len + #rec + 1 > MAX_LEN and #parts > 0 then
                self:Send(head .. "\t" .. table.concat(parts, "\t"), target)
                parts, len = {}, #head
            end
            parts[#parts + 1] = rec
            len = len + #rec + 1
        end
    end
    if #parts > 0 then self:Send(head .. "\t" .. table.concat(parts, "\t"), target) end
end

function S:SendLoot(e, d, version, target)
    self:Send(table.concat({ "L", d, version, e.uid, e.time, e.raidId or 0, e.boss or "", e.player,
        e.class or "", e.cost or 0, e.zone or "", e.link }, "\t"), target)
end

function S:SendBoss(raid, boss, d, version, target)
    self:Send(table.concat({ "B", d, version, raid.id, boss.index or 0, raid.zone or "", raid.start or 0,
        boss.name or "?", boss.time or 0, boss.encounterID or 0, boss.memberCount or #(boss.members or {}), boss.points or 0 }, "\t"), target)
    for i, drop in ipairs(boss.drops or {}) do
        self:Send(table.concat({ "D", d, version, raid.id, boss.index or 0, i, drop.link }, "\t"), target)
    end
end

function S:SendRaid(raid, d, version, target)
    self:Send(table.concat({ "R", d, version, raid.id, raid.start or 0, raid.zone or "", raid.name or "", raid.note or "" }, "\t"), target)
    local head = ("A\t%s\t%d\t%d"):format(d, version, raid.id)
    local parts, len = {}, #head
    local names = {}
    for name in pairs(raid.stats or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local t = raid.stats[name]
        local rec = table.concat({ name, t.bosses or 0, t.earned or 0, t.spent or 0, t.items or 0 }, ",")
        if len + #rec + 1 > MAX_LEN and #parts > 0 then
            self:Send(head .. "\t" .. table.concat(parts, "\t"), target)
            parts, len = {}, #head
        end
        parts[#parts + 1] = rec
        len = len + #rec + 1
    end
    if #parts > 0 then self:Send(head .. "\t" .. table.concat(parts, "\t"), target) end
end

function S:SendMeta(d, version, target)
    self:Send(("M\t%s\t%d\t%d"):format(d, version, db().decayLast or 0), target)
end

function S:Flush()
    if self:IsFollower() then
        wipe(self.dirtyPlayers); wipe(self.dirtyLoot); wipe(self.dirtyBosses); wipe(self.deleted); wipe(self.dirtyRaids)
        self.dirtyMeta = false
        return
    end
    local d = db()
    if not (next(self.dirtyPlayers) or next(self.dirtyLoot) or next(self.dirtyBosses) or next(self.dirtyRaids)
        or #self.deleted > 0 or self.dirtyMeta) then return end
    d.version = d.version + 1

    -- Empfänger: die Gruppe (wenn ich führe) und/oder die Gilde (wenn mein Stand das Gilden-Buch ist)
    local targets = {}
    if IsInGroup() and self:IsAuthority() then targets[#targets + 1] = "GROUP" end
    if self:IsGuildBook() then targets[#targets + 1] = "GUILD" end

    local names = {}
    for name in pairs(self.dirtyPlayers) do names[#names + 1] = name end
    table.sort(names)
    for _, t in ipairs(targets) do
        local tg = (t == "GUILD") and "GUILD" or nil
        if self.dirtyMeta then self:SendMeta(d.dataId, d.version, tg) end
        for raid in pairs(self.dirtyRaids) do self:SendRaid(raid, d.dataId, d.version, tg) end
        for boss, raid in pairs(self.dirtyBosses) do self:SendBoss(raid, boss, d.dataId, d.version, tg) end
        for entry in pairs(self.dirtyLoot) do self:SendLoot(entry, d.dataId, d.version, tg) end
        for _, uid in ipairs(self.deleted) do self:Send(("X\t%s\t%d\t%s"):format(d.dataId, d.version, uid), tg) end
        self:SendPlayers(names, d.dataId, d.version, tg)
    end
    wipe(self.dirtyPlayers); wipe(self.dirtyLoot); wipe(self.dirtyBosses); wipe(self.deleted); wipe(self.dirtyRaids)
    self.dirtyMeta = false
    BB:Refresh()
end

function S:OnReset()
    local d = db()
    d.dataId = randomId()
    d.version = 0
    d.counter = 0
    d.decayLast = nil
    if d.guildData then
        d.guildData = false
        BB:Print(L["Hinweis: Dein Stand ist nicht mehr das Gilden-Buch. Ein Offizier kann mit /bb gilde start ein neues anlegen."])
    end
    if IsInGroup() and self:IsAuthority() then
        self:Send(("AUTH\t%s\t%d\t%d"):format(d.dataId, d.version, self.explicit and 1 or 0))
    end
end

----------------------------------------------------------------------
-- Vollabgleich (führende Person -> eine Person)
----------------------------------------------------------------------

function S:SendFull(target, full)
    local d = db()
    local dataId, version = d.dataId, d.version
    self:Send(("F1\t%s\t%d\t%d"):format(dataId, version, full and 1 or 0), target)
    self:SendMeta(dataId, version, target)

    -- 1. Punktestände zuerst (das Wichtigste)
    local names = {}
    for name in pairs(BB.db.players) do names[#names + 1] = name end
    table.sort(names)
    self:SendPlayers(names, dataId, version, target)

    -- 2. Loot (normal nur die letzten Einträge, mit "voll" alles)
    local loot = BB.db.loot
    local first = full and 1 or math.max(1, #loot - RECENT_LOOT + 1)
    local raidsNeeded = {}
    for i = first, #loot do
        self:SendLoot(loot[i], dataId, version, target)
        raidsNeeded[loot[i].raidId or 0] = true
    end

    -- 3. Boss-Kills der betroffenen Raids (plus des letzten Raids)
    local raids = BB.db.raids
    if raids[#raids] then raidsNeeded[raids[#raids].id] = true end
    for _, raid in ipairs(raids) do
        if full or raidsNeeded[raid.id] then
            self:SendRaid(raid, dataId, version, target)
            for _, boss in ipairs(raid.bosses) do self:SendBoss(raid, boss, dataId, version, target) end
        end
    end
    self:Send(("F9\t%s\t%d"):format(dataId, version), target)
end

function S:RequestFull(full)
    if not self:IsFollower() then
        if self:IsAuthority() then BB:Print(L["Du führst das BeuteBuch selbst – dein Stand ist maßgeblich."])
        else BB:Print(L["Niemand in der Gruppe führt gerade ein BeuteBuch."]) end
        return
    end
    if self.reqPending then return end
    self.reqPending = true
    C_Timer.After(10, function() S.reqPending = nil end)
    self:Send(("REQ\t%s\t%d\t%d"):format(db().dataId, db().version, full and 1 or 0), self.authority)
    BB:Print((L["Fordere den Stand von %s an%s …"]):format(BB:Short(self.authority), full and L[" (kompletter Verlauf – das kann etwas dauern)"] or ""))
end

----------------------------------------------------------------------
-- Empfangen (Mitspieler)
----------------------------------------------------------------------

local function findRaid(id)
    for _, r in ipairs(BB.db.raids) do if r.id == id then return r end end
end

local function getRaid(id, zone, start)
    local r = findRaid(id)
    if not r then
        r = { id = id, zone = zone, start = start, lastActivity = start, bosses = {} }
        table.insert(BB.db.raids, r)
        table.sort(BB.db.raids, function(a, b) return a.id < b.id end)
    end
    if zone and zone ~= "" then r.zone = zone end
    return r
end

function S:ApplyPlayers(fields)
    for i = 4, #fields do
        local name, points, items, bosses, class, lastItem = strsplit(",", fields[i])
        if name and name ~= "" then
            local p = BB.db.players[name] or {}
            p.points, p.items, p.bosses = tonumber(points) or 0, tonumber(items) or 0, tonumber(bosses) or 0
            p.lastItem = tonumber(lastItem) or 0
            if class and class ~= "" then p.class = class end
            BB.db.players[name] = p
            if self.fullSeen then self.fullSeen[name] = true end
        end
    end
end

function S:ApplyLoot(f)
    local uid = f[4]
    local entry
    for _, e in ipairs(BB.db.loot) do if e.uid == uid then entry = e break end end
    local isNew = not entry
    entry = entry or { uid = uid }
    entry.time, entry.raidId, entry.boss = tonumber(f[5]) or 0, tonumber(f[6]) or 0, f[7]
    entry.player, entry.class, entry.cost = f[8], (f[9] ~= "" and f[9] or nil), tonumber(f[10]) or 0
    entry.zone = f[11]
    entry.link = table.concat(f, "\t", 12)
    entry.itemID = BB:ItemIDFromLink(entry.link)
    if isNew then
        local loot = BB.db.loot
        loot[#loot + 1] = entry
        if #loot > 1 and loot[#loot - 1].time > entry.time then
            table.sort(loot, function(a, b) return a.time < b.time end)
        end
    end
end

function S:ApplyDelete(uid)
    for i, e in ipairs(BB.db.loot) do
        if e.uid == uid then table.remove(BB.db.loot, i) return end
    end
end

function S:ApplyBoss(f)
    local raid = getRaid(tonumber(f[4]) or 0, f[6], tonumber(f[7]) or 0)
    local idx = tonumber(f[5]) or (#raid.bosses + 1)
    local boss = raid.bosses[idx] or { drops = {}, members = {} }
    boss.index, boss.name, boss.time = idx, f[8], tonumber(f[9]) or 0
    boss.encounterID, boss.memberCount = tonumber(f[10]), tonumber(f[11]) or 0
    boss.points = tonumber(f[12]) or boss.points
    raid.bosses[idx] = boss
    -- Lücken vermeiden (falls Bosse in anderer Reihenfolge ankommen)
    for i = 1, idx do
        if not raid.bosses[i] then raid.bosses[i] = { index = i, name = "?", time = boss.time, drops = {}, members = {}, memberCount = 0 } end
    end
    raid.lastActivity = math.max(raid.lastActivity or 0, boss.time)
end

function S:ApplyRaid(f)
    local raid = getRaid(tonumber(f[4]) or 0, f[6], tonumber(f[5]) or 0)
    raid.start = tonumber(f[5]) or raid.start
    raid.name = (f[7] and f[7] ~= "") and f[7] or nil
    raid.note = (f[8] and f[8] ~= "") and f[8] or nil
end

function S:ApplyRaidStats(f)
    local raid = findRaid(tonumber(f[4]) or 0)
    if not raid then return end
    raid.stats = raid.stats or {}
    for i = 5, #f do
        local name, bosses, earned, spent, items = strsplit(",", f[i])
        if name and name ~= "" then
            raid.stats[name] = { bosses = tonumber(bosses) or 0, earned = tonumber(earned) or 0,
                spent = tonumber(spent) or 0, items = tonumber(items) or 0 }
        end
    end
end

function S:ApplyDrop(f)
    local raid = findRaid(tonumber(f[4]) or 0)
    if not raid then return end
    local boss = raid.bosses[tonumber(f[5]) or 0]
    if not boss then return end
    local i = tonumber(f[6]) or (#boss.drops + 1)
    local link = table.concat(f, "\t", 7)
    boss.drops[i] = { itemID = BB:ItemIDFromLink(link), link = link }
end

function S:BeginFull(dataId, version)
    local d = db()
    if d.dataId ~= dataId then
        -- Anderer Datenstand (z. B. andere Gilde/anderer Leiter): eigene Daten sichern, dann ersetzen
        if #BB.db.loot > 0 or next(BB.db.players) then
            d.backups[d.dataId] = { players = BB.db.players, loot = BB.db.loot, raids = BB.db.raids, time = time() }
            BB:Print(L["Deine bisherige eigene Liste wurde gesichert und durch den übernommenen Stand ersetzt."])
        end
        BB.db.players, BB.db.loot, BB.db.raids = {}, {}, {}
        d.dataId = dataId
    end
    self.receivingFull = { dataId = dataId, version = version, started = GetTime(), source = self.fullSender }
    self.fullSeen = {}
    C_Timer.After(300, function() if S.receivingFull and S.receivingFull.started and GetTime() - S.receivingFull.started >= 299 then S.receivingFull = nil end end)
end

function S:EndFull(dataId, version)
    local d = db()
    if not self.receivingFull or self.receivingFull.dataId ~= dataId then return end
    -- Spieler, die beim Leiter nicht (mehr) existieren, entfernen
    for name in pairs(BB.db.players) do
        if not self.fullSeen[name] then BB.db.players[name] = nil end
    end
    d.version = version
    local source = self.receivingFull.source or self.authority or "?"
    self.receivingFull, self.fullSeen = nil, nil
    if self.guildSource and source == self.guildSource then
        d.guildData = true
        self.guildSource = nil
        BB:Print((L["Gilden-BeuteBuch von %s übernommen (v%d)."]):format(BB:Short(source), version))
        C_Timer.After(3, function() BB:CheckDecay() end)
    else
        BB:Print((L["Stand von %s übernommen (v%d)."]):format(BB:Short(source), version))
    end
end

function S:ScheduleRefresh()
    if self.refreshPending then return end
    self.refreshPending = true
    C_Timer.After(0.5, function() S.refreshPending = nil; BB:Refresh() end)
end

function S:OnMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or isSecret(msg) or isSecret(sender) then return end
    sender = BB:FullName(sender)
    if not sender or sender == me() then return end
    local f = { strsplit("\t", msg) }
    local op, dataId, version = f[1], f[2], tonumber(f[3]) or 0
    local d = db()

    if op == "WHO" then
        if self:IsAuthority() then
            self:Send(("AUTH\t%s\t%d\t%d"):format(d.dataId, d.version, self.explicit and 1 or 0))
        end
        return
    elseif op == "AUTH" then
        if not isOfficer(sender) then return end
        local explicit = f[4] == "1"
        if self:IsAuthority() then
            -- Zwei Führende: eine ausdrückliche Übernahme gewinnt, sonst der Raidleiter
            local senderIsLeader = IsInRaid() and isOfficer(sender) and UnitIsGroupLeader(BB:Short(sender))
            if not (explicit or (not self.explicit and senderIsLeader)) then
                self:Send(("AUTH\t%s\t%d\t%d"):format(d.dataId, d.version, self.explicit and 1 or 0))
                return
            end
            if dataId == d.dataId and d.version > version then
                BB:Print((L["Achtung: Dein Stand (v%d) ist neuer als der von %s (v%d)."]):format(d.version, BB:Short(sender), version))
            end
        end
        local changed = self.authority ~= sender
        self.authority, self.explicit = sender, false
        if changed then BB:Print((L["%s führt das BeuteBuch – du siehst ab jetzt dessen Stand."]):format(BB:Short(sender))) end
        if dataId ~= d.dataId or version ~= d.version then
            self.reqPending = nil
            self:RequestFull(false)
        end
        BB:Refresh()
        return
    elseif op == "REQ" then
        local guildMember = self.guildSeen[sender]
            or (C_GuildInfo and C_GuildInfo.MemberExistsByName and C_GuildInfo.MemberExistsByName(BB:Short(sender)))
        if self:IsAuthority() or (self:IsGuildBook() and guildMember) then
            self:SendFull(sender, f[4] == "1")
        end
        return
    elseif op == "GHELLO" then
        if channel == "GUILD" then self:OnGuildHello(sender, dataId, version, f[4] == "1") end
        return
    elseif op == "GHAVE" then
        self:OnGuildHave(sender, dataId, version)
        return
    elseif op == "VER" then
        self:Send("VERR\t" .. (BB.VERSION or "?"), sender)
        return
    elseif op == "VERR" then
        if self.verReplies then self.verReplies[sender] = f[2] or "?" end
        return
    end

    -- Datennachrichten annehmen von: der führenden Person in der Gruppe,
    -- oder (Gildenmodus) vom Gildenkanal bzw. von dem Mitglied, von dem wir das Gilden-Buch angefordert haben.
    local fromAuthority = (sender == self.authority) and channel ~= "GUILD"
    local fromGuildSource = self:GuildActive() and self.guildSource == sender and channel == "WHISPER"
    local fromGuildChannel = channel == "GUILD" and self:IsGuildBook() and not self:IsFollower()
    if not (fromAuthority or fromGuildSource or fromGuildChannel) then return end

    if op == "F1" then
        if fromGuildChannel then return end
        self.fullSender = sender
        self:BeginFull(dataId, version)
        return
    elseif op == "F9" then
        self:EndFull(dataId, version)
        self:ScheduleRefresh()
        return
    end

    if dataId ~= d.dataId then
        if fromAuthority and not self.receivingFull then self:RequestFull(false) end
        return
    end
    -- Live-Updates der Gilde: nur annehmen, wenn sie zu unserem Stand passen
    if fromGuildChannel and version < d.version then return end

    if op == "P" then self:ApplyPlayers(f)
    elseif op == "L" then self:ApplyLoot(f)
    elseif op == "X" then self:ApplyDelete(f[4])
    elseif op == "B" then self:ApplyBoss(f)
    elseif op == "D" then self:ApplyDrop(f)
    elseif op == "R" then self:ApplyRaid(f)
    elseif op == "A" then self:ApplyRaidStats(f)
    elseif op == "M" then d.decayLast = (tonumber(f[4]) or 0) > 0 and tonumber(f[4]) or d.decayLast
    end

    if not self.receivingFull then
        if version > d.version + 1 then
            -- Nachrichten verpasst
            if fromAuthority then self:RequestFull(false) else self:GuildHello() end
        elseif version > d.version then
            d.version = version
        end
    end
    self:ScheduleRefresh()
end

----------------------------------------------------------------------
-- Gilden-Synchronisierung
----------------------------------------------------------------------

function S:GuildHello()
    if not self:GuildActive() then return end
    local d = db()
    self:Send(("GHELLO\t%s\t%d\t%d"):format(d.dataId, d.version, d.guildData and 1 or 0), "GUILD")
end

local function replyHave(target)
    C_Timer.After(math.random() * 2, function()
        local d = db()
        S:Send(("GHAVE\t%s\t%d"):format(d.dataId, d.version), target)
    end)
end

function S:OnGuildHello(sender, dataId, version, theirGuildData)
    self.guildSeen[sender] = true
    if not self:IsGuildBook() then return end
    local d = db()
    if theirGuildData and dataId == d.dataId then
        if version > d.version then
            self:GuildRequestFrom(sender, false)   -- ich bin hinterher
        elseif version < d.version then
            replyHave(sender)                      -- der andere ist hinterher
        end
    elseif theirGuildData then
        if not self.guildWarned[sender] then
            self.guildWarned[sender] = true
            BB:Print((L["Achtung: %s nutzt ein anderes Gilden-BeuteBuch. Es sollte nur eins geben."]):format(BB:Short(sender)))
        end
    else
        replyHave(sender)                          -- Neuling: bekommt das Gilden-Buch
    end
end

function S:OnGuildHave(sender, dataId, version)
    if not self:GuildActive() then return end
    self.guildSeen[sender] = true
    self.guildOffers = self.guildOffers or {}
    table.insert(self.guildOffers, { name = sender, dataId = dataId, version = version })
    if self.guildOfferTimer then return end
    self.guildOfferTimer = true
    C_Timer.After(3, function()
        S.guildOfferTimer = nil
        local offers = S.guildOffers or {}
        S.guildOffers = nil
        local d = db()
        local best
        for _, o in ipairs(offers) do
            if not best or o.version > best.version then best = o end
        end
        if not best then return end
        if not d.guildData then
            S:GuildRequestFrom(best.name, true)
        elseif best.dataId == d.dataId and best.version > d.version then
            S:GuildRequestFrom(best.name, false)
        end
    end)
end

function S:GuildRequestFrom(name, full)
    if self.receivingFull or self:IsFollower() then return end
    if self.guildSource and self.guildSourceTime and GetTime() - self.guildSourceTime < 60 then return end
    local d = db()
    self.guildSource, self.guildSourceTime = name, GetTime()
    self:Send(("REQ\t%s\t%d\t%d"):format(d.dataId, d.version, full and 1 or 0), name)
    BB:Print((L["Hole das Gilden-BeuteBuch von %s …"]):format(BB:Short(name)))
end

function S:GuildStart()
    if not IsInGuild() then BB:Print(L["Du bist in keiner Gilde."]) return end
    if not isGuildOfficer() then BB:Print(L["Nur Offiziere (mit Recht auf Offiziersnotizen) können ein Gilden-BeuteBuch anlegen."]) return end
    BB.db.settings.guildSync = true
    db().guildData = true
    self:GuildHello()
    BB:Print(L["Dein BeuteBuch ist jetzt das Gilden-BeuteBuch. Alle Gildenmitglieder mit eingeschalteter Gilden-Synchronisierung übernehmen es."])
    BB:Refresh()
end

function S:SetGuildSync(on)
    BB.db.settings.guildSync = on and true or false
    if on then
        if not IsInGuild() then BB:Print(L["Gilden-Synchronisierung an – wirkt, sobald du in einer Gilde bist."]) return end
        BB:Print(L["Gilden-Synchronisierung an. Suche das Gilden-BeuteBuch …"])
        self:GuildHello()
        C_Timer.After(6, function()
            if S:GuildActive() and not db().guildData and not S.receivingFull and not S.guildSource then
                BB:Print(L["Kein Gilden-BeuteBuch gefunden (oder niemand mit BeuteBuch online). Ein Offizier kann mit /bb gilde start eins anlegen."])
            end
        end)
    else
        BB:Print(L["Gilden-Synchronisierung aus."])
    end
    BB:Refresh()
end

function S:GuildStatus()
    if not IsInGuild() then BB:Print(L["Du bist in keiner Gilde."]) return end
    if not self:GuildActive() then BB:Print(L["Gilden-Synchronisierung ist aus. Einschalten: /bb gilde an"]) return end
    local d = db()
    if d.guildData then
        BB:Print((L["Gilden-BeuteBuch aktiv (v%d). %s"]):format(d.version,
            isGuildOfficer() and L["Du darfst als Offizier auch außerhalb des Raids ändern."] or L["Ändern können außerhalb des Raids nur Offiziere."]))
    else
        BB:Print(L["Gilden-Synchronisierung an, aber noch kein Gilden-Buch übernommen."])
    end
end

----------------------------------------------------------------------
-- Wer hat BeuteBuch?
----------------------------------------------------------------------

function S:CheckVersions()
    if not IsInGroup() then BB:Print(L["Die Abfrage funktioniert in einer Gruppe oder einem Schlachtzug."]) return end
    self.verReplies = {}
    self:Send("VER\t" .. (BB.VERSION or "?"))
    BB:Print(L["Frage ab, wer BeuteBuch nutzt …"])
    C_Timer.After(5, function()
        local replies = S.verReplies or {}
        S.verReplies = nil
        local with, without = {}, {}
        for _, m in ipairs(BB:GetRoster()) do
            if m.name == me() then
                with[#with + 1] = BB:Short(m.name) .. " (" .. (BB.VERSION or "?") .. ")"
            elseif replies[m.name] then
                local v = replies[m.name]
                local col = (v == BB.VERSION) and "" or "|cffff8040"
                with[#with + 1] = col .. BB:Short(m.name) .. " (" .. v .. ")|r"
            else
                without[#without + 1] = BB:Short(m.name)
            end
        end
        BB:Print((L["|cff40ff40Mit BeuteBuch (%d):|r %s"]):format(#with, table.concat(with, ", ")))
        if #without > 0 then
            BB:Print((L["|cffff4040Ohne BeuteBuch (%d):|r %s – können per Flüstern bieten."]):format(#without, table.concat(without, ", ")))
        end
    end)
end

----------------------------------------------------------------------
-- Ereignisse
----------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        S:Init()
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        ev:RegisterEvent("CHAT_MSG_ADDON")
        ev:RegisterEvent("GROUP_ROSTER_UPDATE")
        ev:RegisterEvent("PARTY_LEADER_CHANGED")
        C_Timer.After(5, function() S:OnRosterChanged() end)
        C_Timer.After(12, function() S:GuildHello() end)
        C_Timer.NewTicker(900, function() S:GuildHello() end) -- alle 15 Minuten abgleichen
    elseif event == "CHAT_MSG_ADDON" then
        S:OnMessage(...)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" then
        if S.rosterPending then return end
        S.rosterPending = true
        C_Timer.After(1, function() S.rosterPending = nil; S:OnRosterChanged() end)
    end
end)

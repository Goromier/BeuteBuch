-- BeuteBuch – Discord-Server (Hilfe, Bugs & Ideen)
-- /bb discord zeigt den Link zum Kopieren, nach jedem Update kommt einmal ein Hinweis im Chat.

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB

BB.DISCORD = "https://discord.gg/uEaAeNwx8R"

StaticPopupDialogs["BEUTEBUCH_DISCORD"] = {
    text = L["Discord-Server |cff33ccffForever-Addons|r\nHilfe, Bugs & Ideen\n\nLink mit Strg+C kopieren und im Browser öffnen:"],
    button1 = CLOSE or L["Schließen"],
    hasEditBox = true,
    editBoxWidth = 260,
    OnShow = function(self)
        local eb = (self.GetEditBox and self:GetEditBox()) or self.editBox or self.EditBox
        if eb then
            eb:SetText(BB.DISCORD)
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    EditBoxOnTextChanged = function(self, userInput)
        if userInput then
            self:SetText(BB.DISCORD)
            self:HighlightText()
        end
    end,
    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function BB:ShowDiscord()
    self:Print(L["Hilfe, Bugs & Ideen auf Discord: "] .. "|cff7289da" .. self.DISCORD .. "|r")
    StaticPopup_Show("BEUTEBUCH_DISCORD")
end

-- /bb discord
local origSlash = BB.HandleSlash
function BB:HandleSlash(input)
    local cmd = (input or ""):match("^%s*(%S*)")
    if cmd and cmd:lower() == "discord" then
        self:ShowDiscord()
        return
    end
    return origSlash(self, input)
end

-- Zeile in /bb hilfe
local origHelp = BB.ShowHelp
function BB:ShowHelp()
    origHelp(self)
    print("  |cffffd100Community:|r")
    print("  " .. L["/bb discord – Link zu unserem Discord-Server (Hilfe, Bugs & Ideen)"])
end

-- Einmaliger Hinweis im Chat nach jedem Update
function BB:DiscordNotice()
    if not self.db or self.db.discordNotice == self.VERSION then return end
    self.db.discordNotice = self.VERSION
    self:Print(L["Hilfe, Bugs & Ideen auf unserem Discord: "] .. "|cff7289da" .. self.DISCORD .. "|r  (/bb discord)")
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    C_Timer.After(8, function() BB:DiscordNotice() end)
end)

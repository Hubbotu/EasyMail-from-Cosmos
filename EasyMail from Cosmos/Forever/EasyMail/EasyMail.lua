---------------------------------------------------
-- Global vars
---------------------------------------------------
EasyMail = {};

EASYMAIL_ADDONNAME = "EasyMail";

-- wow version
EasyMail.isClassic = (WOW_PROJECT_ID == WOW_PROJECT_CLASSIC);
EasyMail.isMists = (WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC);
-- WoW Forever (1.60.x, interface 16xxx) uses the Retail UI and API
local tocVersion = select(4, GetBuildInfo());
EasyMail.isForever = (tocVersion >= 16000 and tocVersion < 20000);
EasyMail.isRetail = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) or EasyMail.isForever;

-- List length default and constraints
EasyMail.minListLen = 8;
EasyMail.maxListLen = 40;

EasyMail.curListMaxLen = 15;
EasyMail.buttonHeight = 16;

-- Default addressee width
EasyMail.addrWidth = 0;

-- Clear list dialog
StaticPopupDialogs["EASYMAIL_CLEARLIST"] = {
    text = EASYMAIL_CLEARQUESTION,
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        EasyMail.ClearList();
    end,
    timeout = 0,
    showAlert = 1,
    exclusive = 1,
    hideOnEscape = 1
};

StaticPopupDialogs["EASYMAIL_DELETENAME"] = {
    text = "temp",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        EasyMail.DeleteName();
    end,
    timeout = 0,
    showAlert = 1,
    exclusive = 1,
    hideOnEscape = 1
};

StaticPopupDialogs["EASYMAIL_DELETEMAIL"] = {
    text = EASYMAIL_DELETEQUESTION,
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        EasyMail.ClickDelete();
    end,
    timeout = 0,
    showAlert = 1,
    exclusive = 1,
    hideOnEscape = 1
};

-- Add Name dialog
StaticPopupDialogs["EASYMAIL_ADDNAME"] = {
    text = EASYMAIL_ADDNAMETEXT,
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = 1,
    maxLetters = 12,
    OnAccept = function(self)
        local text = self:GetEditBox():GetText();
        EasyMail.SaveAddressee(text, 2);
    end,
    EditBoxOnEnterPressed = function(self)
        local text = self:GetText();
        EasyMail.SaveAddressee(text, 2);
        self:GetParent():Hide();
    end,
    OnShow = function(self)
        self:GetEditBox():SetFocus();
    end,
    OnHide = function(self)
        EasyMail.FocusChat();
        self:GetEditBox():SetText("");
    end,
    timeout = 0,
    exclusive = 1,
    whileDead = 1,
    hideOnEscape = 1
};

StaticPopupDialogs["EASYMAIL_ADDNAMEMSG"] = {
    text = "temp",
    button1 = OKAY,
    button2 = nil,
    timeout = 0,
    OnAccept = function()
    end,
    OnCancel = function()
    end,
    whileDead = 1,
    hideOnEscape = 1
};

StaticPopupDialogs["EASYMAIL_CLEARHISTORY"] = {
    text = EASYMAIL_CLEARHISTQUESTION,
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        EasyMail.ClearHistory();
    end,
    timeout = 0,
    showAlert = 1,
    exclusive = 1,
    hideOnEscape = 1
};

-- Set up saved variables
EasyMail_SavedVars = {};
-- Create message history saved variable (Lemmoros)
EasyMail_Maillog = {};
-- Lemmoros end
---------------------------------------------------
-- Local vars
---------------------------------------------------

-- Holds the current text from the addressee field as the user types it
local currentAddressee = "";

-- Holds the sorted recently-mailed list
local sortedList = {};

local dropdownTimer = 0;
local isDropdownCounting = false;

-- Holds the complete dropdown list
local fullList = {};
local menuResized = false;

local curPlayer = "";
local curRealm = "";
local curFaction = "";

-- Name to delete from the addressee list
local nameToDel = "";

-- Take all attachments variables
local gettingAtt = false;
local attIndex = 0;
local timeSinceLastAtt = 0;
local attInterval = .5;
local attTimeout = 10;
local attTimer = 0;
local curAtt = nil;

-- Checkbox table
local checkBoxes = {};

-- Get all mail attachment variables
local gettingAll = false;
local curMail = nil;
local deleteCount = 0;

-- Save settings of default inbox
local mailItemX, mailItemY, expireTimeX, expireTimeY, mailItemWidth, subjectWidth;
local inboxTitleText = InboxTitleText;

-- Guild and friends variables
local timeSinceLastGuildQuery = 0;
local guildQueryInterval = 3;
local timeSinceLastFriendQuery = 0;
local friendQueryInterval = 3;
local guildList = {};
local friendList = {};
local topButtonLoc = nil;

-- Mail to delete through right-click
local deleteMail = 0;

local moneySubject = false;
local totalMoney = 0;

local maxTooltipWidth = 40;

-- Money constants
local easyMail_Copper = "";
local easyMail_Silver = "";
local easyMail_Gold = "";

local sendingMail = false;

local mailBoxFull = false;

local function RemoveSpaces(str)
    return gsub(str, " ", "");
end

---------------------------------------------------
-- Mail UI compatibility
-- Retail 12.1.7 replaced several global mail functions with frame
-- methods. Classic clients still use the globals.
---------------------------------------------------
local function UpdateInbox()
    if InboxFrame and InboxFrame.Update then
        InboxFrame:Update();
    elseif InboxFrame_Update then
        InboxFrame_Update();
    end
end

local function UpdateOpenMail()
    if OpenMailFrame and OpenMailFrame.Update then
        OpenMailFrame:Update();
    elseif OpenMail_Update then
        OpenMail_Update();
    end
end

local function DeleteOpenMail()
    if OpenMail_Delete then
        OpenMail_Delete();
    elseif OpenMailDeleteButton then
        OpenMailDeleteButton:Click();
    end
end

function EasyMail.FocusChat()
    if ChatFrameUtil and ChatFrameUtil.FocusActiveWindow then
        ChatFrameUtil.FocusActiveWindow();
    elseif ChatEdit_FocusActiveWindow then
        ChatEdit_FocusActiveWindow();
    end
end

-- history frames (Lemmoros)
EASYMAIL_L_Sowframe_HistoryFrame = CreateFrame("Frame", "EASYMAIL_L_Sowframeort-Frame", UIParent,
    BackdropTemplateMixin and "BackdropTemplate")
EASYMAIL_L_Sowframe_HistoryFrame:SetPoint("CENTER", 0, 0);
EASYMAIL_L_Sowframe_HistoryFrame:SetWidth(450);
EASYMAIL_L_Sowframe_HistoryFrame:SetHeight(535);
EASYMAIL_L_Sowframe_HistoryFrame:SetFrameStrata("DIALOG")
EASYMAIL_L_Sowframe_HistoryFrame:SetBackdrop({
    bgFile = "Interface/AddOns/EasyMail/Images/back.tga",
    tile = false
})

EASYMAIL_L_Sowframe_HistoryFrame:Hide()

local EASYMAIL_L_Sowframe_HistoryFrameboxTitle = EASYMAIL_L_Sowframe_HistoryFrame:CreateFontString(nil, "OVERLAY",
    "GameFontNormalHuge")
EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetPoint("TOP", 0, -15)
EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetSize(400, 40)
EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetTextColor(0.5, 0.3, 0.1, 1)
EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetText(EASYMAIL_L_HistoryTitle)

local EASYMAIL_L_SowframeCloseButton =
    CreateFrame("Button", nil, EASYMAIL_L_Sowframe_HistoryFrame, "UIPanelCloseButton")
if (EasyMail.isRetail) then
    EASYMAIL_L_SowframeCloseButton:SetSize(24, 24)
    EASYMAIL_L_SowframeCloseButton:SetPoint("TOPRIGHT", -5, -5)
else
    EASYMAIL_L_SowframeCloseButton:SetSize(32, 32)
    EASYMAIL_L_SowframeCloseButton:SetPoint("TOPRIGHT", 0, 2)
end
EASYMAIL_L_SowframeCloseButton:SetScript("OnClick", function()
    EASYMAIL_L_Sowframe_HistoryFrame:Hide()
end)

local EASYMAIL_L_Sowframe_scrollFrame = CreateFrame("ScrollFrame", nil, EASYMAIL_L_Sowframe_HistoryFrame,
    "UIPanelScrollFrameTemplate")
EASYMAIL_L_Sowframe_scrollFrame:SetPoint("TOP", -10, -70)
EASYMAIL_L_Sowframe_scrollFrame:SetSize(370, 430)
EASYMAIL_L_Sowframe_scrollFrame:Show()

local EASYMAIL_L_Sowframe_resultframe = CreateFrame("EditBox", nil, EASYMAIL_L_Sowframe_scrollFrame)
EASYMAIL_L_Sowframe_resultframe:SetPoint("CENTER", 0, 0)
EASYMAIL_L_Sowframe_resultframe:SetSize(370, 430)
EASYMAIL_L_Sowframe_resultframe:SetText("")
EASYMAIL_L_Sowframe_resultframe:SetFont("Fonts\\ARIALN.TTF", 15, "")
EASYMAIL_L_Sowframe_resultframe:SetAutoFocus(false)
EASYMAIL_L_Sowframe_resultframe:SetMultiLine(true)
EASYMAIL_L_Sowframe_resultframe:SetScript("OnEscapePressed", function()
    EASYMAIL_L_Sowframe_HistoryFrame:Hide()
end)
EASYMAIL_L_Sowframe_resultframe:Show()

EASYMAIL_L_Sowframe_scrollFrame:SetScrollChild(EASYMAIL_L_Sowframe_resultframe)
EASYMAIL_L_Sowframe_HistoryFrame:EnableMouse(true)
EASYMAIL_L_Sowframe_HistoryFrame:EnableKeyboard(true)

-- make movable
function EASYMAIL_L_ToggleMoveWindows(switch)
    if switch then
        EASYMAIL_L_Sowframe_HistoryFrame:SetMovable(true)
        EASYMAIL_L_Sowframe_HistoryFrame:RegisterForDrag("LeftButton")
        EASYMAIL_L_Sowframe_HistoryFrame:SetScript("OnDragStart", EASYMAIL_L_Sowframe_HistoryFrame.StartMoving)
        EASYMAIL_L_Sowframe_HistoryFrame:SetScript("OnDragStop", EASYMAIL_L_Sowframe_HistoryFrame.StopMovingOrSizing)
    else
        EASYMAIL_L_Sowframe_HistoryFrame:SetMovable(false)
        EASYMAIL_L_Sowframe_HistoryFrame:RegisterForDrag()
        EASYMAIL_L_Sowframe_HistoryFrame:SetScript("OnDragStart", nil)
        EASYMAIL_L_Sowframe_HistoryFrame:SetScript("OnDragStop", nil)
    end
end
-- end History frames (Lemmoros)

---------------------------------------------------
-- SafeHook & Mail UI Binding helpers
---------------------------------------------------
EasyMail._hooks = EasyMail._hooks or {};
EasyMail._scriptHooks = EasyMail._scriptHooks or {};

local function SafeHook(funcName, callback)
    if type(_G[funcName]) == "function" and not EasyMail._hooks[funcName] then
        hooksecurefunc(funcName, callback);
        EasyMail._hooks[funcName] = true;
    end
end

-- Hook a frame method if the client has it, else the old global function
local function SafeHookMethod(frame, method, globalName, callback)
    if frame and type(frame[method]) == "function" then
        if not EasyMail._hooks[globalName] then
            hooksecurefunc(frame, method, callback);
            EasyMail._hooks[globalName] = true;
        end
    else
        SafeHook(globalName, callback);
    end
end

local function SafeHookScript(frame, scriptName, key, callback)
    if frame and type(frame.HookScript) == "function" and not EasyMail._scriptHooks[key] then
        frame:HookScript(scriptName, callback);
        EasyMail._scriptHooks[key] = true;
    end
end

function EasyMail.SetupMailUIElements()
    SafeHook("SendMailFrame_Reset", function()
        EasyMail.SetAddressee(nil, currentAddressee);
    end);
    SafeHookMethod(OpenMailFrame, "Update", "OpenMail_Update", EasyMail.AdjustAtt);
    SafeHookMethod(InboxFrame, "Update", "InboxFrame_Update", EasyMail.InboxUpdate);
    SafeHook("InboxFrameItem_OnEnter", EasyMail.Tooltip);
    if (EasyMail.isRetail) then
        SafeHook("MailFrameTab_OnClick", EasyMail.UpdateTitleText);
    end
    SafeHook("MailFrameTab_OnClick", EasyMail.OpenBags);
    if (not EasyMail.isRetail) then
        SafeHook("SendMailFrame_Update", EasyMail.SendMailFrameUpdate);
    end

    local maxItems = INBOXITEMS_TO_DISPLAY or 7;
    for t = 1, maxItems do
        local btn = _G["MailItem" .. t .. "Button"];
        if btn and not EasyMail._scriptHooks["MailItemButton" .. t] then
            btn:SetScript("OnClick", EasyMail.MailItemOnClickHandler);
            EasyMail._scriptHooks["MailItemButton" .. t] = true;
        end
    end

    if OpenMailFrame and EasyMail_AttButton then
        EasyMail_AttButton:SetParent(OpenMailFrame);
    end

    local prevButton = (InboxFrame and InboxFrame.PrevPageButton) or InboxPrevPageButton;
    local nextButton = (InboxFrame and InboxFrame.NextPageButton) or InboxNextPageButton;
    SafeHookScript(prevButton, "OnClick", "InboxPrevPageButton_OnClick", EasyMail.ResetMarkPage);
    SafeHookScript(nextButton, "OnClick", "InboxNextPageButton_OnClick", EasyMail.ResetMarkPage);

    if MailItem1 and not mailItemX then
        _, _, _, mailItemX, mailItemY = MailItem1:GetPoint(1);
        mailItemWidth = MailItem1:GetWidth();
    end
    if MailItem1Subject and not subjectWidth then
        subjectWidth = MailItem1Subject:GetWidth();
    end
    if MailItem1ExpireTime and not expireTimeX then
        _, _, _, expireTimeX, expireTimeY = MailItem1ExpireTime:GetPoint(1);
    end

    if MailItem1 and not EasyMail._checkBoxesInitialized then
        EasyMail.ShowCheckBoxes();
        EasyMail._checkBoxesInitialized = true;
    end

    SafeHookScript(MailFrame, "OnHide", "MailFrame_OnHide", EasyMail.StopGetAll);
    if MailFrame and not EasyMail._scriptHooks["MailFrame_OnShow"] then
        MailFrame:SetScript("OnShow", EasyMail.ResetMarkAll);
        EasyMail._scriptHooks["MailFrame_OnShow"] = true;
    end

    SafeHookScript(OpenMailMoneyButton, "OnClick", "OpenMailMoneyButton_OnClick", function()
        if (EasyMail_SavedVars.Money == "Y") then
            EasyMail.PrintMoney();
        end
    end);

    -- The mail UI can load after login, so apply the settings again
    if EasyMail_SavedVars.ShowCheckBoxes then
        EasyMail.SetupElementTooltips();
        EasyMail.ApplyElements();
    end
end

---------------------------------------------------
-- Settings support
---------------------------------------------------
local function SetShown(frame, shown)
    if frame then
        if shown then
            frame:Show();
        else
            frame:Hide();
        end
    end
end

-- First character of a UTF-8 string (Cyrillic letters are two bytes)
function EasyMail.FirstChar(str)
    local byte = strbyte(str, 1) or 0;
    local len = (byte >= 240 and 4) or (byte >= 224 and 3) or (byte >= 192 and 2) or 1;
    return strsub(str, 1, len);
end

function EasyMail.UpdateCoinNames()
    if (EasyMail_SavedVars.Language == "auto") then
        easyMail_Copper = EasyMail.Trim(gsub(COPPER_AMOUNT, "%%d", ""));
        easyMail_Silver = EasyMail.Trim(gsub(SILVER_AMOUNT, "%%d", ""));
        easyMail_Gold = EasyMail.Trim(gsub(GOLD_AMOUNT, "%%d", ""));
    else
        easyMail_Copper = EASYMAIL_COIN_COPPER;
        easyMail_Silver = EASYMAIL_COIN_SILVER;
        easyMail_Gold = EASYMAIL_COIN_GOLD;
    end
end

-- Re-apply every string that was copied into a widget or dialog
function EasyMail.RefreshTexts()
    StaticPopupDialogs["EASYMAIL_CLEARLIST"].text = EASYMAIL_CLEARQUESTION;
    StaticPopupDialogs["EASYMAIL_ADDNAME"].text = EASYMAIL_ADDNAMETEXT;
    StaticPopupDialogs["EASYMAIL_CLEARHISTORY"].text = EASYMAIL_CLEARHISTQUESTION;

    for _, entry in ipairs({ { EasyMail_ForwardButton, EASYMAIL_FORWARDTEXT },
                             { EasyMail_AttButton, EASYMAIL_ATTBUTTONTEXT } }) do
        local button, text = entry[1], entry[2];
        if button then
            button:SetNormalFontObject(EasyMail_Font("GameFontNormal"));
            button:SetHighlightFontObject(EasyMail_Font("GameFontHighlight"));
            button:SetDisabledFontObject(EasyMail_Font("GameFontDisable"));
            button:SetText(text);
        end
    end

    EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetFontObject(EasyMail_Font("GameFontNormalHuge"));
    EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetTextColor(0.5, 0.3, 0.1, 1);
    EASYMAIL_L_Sowframe_HistoryFrameboxTitle:SetText(EASYMAIL_L_HistoryTitle);
    EASYMAIL_L_ShowAll(false, "LeftButton");

    EasyMail.UpdateCoinNames();
    if (EasyMail_MailDropdown) then
        EasyMail_MailDropdown:Hide();
    end
end

function EasyMail.SetLanguage(code)
    EasyMail_SavedVars.Language = code;
    EasyMail_ApplyStrings(code);
    EasyMail.RefreshTexts();
    EasyMail.OptionsRefresh();
end

local calendarPoint;

local function ApplyCalendar()
    if not (EasyMail.isMists and GameTimeFrame) then
        return;
    end
    if (EasyMail_SavedVars.MoveCalendar == "Y") then
        calendarPoint = calendarPoint or { GameTimeFrame:GetPoint(1) };
        GameTimeFrame:SetPoint("TOPRIGHT", -1, -24);
    elseif (calendarPoint) then
        GameTimeFrame:ClearAllPoints();
        GameTimeFrame:SetPoint(unpack(calendarPoint));
    end
end

local function ApplyInboxLayout(showBoxes)
    -- mailItemX is only known once the original layout has been saved
    if not (MailItem1 and mailItemX) then
        return;
    end
    if showBoxes then
        MailItem1:SetPoint("TOPLEFT", "InboxFrame", "TOPLEFT", 30, -70);
    else
        MailItem1:SetPoint("TOPLEFT", "InboxFrame", "TOPLEFT", mailItemX, mailItemY);
    end
    for t = 1, INBOXITEMS_TO_DISPLAY or 7 do
        local item, subject = _G["MailItem" .. t], _G["MailItem" .. t .. "Subject"];
        if item then
            item:SetWidth(showBoxes and 288 or mailItemWidth);
        end
        if subject then
            subject:SetWidth(showBoxes and 231 or subjectWidth);
        end
        if not showBoxes then
            SetShown(_G["EasyMail_CheckButton" .. t], false);
        end
    end
end

-- Shows, hides and sizes each element according to the saved settings
function EasyMail.ApplyElements()
    local vars = EasyMail_SavedVars;
    local boxes = vars.ShowCheckBoxes == "Y";
    local select = boxes and vars.ShowSelectButtons == "Y";

    EasyMail.curListMaxLen = vars.DropRows;
    attTimeout = vars.AttTimeout;

    EasyMail.HideDropdown(vars.HideDrop == "Y");
    EasyMail.HideOpenAllButton(vars.OpenAll ~= "Y");
    EASYMAIL_L_ToggleMoveWindows(vars.MoveHFrame == "Y");

    ApplyInboxLayout(boxes);
    if not boxes then
        -- No invisible selections may remain
        for t = 1, #checkBoxes do
            checkBoxes[t] = false;
        end
    end
    SetShown(EasyMail_CheckAllButton, select);
    SetShown(EasyMail_ClearAllButton, select);
    SetShown(EasyMail_CheckPageButton, select);
    SetShown(EasyMail_ClearPageButton, select);
    SetShown(EasyMail_GetAllButton, boxes and vars.ShowGetAll == "Y");

    SetShown(EasyMail_ForwardButton, vars.ShowForward == "Y");
    SetShown(EasyMail_L_HistoryOpen, vars.ShowHistButton == "Y");
    SetShown(EasyMail_L_HistoryOpen1, vars.ShowHistButton == "Y");

    if InboxFrame and InboxFrame:IsShown() then
        EasyMail.InboxUpdate();
    end
    if OpenMailFrame and OpenMailFrame:IsShown() then
        UpdateOpenMail();
    end

    ApplyCalendar();
end

function EasyMail.SetupElementTooltips()
    local function Tip(frame, key, getTitle, getText, anchor)
        SafeHookScript(frame, "OnEnter", key .. "_TipEnter", function(self)
            EasyMail_ShowTip(self, anchor, { getTitle(), getText() });
        end);
        SafeHookScript(frame, "OnLeave", key .. "_TipLeave", EasyMail_HideTip);
    end

    Tip(EasyMail_ForwardButton, "Forward",
        function() return EASYMAIL_FORWARDTEXT end, function() return EASYMAIL_FORWARD_TT end);
    Tip(EasyMail_AttButton, "Att",
        function() return EASYMAIL_ATTBUTTONTEXT end, function() return EASYMAIL_ATT_TT end);
    Tip(EasyMail_MailButton, "Drop",
        function() return EASYMAIL_SEC_DROPDOWN end, function() return EASYMAIL_DROPBTN_TT end);
    Tip(EASYMAIL_L_SowframeCloseButton, "HistClose",
        function() return EASYMAIL_SEC_HISTORY end, function() return EASYMAIL_CLOSE_TT end);
    for t = 1, INBOXITEMS_TO_DISPLAY or 7 do
        Tip(_G["EasyMail_CheckButton" .. t], "Check" .. t,
            function() return EASYMAIL_SEC_SELECT end, function() return EASYMAIL_CHECKBOX_TT end);
    end
end

function EasyMail.ClearList()
    EasyMail_SavedVars[curRealm][curFaction].EasyMailList = {};
    EasyMail.SortList();
    EasyMail_MailDropdown:Hide();
    EasyMail.Print(EASYMAIL_LISTCLEARED);
end

function EasyMail.ClearHistory()
    EasyMail.TruncateHistory(0);
    EASYMAIL_L_ShowAll(false, "LeftButton");
end

function EasyMail.OpenHistory()
    EASYMAIL_L_ShowAll(false, "LeftButton");
    EASYMAIL_L_Sowframe_HistoryFrame:Show();
    -- Stay above the settings window
    EASYMAIL_L_Sowframe_HistoryFrame:SetFrameStrata("FULLSCREEN_DIALOG");
    EASYMAIL_L_Sowframe_HistoryFrame:Raise();
end

function EasyMail.ResetHistoryPosition()
    EASYMAIL_L_Sowframe_HistoryFrame:ClearAllPoints();
    EASYMAIL_L_Sowframe_HistoryFrame:SetPoint("CENTER", 0, 0);
end

---------------------------------------------------
-- EasyMail.OnLoad
-- Register events when the addon is loaded - Frame: EasyMail_MainFrame
---------------------------------------------------
function EasyMail.OnLoad(self)
    self:RegisterEvent("PLAYER_LOGIN");
end

---------------------------------------------------
-- EasyMail.OnEvent
-- Handle registered events - Frame: EasyMail_MainFrame
---------------------------------------------------
function EasyMail.OnEvent(self, event, ...)
    local arg1 = ...;

    if (event == "PLAYER_LOGIN") then
        if (GameLimitedMode_IsActive()) then
            EasyMail_CheckAllButton:Hide()
            EasyMail_ClearAllButton:Hide()
            EasyMail_CheckPageButton:Hide()
            EasyMail_ClearPageButton:Hide()
            EasyMail_GetAllButton:Hide()
            return
        end

        curPlayer = UnitName("player");
        curRealm = GetRealmName();
        curFaction = UnitFactionGroup("player");

        self:RegisterEvent("MAIL_SHOW");
        self:RegisterEvent("MAIL_SEND_SUCCESS");
        self:RegisterEvent("MAIL_INBOX_UPDATE");
        self:RegisterEvent("FRIENDLIST_UPDATE");
        self:RegisterEvent("GUILD_ROSTER_UPDATE");
        self:RegisterEvent("PLAYER_GUILD_UPDATE");

        EasyMail.SetupOptions();
        EasyMail_ApplyStrings(EasyMail_SavedVars.Language);
        EasyMail.RefreshTexts();

        -- Hide Open All button
        EasyMail.HideOpenAllButton(EasyMail_SavedVars.OpenAll ~= "Y");

        -- Place dropdown button and set field width
        if SendMailNameEditBox then
            EasyMail.addrWidth = SendMailNameEditBox:GetWidth();
        end
        EasyMail.HideDropdown(EasyMail_SavedVars.HideDrop == "Y");

        -- Lemmoros Move History Frame
        if EasyMail_SavedVars.MoveHFrame == nil then
            EasyMail_SavedVars.MoveHFrame = "Y"
        end
        EASYMAIL_L_ToggleMoveWindows(EasyMail_SavedVars.MoveHFrame == "Y");

        -- Create the sorted recently-mailed list
        EasyMail.SortList();

        SafeHookScript(SendMailMailButton, "OnClick", "SendMailMailButton_OnClick", EasyMail.GetAddressee);
        SafeHookScript(SendMailFrame, "OnShow", "SendMailFrame_OnShow", function()
            if SendMailNameEditBox then
                SendMailNameEditBox:HighlightText();
            end
        end);

        EasyMail.SetupMailUIElements();
        SafeHook("CloseAllWindows", function()
            EASYMAIL_L_Sowframe_HistoryFrame:Hide();
        end);

        local mailAddon = EasyMail.isRetail and "Blizzard_MailFrame" or "Blizzard_MailUI";
        if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(mailAddon)) then
            self:RegisterEvent("ADDON_LOADED");
        end

        -- Set scroll frame so that it resets the dropdown hide counter
        if EasyMailDropdownScrollFrameScrollBar then
            EasyMailDropdownScrollFrameScrollBar:SetScript("OnEnter", EasyMail.ScrollOnEnter);
            EasyMailDropdownScrollFrameScrollBar:SetScript("OnLeave", EasyMail.ScrollOnLeave);
        end
        if EasyMailDropdownScrollFrameScrollBarScrollUpButton then
            EasyMailDropdownScrollFrameScrollBarScrollUpButton:SetScript("OnEnter", EasyMail.ScrollOnEnter);
            EasyMailDropdownScrollFrameScrollBarScrollUpButton:SetScript("OnLeave", EasyMail.ScrollOnLeave);
        end
        if EasyMailDropdownScrollFrameScrollBarScrollDownButton then
            EasyMailDropdownScrollFrameScrollBarScrollDownButton:SetScript("OnEnter", EasyMail.ScrollOnEnter);
            EasyMailDropdownScrollFrameScrollBarScrollDownButton:SetScript("OnLeave", EasyMail.ScrollOnLeave);
        end

        -- Create invis buttons for scrollbar to hide dropdown
        if EasyMailDropdownScrollFrameScrollBarScrollUpButton and not EasyMail_UpButton then
            CreateFrame("Button", "EasyMail_UpButton", EasyMailDropdownScrollFrameScrollBarScrollUpButton,
                "EasyMailInvisibleButtonTemplate");
            EasyMail_UpButton:SetAllPoints(EasyMailDropdownScrollFrameScrollBarScrollUpButton);
        end
        if EasyMailDropdownScrollFrameScrollBarScrollDownButton and not EasyMail_DownButton then
            CreateFrame("Button", "EasyMail_DownButton", EasyMailDropdownScrollFrameScrollBarScrollDownButton,
                "EasyMailInvisibleButtonTemplate");
            EasyMail_DownButton:SetAllPoints(EasyMailDropdownScrollFrameScrollBarScrollDownButton);
        end
        if EasyMail_MailDropdown and BackdropTemplateMixin then
            Mixin(EasyMail_MailDropdown, BackdropTemplateMixin);
            EasyMail_MailDropdown:SetBackdrop({
                bgFile = "Interface/Tooltips/UI-Tooltip-Background",
                edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
                tile = true,
                tileSize = 16,
                edgeSize = 16,
                insets = {
                    left = 4,
                    right = 4,
                    top = 4,
                    bottom = 4
                }
            });
            EasyMail_MailDropdown:SetBackdropColor(0, 0, 0, 1);
        end

        -- Hook to money frame to set subject automatically
        SafeHookScript(SendMailMoneyGold, "OnTextChanged", "SendMailMoneyGold_OnTextChanged", EasyMail.MoneySubject);
        SafeHookScript(SendMailMoneySilver, "OnTextChanged", "SendMailMoneySilver_OnTextChanged", EasyMail.MoneySubject);
        SafeHookScript(SendMailMoneyCopper, "OnTextChanged", "SendMailMoneyCopper_OnTextChanged", EasyMail.MoneySubject);

        -- Hooks to addressee edit box for custom auto-complete
        if SendMailNameEditBox then
            SendMailNameEditBox:SetScript("OnTabPressed", EasyMail.OnTabPressed);
            SendMailNameEditBox:SetScript("OnEditFocusLost", EasyMail.OnEditFocusLost);
            SendMailNameEditBox:SetScript("OnCharComposition", EasyMail.OnCharComposition);
            SendMailNameEditBox:SetScript("OnChar", EasyMail.OnChar);
            SendMailNameEditBox:SetScript("OnEnterPressed", EasyMail.OnEnterPressed);
            SendMailNameEditBox:SetScript("OnEscapePressed", EasyMail.OnEscapePressed);
            SendMailNameEditBox:SetScript("OnTextChanged", EasyMail.OnTextChanged);
        end

        -- Reposition too many mails warning at top of inbox
        if InboxTooMuchMail and InboxFrame then
            InboxTooMuchMail:SetPoint("TOP", InboxFrame, "TOP", -13, 4);
        end

        if (EasyMail.isRetail) then
            if MailFrame and MailFrame.TitleContainer then
                inboxTitleText = MailFrame.TitleContainer;
            end
            if InboxTooMuchMail then
                InboxTooMuchMail:SetFrameStrata("HIGH");
            end
            if EasyMail_MailButton and SendMailNameEditBox then
                EasyMail_MailButton:SetPoint("LEFT", SendMailNameEditBox, "RIGHT", 5, 0);
            end
        end

        -- Add logged-in character to list if option is enabled
        if (EasyMail_SavedVars.AutoAdd == "Y") then
            EasyMail.SaveAddressee(curPlayer, 1);
        end

        if (not EasyMail.isRetail and EasyMail.isClassic and MailEditBox and MailEditBox.ScrollBox and MailEditBox.ScrollBox.EditBox) then
            MailEditBox.ScrollBox.EditBox:SetScript("OnEscapePressed", function()
                MailEditBox.ScrollBox.EditBox:ClearFocus()
            end)
            MailEditBox.ScrollBox.EditBox:SetScript("OnEnterPressed", function()
                MailEditBox.ScrollBox.EditBox:Insert("\n")
            end)
        end

        -- truncate excess history
        EasyMail.TruncateHistory(EasyMail_SavedVars.HistLen)

        -- fix location of send money radio buttons
        if (EasyMail.isRetail and SendMailSendMoneyButton and SendMailMoney) then
            SendMailSendMoneyButton:SetPoint("TOPLEFT", SendMailMoney, "TOPRIGHT", 25, 12)
        end

        EasyMail.SetupElementTooltips();
        EasyMail.ApplyElements();
    end

    if (event == "ADDON_LOADED" and (arg1 == "Blizzard_MailUI" or arg1 == "Blizzard_MailFrame")) then
        EasyMail.SetupMailUIElements();
    end

    -- MAIL_SHOW fires when the mailbox is opened and when the user opens a mail
    if (event == "MAIL_SHOW") then
        EasyMail.SetupMailUIElements();
        EasyMail.SetAddressee(nil, EasyMail_SavedVars[curRealm][curFaction].LastAddressee[curPlayer]);
    end

    -- MAIL_SEND_SUCCESS fires when a mail is successfully sent
    if (event == "MAIL_SEND_SUCCESS" and sendingMail) then
        EasyMail.SaveAddressee(currentAddressee);
        if (EasyMail_SavedVars.SentMsg == "Y") then
            print("|cff40FB40EasyMail|r|cffFCE94F: " .. EASYMAIL_L_MESSAGETO .. " |r|cff9CBADA" .. currentAddressee ..
                      "|r|cffFCE94F " .. EASYMAIL_L_WSUBJ .. " |r|cff9CBADA\"" .. currenMailSubjectsee .. "\"|r|cffFCE94F " ..
                      EASYMAIL_L_SENT .. ".|r")
        end
        if (EasyMail_SavedVars.HistLen > 0) then
            EasyMail_CreateStoreMessage()
        end
        EASYMAIL_L_ShowAll(false, "LeftButton")
    end

    -- MAIL_INBOX_UPDATE fires many times during mail work
    if (event == "MAIL_INBOX_UPDATE" and gettingAtt and curAtt) then
        if (OpenMailFrame:IsVisible() and InboxFrame.openMailID and InboxFrame.openMailID >= 1) then
            if (not curAtt:IsVisible()) then
                curAtt = nil;
                timeSinceLastAtt = attInterval;
            end
        else
            if (OpenMailFrame:IsVisible()) then
                HideUIPanel(OpenMailFrame);
            end

            if (gettingAtt) then
                checkBoxes[curMail] = false;
                UpdateInbox();
            end

            gettingAtt = false;
        end
    end

    -- Process guild list
    if (IsInGuild() and (event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE") and EasyMail_SavedVars.Guild ==
        "Y") then
        EasyMail.GetGuildNames();
    end

    -- Process friend list
    if (event == "FRIENDLIST_UPDATE" and EasyMail_SavedVars.Friends == "Y") then
        EasyMail.GetFriends();
    end
end

---------------------------------------------------
-- EasyMail.HideDropdown
---------------------------------------------------
function EasyMail.HideDropdown(hide)
    if not (EasyMail_MailButton and SendMailNameEditBox and SendMailNameEditBoxMiddle) then
        return;
    end
    if (EasyMail.addrWidth == 0) then
        EasyMail.addrWidth = SendMailNameEditBox:GetWidth();
    end
    if (hide) then
        EasyMail_MailButton:Hide();
        SendMailNameEditBox:SetWidth(EasyMail.addrWidth);
        SendMailNameEditBoxMiddle:SetWidth(EasyMail.addrWidth)
    else
        EasyMail_MailButton:Show();
        SendMailNameEditBox:SetWidth(EasyMail.addrWidth - 18);
        SendMailNameEditBoxMiddle:SetWidth(EasyMail.addrWidth - 18)
    end
end

-- save message (Lemmoros)
function EasyMail_CreateStoreMessage()
    local message = {
        subject = currenMailSubjectsee,
        mailto = currentAddressee,
        creator = UnitName("player"),
        location = GetRealZoneText() or "Unknown Location",
        subzone = GetMinimapZoneText() or "Unknown Location",
        stamp = date(),
        timestamp = time()
    }

    EasyMail.TruncateHistory(EasyMail_SavedVars.HistLen - 1)
    local mail_our_pos = table.getn(EasyMail_Maillog) + 1;
    EasyMail_Maillog[mail_our_pos] = message;
    return mail_our_pos;
end

---------------------------------------------------
-- EasyMail.TruncateHistory
---------------------------------------------------
function EasyMail.TruncateHistory(count)
    local total_mails = table.getn(EasyMail_Maillog)
    while (total_mails > count) do
        table.remove(EasyMail_Maillog, 1);
        total_mails = table.getn(EasyMail_Maillog);
    end
end

---------------------------------------------------
-- EasyMail.HideOpenAllButton
---------------------------------------------------
function EasyMail.HideOpenAllButton(hide)
    if not OpenAllMail then
        return;
    end
    if (hide) then
        OpenAllMail:Hide();
    else
        OpenAllMail:Show();
    end
end

---------------------------------------------------
-- EasyMail.OnClick
---------------------------------------------------
function EasyMail.OnClick()
    SendMailNameEditBox:SetFocus();

    if (EasyMail_MailDropdown:IsShown()) then
        EasyMail_MailDropdown:Hide();
    else
        EasyMail_MailDropdown:Show();
        FauxScrollFrame_SetOffset(EasyMailDropdownScrollFrame, 0);
        EasyMailDropdownScrollFrame:SetVerticalScroll(0);
    end

    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);
end

---------------------------------------------------
-- EasyMail.DropdownOnShow
---------------------------------------------------
function EasyMail.DropdownOnShow(self)
    local t, r;
    fullList = {};

    for t = 1, #sortedList do
        r = #fullList + 1;
        fullList[r] = {};
        fullList[r].text = sortedList[t];
    end

    r = #fullList + 1;
    fullList[r] = {};
    fullList[r].text = "|cff00ee00" .. EASYMAIL_ADDNAMEOPTION;
    fullList[r].value = "^" .. EASYMAIL_ADDNAMEOPTION;

    if (EasyMail_SavedVars.Friends == "Y" and #friendList > 0) then
        r = #fullList + 1;
        fullList[r] = {};
        fullList[r].text = NORMAL_FONT_COLOR_CODE .. EASYMAIL_FRIENDSTEXT;
        fullList[r].noclick = true;

        for t = 1, #friendList do
            r = #fullList + 1;
            fullList[r] = {};
            fullList[r].text = "    " .. friendList[t];
            fullList[r].value = friendList[t];
        end
    end

    if (IsInGuild() and EasyMail_SavedVars.Guild == "Y" and #guildList > 0) then
        r = #fullList + 1;
        fullList[r] = {};
        fullList[r].text = NORMAL_FONT_COLOR_CODE .. EASYMAIL_GUILDTEXT;
        fullList[r].noclick = true;

        for t = 1, #guildList do
            r = #fullList + 1;
            fullList[r] = {};
            fullList[r].text = "    " .. guildList[t];
            fullList[r].value = guildList[t];
        end
    end

    r = #fullList + 1;
    fullList[r] = {};
    fullList[r].text = "|cff00ffff" .. EASYMAIL_CLEAROPTION;
    fullList[r].value = "^" .. EASYMAIL_CLEAROPTION;

    menuResized = false;

    EasyMail.DropdownUpdate();

    if (#fullList > EasyMail.curListMaxLen) then
        EasyMailDropdownScrollFrame:SetParent(EasyMail_MailDropdown);
        EasyMailDropdownScrollFrame:SetPoint("TOPRIGHT", EasyMail_MailDropdown, "TOPRIGHT", -33, -12);
        EasyMailDropdownScrollFrame:SetPoint("BOTTOMLEFT", EasyMail_MailDropdown, "BOTTOMLEFT", 12, 10);
        EasyMailDropdownScrollFrame:Show();
    else
        EasyMailDropdownScrollFrame:Hide();
    end
end

---------------------------------------------------
-- EasyMail.DropdownUpdate
---------------------------------------------------
function EasyMail.DropdownUpdate()
    local t, index;
    local numButtons = #fullList;
    local button, buttonText, invisButton;
    local maxwidth = 0;

    if (numButtons > EasyMail.curListMaxLen) then
        numButtons = EasyMail.curListMaxLen;
    end

    local offset = FauxScrollFrame_GetOffset(EasyMailDropdownScrollFrame);

    for t = 1, EasyMail.curListMaxLen do
        index = t + offset;
        button = _G["EasyMail_MailDropdownButton" .. t];

        if (index <= #fullList) then
            invisButton = _G["EasyMail_MailDropdownButton" .. t .. "InvisibleButton"];
            buttonText = _G["EasyMail_MailDropdownButton" .. t .. "NormalText"];
            button:SetNormalFontObject(EasyMail_Font("GameFontHighlightSmallLeft"));
            button:SetHighlightFontObject(EasyMail_Font("GameFontHighlightSmallLeft"));
            button:SetDisabledFontObject(EasyMail_Font("GameFontDisableSmallLeft"));
            button:SetText(fullList[index].text or fullList[index].value);

            if (fullList[index].noclick) then
                button:Disable();
                invisButton:Show();
            else
                button.value = (fullList[index].value or fullList[index].text);
                button:Enable();
                invisButton:Hide();
            end

            width = buttonText:GetWidth() + 10;

            if (width > maxwidth) then
                maxwidth = width;
            end

            button:Show();
        else
            button:Hide();
        end
    end

    -- Hide rows left over from a larger row setting
    for t = EasyMail.curListMaxLen + 1, 15 do
        _G["EasyMail_MailDropdownButton" .. t]:Hide();
    end

    if (not menuResized) then
        for t = 1, EasyMail.curListMaxLen do
            button = _G["EasyMail_MailDropdownButton" .. t];
            button:SetWidth(maxwidth);
        end

        if (#fullList > EasyMail.curListMaxLen) then
            maxwidth = maxwidth + 15;
        end

        EasyMail_MailDropdown:SetWidth(maxwidth + 25);
        menuResized = true;
        EasyMail_MailDropdown:SetHeight((numButtons * EasyMail.buttonHeight) + 27);
    end

    if (#fullList > EasyMail.curListMaxLen) then
        if (offset == 0) then
            EasyMail_UpButton:Show();
        else
            EasyMail_UpButton:Hide();
        end

        if (offset == #fullList - EasyMail.curListMaxLen) then
            EasyMail_DownButton:Show();
        else
            EasyMail_DownButton:Hide();
        end
    end

    FauxScrollFrame_Update(EasyMailDropdownScrollFrame, #fullList, EasyMail.curListMaxLen, EasyMail.buttonHeight);
end

---------------------------------------------------
-- EasyMail.DropdownButtonOnClick
---------------------------------------------------
function EasyMail.DropdownButtonOnClick(self, button)
    local value = self.value;

    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON);

    if (button == "RightButton") then
        if (EasyMail.InMailList(value) > 0) then
            nameToDel = value;
            StaticPopupDialogs["EASYMAIL_DELETENAME"].text = format(EASYMAIL_DELNAMEQUESTION, value);
            StaticPopup_Show("EASYMAIL_DELETENAME");
        else
            return;
        end
    end

    if (button == "LeftButton") then
        EasyMail.SetAddressee(nil, value);
    end

    EasyMail_MailDropdown:Hide();
end

---------------------------------------------------
-- EasyMail.DeleteName
---------------------------------------------------
function EasyMail.DeleteName()
    table.remove(EasyMail_SavedVars[curRealm][curFaction].EasyMailList, EasyMail.InMailList(nameToDel));
    EasyMail.SortList();
    EasyMail.Print(format(EASYMAIL_DELNAMEMSG, nameToDel));
end

function EasyMail.ScrollOnEnter()
    EasyMail.StopCounting();
end

function EasyMail.ScrollOnLeave()
    EasyMail.StartCounting();
end

function EasyMail.StartCounting()
    dropdownTimer = UIDROPDOWNMENU_SHOW_TIME;
    isDropdownCounting = true;
end

function EasyMail.StopCounting()
    isDropdownCounting = false;
end

function EasyMail.GetAddressee()
    sendingMail = true;
    local text = SendMailNameEditBox:GetText();
    currenMailSubjectsee = SendMailSubjectEditBox:GetText()
    currentAddressee = EasyMail.NameCase(text);
end

function EasyMail.SetAddressee(self, namestr, arg2, checked, button)
    if not SendMailNameEditBox then
        return;
    end
    if (not namestr or namestr == "^" .. EASYMAIL_CLEAROPTION) then
        SendMailNameEditBox:SetText("");
        return;
    end

    if (namestr == "^" .. EASYMAIL_ADDNAMEOPTION) then
        StaticPopup_Show("EASYMAIL_ADDNAME");
        return;
    end

    SendMailNameEditBox:SetText(namestr);
    SendMailNameEditBox:SetCursorPosition(0)
    SendMailNameEditBox:HighlightText();
end

function EasyMail.SaveAddressee(namestr, type)
    local index, t;
    local listlen = #EasyMail_SavedVars[curRealm][curFaction].EasyMailList;
    local namestr = EasyMail.NameCase(namestr);

    index = EasyMail.InMailList(namestr);

    if (type == 1 and (index > 0 or listlen >= EasyMail_SavedVars[curRealm][curFaction].MailListLen)) then
        return;
    end

    if (type == 2 and index > 0) then
        StaticPopupDialogs["EASYMAIL_ADDNAMEMSG"].text = format(EASYMAIL_ADDNAMEERR, namestr);
        StaticPopup_Show("EASYMAIL_ADDNAMEMSG");
        return
    end

    if (index == 0) then
        if (listlen >= EasyMail_SavedVars[curRealm][curFaction].MailListLen) then
            table.remove(EasyMail_SavedVars[curRealm][curFaction].EasyMailList, 1);
            listlen = listlen - 1;
        end
        EasyMail_SavedVars[curRealm][curFaction].EasyMailList[listlen + 1] = namestr;
    else
        if (index < listlen) then
            table.remove(EasyMail_SavedVars[curRealm][curFaction].EasyMailList, index);
            EasyMail_SavedVars[curRealm][curFaction].EasyMailList[listlen] = namestr;
        end
    end

    if (not type) then
        EasyMail_SavedVars[curRealm][curFaction].LastAddressee[curPlayer] = namestr;
    end

    if (type == 2) then
        EasyMail.Print(format(EASYMAIL_ADDNAMEMSG, namestr));
    end

    EasyMail.SortList();
end

function EasyMail.InMailList(namestr)
    local t;
    for t = 1, #EasyMail_SavedVars[curRealm][curFaction].EasyMailList do
        if (EasyMail_SavedVars[curRealm][curFaction].EasyMailList[t] == namestr) then
            return t;
        end
    end
    return 0;
end

function EasyMail.SortList()
    local t = 1;
    local count = 1;

    while (t <= #EasyMail_SavedVars[curRealm][curFaction].EasyMailList) do
        if (not EasyMail_SavedVars[curRealm][curFaction].EasyMailList[t]) then
            table.remove(EasyMail_SavedVars[curRealm][curFaction].EasyMailList, t);
        else
            local r;
            local removed = false

            for r = t + 1, #EasyMail_SavedVars[curRealm][curFaction].EasyMailList do
                if (EasyMail_SavedVars[curRealm][curFaction].EasyMailList[t] ==
                    EasyMail_SavedVars[curRealm][curFaction].EasyMailList[r]) then
                    table.remove(EasyMail_SavedVars[curRealm][curFaction].EasyMailList, t);
                    removed = true;
                    break
                end
            end

            if (not removed) then
                t = t + 1;
            end
        end
    end

    sortedList = {};
    for t = 1, #EasyMail_SavedVars[curRealm][curFaction].EasyMailList do
        if (EasyMail_SavedVars[curRealm][curFaction].EasyMailList[t] ~= curPlayer) then
            sortedList[count] = EasyMail_SavedVars[curRealm][curFaction].EasyMailList[t];
            count = count + 1;
        end
    end

    table.sort(sortedList);
end

function EasyMail.GetGuildNames()
    local t;
    local count = 1;
    guildList = {};

    for t = 1, GetNumGuildMembers(true) do
        local name = GetGuildRosterInfo(t)
        if (name) then
            name = Ambiguate(name, "none");
            if (name ~= curPlayer) then
                guildList[count] = name;
                count = count + 1
            end
        end
    end

    table.sort(guildList);
    guildQueryInterval = 0;
end

function EasyMail.GetFriends()
    local counter = 1;
    friendList = {};

    for t = 1, BNGetNumFriends() do
        local gameInfo;

        if (EasyMail.isRetail) then
            local accountInfo = C_BattleNet.GetAccountInfoByID(t);
            if (accountInfo) then
                gameInfo = accountInfo.gameAccountInfo;
            end
        else
            gameInfo = select(6, BNGetFriendInfo(t));
        end

        if (gameInfo) then
            local name, realm;

            if (EasyMail.isRetail) then
                name = gameInfo.characterName;
                realm = gameInfo.realmName;
                if (not realm or strlen(realm) < 1) then
                    name = nil;
                end
            else
                _, name, _, realm = BNGetGameAccountInfo(gameInfo);
                if (not realm or strlen(realm) < 1 or realm ~= RemoveSpaces(curRealm)) then
                    name = nil;
                end
            end

            if (name and strlen(name) > 0) then
                if (realm and strlen(realm) > 0 and realm ~=
                    ((EasyMail.isRetail and curRealm) or RemoveSpaces(curRealm))) then
                    name = name .. "-" .. realm;
                end

                friendList[counter] = name;
                counter = counter + 1;
            end
        end
    end

    for t = 1, C_FriendList.GetNumFriends() do
        friendList[counter] = C_FriendList.GetFriendInfoByIndex(t).name;
        counter = counter + 1;
    end

    table.sort(friendList);
    friendQueryInterval = 0;
end

function EasyMail.AdjustAtt()
    if not (InboxFrame and InboxFrame.openMailID and OpenMailScrollFrame and OpenMailFrame and EasyMail_AttButton) then
        return;
    end
    -- Blizzard does not reset the layout without a valid mail, so don't shrink it
    if (InboxFrame.openMailID < 1 or InboxFrame.openMailID > GetInboxNumItems()) then
        return;
    end

    -- Leave Blizzard's layout alone when the button is turned off
    if (EasyMail_SavedVars.ShowAttButton ~= "Y") then
        EasyMail_AttButton:Hide();
        return;
    end

    local scrollHeight = OpenMailScrollFrame:GetHeight() - 8

    OpenMailScrollFrame:SetHeight(scrollHeight);
    OpenMailScrollChildFrame:SetHeight(scrollHeight);
    if OpenMailHorizontalBarLeft then
        OpenMailHorizontalBarLeft:SetPoint("TOPLEFT", "OpenMailFrame", "TOPLEFT", 2,
            0 - OpenMailScrollFrame:GetHeight() - 80);
    end
    if (not EasyMail.isRetail and OpenScrollBarBackgroundTop) then
        OpenScrollBarBackgroundTop:SetHeight(min(scrollHeight, 256));
        OpenScrollBarBackgroundTop:SetTexCoord(0, 0.484375, 0, min(scrollHeight, 256) / 256);
    end
    if OpenStationeryBackgroundLeft then
        OpenStationeryBackgroundLeft:SetHeight(scrollHeight);
        OpenStationeryBackgroundLeft:SetTexCoord(0, 1.0, 0, min(scrollHeight, 256) / 256);
    end
    if OpenStationeryBackgroundRight then
        OpenStationeryBackgroundRight:SetHeight(scrollHeight);
        OpenStationeryBackgroundRight:SetTexCoord(0, 1.0, 0, min(scrollHeight, 256) / 256);
    end

    if OpenMailAttachmentText and OpenMailHorizontalBarLeft then
        if ((OpenMailFrame.itemButtonCount or 0) > 0) then
            OpenMailAttachmentText:SetPoint("TOPLEFT", "OpenMailHorizontalBarLeft", "BOTTOMLEFT", 12, -2);
        else
            OpenMailAttachmentText:SetPoint("TOPLEFT", "OpenMailFrame", "BOTTOMLEFT",
                (OpenMailFrame:GetWidth() - OpenMailAttachmentText:GetWidth()) / 2, 62);
        end
    end

    if OpenMailHorizontalBarLeft then
        EasyMail_AttButton:SetPoint("TOPRIGHT", "OpenMailHorizontalBarLeft", "BOTTOMRIGHT", 67, 5);
    end

    if (not (OpenMailFrame.money or EasyMail.HasAttachments())) then
        EasyMail_AttButton:Hide();
    else
        EasyMail_AttButton:Show();

        if (gettingAtt or OpenMailFrame.cod) then
            EasyMail_AttButton:Disable();
        else
            EasyMail_AttButton:Enable();
        end
    end
end

function EasyMail.HasAttachments()
    if (InboxFrame and InboxFrame.openMailID and InboxFrame.openMailID > 0) then
        local maxAtt = ATTACHMENTS_MAX or 16;
        for t = 1, maxAtt do
            if (GetInboxItem(InboxFrame.openMailID, t)) then
                return true;
            end
        end
    end
    return false;
end

function EasyMail.GetAll()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);

    if (gettingAll) then
        return;
    end

    HideUIPanel(OpenMailFrame);

    gettingAll = true;
    curMail = GetInboxNumItems() + 1;
    totalMoney = 0;
end

function EasyMail.MailAtt(mailid)
    if (gettingAtt) then
        return;
    end

    OpenMailFrame.updateButtonPositions = false;
    EasyMail_AttButton:Disable();

    attIndex = 0;
    timeSinceLastAtt = attInterval;
    curAtt = nil;
    gettingAtt = true;
    curMail = mailid;
end

function EasyMail.OnUpdate(self, elapsed)
    if not (EasyMail_MailDropdown and MailFrame) then
        return;
    end
    if (not EasyMail_MailDropdown:IsShown() and not MailFrame:IsShown()) then
        return;
    end

    timeSinceLastAtt = timeSinceLastAtt + elapsed

    if (timeSinceLastAtt >= attInterval) then
        if (gettingAtt) then
            if (not curAtt) then
                attIndex = attIndex + 1;
                local maxAtt = ATTACHMENTS_MAX or 16;

                for t = attIndex, maxAtt do
                    curAtt = OpenMailFrame.activeAttachmentButtons and OpenMailFrame.activeAttachmentButtons[attIndex];
                    if (curAtt and curAtt:GetName() ~= "OpenMailLetterButton" and curAtt:IsVisible()) then
                        break
                    end
                    attIndex = attIndex + 1;
                end

                attTimer = 0;
            end

            local maxAtt = ATTACHMENTS_MAX or 16;
            if (attIndex <= maxAtt and attTimer <= attTimeout and OpenMailFrame:IsVisible() and
                InboxFrame.openMailID and InboxFrame.openMailID >= 1) then

                if (attTimer == 0) then
                    if (curAtt:GetName() == "OpenMailMoneyButton") then
                        TakeInboxMoney(InboxFrame.openMailID);

                        if (gettingAll and EasyMail_SavedVars.Total == "Y") then
                            totalMoney = totalMoney + OpenMailFrame.money;
                        end

                        if (EasyMail_SavedVars.Money == "Y") then
                            EasyMail.PrintMoney();
                        end
                    else
                        TakeInboxItem(InboxFrame.openMailID, _G[curAtt:GetName()]:GetID());
                    end
                end

                attTimer = attTimer + attInterval;
            else
                if (attTimer > attTimeout) then
                    EasyMail.PrintError(format(EASYMAIL_ERRTIMEOUT, attTimeout));
                    EasyMail.StopGetAll();
                else
                    if (OpenMailFrame:IsVisible()) then
                        HideUIPanel(OpenMailFrame);
                    end
                end

                if (attIndex > maxAtt and gettingAtt) then
                    checkBoxes[curMail] = false;
                    UpdateInbox();
                end

                gettingAtt = false;
            end
        end

        timeSinceLastAtt = 0
    end

    if (gettingAll and not gettingAtt and deleteCount == 0 and not OpenMailFrame:IsVisible()) then
        if (curMail > 1) then
            curMail = curMail - 1;

            local packageIcon, stationeryIcon, sender, subject, money, CODAmount = GetInboxHeaderInfo(curMail);
            local pending = (subject and EasyMail.MatchTemplate(AUCTION_INVOICE_MAIL_SUBJECT, subject));
            local itemsPerPage = INBOXITEMS_TO_DISPLAY or 7;

            if (checkBoxes[curMail] and (not CODAmount or CODAmount == 0) and subject and
                (not pending or EasyMail_SavedVars.DelPending == "Y")) then
                InboxFrame.pageNum = floor((curMail - 1) / itemsPerPage) + 1;
                UpdateInbox();

                local itemBtn = _G["MailItem" .. (((curMail - 1) % itemsPerPage) + 1) .. "Button"];
                if itemBtn then
                    itemBtn:Click("LeftButton");
                end

                if (pending) then
                    DeleteOpenMail();
                    deleteCount = GetInboxNumItems();
                end
            else
                checkBoxes[curMail] = false;
                UpdateInbox();
            end
        else
            EasyMail.StopGetAll();
        end
    end

    if (gettingAll and not gettingAtt and deleteCount == 0 and OpenMailFrame:IsVisible()) then
        EasyMail.MailAtt(curMail);
    end

    if (deleteCount > 0) then
        if (GetInboxNumItems() < deleteCount) then
            deleteCount = 0;
            if (OpenMailFrame:IsVisible()) then
                HideUIPanel(OpenMailFrame);
            end
        end
    end

    if (guildQueryInterval > 0 and IsInGuild() and EasyMail_SavedVars.Guild == "Y") then
        timeSinceLastGuildQuery = timeSinceLastGuildQuery + elapsed
        if (timeSinceLastGuildQuery >= guildQueryInterval) then
            if (GuildRoster) then
                GuildRoster()
            else
                C_GuildInfo.GuildRoster()
            end
            guildQueryInterval = 3;
            timeSinceLastGuildQuery = 0
        end
    end

    if (friendQueryInterval > 0 and EasyMail_SavedVars.Friends == "Y") then
        timeSinceLastFriendQuery = timeSinceLastFriendQuery + elapsed
        if (timeSinceLastFriendQuery >= friendQueryInterval) then
            C_FriendList.ShowFriends();
            friendQueryInterval = 3;
            timeSinceLastFriendQuery = 0
        end
    end

    if (EasyMail_MailDropdown:IsShown() and SendMailFrame and not SendMailFrame:IsVisible()) then
        EasyMail_MailDropdown:Hide();
    end

    if (isDropdownCounting) then
        dropdownTimer = dropdownTimer - elapsed;
        if (dropdownTimer < 0) then
            EasyMail_MailDropdown:Hide();
            isDropdownCounting = false;
        end
    end
end

function EasyMail.StopGetAll()
    sendingMail = false;

    if (not gettingAll) then
        return;
    end

    if (totalMoney > 0) then
        EasyMail.PrintTotal();
        totalMoney = 0;
    end

    gettingAtt = false;
    gettingAll = false;
end

function EasyMail.MailItemOnClickHandler(self, button)
    local index = self.index;
    local modifiedClick = IsModifiedClick("MAILAUTOLOOTTOGGLE");

    if (gettingAtt) then
        EasyMail.StopGetAll();
    end

    if (modifiedClick and type(InboxFrame_OnModifiedClick) == "function") then
        InboxFrame_OnModifiedClick(self, index);
        return;
    end

    if (button ~= "RightButton") then
        if type(InboxFrame_OnClick) == "function" then
            InboxFrame_OnClick(self, index);
        end
        return;
    end

    local packageIcon, stationeryIcon, sender, subject, money, CODAmount, daysLeft, hasItem, wasRead =
        GetInboxHeaderInfo(index);

    local doGet = (money > 0 or hasItem);
    local doDel = not (money > 0 or hasItem);

    if ((doGet and EasyMail_SavedVars.ClickGet ~= "Y") or
        (doDel and EasyMail_SavedVars.ClickDel ~= "Y" or CODAmount > 0)) then
        if type(InboxFrame_OnClick) == "function" then
            InboxFrame_OnClick(self, index);
        end
        return;
    end

    self:SetChecked(not self:GetChecked());

    if (doDel) then
        deleteMail = index;

        if (wasRead and EasyMail_SavedVars.DelPrompt ~= "Y") then
            EasyMail.ClickDelete();
        else
            if (not wasRead) then
                StaticPopupDialogs["EASYMAIL_DELETEMAIL"].text = format(EASYMAIL_DELETEUNREADQUESTION, sender);
            else
                StaticPopupDialogs["EASYMAIL_DELETEMAIL"].text = format(EASYMAIL_DELETEQUESTION, sender);
            end

            StaticPopup_Show("EASYMAIL_DELETEMAIL");
        end

        return;
    end

    EasyMail.OpenMail(index);

    if (doGet) then
        EasyMail.MailAtt(index);
    end
end

function EasyMail.OpenMail(index)
    local isShown = OpenMailFrame:IsShown();

    InboxFrame.openMailID = index;
    OpenMailFrame.updateButtonPositions = true;
    UpdateOpenMail();
    ShowUIPanel(OpenMailFrame);

    if (not isShown) then
        PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN);
    end

    UpdateInbox();
end

function EasyMail.ClickDelete()
    EasyMail.OpenMail(deleteMail);
    DeleteOpenMail();
end

function EasyMail.ShowCheckBoxes()
    if not (MailItem1 and InboxFrame) then
        return;
    end
    MailItem1:SetPoint("TOPLEFT", "InboxFrame", "TOPLEFT", 30, -70);

    local maxItems = INBOXITEMS_TO_DISPLAY or 7;
    for t = 1, maxItems do
        local mailItem = _G["MailItem" .. t];
        local mailSubj = _G["MailItem" .. t .. "Subject"];
        if mailItem then
            mailItem:SetWidth(288);
        end
        if mailSubj then
            mailSubj:SetWidth(231);
        end

        if mailItem and not _G["EasyMail_CheckButton" .. t] then
            local frame = CreateFrame("CheckButton", "EasyMail_CheckButton" .. t, mailItem,
                "EasyMail_CheckButtonTemplate");
            frame:SetPoint("TOPLEFT", mailItem, "TOPLEFT", -25, -9);
            frame:Hide();
        end
    end
end

function EasyMail.InboxUpdate()
    local numItems, totalItems = GetInboxNumItems();

    if (numItems > 0) then
        if EasyMail_CheckAllButton then EasyMail_CheckAllButton:Enable(); end
        if EasyMail_ClearAllButton then EasyMail_ClearAllButton:Enable(); end
        if EasyMail_CheckPageButton then EasyMail_CheckPageButton:Enable(); end
        if EasyMail_ClearPageButton then EasyMail_ClearPageButton:Enable(); end
        if OpenAllMail then OpenAllMail:Enable(); end
    else
        if EasyMail_CheckAllButton then EasyMail_CheckAllButton:Disable(); end
        if EasyMail_ClearAllButton then EasyMail_ClearAllButton:Disable(); end
        if EasyMail_CheckPageButton then EasyMail_CheckPageButton:Disable(); end
        if EasyMail_ClearPageButton then EasyMail_ClearPageButton:Disable(); end
        if OpenAllMail then OpenAllMail:Disable(); end
    end

    EasyMail.EnableGetButton();

    while numItems < #checkBoxes do
        tremove(checkBoxes, numItems + 1);
    end

    for t = #checkBoxes + 1, numItems do
        tinsert(checkBoxes, 1, false);
    end

    local itemsPerPage = INBOXITEMS_TO_DISPLAY or 7;
    local pageNum = (InboxFrame and InboxFrame.pageNum) or 1;
    local index = ((pageNum - 1) * itemsPerPage) + 1;

    for i = 1, itemsPerPage do
        local cb = _G["EasyMail_CheckButton" .. i];
        if cb then
            if (index <= numItems and EasyMail_SavedVars.ShowCheckBoxes == "Y") then
                cb:SetChecked(checkBoxes[index]);
                cb:Show();
            else
                cb:Hide();
            end
        end

        index = index + 1;
    end

    mailBoxFull = totalItems > numItems
    EasyMail.UpdateTitleText()
end

function EasyMail.UpdateTitleText()
    if not inboxTitleText then
        return;
    end
    if (mailBoxFull and (not EasyMail.isRetail or (InboxFrame and InboxFrame:IsShown()))) then
        inboxTitleText:Hide()
    else
        inboxTitleText:Show()
    end
end

function EasyMail.EnableGetButton()
    if not EasyMail_GetAllButton then
        return;
    end
    local t;
    local val = false;

    for t = 1, GetInboxNumItems() do
        if (checkBoxes[t]) then
            val = true;
            break
        end
    end

    if (val) then
        EasyMail_GetAllButton:Enable();
    else
        EasyMail_GetAllButton:Disable();
    end
end

function EasyMail.CheckButtonOnMouseUp(self)
    local index = gsub(self:GetName(), "EasyMail_CheckButton(%d+)", "%1");
    local button = _G["MailItem" .. index .. "Button"];
    if button and button.index then
        checkBoxes[button.index] = not checkBoxes[button.index];
        EasyMail.EnableGetButton();
    end
end

function EasyMail.CheckAll(flag)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);

    if (not gettingAll) then
        for t = 1, #checkBoxes do
            checkBoxes[t] = flag;
        end
        EasyMail.InboxUpdate();
    end
end

function EasyMail.CheckPage(flag)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);

    if (not gettingAll) then
        local itemsPerPage = INBOXITEMS_TO_DISPLAY or 7;
        local pageNum = (InboxFrame and InboxFrame.pageNum) or 1;
        local index = ((pageNum - 1) * itemsPerPage) + 1;

        for i = 1, itemsPerPage do
            if (index > #checkBoxes) then
                break
            end

            checkBoxes[index] = flag;
            index = index + 1;
        end

        EasyMail.InboxUpdate();
    end
end

function EasyMail.ResetMarkAll()
    if (IsInGuild() and EasyMail_SavedVars.Guild == "Y") then
        guildQueryInterval = .5;
    end

    if (EasyMail_SavedVars.Friends == "Y") then
        friendQueryInterval = .5;
    end
end

function EasyMail.ResetMarkPage()
    CheckPage = true;
    EasyMail.InboxUpdate();
end

function EasyMail.MatchTemplate(template, str)
    local loc = strfind(template, "%s", 1, true);
    local front = strsub(template, 1, loc - 1);
    local back = strsub(template, loc + 2);

    local matchfront = (strsub(str, 1, strlen(front)) == front);
    local matchback = (strsub(str, strlen(str) - strlen(back) + 1) == back);

    return (matchfront and matchback);
end

function EasyMail.PrintMoney()
    local fromtext = "";
    local auctiontext = AUCTION_SOLD_MAIL_SUBJECT;
    local subject = OpenMailSubject:GetText();

    local loc = strfind(auctiontext, "%s", 1, true);
    local front = strsub(auctiontext, 1, loc - 1);
    local back = strsub(auctiontext, loc + 2);

    if (subject and EasyMail.MatchTemplate(auctiontext, subject)) then
        fromtext = format(EASYMAIL_FROMAUCTION, gsub(subject, front .. "(.+)" .. back, "%1"));
    else
        fromtext = format(EASYMAIL_FROM, OpenMailSender.Name:GetText());
    end

    EasyMail.Print("|cffffff00" ..
                       format(EASYMAIL_RECEIVEMONEY, EasyMail.GetLongMoneyString(OpenMailFrame.money), fromtext));
end

function EasyMail.PrintTotal()
    EasyMail.Print("|cffffff00" ..
                       format(EASYMAIL_TOTALMONEY, HIGHLIGHT_FONT_COLOR_CODE .. EasyMail.GetLongMoneyString(totalMoney)));
end

function EasyMail.MoneySubject()
    if (EasyMail_SavedVars.AutoSubject ~= "Y") then
        moneySubject = false;
        return;
    end

    if (moneySubject or SendMailSubjectEditBox:GetText() == "") then
        local copper = MoneyInputFrame_GetCopper(SendMailMoney)

        if (copper > 0) then
            SendMailSubjectEditBox:SetText(format(EASYMAIL_MONEYSUBJECT, EasyMail.GetShortMoneyString(copper)));
            moneySubject = true;
        else
            SendMailSubjectEditBox:SetText("");
            moneySubject = false;
        end
    end
end

function EasyMail.GetLongMoneyString(money)
    local moneytext = "";

    local gold = floor(money / (COPPER_PER_SILVER * SILVER_PER_GOLD));
    local silver = floor((money - (gold * COPPER_PER_SILVER * SILVER_PER_GOLD)) / COPPER_PER_SILVER);
    local copper = mod(money, COPPER_PER_SILVER);

    if (copper > 0) then
        moneytext = copper .. " " .. easyMail_Copper;
    end

    if (silver > 0) then
        if (copper > 0) then
            moneytext = ", " .. moneytext;
        end
        moneytext = silver .. " " .. easyMail_Silver .. moneytext
    end

    if (gold > 0) then
        if (copper > 0 or silver > 0) then
            moneytext = ", " .. moneytext;
        end
        moneytext = gold .. " " .. easyMail_Gold .. moneytext
    end

    return moneytext;
end

function EasyMail.GetShortMoneyString(money)
    local gold = floor(money / (COPPER_PER_SILVER * SILVER_PER_GOLD));
    local silver = floor((money - (gold * COPPER_PER_SILVER * SILVER_PER_GOLD)) / COPPER_PER_SILVER);
    local copper = mod(money, COPPER_PER_SILVER);

    local copperString = "";
    if (copper > 0) then
        copperString = copper .. EasyMail.Lower(EasyMail.FirstChar(easyMail_Copper));
    end

    local silverString = "";
    if (silver > 0) then
        silverString = silver .. EasyMail.Lower(EasyMail.FirstChar(easyMail_Silver));
        if (copper > 0) then
            silverString = silverString .. " ";
        end
    end

    local goldString = "";
    if (tonumber(gold) > 0) then
        goldString = gold .. EasyMail.Lower(EasyMail.FirstChar(easyMail_Gold));
        if (copper > 0 or silver > 0) then
            goldString = goldString .. " ";
        end
    end
    return goldString .. silverString .. copperString;
end

function EasyMail.Tooltip(self)
    if (EasyMail_SavedVars.TextTooltip ~= "Y") then
        return;
    end

    if (not GameTooltip:IsOwned(self)) then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    end

    bodyText = GetInboxText(self.index);

    if (bodyText and strfind(bodyText, "%S")) then
        if (self.hasItem or self.money or self.cod) then
            GameTooltip:AddLine(" ");
        end

        GameTooltip:AddLine(EASYMAIL_MAILTEXT);

        local lines = {strsplit("\n", bodyText)};
        local t;

        for t = 1, #lines do
            local line;
            local remainder = lines[t];

            while (remainder) do
                if (strlen(remainder) > maxTooltipWidth) then
                    local lastchar, nextstart;
                    local lastspace = EasyMail.ReverseFind(strsub(remainder, 1, maxTooltipWidth + 1), " ");

                    if (lastspace and lastspace ~= maxTooltipWidth + 1) then
                        lastchar = lastspace - 1;
                        nextstart = lastspace + 1;
                    else
                        lastchar = maxTooltipWidth;
                        nextstart = lastchar +
                                        (((strsub(remainder, maxTooltipWidth + 1, maxTooltipWidth + 1) == " ") and 2) or
                                            1);
                    end

                    line = strsub(remainder, 1, lastchar);
                    remainder = strsub(remainder, nextstart);
                else
                    line = remainder;
                    remainder = nil;
                end

                GameTooltip:AddLine(line, .85, .85, .85);
            end
        end
    else
        GameTooltip:AddLine(EASYMAIL_NOTEXT, .85, .85, .85);
    end

    GameTooltip:Show();
end

function EasyMail.ReverseFind(str, ch)
    local t;
    local location;

    for t = strlen(str), 1, -1 do
        if (strsub(str, t, t) == ch) then
            location = t;
            break
        end
    end

    return location;
end

function EasyMail.OnTabPressed(self)
    if (EasyMail_SavedVars.BlizzList ~= "Y" or not AutoCompleteEditBox_OnTabPressed(self)) then
        EditBox_HandleTabbing(self, SEND_MAIL_TAB_LIST);
    end
end

function EasyMail.OnEditFocusLost(self)
    if (EasyMail_SavedVars.BlizzList == "Y") then
        AutoCompleteEditBox_OnEditFocusLost(self);
    end

    EditBox_ClearHighlight(self);
end

function EasyMail.OnCharComposition(self, text)
    if (EasyMail_SavedVars.BlizzList ~= "Y") then
        EasyMail.AutoComplete(self, text);
    end
end

function EasyMail.OnChar(self, text)
    if (EasyMail_SavedVars.BlizzList == "Y") then
        AutoCompleteEditBox_OnChar(self, text);
        return;
    end

    if (not self:IsInIMECompositionMode()) then
        EasyMail.AutoComplete(self, text);
    end
end

function EasyMail.OnEnterPressed(self)
    if (EasyMail_SavedVars.BlizzList ~= "Y" or not AutoCompleteEditBox_OnEnterPressed(self)) then
        SendMailSubjectEditBox:SetFocus();
    end
end

function EasyMail.OnEscapePressed(self)
    if (EasyMail_MailDropdown:IsVisible()) then
        EasyMail_MailDropdown:Hide();
        return;
    end

    if (EasyMail_SavedVars.BlizzList ~= "Y" or not AutoCompleteEditBox_OnEscapePressed(self)) then
        EditBox_ClearFocus(self);
    end
end

function EasyMail.OnTextChanged(self, userInput)
    if (EasyMail_SavedVars.BlizzList == "Y") then
        AutoCompleteEditBox_OnTextChanged(self, userInput);
    end

    if type(SendMailFrame_CanSend) == "function" then
        SendMailFrame_CanSend(self);
    end
end

function EasyMail.AutoComplete(self, char, skipFriends, skipGuild)
    local text = self:GetText();
    local textlen = strlen(text);

    if (textlen < 1) then
        return;
    end

    local numFriends, name;

    if (EasyMail_SavedVars.Inclusive == "Y") then
        local namelist = {};

        for i = 1, #sortedList do
            tinsert(namelist, sortedList[i]);
        end

        if (not skipFriends) then
            for i = 1, BNGetNumFriends() do
                local gameInfo;

                if (EasyMail.isRetail) then
                    local accountInfo = C_BattleNet.GetAccountInfoByID(i);
                    if (accountInfo) then
                        gameInfo = accountInfo.gameAccountInfo;
                    end
                else
                    gameInfo = select(6, BNGetFriendInfo(i));
                end

                if (gameInfo) then
                    local name, realm;

                    if (EasyMail.isRetail) then
                        name = gameInfo.characterName;
                        realm = gameInfo.realmName;
                        if (not realm or strlen(realm) < 1) then
                            name = nil;
                        end
                    else
                        _, name, _, realm = BNGetGameAccountInfo(gameInfo);
                        if (not realm or strlen(realm) < 1 or realm ~= RemoveSpaces(curRealm)) then
                            name = nil;
                        end
                    end

                    if (name and strlen(name) > 0) then
                        if (realm and strlen(realm) > 0 and realm ~=
                            ((EasyMail.isRetail and curRealm) or RemoveSpaces(curRealm))) then
                            name = name .. "-" .. realm;
                        end

                        if (not tContains(namelist, name)) then
                            tinsert(namelist, name);
                        end
                    end
                end
            end

            numFriends = C_FriendList.GetNumFriends();
            if (numFriends > 0) then
                for i = 1, numFriends do
                    name = C_FriendList.GetFriendInfoByIndex(i).name;
                    if (name and not tContains(namelist, name)) then
                        tinsert(namelist, name);
                    end
                end
            end
        end

        if (not skipGuild) then
            numFriends = GetNumGuildMembers(true);
            if (numFriends > 0) then
                for i = 1, numFriends do
                    name = Ambiguate(GetGuildRosterInfo(i), "none");
                    if (name and not tContains(namelist, name)) then
                        tinsert(namelist, name);
                    end
                end
            end
        end

        sort(namelist);

        for i = 1, #namelist do
            if (strfind(EasyMail.Upper(namelist[i]), EasyMail.Upper(text), 1, 1) == 1) then
                self:SetText(namelist[i]);

                if (self:IsInIMECompositionMode()) then
                    self:HighlightText(textlen - strlen(char), -1);
                else
                    self:HighlightText(textlen, -1);
                end

                return;
            end
        end
    else
        for i = 1, #sortedList do
            if (strfind(EasyMail.Upper(sortedList[i]), EasyMail.Upper(text), 1, 1) == 1) then
                self:SetText(sortedList[i]);

                if (self:IsInIMECompositionMode()) then
                    self:HighlightText(textlen - strlen(char), -1);
                else
                    self:HighlightText(textlen, -1);
                end

                return;
            end
        end

        if (not skipFriends) then
            local fList = {};

            for i = 1, BNGetNumFriends() do
                local gameInfo;

                if (EasyMail.isRetail) then
                    local accountInfo = C_BattleNet.GetAccountInfoByID(i);
                    if (accountInfo) then
                        gameInfo = accountInfo.gameAccountInfo;
                    end
                else
                    gameInfo = select(6, BNGetFriendInfo(i));
                end

                if (gameInfo) then
                    local name, realm;

                    if (EasyMail.isRetail) then
                        name = gameInfo.characterName;
                        realm = gameInfo.realmName;
                        if (not realm or strlen(realm) < 1) then
                            name = nil;
                        end
                    else
                        _, name, _, realm = BNGetGameAccountInfo(gameInfo);
                        if (not realm or strlen(realm) < 1 or realm ~= RemoveSpaces(curRealm)) then
                            name = nil;
                        end
                    end

                    if (name and strlen(name) > 0) then
                        if (realm and strlen(realm) > 0 and realm ~=
                            ((EasyMail.isRetail and curRealm) or RemoveSpaces(curRealm))) then
                            name = name .. "-" .. realm;
                        end

                        tinsert(fList, name);
                    end
                end
            end

            numFriends = C_FriendList.GetNumFriends();
            if (numFriends > 0) then
                for i = 1, numFriends do
                    name = C_FriendList.GetFriendInfoByIndex(i).name;
                    if (name and not tContains(fList, name)) then
                        tinsert(fList, name);
                    end
                end
            end

            sort(fList);

            for i = 1, #fList do
                local name = fList[i];

                if (strfind(strupper(name), strupper(text), 1, 1) == 1) then
                    self:SetText(name);
                    if (self:IsInIMECompositionMode()) then
                        self:HighlightText(textlen - strlen(char), -1);
                    else
                        self:HighlightText(textlen, -1);
                    end
                    return;
                end
            end
        end

        if (not skipGuild) then
            numFriends = GetNumGuildMembers(true);
            if (numFriends > 0) then
                for i = 1, numFriends do
                    name = Ambiguate(GetGuildRosterInfo(i), "none");
                    if (name and (strfind(strupper(name), strupper(text), 1, 1) == 1)) then
                        self:SetText(name);
                        if (self:IsInIMECompositionMode()) then
                            self:HighlightText(textlen - strlen(char), -1);
                        else
                            self:HighlightText(textlen, -1);
                        end
                        return;
                    end
                end
            end
        end
    end
end

function EasyMail.Forward()
    if type(MailFrameTab_OnClick) == "function" then
        MailFrameTab_OnClick(nil, 2);
    end
    SendMailNameEditBox:SetText("");
    local subject = OpenMailSubject:GetText();
    local prefix = EASYMAIL_FORWARD_PREFIX .. " ";
    if (strsub(subject, 1, strlen(prefix)) ~= prefix) then
        subject = prefix .. subject;
    end
    SendMailSubjectEditBox:SetText(subject);
    local bodytext = "";
    local currentText = GetInboxText(InboxFrame.openMailID);
    if (strfind(currentText, "%S")) then
        bodytext = "\n---\n" .. currentText;
    end
    local editbox = (EasyMail.isRetail and SendMailBodyEditBox) or MailEditBox

    editbox:SetText(bodytext);
    editbox:SetFocus();
    editbox:SetCursorPosition(0);

    SendMailFrame.sendMode = "reply";
end

function EasyMail.OpenBags(self, tabID)
    if (tabID ~= 1 and EasyMail_SavedVars.OpenBags == "Y") then
        OpenAllBags(MailFrame);
    end
end

function EasyMail.SendMailFrameUpdate()
    if not (MailEditBox and SendMailHorizontalBarLeft2) then
        return;
    end
    MailEditBox:SetSize(MailEditBox:GetWidth(), MailEditBox:GetTop() - SendMailHorizontalBarLeft2:GetTop() + 6)
end

function EasyMail.Trim(str)
    return gsub(str, "%s*(.*)%s*", "%1");
end

function EasyMail.NameCase(instr)
    if (not strfind("koKRzhCNzhTW", GetLocale())) then
        local ch = strbyte(strsub(instr, 1, 1));
        local pos = 1;

        if (ch >= 240) then
            pos = 4;
        elseif (ch >= 224) then
            pos = 3;
        elseif (ch >= 192) then
            pos = 2;
        end

        return strupper(strsub(instr, 1, pos)) .. strlower(strsub(instr, pos + 1));
    end

    return instr;
end

function EasyMail.Upper(str)
    return ((strfind("koKRzhCNzhTW", GetLocale()) and str) or strupper(str));
end

function EasyMail.Lower(str)
    return ((strfind("koKRzhCNzhTW", GetLocale()) and str) or strlower(str));
end

function EasyMail.PrintError(errMsg)
    PlaySound(SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST);
    DEFAULT_CHAT_FRAME:AddMessage(EASYMAIL_ADDONNAME .. ": " .. errMsg, 1.0, 0.1, 0.1);
end

function EasyMail.Print(msg)
    if (DEFAULT_CHAT_FRAME) then
        DEFAULT_CHAT_FRAME:AddMessage(msg, 0, 1, 0);
    end
end

-- UI Functions (Lemmoros)
function EasyMail.OpenSettings()
    if not easymail_options_category then
        EasyMail.PrintError("the settings page was not registered.");
        return;
    end
    Settings.OpenToCategory(easymail_options_category:GetID());
end

function EASYMAIL_L_ShowAll(open, button)
    if button == "LeftButton" then
        local ml = EasyMail_Maillog
        local historyout = ""
        local spacer = "  "
        for i, j in pairs(ml) do
            if i > 9 then
                spacer = " "
            end
            if i > 99 then
                spacer = ""
            end
            historyout =
                historyout .. "\n|cffAE0000" .. spacer .. i .. ".    |r|cff121377" .. ml[(#ml + 1 - i)].creator .. ", " ..
                    date("%Y-%m-%d %H:%M", ml[(#ml + 1 - i)].timestamp) .. "|r|cff204200 " .. EASYMAIL_L_To ..
                    " |r|cff121377" .. ml[(#ml + 1 - i)].mailto .. "|r\n|cff204200            " .. EASYMAIL_L_Subject ..
                    " |r|cff121377" .. ml[(#ml + 1 - i)].subject .. "|r\n"
        end
        EASYMAIL_L_Sowframe_resultframe:SetText(historyout)
        if open == true then
            if EASYMAIL_L_Sowframe_HistoryFrame:IsVisible() == true then
                EASYMAIL_L_Sowframe_HistoryFrame:Hide()
            else
                EASYMAIL_L_Sowframe_HistoryFrame:Show()
            end
        end
    end
    if button == "RightButton" then
        EasyMail.OpenSettings();
    end
end

function EASYMAIL_L_TTLast(owner)
    local lines = {"|cff40FB40EasyMail|r"};
    local last = EasyMail_Maillog[#EasyMail_Maillog];
    if last then
        local function Row(label, value)
            tinsert(lines, {"|cffFCE94F" .. label .. "|r", "|cff9CBADA" .. value});
        end
        tinsert(lines, "|cffFCE94F" .. EASYMAIL_L_LMS .. "|r");
        Row(EASYMAIL_L_Date, date("%Y-%m-%d %H:%M", last.timestamp));
        Row(EASYMAIL_L_To, last.mailto);
        Row(EASYMAIL_L_From, last.creator);
        Row(EASYMAIL_L_Subject, last.subject);
    end
    tinsert(lines, "|cffFFD697" .. EASYMAIL_L_OpenList .. "|r");
    EasyMail_ShowTip(owner or EasyMail_L_HistoryOpen, "ANCHOR_BOTTOMRIGHT", lines);
end

-- slash commands (Lemmoros)
SLASH_EASYMAIL1 = '/easymail'
function SlashCmdList.EASYMAIL(msg)
    if msg ~= {} and msg ~= "" then
        if msg == 'p' then
            EASYMAIL_L_ShowAll(true, "LeftButton")
        elseif msg == 'l' then
            local ml = EasyMail_Maillog
            if table.getn(ml) ~= 0 then
                print("|cff40FB40EasyMail|r|cffFCE94F: " .. EASYMAIL_L_LMS .. " |r|cff9CBADA" ..
                          date("%Y-%m-%d %H:%M", ml[table.getn(ml)].timestamp) .. "|r|cffFCE94F " .. EASYMAIL_L_To ..
                          " |r|cff9CBADA" .. ml[table.getn(ml)].mailto .. "|r|cffFCE94F " .. EASYMAIL_L_From ..
                          " |r|cff9CBADA" .. ml[table.getn(ml)].creator .. "|r|cffFCE94F " .. EASYMAIL_L_Subject ..
                          " |r|cff9CBADA" .. ml[table.getn(ml)].subject .. "|r")
            end
        end
    else
        EasyMail.OpenSettings();
    end
end
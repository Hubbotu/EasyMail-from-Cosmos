
---------------------------------------------------
-- Global vars
---------------------------------------------------
EasyMail.clearAll = false;

---------------------------------------------------
-- Local vars
---------------------------------------------------
local curPlayer = "";
local curRealm = "";
local curFaction = "";

local EasyMail_Defaults =
{
	MailListLen = 15,
	AutoAdd = "N",
	Guild = "N",
	Friends = "N",
	Inclusive = "N",
	BlizzList = "N",
	HideDrop = "N",
	OpenAll = "N",
	ClickGet = "N",
	ClickDel = "N",
	DelPending = "N",
	Money = "Y",
	Total = "Y",
	TextTooltip = "N",
	DelPrompt = "Y",
-- Lemmoros Move History Frame
	MoveHFrame = "Y",
-- Lemmoros Move History Frame end
	HistLen = 100,
	Language = "auto",
	ShowCheckBoxes = "Y",
	ShowSelectButtons = "Y",
	ShowGetAll = "Y",
	ShowAttButton = "Y",
	ShowForward = "Y",
	ShowHistButton = "Y",
	AutoSubject = "Y",
	OpenBags = "Y",
	SentMsg = "Y",
	MoveCalendar = "Y",
	DropRows = 15,
	AttTimeout = 10
}

-- Durability status warning dialog
StaticPopupDialogs["EASYMAIL_LENGTHWARNING"] = {
	text = "",
	button1 = OKAY,
	timeout = 0,
	showAlert = 1,
	whileDead = 1,
	exclusive = 1,
	hideOnEscape = 1
};

---------------------------------------------------
-- EasyMail.SetupOptions
---------------------------------------------------
function EasyMail.SetupOptions()
  curPlayer = UnitName("player");
  curRealm = GetRealmName();
	curFaction = UnitFactionGroup("player");
  
  -- Setup saved variables
  if (not EasyMail_SavedVars[curRealm]) then
    -- Separate saved variable sets for each realm
    EasyMail_SavedVars[curRealm] = {};
  end
  if (not EasyMail_SavedVars[curRealm][curFaction]) then
    -- Separate saved variable sets for each faction
    EasyMail_SavedVars[curRealm][curFaction] = {};
  end
  if (not EasyMail_SavedVars[curRealm][curFaction].EasyMailList) then
    -- List of all addresses mailed to recently
    EasyMail_SavedVars[curRealm][curFaction].EasyMailList = {};
  end
  if (not EasyMail_SavedVars[curRealm][curFaction].LastAddressee) then
    -- List of last addressee each character mailed to
    EasyMail_SavedVars[curRealm][curFaction].LastAddressee = {};
  end
  if (not EasyMail_SavedVars[curRealm][curFaction].LastAddressee[curPlayer]) then
    -- Set the default last addressee for this player to empty string
    EasyMail_SavedVars[curRealm][curFaction].LastAddressee[curPlayer] = "";
  end
  if (not EasyMail_SavedVars[curRealm][curFaction].MailListLen) then
    EasyMail_SavedVars[curRealm][curFaction].MailListLen = EasyMail_Defaults.MailListLen;
  end

  -- check all options
  for k,v in pairs(EasyMail_Defaults) do
    if (k ~= "MailListLen" and EasyMail_SavedVars[k] == nil) then
      EasyMail_SavedVars[k] = EasyMail_Defaults[k];
    end
  end
end


---------------------------------------------------
-- EasyMail.SetDefaults
---------------------------------------------------
function EasyMail.SetDefaults()
	EasyMail_SavedVars[curRealm][curFaction].LastAddressee = {};
	EasyMail_SavedVars[curRealm][curFaction].MailListLen = EasyMail_Defaults.MailListLen;
	for key, value in pairs(EasyMail_Defaults) do
		if (key ~= "MailListLen" and key ~= "Language") then
			EasyMail_SavedVars[key] = value;
		end
	end
end


---------------------------------------------------
-- EasyMail.OptionsDefault
---------------------------------------------------
function EasyMail.OptionsDefault()
	EasyMail.SetDefaults();
	EasyMail.UpdateInterface();
	EasyMail.OptionsRefresh();
end


---------------------------------------------------
-- EasyMail.UpdateInterface
---------------------------------------------------
function EasyMail.UpdateInterface()
	local list = EasyMail_SavedVars[curRealm][curFaction].EasyMailList;
	local newLen = EasyMail_SavedVars[curRealm][curFaction].MailListLen;

	-- Remove oldest entries when the list is longer than the new length
	while (#list > newLen) do
		tremove(list, 1);
	end

	if (EasyMail_SavedVars.AutoAdd == "Y") then
		EasyMail.SaveAddressee(UnitName("player"), 1);
	end

	-- Ask for fresh guild and friend lists
	EasyMail.ResetMarkAll();
	EasyMail.SortList();
	EasyMail.TruncateHistory(EasyMail_SavedVars.HistLen);
	EasyMail.ApplyElements();
end


---------------------------------------------------
-- Settings panel definition
-- One section per addon element. Labels and tooltips are global string
-- names, looked up when drawn so a language change applies at once.
---------------------------------------------------
local function On(key)
	return EasyMail_SavedVars[key] == "Y";
end

local function Check(key, label, tip, enabled)
	return { kind = "check", key = key, label = label, tip = tip, enabled = enabled };
end

local function Number(key, label, tip, min, max)
	return { kind = "number", key = key, label = label, tip = tip, min = min, max = max };
end

local function Button(label, tip, click)
	return { kind = "button", label = label, tip = tip, click = click };
end

local function Language(code, label, text)
	return { kind = "language", code = code, label = label, text = text,
		tip = code == "auto" and "EASYMAIL_LANG_AUTO_TT" or "EASYMAIL_LANG_TT" };
end

local function CheckBoxesOn()
	return On("ShowCheckBoxes");
end

local sections = {
	{ "LANGUAGE", columns = 4,
		Language("auto", "EASYMAIL_LANG_AUTO"),
		Language("enUS", nil, "English"),
		Language("deDE", nil, "Deutsch"),
		Language("ruRU", nil, "Русский") },
	{ "ADDRESS",
		Check("BlizzList", "EASYMAIL_CONFIG_BLIZZLIST", "EASYMAIL_BLIZZLISTHELPMSG"),
		Check("Inclusive", "EASYMAIL_CONFIG_INCLUSIVE", "EASYMAIL_INCLUSIVEHELPMSG",
			function() return not On("BlizzList") end) },
	{ "DROPDOWN",
		Check("HideDrop", "EASYMAIL_CONFIG_HIDEDROP", "EASYMAIL_HIDEDROPHELPMSG"),
		Number("DropRows", "EASYMAIL_CONFIG_DROPROWS", "EASYMAIL_DROPROWS_TT", 5, 15),
		Check("Friends", "EASYMAIL_CONFIG_FRIENDS", "EASYMAIL_FRIENDSHELPMSG"),
		Check("Guild", "EASYMAIL_CONFIG_GUILD", "EASYMAIL_GUILDHELPMSG") },
	{ "RECENT",
		Check("AutoAdd", "EASYMAIL_CONFIG_AUTOADD", "EASYMAIL_AUTOADDHELPMSG"),
		Number("MailListLen", "EASYMAIL_CONFIG_MAXLEN", "EASYMAIL_MAXLENHELPMSG",
			EasyMail.minListLen, EasyMail.maxListLen),
		Button("EASYMAIL_CONFIG_CLEARLISTBTNTEXT", "EASYMAIL_CLEARHELPMSG",
			function() StaticPopup_Show("EASYMAIL_CLEARLIST") end) },
	{ "SEND",
		Check("AutoSubject", "EASYMAIL_CONFIG_AUTOSUBJECT", "EASYMAIL_AUTOSUBJECT_TT"),
		Check("OpenBags", "EASYMAIL_CONFIG_OPENBAGS", "EASYMAIL_OPENBAGS_TT"),
		Check("SentMsg", "EASYMAIL_CONFIG_SENTMSG", "EASYMAIL_SENTMSG_TT") },
	{ "SELECT",
		Check("ShowCheckBoxes", "EASYMAIL_CONFIG_CHECKBOXES", "EASYMAIL_CHECKBOXES_TT"),
		Check("ShowSelectButtons", "EASYMAIL_CONFIG_SELECTBUTTONS", "EASYMAIL_SELECTBUTTONS_TT", CheckBoxesOn),
		Check("ShowGetAll", "EASYMAIL_CONFIG_GETBUTTON", "EASYMAIL_GETBUTTON_TT", CheckBoxesOn),
		Check("DelPending", "EASYMAIL_CONFIG_DELPENDING", "EASYMAIL_DELPENDINGHELPMSG", CheckBoxesOn) },
	{ "OPENALL",
		Check("OpenAll", "EASYMAIL_CONFIG_OPENALL", "EASYMAIL_OPENALLHELPMSG") },
	{ "RIGHTCLICK",
		Check("ClickGet", "EASYMAIL_CONFIG_CLICKGET", "EASYMAIL_CLICKGETHELPMSG"),
		Check("ClickDel", "EASYMAIL_CONFIG_CLICKDEL", "EASYMAIL_CLICKDELHELPMSG"),
		Check("DelPrompt", "EASYMAIL_CONFIG_DELPROMPT", "EASYMAIL_DELPROMPTHELPMSG",
			function() return On("ClickDel") end) },
	{ "INBOXTIP",
		Check("TextTooltip", "EASYMAIL_CONFIG_TOOLTIP", "EASYMAIL_TOOLTIPHELPMSG") },
	{ "TAKEALL",
		Check("ShowAttButton", "EASYMAIL_CONFIG_ATTBUTTON", "EASYMAIL_ATTBUTTON_TT"),
		Number("AttTimeout", "EASYMAIL_CONFIG_TIMEOUT", "EASYMAIL_TIMEOUT_TT", 3, 30) },
	{ "FORWARD",
		Check("ShowForward", "EASYMAIL_CONFIG_FORWARD", "EASYMAIL_FORWARD_TT") },
	{ "MONEY",
		Check("Money", "EASYMAIL_CONFIG_MONEY", "EASYMAIL_MONEYHELPMSG"),
		Check("Total", "EASYMAIL_CONFIG_TOTAL", "EASYMAIL_TOTALHELPMSG") },
	{ "HISTBTN",
		Check("ShowHistButton", "EASYMAIL_CONFIG_HISTBUTTON", "EASYMAIL_HISTBUTTON_TT") },
	{ "HISTORY", columns = 3,
		Number("HistLen", "EASYMAIL_CONFIG_HISTLEN", "EASYMAIL_HISTLENHELPMSG", 0, 9999),
		Check("MoveHFrame", "EASYMAIL_L_OptMoveHFrame", "EASYMAIL_L_OptMoveHFrameTT"),
		{ kind = "break" },
		Button("EASYMAIL_BTN_OPENHIST", "EASYMAIL_BTN_OPENHIST_TT",
			function() EasyMail.OpenHistory() end),
		Button("EASYMAIL_BTN_RESETPOS", "EASYMAIL_BTN_RESETPOS_TT",
			function() EasyMail.ResetHistoryPosition() end),
		Button("EASYMAIL_BTN_CLEARHIST", "EASYMAIL_BTN_CLEARHIST_TT",
			function() StaticPopup_Show("EASYMAIL_CLEARHISTORY") end) },
	{ "CALENDAR",
		Check("MoveCalendar", "EASYMAIL_CONFIG_CALENDAR", "EASYMAIL_CALENDAR_TT",
			function() return EasyMail.isMists end) },
};

StaticPopupDialogs["EASYMAIL_RESETDEFAULTS"] = {
	text = "",
	button1 = YES,
	button2 = NO,
	OnAccept = function() EasyMail.OptionsDefault() end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1
};


---------------------------------------------------
-- Settings panel widgets
---------------------------------------------------
local panel = CreateFrame("Frame", "EasyMail_OptionsPanel");
panel:Hide();
panel.name = EASYMAIL_ADDONNAME;

local scroll = CreateFrame("ScrollFrame", "EasyMail_OptionsScrollFrame", panel, "UIPanelScrollFrameTemplate");
scroll:SetPoint("TOPLEFT", 8, -52);
scroll:SetPoint("BOTTOMRIGHT", -30, 8);

local content = CreateFrame("Frame", nil, scroll);
content:SetSize(600, 100);
scroll:SetScrollChild(content);

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge");
title:SetPoint("TOPLEFT", 16, -16);
title:SetText(EASYMAIL_ADDONNAME);

local widgets = {};
local headers = {};
local defaultsButton;

local function SetTip(frame, getTitle, getText)
	frame:SetScript("OnEnter", function(self)
		EasyMail_ShowTip(self, "ANCHOR_RIGHT", { getTitle(), getText() });
	end);
	frame:SetScript("OnLeave", EasyMail_HideTip);
end

local function SetButtonText(button, text, forceCyrillic)
	button:SetNormalFontObject(EasyMail_Font("GameFontNormal", forceCyrillic));
	button:SetHighlightFontObject(EasyMail_Font("GameFontHighlight", forceCyrillic));
	button:SetDisabledFontObject(EasyMail_Font("GameFontDisable", forceCyrillic));
	button:SetText(text);
	button:SetWidth(button:GetFontString():GetStringWidth() + 28);
end

local function Label(item)
	if (item.text) then
		return item.text;
	end
	local text = _G[item.label] or item.label;
	-- "Label (min - max)" for numbers that have a %i pair
	if (item.kind == "number" and strfind(text, "%i", 1, true)) then
		text = format(text, item.min, item.max);
	end
	return text;
end

local function GetNumber(item)
	if (item.key == "MailListLen") then
		return EasyMail_SavedVars[curRealm][curFaction].MailListLen;
	end
	return EasyMail_SavedVars[item.key];
end

local function CommitNumber(box, item)
	local value = tonumber(box:GetText());
	if (value) then
		value = max(item.min, min(item.max, floor(value)));
		if (value ~= GetNumber(item)) then
			if (item.key == "MailListLen") then
				EasyMail_SavedVars[curRealm][curFaction].MailListLen = value;
			else
				EasyMail_SavedVars[item.key] = value;
			end
			EasyMail.UpdateInterface();
		end
	end
	box:SetText(tostring(GetNumber(item)));
	box:SetCursorPosition(0);
end

local function CreateWidget(item, index)
	local name = "EasyMail_Option" .. index;
	local widget = { item = item };
	local frame;

	if (item.kind == "check" or item.kind == "language") then
		frame = CreateFrame("CheckButton", name, content, "UICheckButtonTemplate");
		frame:SetSize(26, 26);
		frame:SetScript("OnClick", function(self)
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);
			if (item.kind == "language") then
				EasyMail.SetLanguage(item.code);
			else
				EasyMail_SavedVars[item.key] = self:GetChecked() and "Y" or "N";
				EasyMail.UpdateInterface();
				EasyMail.OptionsRefresh();
			end
		end);
	elseif (item.kind == "number") then
		frame = CreateFrame("EditBox", name, content, "InputBoxTemplate");
		frame:SetSize(44, 20);
		frame:SetAutoFocus(false);
		frame:SetNumeric(true);
		frame:SetMaxLetters(4);
		frame:SetScript("OnEnterPressed", function(self) self:ClearFocus() end);
		frame:SetScript("OnEditFocusLost", function(self) CommitNumber(self, item) end);
		frame:SetScript("OnEscapePressed", function(self)
			self:SetText(tostring(GetNumber(item)));
			self:ClearFocus();
		end);
	else
		frame = CreateFrame("Button", name, content, "UIPanelButtonTemplate");
		frame:SetSize(120, 22);
		frame:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON);
			item.click();
		end);
	end

	if (item.kind ~= "button") then
		widget.label = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight");
		widget.label:SetJustifyH("LEFT");
		widget.label:SetWordWrap(true);
		widget.label:SetPoint("LEFT", frame, "RIGHT", item.kind == "number" and 6 or 2, 0);
	end

	SetTip(frame,
		function() return Label(item) end,
		function() return _G[item.tip] end);

	widget.frame = frame;
	return widget;
end

local function CreateHeader(section)
	local header = {};
	-- A frame behind the title gives the header its own tooltip
	header.hover = CreateFrame("Frame", nil, content);
	header.hover:SetHeight(18);
	header.hover:EnableMouse(true);
	header.text = header.hover:CreateFontString(nil, "ARTWORK", "GameFontNormal");
	header.text:SetPoint("LEFT");
	header.line = content:CreateTexture(nil, "ARTWORK");
	header.line:SetColorTexture(1, .82, 0, .3);
	header.line:SetHeight(1);
	header.key = "EASYMAIL_SEC_" .. section[1];
	SetTip(header.hover,
		function() return _G[header.key] end,
		function() return _G[header.key .. "_TT"] end);
	return header;
end

local function Build()
	local index = 0;
	for s, section in ipairs(sections) do
		headers[s] = CreateHeader(section);
		widgets[s] = {};
		for i = 2, #section do
			index = index + 1;
			local item = section[i];
			widgets[s][i - 1] = item.kind == "break" and { item = item } or CreateWidget(item, index);
		end
	end

	defaultsButton = CreateFrame("Button", "EasyMail_OptionsDefaultsButton", panel, "UIPanelButtonTemplate");
	defaultsButton:SetSize(110, 22);
	defaultsButton:SetPoint("TOPRIGHT", -36, -16);
	defaultsButton:SetScript("OnClick", function()
		StaticPopupDialogs["EASYMAIL_RESETDEFAULTS"].text = EASYMAIL_CONFIG_DEFAULTEXT;
		StaticPopup_Show("EASYMAIL_RESETDEFAULTS");
	end);
	SetTip(defaultsButton,
		function() return EASYMAIL_DEFAULTS_BTN end,
		function() return EASYMAIL_DEFAULTS_TT end);
end

-- Sets every text and places the controls in columns
local function Layout()
	local width = scroll:GetWidth();
	if (not width or width < 300) then
		width = 600;
	end
	content:SetWidth(width);
	SetButtonText(defaultsButton, EASYMAIL_DEFAULTS_BTN);

	local y = -4;
	for s, section in ipairs(sections) do
		local header = headers[s];
		header.text:SetFontObject(EasyMail_Font("GameFontNormal"));
		header.text:SetText(_G[header.key]);
		header.hover:SetWidth(header.text:GetStringWidth() + 4);
		header.hover:ClearAllPoints();
		header.hover:SetPoint("TOPLEFT", 8, y);
		header.line:ClearAllPoints();
		header.line:SetPoint("TOPLEFT", 8, y - 19);
		header.line:SetWidth(width - 16);
		y = y - 24;

		local columns = section.columns or 2;
		local cell = (width - 16) / columns;
		local column = 0;
		for _, widget in ipairs(widgets[s]) do
			local item = widget.item;
			if (item.kind == "break") then
				if (column > 0) then
					column, y = 0, y - 38;
				end
			else
				local x = 8 + column * cell;
				local frame = widget.frame;
				frame:ClearAllPoints();
				if (item.kind == "button") then
					SetButtonText(frame, Label(item));
					frame:SetPoint("TOPLEFT", x, y - 4);
				else
					-- Native language names need the Cyrillic-capable font on any client
					widget.label:SetFontObject(EasyMail_Font("GameFontHighlight", item.code == "ruRU"));
					widget.label:SetWidth(cell - (item.kind == "number" and 60 or 36));
					widget.label:SetText(Label(item));
					if (item.kind == "number") then
						frame:SetPoint("TOPLEFT", x + 8, y - 5);
					else
						frame:SetPoint("TOPLEFT", x, y - 2);
					end
				end
				column = column + 1;
				if (column == columns) then
					column, y = 0, y - 38;
				end
			end
		end
		if (column > 0) then
			y = y - 38;
		end
		y = y - 10;
	end
	content:SetHeight(-y);
end


---------------------------------------------------
-- EasyMail.OptionsRefresh
---------------------------------------------------
local function Draw()
	-- Don't leave the page empty if the login setup did not get this far
	if (curRealm == "") then
		EasyMail_SavedVars = EasyMail_SavedVars or {};
		EasyMail.SetupOptions();
		EasyMail_ApplyStrings(EasyMail_SavedVars.Language);
	end
	Layout();

	for s in ipairs(sections) do
		for _, widget in ipairs(widgets[s]) do
			local item, frame = widget.item, widget.frame;
			local enabled = not item.enabled or item.enabled();

			if (item.kind == "check") then
				frame:SetChecked(On(item.key));
			elseif (item.kind == "language") then
				frame:SetChecked(EasyMail_SavedVars.Language == item.code);
			elseif (item.kind == "number" and not frame:HasFocus()) then
				frame:SetText(tostring(GetNumber(item)));
				frame:SetCursorPosition(0);
			end

			if (item.kind == "check") then
				frame:SetEnabled(enabled and true or false);
				widget.label:SetAlpha(enabled and 1 or .4);
			end
		end
	end
end

function EasyMail.OptionsRefresh()
	if (not defaultsButton) then
		return;
	end
	-- Report drawing errors in chat instead of showing a blank page
	local ok, err = pcall(Draw);
	if (not ok) then
		print("EasyMail settings error: " .. tostring(err));
	end
end


Build();
panel:SetScript("OnShow", EasyMail.OptionsRefresh);
panel.OnRefresh = EasyMail.OptionsRefresh;

-- Register the settings page on load, without waiting for the mail setup
easymail_options_category = Settings.RegisterCanvasLayoutCategory(panel, panel.name);
Settings.RegisterAddOnCategory(easymail_options_category);

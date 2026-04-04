--[[
  LazyDudu
  Feral Druid rotation helper for Turtle WoW.
  Currently supports: Bear Tank (FeralBear.lua)
  By: Marco
]]--

-- ============================================================
-- Config init
-- ============================================================
function LazyDudu_Configuration_Init()
  if not LazyDudu_Configuration then
    LazyDudu_Configuration = {};
  end
  local cfg = LazyDudu_Configuration;
  if cfg["Debug"]       == nil then cfg["Debug"]       = false; end
  if cfg["MaulRage"]    == nil then cfg["MaulRage"]    = 35;    end
  if cfg["SwipeRage"]   == nil then cfg["SwipeRage"]   = 50;    end
  if cfg["RakeEnergy"]  == nil then cfg["RakeEnergy"]  = 35;    end
  if cfg["ClawEnergy"]  == nil then cfg["ClawEnergy"]  = 40;    end
  if cfg["IdolOfFerocity"] == nil then cfg["IdolOfFerocity"] = false; end
  if cfg["MinimapAngle"] == nil then cfg["MinimapAngle"] = 210;  end
end

-- ============================================================
-- Utility
-- ============================================================
local function Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(msg);
  end
end

function LazyDudu_Debug(msg)
  if LazyDudu_Configuration and LazyDudu_Configuration["Debug"] and DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cff888888[LazyDudu]|r " .. msg);
  end
end

-- ============================================================
-- Main entry point - dispatches to spec rotation
-- ============================================================
function LazyDudu_Run()
  local _, class = UnitClass("player");
  if class ~= "DRUID" then return; end

  if LazyDudu_IsInBearForm() then
    LazyDudu_Bear();
  elseif LazyDudu_IsInCatForm() then
    LazyDudu_Cat();
  end
end

-- ============================================================
-- Minimap Button
-- ============================================================
local _configFrame;
local _isDragging = false;

local _minimapBtn = CreateFrame("Button", "LazyDuduMinimapButton", Minimap);
_minimapBtn:SetWidth(31);
_minimapBtn:SetHeight(31);
_minimapBtn:SetFrameStrata("MEDIUM");
_minimapBtn:SetFrameLevel(8);
_minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");
_minimapBtn:SetMovable(true);

local _minimapIcon = _minimapBtn:CreateTexture(nil, "BACKGROUND");
_minimapIcon:SetTexture("Interface\\Icons\\Ability_Racial_BearForm");
_minimapIcon:SetWidth(20);
_minimapIcon:SetHeight(20);
_minimapIcon:SetPoint("CENTER", _minimapBtn, "CENTER", 0, 0);

local _minimapBorder = _minimapBtn:CreateTexture(nil, "OVERLAY");
_minimapBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder");
_minimapBorder:SetWidth(56);
_minimapBorder:SetHeight(56);
_minimapBorder:SetPoint("TOPLEFT", _minimapBtn, "TOPLEFT", 0, 0);

local function MinimapUpdatePosition()
  local angle = (LazyDudu_Configuration and LazyDudu_Configuration["MinimapAngle"]) or 210;
  local rad = math.rad(angle);
  _minimapBtn:ClearAllPoints();
  _minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * 80, math.sin(rad) * 80);
end

_minimapBtn:RegisterForDrag("LeftButton");
_minimapBtn:SetScript("OnDragStart", function() _isDragging = true; end);
_minimapBtn:SetScript("OnDragStop",  function() _isDragging = false; end);
_minimapBtn:SetScript("OnUpdate", function()
  if not _isDragging then return; end
  local mx, my = Minimap:GetCenter();
  local scale  = UIParent:GetEffectiveScale();
  local cx, cy = GetCursorPosition();
  cx = cx / scale; cy = cy / scale;
  local angle = math.deg(math.atan2(cy - my, cx - mx));
  LazyDudu_Configuration["MinimapAngle"] = angle;
  MinimapUpdatePosition();
end);

_minimapBtn:RegisterForClicks("LeftButtonUp");
_minimapBtn:SetScript("OnClick", function()
  if arg1 == "LeftButton" then
    if _configFrame:IsShown() then
      _configFrame:Hide();
    else
      if LazyDudu_Configuration then LazyDudu_ConfigFrame_Refresh(); end
      _configFrame:Show();
    end
  end
end);

_minimapBtn:SetScript("OnEnter", function()
  GameTooltip:SetOwner(_minimapBtn, "ANCHOR_LEFT");
  GameTooltip:AddLine("|cffff8800LazyDudu|r - Feral Druid");
  GameTooltip:AddLine("Left-click: Open config", 0.7, 0.7, 0.7);
  GameTooltip:AddLine("/lazydudu config", 0.7, 0.7, 0.7);
  GameTooltip:AddLine("Drag: Move icon", 0.7, 0.7, 0.7);
  GameTooltip:Show();
end);
_minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide(); end);

-- ============================================================
-- Config Frame helpers
-- ============================================================
local _maulRageVal;
local _swipeRageVal;
local _rakeEnergyVal;
local _clawEnergyVal;
local _idolCheckbox;

local function MakeLabel(parent, text, x, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
  fs:SetText(text);
  return fs;
end

local function MakeSlider(name, parent, minV, maxV, step, x, y, width, onChangeFn)
  local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate");
  s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
  s:SetWidth(width or 260);
  s:SetMinMaxValues(minV, maxV);
  s:SetValueStep(step);
  getglobal(name .. "Low"):SetText(minV);
  getglobal(name .. "High"):SetText(maxV);
  getglobal(name .. "Text"):SetText("");
  s:SetScript("OnValueChanged", onChangeFn);
  return s;
end

-- ============================================================
-- Config Frame
-- ============================================================
_configFrame = CreateFrame("Frame", "LazyDuduConfigFrame", UIParent);
_configFrame:SetWidth(300);
_configFrame:SetHeight(400);
_configFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 50);
_configFrame:SetBackdrop({
  bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 },
});
_configFrame:SetFrameStrata("DIALOG");
_configFrame:EnableMouse(true);
_configFrame:SetMovable(true);
_configFrame:RegisterForDrag("LeftButton");
_configFrame:SetScript("OnDragStart", function() _configFrame:StartMoving(); end);
_configFrame:SetScript("OnDragStop",  function() _configFrame:StopMovingOrSizing(); end);
_configFrame:SetScript("OnShow", function()
  if LazyDudu_Configuration then LazyDudu_ConfigFrame_Refresh(); end
end);
_configFrame:Hide();
table.insert(UISpecialFrames, "LazyDuduConfigFrame");

local _cfgTitle = _configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal");
_cfgTitle:SetPoint("TOP", _configFrame, "TOP", 0, -16);
_cfgTitle:SetText(LAZYDUDU_UI_TITLE);

local _cfgClose = CreateFrame("Button", "LazyDuduConfigClose", _configFrame, "UIPanelCloseButton");
_cfgClose:SetPoint("TOPRIGHT", _configFrame, "TOPRIGHT", -4, -4);
_cfgClose:SetScript("OnClick", function() _configFrame:Hide(); end);

local _div = _configFrame:CreateTexture(nil, "ARTWORK");
_div:SetHeight(1);
_div:SetPoint("TOPLEFT",  _configFrame, "TOPLEFT",  14, -36);
_div:SetPoint("TOPRIGHT", _configFrame, "TOPRIGHT", -14, -36);
_div:SetTexture(0.5, 0.5, 0.5, 0.8);

-- Bear section header
local _bearHeader = _configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal");
_bearHeader:SetPoint("TOPLEFT", _configFrame, "TOPLEFT", 14, -44);
_bearHeader:SetText("|cffff8800" .. LAZYDUDU_UI_BEAR_HEADER .. "|r");

MakeLabel(_configFrame, LAZYDUDU_UI_MAUL_RAGE, 14, -62);
_maulRageVal = MakeLabel(_configFrame, "", 200, -62);
MakeSlider("LazyDuduMaulRage", _configFrame, 7, 80, 1, 14, -82, 260, function()
  local v = math.floor(this:GetValue());
  LazyDudu_Configuration["MaulRage"] = v;
  _maulRageVal:SetText(v);
end);

MakeLabel(_configFrame, LAZYDUDU_UI_SWIPE_RAGE, 14, -118);
_swipeRageVal = MakeLabel(_configFrame, "", 200, -118);
MakeSlider("LazyDuduSwipeRage", _configFrame, 15, 100, 1, 14, -138, 260, function()
  local v = math.floor(this:GetValue());
  LazyDudu_Configuration["SwipeRage"] = v;
  _swipeRageVal:SetText(v);
end);

-- Divider between bear and cat
local _div2 = _configFrame:CreateTexture(nil, "ARTWORK");
_div2:SetHeight(1);
_div2:SetPoint("TOPLEFT",  _configFrame, "TOPLEFT",  14, -172);
_div2:SetPoint("TOPRIGHT", _configFrame, "TOPRIGHT", -14, -172);
_div2:SetTexture(0.5, 0.5, 0.5, 0.8);

-- Cat section header
local _catHeader = _configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal");
_catHeader:SetPoint("TOPLEFT", _configFrame, "TOPLEFT", 14, -180);
_catHeader:SetText("|cffff8800" .. LAZYDUDU_UI_CAT_HEADER .. "|r");

MakeLabel(_configFrame, LAZYDUDU_UI_RAKE_ENERGY, 14, -198);
_rakeEnergyVal = MakeLabel(_configFrame, "", 200, -198);
MakeSlider("LazyDuduRakeEnergy", _configFrame, 20, 50, 1, 14, -218, 260, function()
  local v = math.floor(this:GetValue());
  LazyDudu_Configuration["RakeEnergy"] = v;
  _rakeEnergyVal:SetText(v);
end);

MakeLabel(_configFrame, LAZYDUDU_UI_CLAW_ENERGY, 14, -254);
_clawEnergyVal = MakeLabel(_configFrame, "", 200, -254);
MakeSlider("LazyDuduClawEnergy", _configFrame, 20, 55, 1, 14, -274, 260, function()
  local v = math.floor(this:GetValue());
  LazyDudu_Configuration["ClawEnergy"] = v;
  _clawEnergyVal:SetText(v);
end);

-- Idol of Ferocity checkbox
_idolCheckbox = CreateFrame("CheckButton", "LazyDuduIdolCheck", _configFrame, "UICheckButtonTemplate");
_idolCheckbox:SetPoint("TOPLEFT", _configFrame, "TOPLEFT", 10, -306);
_idolCheckbox:SetWidth(24);
_idolCheckbox:SetHeight(24);
getglobal("LazyDuduIdolCheckText"):SetText(LAZYDUDU_UI_IDOL_OF_FEROCITY);
_idolCheckbox:SetScript("OnClick", function()
  local checked = (this:GetChecked() == 1);
  LazyDudu_Configuration["IdolOfFerocity"] = checked;
  if checked then
    LazyDudu_Configuration["RakeEnergy"] = 32;
    LazyDudu_Configuration["ClawEnergy"] = 37;
  else
    LazyDudu_Configuration["RakeEnergy"] = 35;
    LazyDudu_Configuration["ClawEnergy"] = 40;
  end
  LazyDudu_ConfigFrame_Refresh();
end);

local _note = _configFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
_note:SetPoint("TOPLEFT", _configFrame, "TOPLEFT", 14, -340);
_note:SetText("|cff888888Thresholds control when abilities are used.\nIdol checkbox auto-sets Rake/Claw energy costs.|r");

-- ============================================================
-- Config Frame Refresh
-- ============================================================
function LazyDudu_ConfigFrame_Refresh()
  local cfg = LazyDudu_Configuration;
  getglobal("LazyDuduMaulRage"):SetValue(cfg["MaulRage"]);
  getglobal("LazyDuduSwipeRage"):SetValue(cfg["SwipeRage"]);
  _maulRageVal:SetText(cfg["MaulRage"]);
  _swipeRageVal:SetText(cfg["SwipeRage"]);
  getglobal("LazyDuduRakeEnergy"):SetValue(cfg["RakeEnergy"]);
  getglobal("LazyDuduClawEnergy"):SetValue(cfg["ClawEnergy"]);
  _rakeEnergyVal:SetText(cfg["RakeEnergy"]);
  _clawEnergyVal:SetText(cfg["ClawEnergy"]);
  _idolCheckbox:SetChecked(cfg["IdolOfFerocity"]);
end

-- ============================================================
-- Slash Command
-- ============================================================
function LazyDudu_SlashCommand(msg)
  local _, _, command = string.find(msg, "([%w%p]+)");
  if command then command = string.lower(command); end

  if command == nil or command == "" then
    LazyDudu_Run();
  elseif command == "config" then
    if _configFrame:IsShown() then
      _configFrame:Hide();
    else
      if LazyDudu_Configuration then LazyDudu_ConfigFrame_Refresh(); end
      _configFrame:Show();
    end
  elseif command == "debug" then
    LazyDudu_Configuration["Debug"] = not LazyDudu_Configuration["Debug"];
    local state = LazyDudu_Configuration["Debug"] and SLASH_LAZYDUDU_ENABLED or SLASH_LAZYDUDU_DISABLED;
    Print("|cffffff00[LazyDudu]|r " .. SLASH_LAZYDUDU_DEBUG .. " " .. state .. ".");
  else
    Print("|cffffff00[LazyDudu]|r " .. SLASH_LAZYDUDU_HELP);
  end
end

-- ============================================================
-- Event Handlers
-- ============================================================
function LazyDudu_OnLoad()
  this:RegisterEvent("VARIABLES_LOADED");
  this:RegisterEvent("PLAYER_LEAVE_COMBAT");
  this:RegisterEvent("PLAYER_TARGET_CHANGED");
  this:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE");

  SlashCmdList["LAZYDUDU"] = LazyDudu_SlashCommand;
  SLASH_LAZYDUDU1 = "/lazydudu";
  SLASH_LAZYDUDU2 = "/ldd";

  SlashCmdList["LAZYDUDUSHRED"] = function() LazyDudu_CatShred(); end;
  SLASH_LAZYDUDUSHRED1 = "/lazydudushred";
  SLASH_LAZYDUDUSHRED2 = "/ldshred";
end

function LazyDudu_OnEvent(event)
  if event == "VARIABLES_LOADED" then
    LazyDudu_Configuration_Init();
    MinimapUpdatePosition();
    LazyDudu_Bear_Reset();
    LazyDudu_Cat_Reset();
    Print("|cffffff00[LazyDudu]|r Bear Tank + Cat DPS loaded. Keybind or |cffffff00/lazydudu|r.");
  end

  LazyDudu_Bear_OnEvent(event);
  LazyDudu_Cat_OnEvent(event);
end

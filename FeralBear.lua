--[[
  FeralBear.lua - Bear Tank rotation module for LazyDudu.
  Called by LazyDudu_Run() when in Bear Form / Dire Bear Form.

  Priority:
    1. Savage Bite (25 rage) - whenever off cooldown
    2. Maul (7 rage)         - when rage >= configurable threshold (default 35)
    3. Swipe (15 rage)       - when rage >= configurable threshold (default 50)
]]--

-- ============================================================
-- Spell helpers
-- ============================================================
local function SpellId(spellname)
  local id = 1;
  for i = 1, GetNumSpellTabs() do
    local _, _, _, numSpells = GetSpellTabInfo(i);
    for j = 1, numSpells do
      if GetSpellName(id, BOOKTYPE_SPELL) == spellname then
        return id;
      end
      id = id + 1;
    end
  end
  return nil;
end

local function SpellReady(spellname)
  local id = SpellId(spellname);
  if id then
    local start, duration = GetSpellCooldown(id, BOOKTYPE_SPELL);
    if start == 0 and duration == 0 then
      return true;
    end
  end
  return nil;
end

local function SpellCooldownRemaining(spellname)
  local id = SpellId(spellname);
  if id then
    local start, duration = GetSpellCooldown(id, BOOKTYPE_SPELL);
    if start and start > 0 and duration and duration > 0 then
      return (start + duration) - GetTime();
    end
  end
  return 0;
end

local function IsSpellQueued(spellname)
  for slot = 1, 120 do
    if IsCurrentAction(slot) and HasAction(slot) then
      LazyDudu_Tooltip:SetAction(slot);
      local text = LazyDudu_TooltipTextLeft1:GetText();
      if text and text == spellname then
        return true;
      end
    end
  end
  return false;
end

local function Cast(name, rageCost, currentRage)
  if SpellReady(name) and currentRage >= rageCost then
    CastSpellByName(name);
    return true;
  end
  return false;
end

-- ============================================================
-- Hidden tooltip for spell name scanning
-- ============================================================
local _tt = CreateFrame("GameTooltip", "LazyDudu_Tooltip", UIParent, "GameTooltipTemplate");
_tt:SetOwner(UIParent, "ANCHOR_NONE");

-- ============================================================
-- Bear Form detection
-- ============================================================
function LazyDudu_IsInBearForm()
  for i = 1, GetNumShapeshiftForms() do
    local _, _, active = GetShapeshiftFormInfo(i);
    if active then
      local _, name = GetShapeshiftFormInfo(i);
      if name == "Bear Form" or name == "Dire Bear Form" then
        return true;
      end
    end
  end
  return false;
end

-- ============================================================
-- Bear rotation (called by LazyDudu_Run)
-- ============================================================
function LazyDudu_Bear()
  if not UnitExists("target") then return; end
  if UnitIsDead("target") then return; end
  if not LazyDudu_IsInBearForm() then return; end

  local rage = UnitMana("player");
  local cfg  = LazyDudu_Configuration;

  -- Lower Maul/Swipe thresholds by 10 when Savage Bite CD > 2s
  local sbCD = SpellCooldownRemaining(ABILITY_SAVAGE_BITE_BEAR);
  local rageDiscount = (sbCD > 2) and 10 or 0;
  local maulThresh  = cfg["MaulRage"]  - rageDiscount;
  local swipeThresh = cfg["SwipeRage"] - rageDiscount;

  LazyDudu_Debug("STATE: " .. rage .. " rage | SB CD: " .. string.format("%.1f", sbCD) .. "s | discount: " .. rageDiscount);

  -- Priority 1: Savage Bite (25 rage, off cooldown)
  if Cast(ABILITY_SAVAGE_BITE_BEAR, 25, rage) then
    LazyDudu_Debug("Savage Bite (" .. rage .. " rage)");
    return;
  end

  -- Priority 2: Maul (queue next-attack if not already queued)
  local maulQueued = IsSpellQueued(ABILITY_MAUL_BEAR);
  if not maulQueued and rage >= maulThresh then
    if Cast(ABILITY_MAUL_BEAR, 7, rage) then
      LazyDudu_Debug("Maul queued (" .. rage .. " rage, thresh " .. maulThresh .. ")");
    end
  end

  -- Priority 3: Swipe (instant, fires alongside queued Maul)
  if rage >= swipeThresh then
    if Cast(ABILITY_SWIPE_BEAR, 15, rage) then
      LazyDudu_Debug("Swipe (" .. rage .. " rage, thresh " .. swipeThresh .. ")");
      return;
    end
  end
end

-- ============================================================
-- Event handler (called by LazyDudu_OnEvent)
-- ============================================================
function LazyDudu_Bear_OnEvent(event)
  -- Reserved for future buff/debuff tracking
end

function LazyDudu_Bear_Reset()
  -- Reserved for future state reset
end

--[[
  FeralCat.lua - Cat DPS rotation module for LazyDudu.
  Called by LazyDudu_Run() when in Cat Form.

  Talent: Carnage 2/2 - Ferocious Bite has 20% chance per CP to
         refresh active Rake+Rip and grant a bonus CP.

  Priority:
    1. Tiger's Fury (30 energy) - keep buff up always (18s duration)
    2. Rake (35 energy, 32 w/ Idol of Ferocity) - apply if missing on target
    3. Rip (30 energy, 4+ CP)   - apply if missing on target
    4. Ferocious Bite (35 energy) - main finisher, refreshes bleeds via Carnage
         >= 4 CP if a bleed is about to expire (< 4s)
         5 CP otherwise (100% Carnage chance)
    5. Claw (40 energy, 37 w/ Idol of Ferocity) - filler CP builder (+10% dmg per bleed)
]]--

-- ============================================================
-- Spell helpers (shared pattern with FeralBear)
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

local function Cast(name, energyCost, currentEnergy)
  if SpellReady(name) and currentEnergy >= energyCost then
    CastSpellByName(name);
    return true;
  end
  return false;
end

-- ============================================================
-- Buff / Debuff helpers
-- ============================================================
local function HasPlayerBuff(textureName)
  local idx = 0;
  while GetPlayerBuff(idx) >= 0 do
    local texture = GetPlayerBuffTexture(GetPlayerBuff(idx));
    if texture and string.find(texture, textureName) then
      return true;
    end
    idx = idx + 1;
  end
  return false;
end

local function TargetDebuffRemaining(debuffName)
  -- Use pfUI's libdebuff (nampower-backed) for accurate debuff tracking
  if pfUI and pfUI.api and pfUI.api.libdebuff then
    for i = 1, 16 do
      local name, _, _, _, _, _, timeleft = pfUI.api.libdebuff:UnitDebuff("target", i);
      if not name then break; end
      if name == debuffName and timeleft and timeleft > 0 then
        return timeleft;
      end
    end
  end
  return 0;
end

-- ============================================================
-- Cat Form detection
-- ============================================================
function LazyDudu_IsInCatForm()
  for i = 1, GetNumShapeshiftForms() do
    local _, _, active = GetShapeshiftFormInfo(i);
    if active then
      local _, name = GetShapeshiftFormInfo(i);
      if name == "Cat Form" then
        return true;
      end
    end
  end
  return false;
end

-- ============================================================
-- Cat rotation (called by LazyDudu_Run)
-- ============================================================
function LazyDudu_Cat()
  if not UnitExists("target") then return; end
  if UnitIsDead("target") then return; end
  if not LazyDudu_IsInCatForm() then return; end

  local energy = UnitMana("player");
  local cp     = GetComboPoints();
  local cfg    = LazyDudu_Configuration;
  local rakeCost = cfg["RakeEnergy"];
  local clawCost = cfg["ClawEnergy"];

  local rakeRemain = TargetDebuffRemaining(ABILITY_RAKE_CAT);
  local ripRemain  = TargetDebuffRemaining(ABILITY_RIP_CAT);
  local hasTF      = HasPlayerBuff("Ability_Mount_JungleTiger");

  LazyDudu_Debug("CAT: " .. energy .. " energy | " .. cp .. " CP | TF:" .. (hasTF and "Y" or "N")
    .. " | Rake:" .. string.format("%.1f", rakeRemain) .. "s"
    .. " | Rip:" .. string.format("%.1f", ripRemain) .. "s");

  -- Priority 1: Tiger's Fury (keep buff up always)
  if not hasTF then
    if Cast(ABILITY_TIGERS_FURY_CAT, 30, energy) then
      LazyDudu_Debug("Tiger's Fury (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 2: Rake (apply only if missing from target)
  if rakeRemain == 0 then
    if Cast(ABILITY_RAKE_CAT, rakeCost, energy) then
      LazyDudu_Debug("Rake APPLY (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 3: Rip (apply only if missing, 4+ CP)
  if cp >= 4 and ripRemain == 0 then
    if Cast(ABILITY_RIP_CAT, 30, energy) then
      LazyDudu_Debug("Rip APPLY @ " .. cp .. " CP (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 4: Ferocious Bite (Carnage refreshes Rake+Rip)
  --   4+ CP if a bleed is about to expire (< 4s)
  --   5 CP otherwise for guaranteed Carnage refresh
  local bleedUrgent = (rakeRemain > 0 and rakeRemain < 4) or (ripRemain > 0 and ripRemain < 4);
  local cpReady = (bleedUrgent and cp >= 4) or (cp >= 5);

  if cpReady and rakeRemain > 0 and ripRemain > 0 then
    if Cast(ABILITY_FEROCIOUS_BITE_CAT, 35, energy) then
      LazyDudu_Debug("Ferocious Bite @ " .. cp .. " CP (" .. energy .. " energy"
        .. (bleedUrgent and " URGENT" or "") .. ")");
      return;
    end
  end

  -- Priority 5: Rake over Claw if bleed is expiring (< 4s) - also builds CP
  if rakeRemain > 0 and rakeRemain < 4 then
    if Cast(ABILITY_RAKE_CAT, rakeCost, energy) then
      LazyDudu_Debug("Rake REFRESH (" .. energy .. " energy, was " .. string.format("%.1f", rakeRemain) .. "s)");
      return;
    end
  end

  -- Priority 6: Claw (filler CP builder)
  if Cast(ABILITY_CLAW_CAT, clawCost, energy) then
    LazyDudu_Debug("Claw (" .. energy .. " energy, " .. cp .. " CP)");
    return;
  end
end

-- ============================================================
-- Event / Reset hooks
-- ============================================================
function LazyDudu_Cat_OnEvent(event)
  -- Reserved for future tracking
end

function LazyDudu_Cat_Reset()
  -- Reserved for future state reset
end

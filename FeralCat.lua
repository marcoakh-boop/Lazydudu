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

-- ============================================================
-- Bleed immunity tracking (per-target, per-ability)
-- ============================================================
local rakeImmune      = false;
local ripImmune       = false;
local rakeHitPending  = false;

-- ============================================================
-- Debuff tracking via DoiteTrack API (real duration, works on bosses)
-- Fallback to pfUI libdebuff if DoiteAuras not installed
-- ============================================================
local function TargetDebuffRemaining(debuffName)
  -- Primary: DoiteTrack (real debuff duration, works past 16-debuff cap)
  if DoiteTrack and DoiteTrack.GetAuraRemainingSecondsByName then
    local rem = DoiteTrack:GetAuraRemainingSecondsByName(debuffName, "target");
    if rem and rem > 0 then return rem; end
    if rem then return 0; end -- DoiteTrack knows about this spell, it's not on target
  end

  -- Fallback: pfUI libdebuff (normal mobs under 16 debuffs)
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

  -- Detect Rake DoT immunity: direct damage landed but debuff never appeared
  if rakeHitPending then
    rakeHitPending = false;
    if TargetDebuffRemaining(ABILITY_RAKE_CAT) == 0 then
      rakeImmune = true;
      LazyDudu_Debug("|cffff4444Rake DoT IMMUNE|r - direct hit landed but no debuff applied");
    end
  end

  local rakeRemain = TargetDebuffRemaining(ABILITY_RAKE_CAT);
  local ripRemain  = TargetDebuffRemaining(ABILITY_RIP_CAT);
  local hasTF      = HasPlayerBuff("Ability_Mount_JungleTiger");

  LazyDudu_Debug("CAT: " .. energy .. " energy | " .. cp .. " CP | TF:" .. (hasTF and "Y" or "N")
    .. " | Rake:" .. string.format("%.1f", rakeRemain) .. "s" .. (rakeImmune and " [IMMUNE]" or "")
    .. " | Rip:" .. string.format("%.1f", ripRemain) .. "s" .. (ripImmune and " [IMMUNE]" or ""));

  -- Priority 1: Tiger's Fury (keep buff up always)
  if not hasTF then
    if Cast(ABILITY_TIGERS_FURY_CAT, 30, energy) then
      LazyDudu_Debug("Tiger's Fury (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 2: Rake (apply only if missing from target, skip if immune)
  if not rakeImmune and rakeRemain == 0 then
    if Cast(ABILITY_RAKE_CAT, rakeCost, energy) then
      LazyDudu_Debug("Rake APPLY (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 3: Rip (apply only if missing, 4+ CP, skip if immune)
  if not ripImmune and cp >= 4 and ripRemain == 0 then
    if Cast(ABILITY_RIP_CAT, 30, energy) then
      LazyDudu_Debug("Rip APPLY @ " .. cp .. " CP (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 4: Ferocious Bite (Carnage refreshes Rake+Rip)
  --   4+ CP if a bleed is about to expire (< 4s)
  --   5 CP otherwise for guaranteed Carnage refresh
  --   When bleed(s) are immune, relax the bleed-active requirement
  local rakeOk = rakeImmune or (rakeRemain > 0);
  local ripOk  = ripImmune  or (ripRemain > 0);
  local bleedUrgent = (not rakeImmune and rakeRemain > 0 and rakeRemain < 4)
                   or (not ripImmune  and ripRemain > 0  and ripRemain < 4);
  local bothImmune = rakeImmune and ripImmune;
  local cpReady = (bothImmune and cp >= 5) or (bleedUrgent and cp >= 4) or (cp >= 5);

  if cpReady and rakeOk and ripOk then
    if Cast(ABILITY_FEROCIOUS_BITE_CAT, 35, energy) then
      LazyDudu_Debug("Ferocious Bite @ " .. cp .. " CP (" .. energy .. " energy"
        .. (bleedUrgent and " URGENT" or "")
        .. (bothImmune and " NO-BLEEDS" or "") .. ")");
      return;
    end
  end

  -- Priority 5: Rake over Claw if bleed is expiring (< 4s) - also builds CP
  if not rakeImmune and rakeRemain > 0 and rakeRemain < 4 then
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
-- Shred rotation (called by /lazydudushred)
-- Tiger's Fury > Shred to 5 CP > Rip (or FB if Rip active/immune)
-- ============================================================
function LazyDudu_CatShred()
  if not UnitExists("target") then return; end
  if UnitIsDead("target") then return; end
  if not LazyDudu_IsInCatForm() then return; end

  local energy = UnitMana("player");
  local cp     = GetComboPoints();
  local ripRemain = TargetDebuffRemaining(ABILITY_RIP_CAT);
  local hasTF    = HasPlayerBuff("Ability_Mount_JungleTiger");

  LazyDudu_Debug("SHRED: " .. energy .. " energy | " .. cp .. " CP | TF:" .. (hasTF and "Y" or "N")
    .. " | Rip:" .. string.format("%.1f", ripRemain) .. "s" .. (ripImmune and " [IMMUNE]" or ""));

  -- Priority 1: Tiger's Fury
  if not hasTF then
    if Cast(ABILITY_TIGERS_FURY_CAT, 30, energy) then
      LazyDudu_Debug("Tiger's Fury (" .. energy .. " energy)");
      return;
    end
  end

  -- Priority 2: At 5 CP, use Rip if missing and not immune, else Ferocious Bite
  if cp >= 5 then
    if not ripImmune and ripRemain == 0 then
      if Cast(ABILITY_RIP_CAT, 30, energy) then
        LazyDudu_Debug("Rip APPLY @ " .. cp .. " CP (" .. energy .. " energy)");
        return;
      end
    else
      if Cast(ABILITY_FEROCIOUS_BITE_CAT, 35, energy) then
        LazyDudu_Debug("Ferocious Bite @ " .. cp .. " CP (" .. energy .. " energy)");
        return;
      end
    end
  end

  -- Priority 3: Shred (CP builder, 48 energy)
  if Cast(ABILITY_SHRED_CAT, 48, energy) then
    LazyDudu_Debug("Shred (" .. energy .. " energy, " .. cp .. " CP)");
    return;
  end
end

-- ============================================================
-- Event / Reset hooks
-- ============================================================
function LazyDudu_Cat_OnEvent(event)
  if event == "PLAYER_TARGET_CHANGED" then
    rakeImmune = false;
    ripImmune  = false;
  end

  -- Detect bleed immunity from combat log
  if event == "CHAT_MSG_SPELL_SELF_DAMAGE" and arg1 then
    if string.find(arg1, "immune") then
      if string.find(arg1, ABILITY_RAKE_CAT) then
        rakeImmune = true;
        LazyDudu_Debug("|cffff4444Rake IMMUNE|r - removed from rotation for this target");
      end
      if string.find(arg1, ABILITY_RIP_CAT) then
        ripImmune = true;
        LazyDudu_Debug("|cffff4444Rip IMMUNE|r - removed from rotation for this target");
      end
    end
    -- Rake direct damage landed: flag pending to verify DoT applied on next rotation tick
    if not rakeImmune and string.find(arg1, ABILITY_RAKE_CAT) then
      if string.find(arg1, "hits") or string.find(arg1, "crits") then
        rakeHitPending = true;
      end
    end
  end
end

function LazyDudu_Cat_Reset()
  rakeImmune     = false;
  ripImmune      = false;
  rakeHitPending = false;
end

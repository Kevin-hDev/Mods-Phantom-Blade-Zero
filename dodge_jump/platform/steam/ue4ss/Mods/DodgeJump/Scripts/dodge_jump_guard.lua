-- The air jumps' invulnerability (1.0.8): the game's own dodge effect, the one its ground dodges give for 0.25 s,
-- given to the player at an air jump and taken back when the time set in the settings is up.
--
-- The effect never ends by itself (the game's dodge takes its own back by its handle, with a timer), and it stays
-- through a death and the respawn that follows (seen in game, 26 November 2026): one left behind would keep the
-- player invulnerable for good. So one handle at most is held, it is given up only once the effect is gone or its
-- ability system is, and its time is checked first thing each tick, mod on or off. An effect that cannot be ended
-- in any way switches the invulnerability off until the game is started again, rather than adding one more at each
-- air jump. It does not save from a deadly fall (seen in game, the same day).

local U = require("dodge_jump_unreal")
local Objects = require("dodge_jump_objects")

local M = {}

local EFFECT = "/PBZCombatAsset/Prototypes/GameplayEffects/GE_DodgeInvulnerable.GE_DodgeInvulnerable_C"
local EFFECT_BASE = "/Script/GameplayAbilities.GameplayEffect"
local ABILITY_SYSTEM = "/Script/GameplayAbilities.AbilitySystemComponent"
local MAX_TRIES = 3               -- removals by the handle the game may refuse before the effect goes by its class
local MAX_REASON = 120            -- characters kept of what a refused call said
local WITHOUT = ": air jumps stay without invulnerability"
local STAYS = "it could not be ended, stays until the next loaded save, and air jumps give no more"

-- said: the lines written once, by reason; a handful of fixed reasons. off: an effect could not be ended.
local G = { handle = nil, asc = nil, until_t = nil, tries = 0, off = false, said = {} }

local function once(log, key, fmt, ...)
	if G.said[key] then return end
	G.said[key] = true
	log(fmt .. "; said once", ...)
end

-- What a refused call said, on one line and short enough for the log.
local function reason(err)
	return (tostring(err):gsub("%s+", " "):sub(1, MAX_REASON))
end

local function drop()
	G.handle, G.asc, G.until_t, G.tries = nil, nil, nil, 0
end

local function count(asc, class)
	local n = nil
	pcall(function() n = U.num(asc:GetGameplayEffectCount(class, nil, true)) end)
	return n
end

-- Every effect of the class, the game's own dodge's too: only when ours cannot be taken back by its handle.
-- A call that goes through says nothing of what it removed (never run in the real game): the effects are counted
-- again, and anything but none left is a failure.
local function sweep(asc, class)
	if not pcall(function() asc:RemoveActiveGameplayEffectBySourceEffect(class, nil, -1) end) then return false end
	return count(asc, class) == 0
end

-- Takes the held effect back. While the game does not, the handle is kept and the next tick tries again.
local function remove(log)
	local asc, handle = G.asc, G.handle
	-- Its ability system gone, the effect went with it.
	if not Objects.usable(asc, ABILITY_SYSTEM) then return drop() end
	local ok, answer = pcall(function()
		return asc:RemoveActiveGameplayEffect({ Handle = handle, bPassedFiltersAndWasExecuted = true }, -1)
	end)
	if ok and answer == true then return drop() end
	local class = Objects.class(EFFECT, EFFECT_BASE)
	-- The game answers false for a handle it no longer has. With no effect of the class left, ours is gone for sure.
	-- With one left nothing says whose it is, and ours must not stay: it counts as a refusal.
	if ok and class ~= nil and count(asc, class) == 0 then return drop() end
	G.tries = G.tries + 1
	if G.tries < MAX_TRIES then return end
	local swept = class ~= nil and sweep(asc, class)
	if not swept then G.off = true end
	once(log, "stuck", "the game did not end an air jump's invulnerability in %d tries (%s): %s", MAX_TRIES,
		ok and "it answered " .. tostring(answer) or reason(answer),
		swept and "ended with every effect of its kind instead" or STAYS)
	drop()
end

local function apply(asc, class, seconds, now, log)
	local before = count(asc, class)
	local handle = nil
	local ok, err = pcall(function() handle = U.num(asc:BP_ApplyGameplayEffectToSelf(class, 1.0, {}).Handle) end)
	if handle ~= nil and handle >= 0 then
		G.handle, G.asc, G.until_t, G.tries = handle, asc, now + seconds, 0
		once(log, "given", "air jumps are invulnerable, with the game's own dodge effect")
		return true
	end
	local why = ok and "handle " .. tostring(handle) or reason(err)
	local after = count(asc, class)
	if before ~= nil and after ~= nil and after <= before then
		once(log, "refused", "the game did not give its dodge invulnerability to an air jump (%s)" .. WITHOUT, why)
		return false
	end
	-- An effect given, or maybe given, with no handle to take it back by must not stay: every effect of the class
	-- goes. And the invulnerability is off from here: the next air jump would give one the same way, and take the
	-- game's own dodge effect away with it each time.
	G.off = true
	if sweep(asc, class) then
		once(log, "no handle", "an air jump's invulnerability may have been given without the handle that ends it "
			.. "(%s): every effect of its kind was ended, and air jumps give no more", why)
	else
		once(log, "left", "an air jump's invulnerability may have been given without the handle that ends it (%s): %s",
			why, STAYS)
	end
	return false
end

-- An air jump was just made: the player is invulnerable for `seconds` from now. Returns whether it is.
function M.start(pawn, seconds, now, log)
	if G.off then return false end
	local asc = nil
	pcall(function() asc = pawn.AbilitySystemComponent end)
	if not Objects.usable(asc, ABILITY_SYSTEM) then
		once(log, "system", "the player's ability system is not where the mod looks for it" .. WITHOUT)
		return false
	end
	if G.handle ~= nil then
		-- The effect held goes on for a new time.
		local address = U.address(asc)
		if address ~= nil and address == U.address(G.asc) then
			G.until_t = now + seconds
			return true
		end
		-- Another pawn's is taken back first. While the game refuses, no second effect is given: only one handle
		-- can be followed. And none once that removal has switched the invulnerability off.
		remove(log)
		if G.handle ~= nil or G.off then return false end
	end
	local class, why = Objects.class(EFFECT, EFFECT_BASE)
	if class == nil then
		once(log, why, "the game's dodge invulnerability effect is %s" .. WITHOUT, why)
		return false
	end
	return apply(asc, class, seconds, now, log)
end

-- First thing each tick. allowed: the mod and its invulnerability are on.
function M.frame(now, allowed, log)
	if G.handle == nil then return end
	if not allowed or now >= G.until_t then remove(log) end
end

-- A new pawn (a loaded save, a respawn): the effect held is taken back now if its ability system is still there,
-- a respawn keeping the pawn and its effects.
function M.forget(log)
	if G.handle == nil then return end
	G.until_t = 0
	remove(log)
end

return M

-- The dodges' invulnerability (movement_iframes.lua): the game's own dodge effect, GE_DodgeInvulnerable, held by the
-- mod past the game's dodge, and the game's taken back sooner by its handle. Rewritten from Dodge Jump's air jumps
-- (dodge_jump_guard.lua, conception.md rule 10: a fault there is fixed here too).
--
-- The effect never ends by itself (the game's dodge takes its own back by its handle, with a timer), and it stays
-- through a death and the respawn that follows (seen in game, 26 November 2026): one left behind would keep the
-- player invulnerable for good. So one handle at most is held, it is given up only once the effect is gone or its
-- ability system is, and its time is checked first thing each tick, mod on or off. An effect that cannot be ended
-- in any way switches the mod's part off until the game is started again. It does not save from a deadly fall (seen
-- in game, the same day).

local U = require("movement_unreal")

local M = {}

local EFFECT = "/PBZCombatAsset/Prototypes/GameplayEffects/GE_DodgeInvulnerable.GE_DodgeInvulnerable_C"
local EFFECT_BASE = "/Script/GameplayAbilities.GameplayEffect"
local ABILITY_SYSTEM = "/Script/GameplayAbilities.AbilitySystemComponent"
local MAX_TRIES = 3               -- removals by the handle the game may refuse before the effect goes by its class
local MAX_REASON = 120            -- characters kept of what a refused call said
local EPSILON = 1e-6              -- seconds: a time summed frame by frame reads a hair short of the same time
local WITHOUT = ": dodges keep the game's own invulnerability"
local STAYS = "it could not be ended, stays until the next loaded save, and dodges get no more"

-- said: the lines written once, by reason; a handful of fixed reasons. off: an effect could not be ended.
local E = { handle = nil, asc = nil, until_t = nil, tries = 0, off = false, said = {} }

local function once(log, key, fmt, ...)
	if E.said[key] then return end
	E.said[key] = true
	log(fmt .. "; said once", ...)
end

local function reason(err)
	return (tostring(err):gsub("%s+", " "):sub(1, MAX_REASON))
end

-- Found anew each time (a dodge's start, a removal refused): a class kept across a load could be gone, and something
-- else at its address would be read as a class. Never loaded: in memory once the player is (seen in game).
local function effect_class()
	local class, parent = nil, nil
	pcall(function() class, parent = StaticFindObject(EFFECT), StaticFindObject(EFFECT_BASE) end)
	if not U.is_valid(class) or not U.is_valid(parent) then return nil, "not loaded" end
	local ok, yes = pcall(function() return class:IsChildOf(parent) end)
	if ok and yes == true then return class end
	return nil, "not what the mod expects"
end

-- The ability system kept up to 0.5 s: UE4SS's IsValid only says that a live object sits at its address, and another
-- object can take it once it is destroyed (dodge_jump_objects.lua), so its class is checked at each use.
local function usable(asc)
	if not U.is_valid(asc) then return false end
	local ok, yes = pcall(function() return asc:IsA(ABILITY_SYSTEM) end)
	return ok and yes == true
end

local function drop()
	E.handle, E.asc, E.until_t, E.tries = nil, nil, nil, 0
end

local function count(asc, class)
	local n = nil
	pcall(function() n = U.num(asc:GetGameplayEffectCount(class, nil, true)) end)
	return n
end

-- Every effect of the class, the game's own dodge's and another mod's too: only when the mod's own cannot be taken back
-- by its handle, as one left behind would never end. Done only once none is left (never tried in game).
local function sweep(asc, class)
	pcall(function() asc:RemoveActiveGameplayEffectBySourceEffect(class, nil, -1) end)
	return count(asc, class) == 0
end

local function remove_handle(asc, handle)
	return pcall(function()
		return asc:RemoveActiveGameplayEffect({ Handle = handle, bPassedFiltersAndWasExecuted = true }, -1)
	end)
end

-- Takes the held effect back. While the game does not, the handle is kept and the next tick tries again.
local function remove(log)
	local asc = E.asc
	-- Its ability system gone, the effect went with it.
	if not usable(asc) then return drop() end
	local ok, answer = remove_handle(asc, E.handle)
	if ok and answer == true then return drop() end
	local class = effect_class()
	-- The game answers false for a handle it no longer has. With no effect of the class left, the mod's is gone for
	-- sure; with one left nothing says whose it is, and the mod's must not stay: it counts as a refusal.
	if ok and class ~= nil and count(asc, class) == 0 then return drop() end
	E.tries = E.tries + 1
	if E.tries < MAX_TRIES then return end
	local swept = class ~= nil and sweep(asc, class)
	if not swept then E.off = true end
	once(log, "stuck", "the game did not end a dodge's invulnerability in %d tries (%s): %s", MAX_TRIES,
		ok and "it answered " .. tostring(answer) or reason(answer),
		swept and "ended with every effect of its kind instead" or STAYS)
	drop()
end

local function apply(asc, class, until_t, log)
	local before = count(asc, class)
	local handle = nil
	local ok, err = pcall(function() handle = U.num(asc:BP_ApplyGameplayEffectToSelf(class, 1.0, {}).Handle) end)
	if handle ~= nil and handle >= 0 then
		E.handle, E.asc, E.until_t, E.tries = handle, asc, until_t, 0
		return true
	end
	local why = ok and "handle " .. tostring(handle) or reason(err)
	local after = count(asc, class)
	if before ~= nil and after ~= nil and after <= before then
		once(log, "refused", "the game did not give its dodge invulnerability to a dodge (%s)" .. WITHOUT, why)
		return false
	end
	-- An effect given, or maybe given, with no handle to take it back by must not stay: every effect of the class goes,
	-- the game's own dodge's too. It would happen again at each dodge: the mod's part stops until the game starts again.
	E.off = true
	if sweep(asc, class) then
		once(log, "no handle", "a dodge's invulnerability may have been given without the handle that ends it (%s): "
			.. "every effect of its kind was ended, and dodges keep the game's own from now on", why)
	else
		once(log, "left", "a dodge's invulnerability may have been given without the handle that ends it (%s): %s",
			why, STAYS)
	end
	return false
end

-- The player stays invulnerable until until_t (os.clock), on asc, the player's ability system. A dodge chained while
-- one is held makes it last longer. Returns whether it is held.
function M.hold(asc, until_t, log)
	if E.off or not usable(asc) then return false end
	if E.handle ~= nil then
		local address = U.address(asc)
		if address ~= nil and address == U.address(E.asc) then
			if until_t > E.until_t then E.until_t = until_t end
			return true
		end
		-- Another pawn's is taken back first. While the game refuses, no second effect is given: only one handle can
		-- be followed. Nor once that removal has just switched the mod's part off.
		remove(log)
		if E.handle ~= nil or E.off then return false end
	end
	local class, why = effect_class()
	if class == nil then
		once(log, why, "the game's dodge invulnerability effect is %s" .. WITHOUT, why)
		return false
	end
	return apply(asc, class, until_t, log)
end

-- The game's own dodge effect, taken back sooner by its handle. Its dodge takes it back later by the same handle,
-- which the game then answers false for, with nothing to do.
function M.cut(asc, handle)
	if not usable(asc) then return false end
	local ok, answer = remove_handle(asc, handle)
	return ok and answer == true
end

-- First thing each tick. allowed: the mod and its dodges' time are on.
function M.frame(now, allowed, log)
	if E.handle == nil then return end
	if not allowed or now >= E.until_t - EPSILON then remove(log) end
end

-- A new pawn (a loaded save, a respawn): the effect held is taken back now if its ability system is still there, a
-- respawn keeping the pawn and its effects.
function M.forget(log)
	if E.handle == nil then return end
	E.until_t = 0
	remove(log)
end

return M

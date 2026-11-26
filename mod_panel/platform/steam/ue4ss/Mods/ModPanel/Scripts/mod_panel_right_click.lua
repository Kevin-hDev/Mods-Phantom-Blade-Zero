-- The right mouse button in the open panel: a right click on a row puts it back to its default (D188). The panel's
-- buttons are pressed by the left click alone, so a UE4SS bind reads it (RIGHT_MOUSE_BUTTON, UE4SS's Types.lua), as
-- mod_panel_keys.lua reads the keyboard: the bind counts presses on UE4SS's thread, the pointer takes them at its next
-- read (mod_panel_pointer.lua). Bound at the first opening, never before: Mod Panel off binds nothing (D46). UE4SS
-- cannot drop a bind, so the presses made while the panel is closed are dropped at each opening.

local M = {}

local MAX_PENDING = 8             -- presses kept between two reads, as mod_panel_keys.lua keeps them

-- bound: the bind was tried; n: the presses since the last take().
local S = { bound = false, n = 0 }

local function count()
	if S.n < MAX_PENDING then S.n = S.n + 1 end
end

-- At each opening: the bind made the first time, report(fmt, ...) told once when UE4SS refuses it; the presses made
-- before dropped.
function M.start(report)
	if not S.bound then
		S.bound = true
		local keys = rawget(_G, "Key")
		local code = keys and keys.RIGHT_MOUSE_BUTTON
		local ok, err = false, "no such key in this UE4SS"
		if code ~= nil then ok, err = pcall(RegisterKeyBind, code, count) end
		if not ok and report then report("panel: a right click does nothing (%s)", tostring(err)) end
	end
	S.n = 0
end

-- The presses since the last call.
function M.take()
	local n = S.n
	S.n = 0
	return n
end

return M

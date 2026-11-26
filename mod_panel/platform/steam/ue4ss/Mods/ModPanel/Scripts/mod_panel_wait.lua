-- A frame of the open panel while a key or a button is awaited (mod_panel_capture.lua): the presses go to the wait, and
-- only a click on another mod, which ends it, acts (D83). Taken out of mod_panel_commands.lua at 1.0.5.

local View = require("mod_panel_view")

local M = {}

-- The keyboard's commands that move or change in the panel: their keys are no keys to choose.
local MOVING = { "up", "down", "left", "right", "enter", "prev", "next", "restore", "descriptions", "favorite",
	"reset" }

-- d: nav (mod_panel_nav.lua), capture (mod_panel_capture.lua), controls (mod_panel_controls.lua). Returns the frame's
-- function.
function M.new(d)
	local nav, capture, controls = d.nav, d.capture, d.controls
	-- What the wait is given at each frame, used again.
	local input = { moves = 0, escape = 0, buttons = nil, button = false }

	-- k, the keys' presses; R, the pointer's. A click on another mod chooses it instead. A bar moved meanwhile goes back
	-- to its value, else the move would change it once the wait is over.
	return function(k, R, now)
		local was = nav.mod
		if R.pick ~= nil then nav.pick(R.pick, true) end
		if R.moved ~= nil then View.bar_moved(R.moved) end
		if nav.mod ~= was then return end
		local n = 0
		if k ~= nil then
			for _, name in ipairs(MOVING) do n = n + k[name] end
		end
		input.moves, input.escape = n, k and k.escape or 0
		input.buttons, input.button = controls.buttons(), controls.button()
		capture.frame(input, now)
	end
end

return M

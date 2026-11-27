-- The panel's size to paint (Text size, D199, D201): the one in Mod Panel's settings, but kept while the mouse holds a
-- bar (D202). The engine's slider keeps the mouse from its press to its release and sets its value under the cursor
-- at each move (SSlider.cpp lines 293 to 341, Unreal 5.7): a size taken while Text size's bar was held slid the bar
-- under a still cursor, and the next move read a value further on, up to 115 or down to 80 (final review of 1.0.6).

local Pool = require("mod_panel_pool")

local M = {}

local function captured(slider) return slider:HasMouseCapture() end

-- d: Mod Panel's own, settings(); nav: the navigation (mod_panel_nav.lua), reveal().
function M.new(d, nav)
	-- painted: the size last painted, nil before the first paint; grabbed: the row whose bar the mouse moved last,
	-- asked whether it still holds the mouse until it does not.
	local S = { painted = nil, grabbed = nil }

	-- Whether a bar holds the mouse, moved: the row whose bar the mouse moved at this read, or nil. The game asked
	-- only after a bar moved, until it lets go. A read the game refuses counts as let go: the size then follows the
	-- settings, as before D202, rather than staying held for ever.
	local function holding(moved)
		if moved ~= nil then S.grabbed = moved end
		local r = S.grabbed and Pool.row(S.grabbed)
		if r ~= nil then
			local ok, held = pcall(captured, r.slider)
			if ok and held == true then return true end
		end
		S.grabbed = nil
		return false
	end

	-- The size to paint for R, what the pointer did (mod_panel_pointer.lua; nil before the first read of an opening).
	-- A size other than the last painted brings the chosen row and mod back into view at the next frame (D199).
	function S.take(R)
		local want = d.settings().scale
		if holding(R and R.moved) and S.painted ~= nil then want = S.painted end
		if S.painted ~= nil and S.painted ~= want then nav.reveal() end
		S.painted = want
		return want
	end

	return S
end

return M

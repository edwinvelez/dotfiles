-- --- Cursor Follows New Windows ---
-- With input.follow_mouse = 1, focus tracks the pointer. A new window gets focus when it
-- opens, but the slightest mouse nudge hands focus back to the window under the cursor,
-- so typing lands behind the new window. Warp the cursor onto new windows that took focus.
hl.on("window.open", function(w)
    local address = w.address

    -- Toolbox drops down under its tray icon (handler below), so the cursor is already there
    if w.class == "jetbrains-toolbox" then
        return
    end

    -- Defer briefly so focus and window rules (e.g. no_initial_focus) have settled
    hl.timer(function()
        local active = hl.get_active_window()
        if not active or active.address ~= address then
            return -- the window did not take focus; leave the cursor alone
        end

        local cursor, at, size = hl.get_cursor_pos(), active.at, active.size
        local inside = cursor.x >= at.x and cursor.x < at.x + size.x
            and cursor.y >= at.y and cursor.y < at.y + size.y
        if inside then
            return
        end

        hl.dispatch(hl.dsp.cursor.move({ x = at.x + size.x / 2, y = at.y + size.y / 2 }))
    end, { timeout = 50, type = "oneshot" })
end)

-- --- JetBrains Toolbox: Drop Down Under Its Tray Icon ---
-- Toolbox (XWayland) places its window from the tray click itself, but divides the
-- click position by the monitor scale, so on a scaled output it lands left of the icon
-- and over the bar (y = 0). A static window rule can't fix it: Toolbox moves itself
-- ~50ms after mapping, overriding the rule. Re-place it after that instead: right edge
-- just past the cursor (still on the tray icon), top edge below the bar's reserved area.
-- Two passes in case Toolbox is slower to settle (e.g. on the laptop).
hl.on("window.open", function(w)
    if w.class ~= "jetbrains-toolbox" then
        return
    end

    local address, cursor = w.address, hl.get_cursor_pos()
    local mon = hl.get_monitor_at_cursor()
    if not mon then
        return
    end

    local gap = 10
    local function place()
        local win = hl.get_window("address:" .. address)
        if not win or not win.floating then
            return -- closed (hidden to tray) or tiled by the user; leave it
        end

        local mon_w = mon.width / mon.scale -- width is in physical pixels
        local min_x = mon.x + gap
        local max_x = mon.x + mon_w - win.size.x - gap
        local x = math.max(min_x, math.min(max_x, cursor.x - win.size.x + 40))
        local y = mon.y + mon.reserved.top + gap

        hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = "address:" .. address }))
    end

    for _, ms in ipairs({ 100, 400 }) do
        hl.timer(place, { timeout = ms, type = "oneshot" })
    end
end)

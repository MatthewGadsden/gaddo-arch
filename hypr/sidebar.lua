-- Sidebar: a column of widget cards down the right edge of the current
-- workspace.
--
-- The column is a dark backdrop window (never focused, always underneath)
-- with the widget cards placed on top of it at exact positions, so it reads
-- as one container with distinct cards inside. Terminal widgets are kitty
-- windows; the video card is a real mpv window so playback runs on the GPU.
--
-- Toggle it per workspace (only the workspace you're on gets it); sizes are
-- worked out from that workspace's monitor, so the column comes out with the
-- same proportions on any screen. There's only one video player: it moves to
-- whichever workspace with a column you're on, and keeps playing (hidden)
-- while you're somewhere without one.
--
-- Customise M.config.widgets below and reload Hyprland: open columns are
-- updated in place (cards moved, added or removed as needed).

local M = {}

local HOME = os.getenv("HOME")
local DIR = HOME .. "/.config/hypr/sidebar"
local BACKDROP = "sidebar"      -- class of the container window
local CARD = "sidebar-"         -- class prefix of every card
local VIDEO = "sidebar-video"   -- class of the shared video player
local HIDDEN = "special:sidebar-video"

M.config = {
    width = 0.19,      -- share of the monitor's width
    min_width = 288,   -- never narrower than this (logical px)
    padding = 8,       -- container edge to the cards
    spacing = 8,       -- between cards

    -- Top to bottom; `height` is relative to the other rows. A row can hold
    -- several widgets side by side (`row = { ... }`), each with a relative
    -- `width`. `cmd` runs in a kitty card (leave it out for a plain shell);
    -- `video = true` makes the shared mpv card. Names must be unique.
    widgets = {
        { height = 0.47, row = {
            { name = "clock",      width = 2, cmd = "python3 " .. DIR .. "/clock.py" },
            { name = "visualiser", width = 3, cmd = DIR .. "/visualiser.sh" },
        } },
        -- Drop a file on it, or copy a URL (needs yt-dlp) and press Ctrl+V on it
        { name = "video",    height = 1.5, video = true },
        { name = "terminal", height = 2.73 },
    },
}

-- M.config.widgets as rows of widgets, whether or not they were written as rows
local function rows()
    local out = {}
    for _, r in ipairs(M.config.widgets) do
        out[#out + 1] = { height = r.height, items = r.row or { r } }
    end
    return out
end

local function all_widgets()
    local out = {}
    for _, r in ipairs(rows()) do
        for _, w in ipairs(r.items) do out[#out + 1] = w end
    end
    return out
end

local function kitty(class, bg, cmd)
    return table.concat({
        "kitty --class " .. class,
        "-o 'background=" .. bg .. "'",
        "-o 'foreground=#f1e4b5'",
        "-o 'font_family=FiraCode Nerd Font'",
        "-o font_size=10",
        "-o window_padding_width=10",
        "-o confirm_os_window_close=0",
        "-o hide_window_decorations=yes",
        "-o remember_window_size=no",
        "--directory " .. HOME,
        cmd or "",
    }, " ")
end

local BACKDROP_CMD = kitty(BACKDROP, "#1c1c1a", [[sh -c 'printf "\033[?25l"; exec sleep infinity']])

local VIDEO_CMD = table.concat({
    "mpv --idle=yes --force-window=yes --keep-open=yes",
    "--wayland-app-id=" .. VIDEO,
    "--hwdec=auto-safe",
    "--input-ipc-server=" .. (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/sidebar-mpv.sock",
    "--background=color --background-color='#2a2a28'",
    "--input-conf=" .. DIR .. "/mpv-input.conf",
}, " ")

local function card_cmd(w)
    return kitty(CARD .. w.name, "#2a2a28", w.cmd)
end

-- gap rule per workspace id: { rule = HL.WorkspaceRule, right = px }
local rules = {}
-- workspaces whose column is still starting up (backdrop not mapped yet)
local opening = {}

local function base_gap()
    local g = hl.get_config("general.gaps_out")
    if type(g) == "table" then return g end
    return { top = g or 0, right = g or 0, bottom = g or 0, left = g or 0 }
end

local function addr(w) return "address:" .. w.address end

local function is_column(w)
    return w.class == BACKDROP or (w.class:sub(1, #CARD) == CARD and w.class ~= VIDEO)
end

-- backdrop + terminal cards on a workspace (the video is handled separately)
local function column_on(wsid)
    local backdrop, wins = nil, {}
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == wsid and is_column(w) then
            wins[#wins + 1] = w
            if w.class == BACKDROP then backdrop = w end
        end
    end
    return backdrop, wins
end

local function find_video()
    for _, w in ipairs(hl.get_windows()) do
        if w.class == VIDEO then return w end
    end
end

-- is there a column on any workspace (other than `except`, if given)?
local function any_column(except)
    for _, w in ipairs(hl.get_windows()) do
        if w.class == BACKDROP and not (except and w.workspace and w.workspace.id == except) then
            return true
        end
    end
    return false
end

-- Container and card rectangles, in logical px for this monitor
local function geometry(mon)
    local c = M.config
    local g = base_gap()
    local b = hl.get_config("general.border_size") or 0
    local mw, mh = mon.width / mon.scale, mon.height / mon.scale
    if mon.transform % 2 == 1 then mw, mh = mh, mw end
    local r = type(mon.reserved) == "table" and mon.reserved or {}
    local top, right, bottom = r.top or 0, r.right or 0, r.bottom or 0

    local col = {
        w = math.floor(math.max(c.min_width, mw * c.width)),
        h = math.floor(mh - top - bottom - g.top - g.bottom - 2 * b),
    }
    col.x = math.floor(mon.x + mw - right - g.right - b - col.w)
    col.y = math.floor(mon.y + top + g.top + b)

    -- split the column into rows, then each row into its widgets;
    -- the last row / widget takes any rounding remainder
    local rs = rows()
    local total = 0
    for _, r in ipairs(rs) do total = total + r.height end
    local inner_w, inner_h = col.w - 2 * c.padding, col.h - 2 * c.padding
    local usable_h = inner_h - c.spacing * (#rs - 1)

    local cards, y = {}, col.y + c.padding
    for i, r in ipairs(rs) do
        local h = math.floor(usable_h * r.height / total)
        if i == #rs then h = col.y + c.padding + inner_h - y end

        local wtotal = 0
        for _, w in ipairs(r.items) do wtotal = wtotal + (w.width or 1) end
        local usable_w = inner_w - c.spacing * (#r.items - 1)
        local x = col.x + c.padding
        for j, w in ipairs(r.items) do
            local cw = math.floor(usable_w * (w.width or 1) / wtotal)
            if j == #r.items then cw = col.x + c.padding + inner_w - x end
            cards[w.name] = { x = x, y = y, w = cw, h = h }
            x = x + cw + c.spacing
        end
        y = y + h + c.spacing
    end
    -- tiled windows keep clear of the column plus one gap
    return { col = col, cards = cards, gap_right = g.right + col.w + 2 * b + g.right }
end

local function video_name()
    for _, w in ipairs(all_widgets()) do
        if w.video then return w.name end
    end
end

-- Changing workspace rules doesn't re-lay out tiles on its own; re-applying
-- gaps_out makes Hyprland recalculate the visible workspaces
local function relayout()
    hl.config({ general = { gaps_out = base_gap() } })
end

local function set_gap(wsid, right)
    local cur = rules[wsid]
    if cur then cur.rule:set_enabled(false) end
    if right then
        if cur and cur.right == right then
            cur.rule:set_enabled(true)
        else
            local g = base_gap()
            rules[wsid] = {
                right = right,
                rule = hl.workspace_rule({
                    workspace = tostring(wsid),
                    gaps_out = { top = g.top, right = right, bottom = g.bottom, left = g.left },
                }),
            }
        end
    end
    relayout()
end

local function spawn(cmd, wsid, rect, extra)
    local r = {
        workspace = tostring(wsid) .. " silent",
        float = true,
        size = rect.w .. " " .. rect.h,
        move = rect.x .. " " .. rect.y,
    }
    for k, v in pairs(extra or {}) do r[k] = v end
    hl.exec_cmd(cmd, r)
end

-- Put the one video player on the active workspace's column, or tuck it away
-- (still playing) if this workspace has none; close it once no columns are left
function M.place_video()
    local vname = video_name()
    if not vname then return end
    local ws = hl.get_active_workspace()
    local vid = find_video()
    local backdrop = ws and not ws.special and column_on(ws.id)

    if not backdrop then
        if vid and not any_column() then
            hl.dispatch(hl.dsp.window.close({ window = addr(vid) }))
        elseif vid and vid.workspace and vid.workspace.name ~= HIDDEN then
            hl.dispatch(hl.dsp.window.move({ workspace = HIDDEN, window = addr(vid), follow = false }))
        end
        return
    end

    local rect = geometry(ws.monitor or hl.get_active_monitor()).cards[vname]
    if not vid then
        -- a new mpv window takes focus when it maps; hand it back
        local prev = hl.get_active_window()
        local sub
        sub = hl.on("window.open", function(w)
            if w.class ~= VIDEO then return end
            if prev then hl.dispatch(hl.dsp.focus({ window = addr(prev) })) end
            sub:remove()
        end)
        hl.timer(function() if sub:is_active() then sub:remove() end end, { timeout = 10000, type = "oneshot" })
        spawn(VIDEO_CMD, ws.id, rect)
        return
    end
    -- follow = false: don't switch to (or focus) the window being moved
    if not (vid.workspace and vid.workspace.id == ws.id) then
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(ws.id), window = addr(vid), follow = false }))
    end
    -- resize first: resizing keeps the window centred
    hl.dispatch(hl.dsp.window.resize({ x = rect.w, y = rect.h, window = addr(vid) }))
    hl.dispatch(hl.dsp.window.move({ x = rect.x, y = rect.y, window = addr(vid) }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = addr(vid) }))
end

local function open(ws)
    local mon = ws.monitor or hl.get_active_monitor()
    if not mon then return end
    local geo = geometry(mon)
    set_gap(ws.id, geo.gap_right)

    local prev = hl.get_active_window()
    local pending = 0
    for _, w in ipairs(all_widgets()) do
        if not w.video then pending = pending + 1 end
    end

    -- The backdrop has to be mapped before the cards so it sits under them.
    -- Every card that opens steals focus; hand it back each time.
    local sub
    sub = hl.on("window.open", function(w)
        if not (w.workspace and w.workspace.id == ws.id) then return end
        if w.class == BACKDROP then
            opening[ws.id] = nil
            for _, wdg in ipairs(all_widgets()) do
                if not wdg.video then spawn(card_cmd(wdg), ws.id, geo.cards[wdg.name]) end
            end
            M.place_video()
        elseif is_column(w) then
            if prev then hl.dispatch(hl.dsp.focus({ window = addr(prev) })) end
            pending = pending - 1
            if pending <= 0 then sub:remove() end
        end
    end)
    hl.timer(function()
        opening[ws.id] = nil
        if sub:is_active() then sub:remove() end
    end, { timeout = 10000, type = "oneshot" })

    opening[ws.id] = true
    spawn(BACKDROP_CMD, ws.id, geo.col, { no_focus = true })
end

local function close(wsid, wins)
    -- get the video out of sight first (mpv is slow to quit, so hide it
    -- straight away), then close it if this was the last column
    local vid = find_video()
    if vid and vid.workspace and vid.workspace.id == wsid then
        hl.dispatch(hl.dsp.window.move({ workspace = HIDDEN, window = addr(vid), follow = false }))
        if not any_column(wsid) then
            hl.dispatch(hl.dsp.window.close({ window = addr(vid) }))
        end
    end
    for _, w in ipairs(wins) do
        hl.dispatch(hl.dsp.window.close({ window = addr(w) }))
    end
    set_gap(wsid, nil)
    -- catch anything left over once the windows are gone
    hl.timer(M.place_video, { timeout = 300, type = "oneshot" })
end

-- toggle the column on the active workspace, or on `wsid` if given
function M.toggle(wsid)
    local ws
    if wsid then
        ws = hl.get_workspace(tostring(wsid))
    else
        ws = hl.get_active_workspace()
    end
    if not ws or ws.special then return end
    -- a second press while the backdrop is still starting would build a second column
    if opening[ws.id] then return end
    local backdrop, wins = column_on(ws.id)
    if backdrop or #wins > 0 then close(ws.id, wins) else open(ws) end
end

-- Bring every open column in line with the current config and monitor:
-- move/resize existing cards in place, open cards that are missing and close
-- ones that were removed from the config
function M.relayout()
    local prev = hl.get_active_window()
    local spawned = 0
    for _, b in ipairs(hl.get_windows()) do
        local ws = b.workspace
        if b.class == BACKDROP and ws and ws.monitor then
            local geo = geometry(ws.monitor)
            set_gap(ws.id, geo.gap_right)
            local _, wins = column_on(ws.id)
            local present = {}
            for _, w in ipairs(wins) do
                local rect = w.class == BACKDROP and geo.col or geo.cards[w.class:sub(#CARD + 1)]
                if rect then
                    present[w.class] = true
                    -- resize first: resizing keeps the window centred
                    hl.dispatch(hl.dsp.window.resize({ x = rect.w, y = rect.h, window = addr(w) }))
                    hl.dispatch(hl.dsp.window.move({ x = rect.x, y = rect.y, window = addr(w) }))
                else
                    hl.dispatch(hl.dsp.window.close({ window = addr(w) }))
                end
            end
            for _, wdg in ipairs(all_widgets()) do
                if not wdg.video and not present[CARD .. wdg.name] then
                    spawn(card_cmd(wdg), ws.id, geo.cards[wdg.name])
                    spawned = spawned + 1
                end
            end
        end
    end

    -- new cards take focus as they map; hand it back
    if spawned > 0 and prev then
        local sub
        sub = hl.on("window.open", function(w)
            if not is_column(w) then return end
            hl.dispatch(hl.dsp.focus({ window = addr(prev) }))
            spawned = spawned - 1
            if spawned <= 0 then sub:remove() end
        end)
        hl.timer(function() if sub:is_active() then sub:remove() end end, { timeout = 10000, type = "oneshot" })
    end
    M.place_video()
end

function M.setup()
    -- After a config reload the gap rules are gone but the windows aren't:
    -- put the gaps back for any workspace that still has a column
    for _, w in ipairs(hl.get_windows()) do
        local ws = w.workspace
        if w.class == BACKDROP and ws and ws.monitor and not rules[ws.id] then
            local g, right = base_gap(), geometry(ws.monitor).gap_right
            rules[ws.id] = {
                right = right,
                rule = hl.workspace_rule({
                    workspace = tostring(ws.id),
                    gaps_out = { top = g.top, right = right, bottom = g.bottom, left = g.left },
                }),
            }
        end
    end

    -- Pick up layout changes from this (re)load
    hl.timer(M.relayout, { timeout = 200, type = "oneshot" })

    -- Re-fit columns when monitors come and go or a workspace changes screen
    for _, ev in ipairs({ "monitor.added", "monitor.removed", "monitor.layout_changed", "workspace.move_to_monitor" }) do
        hl.on(ev, function()
            hl.timer(M.relayout, { timeout = 300, type = "oneshot" })
        end)
    end

    -- The video follows you between workspaces
    hl.on("workspace.active", function()
        hl.timer(M.place_video, { timeout = 50, type = "oneshot" })
    end)

    -- If the backdrop is closed by hand, take the rest of the column with it
    hl.on("window.close", function()
        hl.timer(function()
            for wsid, r in pairs(rules) do
                if r.rule:is_enabled() and not opening[wsid] then
                    local backdrop, wins = column_on(wsid)
                    if not backdrop then close(wsid, wins) end
                end
            end
        end, { timeout = 300, type = "oneshot" })
    end)
end

return M

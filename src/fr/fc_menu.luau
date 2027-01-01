--!strict
-- In-game club menu.

local Input = require("ui_kit_input")
Input.bind("accept", { "RETURN", "SPACE", "F" }, { "A" })
Input.bind("back", { "BACK", "R" }, { "B" })
Input.bind("yes", { "RETURN" }, { "A" })
Input.bind("no", { "BACK" }, { "B" })

local Menu = {}
local rows: { string } = {}
local title = ""
local at = 1
local open = false
local release = false
local appear = 0.0
local info: any = {}
local last: { [string]: number } = {}
local SHOWN = 11

local BLOCK: { number } = {
    0x4CF871D0, 0x0F39B3D4, 0x972F8D1E, 0xE8342FF2, 0x580C4473, 0xF1301666, 0xAC4BD4F1, 0xD9D0E1C0, 0x8FFC75D6,
    0xCEFD9220, 0x07CE1E61, 0xB2F377E8, 0xE30CD707, 0xDE794E3E, 0x7DCA9C75, 0xB73BCA77, 0xF19BE385, 0x9469BE68,
    0xCEE12B50, 0xD0842EDF, 0xF78D7337, 0xF6BB7378, 0x424BD2D2, 0xFEFAB9B4, 0x63A0D258, 0x65D24C98, 0x22E0F7E7,
    0x9785CE13, 0x889A626F, 0x4403F97F, 0x43DBF61F, 0x308588E6,
}

local function block()
    for _, hash in BLOCK do
        pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, hash, false)
    end
end

function Menu.open(list: { string }, name: string?, more: any): (boolean, string?)
    if #list == 0 then
        return false, "liste vide"
    end
    if open or title ~= "" then
        last[title] = at
    end
    rows = table.clone(list)
    title = name or "FINAL CHAPTER"
    info = more or {}
    at = math.clamp(last[title] or 1, 1, #rows)
    if info.hot or info.fight then
        at = 1
    end
    if not open then
        appear = 0
    end
    open = true
    release = false
    Input.settle()
    return true
end

Menu.block = block
function Menu.close()
    if open then
        last[title] = at
        open = false
        release = true
    end
end

function Menu.turn(dt: number): string?
    Input.poll(dt)
    block()
    if Input.pressed("accept") or Input.pressed("right") then
        return "next"
    elseif Input.pressed("left") then
        return "prev"
    elseif Input.pressed("back") then
        return "skip"
    end
    return nil
end

function Menu.is_open(): boolean
    return open
end

function Menu.side(t: any)
    info.side = t
end

function Menu.row(): number
    return at
end

function Menu.update(dt: number?): (string?, number?)
    if not open and not release then
        return nil, nil
    end
    local step = dt or 1 / 60
    Input.poll(step)
    local fight = info.fight == true
    if not fight then
        block()
    end
    if release then
        release = if fight then false else Input.held("accept") or Input.held("back")
        return nil, nil
    end
    appear = math.min(1, appear + step * 8)
    if Input.pressed("up") then
        at = (at - 2) % #rows + 1
    elseif Input.pressed("down") then
        at = at % #rows + 1
    elseif Input.pressed(if fight then "yes" else "accept") then
        local picked = at
        Menu.close()
        return "picked", picked
    elseif Input.pressed(if fight then "no" else "back") then
        Menu.close()
        return "back", nil
    end
    return nil, nil
end

local function wrap(text: string, max: number): { string }
    local out, line = {}, ""
    for word in string.gmatch(text, "%S+") do
        if line ~= "" and #line + #word + 1 > max then
            table.insert(out, line)
            line = word
        else
            line = if line == "" then word else line .. " " .. word
        end
    end
    table.insert(out, line)
    return out
end

local GOLD = { 0.95, 0.72, 0.13 }

local function draw_side(t: any, x: number, mid: number, u: number, a: number)
    local ui = vise.ui
    local wide, line = 62 * u, 2.9 * u
    local marks = { 29, 39, 50, 60 }
    local tall = 4.6 * u + 2.6 * u + (#t.rows + 1) * line + 4.6 * u + math.max(1, #t.list) * line + 1.4 * u + #t.foot * 2.3 * u + 1.4 * u
    local y = math.max(2 * u, mid - tall / 2)
    ui.draw_rect(x, y, wide, tall, 0.035, 0.035, 0.042, 0.94 * a, 0.9 * u)
    ui.draw_rect(x, y, wide, 3.8 * u, 0.085, 0.07, 0.05, a, 0.9 * u)
    ui.draw_text_px(x + 2 * u, y + 1 * u, t.title, 1.75 * u, GOLD[1], GOLD[2], GOLD[3], a, 2, 0)
    local ty = y + 4.6 * u
    local function put(cells: { string }, size: number, r: number, g: number, b: number, weight: number, green: boolean)
        for i, text in cells do
            local last_one = green and i == #cells
            local bad = last_one and string.sub(text, 1, 1) == "-"
            ui.draw_text_px(x + (if i == 1 then 2 else marks[i - 1]) * u, ty, text, size,
                if bad then 0.9 elseif last_one then 0.5 else r, if bad then 0.42 elseif last_one then 0.86 else g, if bad then 0.36 elseif last_one then 0.45 else b, a, weight, if i == 1 then 0 else 2)
        end
    end
    put(t.cols, 1.3 * u, 0.62, 0.6, 0.54, 1, false)
    ty += 2.6 * u
    for _, cells in t.rows do
        put(cells, 1.75 * u, 0.93, 0.93, 0.93, 1, true)
        ty += line
    end
    ui.draw_rect(x + 1.8 * u, ty - 0.35 * u, wide - 3.6 * u, 0.12 * u, 0.4, 0.36, 0.28, 0.6 * a)
    put(t.total, 1.75 * u, 1, 1, 1, 2, true)
    ty += line + 1.7 * u
    ui.draw_text_px(x + 2 * u, ty, t.second, 1.5 * u, GOLD[1], GOLD[2], GOLD[3], a, 2, 0)
    ty += 2.9 * u
    if #t.list == 0 then
        ui.draw_text_px(x + 2 * u, ty, t.empty, 1.6 * u, 0.62, 0.6, 0.54, a, 1, 0)
        ty += line
    end
    for _, cells in t.list do
        put(cells, 1.6 * u, 0.84, 0.81, 0.74, 1, true)
        ty += line
    end
    ui.draw_rect(x + 1.8 * u, ty, wide - 3.6 * u, 0.12 * u, 0.4, 0.36, 0.28, 0.6 * a)
    ty += 1 * u
    for _, text in t.foot do
        ui.draw_text_px(x + 2 * u, ty, text, 1.5 * u, 0.84, 0.81, 0.74, a, 1, 0)
        ty += 2.3 * u
    end
end

vise.ui.on_hud(function()
    if not open then
        return
    end
    local w, h = vise.ui.viewport_size()
    local ui = vise.ui
    local a = appear
    local u = h / 100
    local size, line, wide = 2.05 * u, 3.9 * u, 56 * u
    local head = info.head
    local top_h = if head ~= nil then 13.2 * u else 0
    local shown = math.min(#rows, SHOWN)
    local first = math.clamp(at - SHOWN // 2, 1, math.max(1, #rows - shown + 1))
    local note = if info.notes ~= nil then info.notes[at] else nil
    local foot = 7.6 * u
    local tall = top_h + 4.2 * u + shown * line + 1.2 * u + foot
    local x, y = w * 0.045 - (1 - a) * 3 * u, math.max(2 * u, (h - tall) / 2)

    ui.draw_rect(x, y, wide, tall, 0.035, 0.035, 0.042, 0.94 * a, 0.9 * u)
    if head ~= nil then
        ui.draw_rect(x, y, wide, top_h, 0.085, 0.07, 0.05, a, 0.9 * u)
        ui.draw_image("fc/club.png", x + 1.4 * u, y + 1.6 * u, 10 * u, 10 * u, 1, 1, 1, a)
        local tx = x + 13 * u
        ui.draw_text_px(tx, y + 1.7 * u, "FINAL CHAPTER MC  -  AMBROSIA", 1.55 * u, GOLD[1], GOLD[2], GOLD[3], a, 2, 0)
        ui.draw_text_px(tx, y + 3.7 * u, head.name, 3.5 * u, 1, 1, 1, a, 2, 0)
        if head.cash ~= nil then
            ui.draw_text_px(x + wide - 1.6 * u, y + 1.7 * u, head.cash .. " $", 1.9 * u, 0.5, 0.86, 0.45, a, 2, 2)
        end
        ui.draw_text_px(x + wide - 1.6 * u, y + 4.6 * u, head.done .. " missions", 1.5 * u, 0.75, 0.72, 0.66, a, 1, 2)
        local bar = wide - 14.6 * u
        local part = if head.to ~= nil then math.clamp((head.rep - head.from) / math.max(1, head.to - head.from), 0, 1) else 1
        ui.draw_rect(tx, y + 8.6 * u, bar, 0.9 * u, 0.2, 0.18, 0.15, a, 0.45 * u)
        ui.draw_rect(tx, y + 8.6 * u, math.max(0.9 * u, bar * part), 0.9 * u, GOLD[1], GOLD[2], GOLD[3], a, 0.45 * u)
        ui.draw_text_px(tx, y + 10 * u,
            if head.to ~= nil then string.format("Réputation %g / %d  -  prochain grade : %s", head.rep, head.to, head.next) else string.format("Réputation %d  -  tu diriges le club", head.rep),
            1.5 * u, 0.82, 0.79, 0.72, a, 1, 0)
        ui.draw_rect(x, y + top_h, wide, 0.3 * u, GOLD[1], GOLD[2], GOLD[3], a)
    end
    local ty = y + top_h
    ui.draw_text_px(x + 2 * u, ty + 1.3 * u, title, 1.75 * u, GOLD[1], GOLD[2], GOLD[3], a, 2, 0)
    ui.draw_text_px(x + wide - 1.8 * u, ty + 1.4 * u, at .. " / " .. #rows, 1.5 * u, 0.6, 0.58, 0.53, a, 1, 2)
    ty += 4.2 * u
    for i = first, first + shown - 1 do
        local top = ty + (i - first) * line
        local on = i == at
        local tag = if info.tags ~= nil then info.tags[i] else nil
        local hot = info.hot == true and i == 1
        if on then
            ui.draw_rect(x + 0.9 * u, top + 0.2 * u, wide - 1.8 * u, line - 0.4 * u, GOLD[1], GOLD[2], GOLD[3], a, 0.5 * u)
        elseif hot then
            ui.draw_rect(x + 0.9 * u, top + 0.2 * u, wide - 1.8 * u, line - 0.4 * u, GOLD[1], GOLD[2], GOLD[3], 0.22 * a, 0.5 * u)
        end
        local c = if on then 0.05 else 0.93
        ui.draw_text_px(x + 2.2 * u, top + (line - size) / 2 - 0.2 * u, rows[i], size, c, c, if hot and not on then 0.6 else c, a, if on or hot then 2 else 1, 0)
        if tag ~= nil then
            local g = if on then 0.12 elseif tag == "NON" then 0.5 else 0.72
            ui.draw_text_px(x + wide - 2.2 * u, top + (line - size) / 2 - 0.1 * u, tag, size * 0.88, g, if tag == "OUI" and not on then 0.86 else g, g, a, 2, 2)
        end
    end
    if #rows > shown then
        local track = shown * line - 0.6 * u
        ui.draw_rect(x + wide - 0.6 * u, ty + 0.3 * u + track * (first - 1) / #rows, 0.25 * u, track * shown / #rows, GOLD[1], GOLD[2], GOLD[3], 0.7 * a, 0.12 * u)
    end
    local fy = y + tall - foot
    ui.draw_rect(x + 1.8 * u, fy, wide - 3.6 * u, 0.12 * u, 0.4, 0.36, 0.28, 0.6 * a)
    if note ~= nil then
        for i, l in wrap(note, 62) do
            if i <= 2 then
                ui.draw_text_px(x + 2.2 * u, fy + (0.7 + (i - 1) * 2) * u, l, 1.55 * u, 0.84, 0.81, 0.74, a, 1, 0)
            end
        end
    end
    ui.draw_text_px(x + 2.2 * u, y + tall - 2.4 * u, if info.fight then "Flèches : choisir     Entrée : valider     Fin ou Retour arrière : fermer" else "Flèches : choisir     Entrée : valider     R : retour     Fin : fermer", 1.4 * u, 0.58, 0.56, 0.5, a, 1, 0)
    if info.side ~= nil then
        draw_side(info.side, x + wide + 1.4 * u, h / 2, u, a)
    end
end)

return Menu

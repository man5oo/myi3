-- Draws one card per note (.txt file in NOTES_DIR) for conky.conf. Newest note first.
-- First line = title, the rest = body. Colours come from colors.lua when it exists
-- (generated from the palette), otherwise the defaults below are used.

require 'cairo'
pcall(require, 'cairo_xlib')

local HOME = os.getenv('HOME') or ''
local CONFIG = os.getenv('XDG_CONFIG_HOME') or (HOME .. '/.config')

-- Look of the cards: edit here.
local STYLE = {
    font = 'Roboto',
    title_size = 15,
    body_size = 13,
    line_height = 19,       -- body line spacing
    pad = 14,               -- space inside a card
    gap = 12,               -- space between cards
    strip = 4,              -- height of the accent strip at the top of each card
    max_body_lines = 8,     -- longer notes end with "…"
    alpha = 0.92,           -- card background opacity
}

local DEFAULT_COLORS = {
    bg = '#1B1C1E', surface = '#232427', elevated = '#2D2E31', border = '#35363A',
    fg = '#E8EAED', fg_dim = '#9AA0A6', accent = '#8AB4F8',
}

local notes_dir = nil
local ext = nil

local function load_colors()
    local ok, c = pcall(dofile, CONFIG .. '/conky/colors.lua')
    local colors = {}
    for k, v in pairs(DEFAULT_COLORS) do colors[k] = (ok and type(c) == 'table' and c[k]) or v end
    return colors
end

local function set_color(cr, hex, alpha)
    hex = hex:gsub('#', '')
    cairo_set_source_rgba(cr, tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255, alpha or 1)
end

local function shell(cmd)
    local p = io.popen(cmd)
    if not p then return '' end
    local out = p:read('*a') or ''
    p:close()
    return out
end

local function quote(s) return "'" .. (s:gsub("'", "'\\''")) .. "'" end

-- NOTES_DIR comes from machine.conf, so there is one place to change it.
local function find_notes_dir()
    local cmd = '. ' .. quote(CONFIG .. '/myi3/machine.conf') .. ' 2>/dev/null; printf %s "${NOTES_DIR:-$HOME/Notes}"'
    local out = shell('bash -c ' .. quote(cmd))
    return out ~= '' and out or (HOME .. '/Notes')
end

local function list_notes()
    local files = {}
    local out = shell('find ' .. quote(notes_dir) .. " -maxdepth 1 -name '*.txt' 2>/dev/null | sort -r")
    for path in out:gmatch('[^\n]+') do files[#files + 1] = path end
    return files
end

-- Returns title, body lines (nil for an empty note).
local function read_note(path)
    local f = io.open(path, 'r')
    if not f then return nil end
    local text = f:read(4096) or ''
    f:close()
    text = text:gsub('\r', ''):gsub('\t', '    ')
    local lines = {}
    for line in (text .. '\n'):gmatch('(.-)\n') do lines[#lines + 1] = line end
    local first
    for i, line in ipairs(lines) do
        if line:match('%S') then first = i break end
    end
    if not first then return nil end
    local title = lines[first]:match('^%s*(.-)%s*$')
    local body = {}
    local blank = false
    for i = first + 1, #lines do
        if lines[i]:match('%S') then
            if blank and #body > 0 then body[#body + 1] = '' end
            body[#body + 1] = (lines[i]:gsub('%s+$', ''))
            blank = false
        else
            blank = true
        end
    end
    return title, body
end

local function text_w(cr, s)
    cairo_text_extents(cr, s, ext)
    return ext.x_advance
end

local function utf8_chars(s)
    return s:gmatch('[%z\1-\127\194-\244][\128-\191]*')
end

-- Cut s with an ellipsis so that it fits in w.
local function fit(cr, s, w)
    if text_w(cr, s) <= w then return s end
    local out = ''
    for ch in utf8_chars(s) do
        if text_w(cr, out .. ch .. '…') > w then break end
        out = out .. ch
    end
    return out .. '…'
end

-- Word wrap one line (keeps its leading spaces on every row).
local function wrap(cr, line, w)
    if line == '' then return { '' } end
    local indent, rest = line:match('^(%s*)(.*)$')
    local avail = w - text_w(cr, indent)
    local rows, cur = {}, ''
    local function push_word(word)
        if cur == '' then
            cur = word
        elseif text_w(cr, cur .. ' ' .. word) <= avail then
            cur = cur .. ' ' .. word
        else
            rows[#rows + 1] = indent .. cur
            cur = word
        end
    end
    for word in rest:gmatch('%S+') do
        if text_w(cr, word) > avail then          -- a word wider than the card: split it
            for ch in utf8_chars(word) do
                if cur ~= '' and text_w(cr, cur .. ch) > avail then
                    rows[#rows + 1] = indent .. cur
                    cur = ''
                end
                cur = cur .. ch
            end
        else
            push_word(word)
        end
    end
    rows[#rows + 1] = indent .. cur
    return rows
end

local function layout(cr, title, body, inner_w)
    cairo_select_font_face(cr, STYLE.font, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, STYLE.title_size)
    local card = { title = fit(cr, title, inner_w), rows = {} }
    cairo_select_font_face(cr, STYLE.font, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, STYLE.body_size)
    for _, line in ipairs(body) do
        for _, row in ipairs(wrap(cr, line, inner_w)) do card.rows[#card.rows + 1] = row end
    end
    if #card.rows > STYLE.max_body_lines then
        for i = #card.rows, STYLE.max_body_lines + 1, -1 do card.rows[i] = nil end
        card.rows[STYLE.max_body_lines] = fit(cr, card.rows[STYLE.max_body_lines] .. ' …', inner_w)
    end
    card.title_h = STYLE.title_size + 6
    card.h = STYLE.pad * 2 + card.title_h + STYLE.strip
    if #card.rows > 0 then card.h = card.h + 6 + #card.rows * STYLE.line_height end
    return card
end

local function draw_card(cr, c, card, y, w)
    set_color(cr, c.surface, STYLE.alpha)
    cairo_rectangle(cr, 0, y, w, card.h)
    cairo_fill(cr)
    set_color(cr, c.border, 1)
    cairo_set_line_width(cr, 1)
    cairo_rectangle(cr, 0.5, y + 0.5, w - 1, card.h - 1)
    cairo_stroke(cr)
    set_color(cr, c.accent, 1)
    cairo_rectangle(cr, 0, y, w, STYLE.strip)
    cairo_fill(cr)

    local x = STYLE.pad
    cairo_select_font_face(cr, STYLE.font, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, STYLE.title_size)
    set_color(cr, c.accent, 1)
    cairo_move_to(cr, x, y + STYLE.strip + STYLE.pad + STYLE.title_size)
    cairo_show_text(cr, card.title)

    cairo_select_font_face(cr, STYLE.font, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, STYLE.body_size)
    set_color(cr, c.fg, 1)
    local top = y + STYLE.strip + STYLE.pad + card.title_h + 6
    for i, row in ipairs(card.rows) do
        cairo_move_to(cr, x, top + (i - 1) * STYLE.line_height + STYLE.body_size)
        cairo_show_text(cr, row)
    end
end

local function draw(cr, width, height)
    ext = ext or cairo_text_extents_t:create()
    notes_dir = notes_dir or find_notes_dir()
    local c = load_colors()
    local inner_w = width - STYLE.pad * 2

    local cards = {}
    for _, path in ipairs(list_notes()) do
        local title, body = read_note(path)
        if title then cards[#cards + 1] = layout(cr, title, body, inner_w) end
    end

    local more_h = STYLE.body_size + 10
    local y = 0
    for i, card in ipairs(cards) do
        local reserve = (i < #cards) and (more_h + STYLE.gap) or 0
        if y + card.h + reserve > height and i > 1 then
            cairo_select_font_face(cr, STYLE.font, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL)
            cairo_set_font_size(cr, STYLE.body_size)
            set_color(cr, c.fg_dim, 1)
            cairo_move_to(cr, STYLE.pad, y + STYLE.body_size)
            cairo_show_text(cr, '+' .. (#cards - i + 1) .. ' more')
            return
        end
        draw_card(cr, c, card, y, width)
        y = y + card.h + STYLE.gap
    end
end

function conky_draw_notes()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    local ok, err = pcall(draw, cr, conky_window.width, conky_window.height)
    if not ok then io.stderr:write('notes.lua: ' .. tostring(err) .. '\n') end
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

local MOD = SMODS.current_mod
local cfg = MOD.config
if cfg.enabled == nil then cfg.enabled = true end

local JF = { pass = {}, host = {}, split = {}, solo = {}, cur = {}, busy = false, count = 0 }
JokerFusion = JF

local LIGHT = HEX('4A9EFF')
local COBALT = HEX('0047AB')
local LIFT = 0.55
local RARITY_NAME = { [1] = 'Common', [2] = 'Uncommon', [3] = 'Rare', [4] = 'Legendary' }
local RARITY_NUM = { Common = 1, Uncommon = 2, Rare = 3, Legendary = 4 }
local DUO_NAMES = { ['j_photograph+j_hanging_chad'] = 'PhotoChad' }
local VIEW_UPDATE = { ['Joker Stencil'] = true, ['Swashbuckler'] = true, ['Blueprint'] = true, ['Brainstorm'] = true }

local function log(msg) sendInfoMessage(msg, 'JokerFusion') end

local function active()
    return cfg.enabled
end

local function rarity_of(card)
    local r = card and card.config and card.config.center and card.config.center.rarity
    if type(r) == 'string' then r = RARITY_NUM[r] or r end
    return r
end

local function edition_key(card)
    return card and card.edition and card.edition.key or nil
end

local function edition_name(key)
    if not key then return nil end
    local ok, name = pcall(localize, { type = 'name_text', set = 'Edition', key = key })
    if ok and type(name) == 'string' and name ~= 'ERROR' then return name end
    return (G.P_CENTERS[key] and G.P_CENTERS[key].name) or key
end

local function joker_name(card)
    local c = card.config.center
    local ok, name = pcall(localize, { type = 'name_text', set = c.set, key = c.key })
    if ok and type(name) == 'string' and name ~= 'ERROR' then return name end
    return card.ability.name or c.key
end

local function duo_name(a, b)
    local ka, kb = a.config.center.key, b.config.center.key
    return DUO_NAMES[ka .. '+' .. kb] or DUO_NAMES[kb .. '+' .. ka]
end

local function fused_name(a, b)
    return duo_name(a, b) or (joker_name(a) .. ' + ' .. joker_name(b))
end

local function name_text(text)
    return { n = G.UIT.O, config = { object = DynaText({
        string = { text }, colours = { G.C.UI.TEXT_LIGHT }, bump = true, silent = true, pop_in = 0, pop_in_rate = 4,
        maxw = 5, shadow = true, y_offset = -0.6, spacing = math.max(0, 0.32 * (17 - #text)), scale = 0.55 - 0.004 * #text,
    }) } }
end

local function drop_name_text(nodes)
    for _, n in ipairs(nodes) do
        if n.config and n.config.object and n.config.object.remove then n.config.object:remove() end
        if n.nodes then drop_name_text(n.nodes) end
    end
end

local function is_eternal(card)
    if card.ability and card.ability.eternal then return true end
    if SMODS.is_eternal then
        local ok, res = pcall(SMODS.is_eternal, card)
        if ok and res then return true end
    end
    return false
end

local function in_jokers(card)
    if not (G.jokers and card) then return false end
    for _, c in ipairs(G.jokers.cards) do
        if c == card then return true end
    end
    return false
end

local function recount()
    local n = 0
    for _ in pairs(JF.pass) do n = n + 1 end
    JF.count = n
end

local function link(h, p)
    JF.pass[h] = p
    JF.host[p] = h
    recount()
end

local function drop_link(h)
    local p = JF.pass[h]
    JF.pass[h] = nil
    if p then JF.host[p] = nil end
    recount()
    return p
end

function JF.partner(card) return JF.pass[card] or JF.host[card] end
function JF.is_fused(card) return (JF.pass[card] or JF.host[card]) and true or false end

local function pair_problem(a, b)
    if not (a and b) or a == b then return 'need two Jokers' end
    if not (in_jokers(a) and in_jokers(b)) then return 'both must be in your Joker row' end
    if a.ntgjf_busy or b.ntgjf_busy or a.getting_sliced or b.getting_sliced
        or a.removed or b.removed or a.REMOVED or b.REMOVED then return 'busy' end
    if a.ability.set ~= 'Joker' or b.ability.set ~= 'Joker' then return 'only Jokers fuse' end
    if JF.pass[a] or JF.pass[b] then return 'already fused' end
    if rarity_of(a) ~= rarity_of(b) then return 'different rarities' end
    if is_eternal(a) or is_eternal(b) then return 'Eternal Jokers cannot be fused' end
    return nil
end
JF.pair_problem = pair_problem

local SHORT_REASON = {
    ['different rarities'] = 'Different rarity',
    ['already fused'] = 'Already fused',
    ['Eternal Jokers cannot be fused'] = 'Eternal',
    ['busy'] = 'Busy',
}

local function pack_state(s)
    return s ~= nil and (s == G.STATES.SMODS_BOOSTER_OPENED or s == G.STATES.TAROT_PACK
        or s == G.STATES.PLANET_PACK or s == G.STATES.SPECTRAL_PACK
        or s == G.STATES.STANDARD_PACK or s == G.STATES.BUFFOON_PACK)
end

local function fuse_allowed()
    if not active() or G.STAGE ~= G.STAGES.RUN then return false end
    if G.SETTINGS.paused or G.OVERLAY_MENU or JF.busy or not G.jokers then return false end
    local s = G.STATE
    if s == G.STATES.SHOP or s == G.STATES.BLIND_SELECT or s == G.STATES.SELECTING_HAND then return true end
    if pack_state(s) then
        return G.pack_cards ~= nil and not G.pack_cards.REMOVED and G.pack_cards.cards ~= nil and #G.pack_cards.cards > 0
    end
    return false
end

local function center_atlas(center)
    local key = center.atlas or 'Joker'
    return G.ASSET_ATLAS[key] or G.ASSET_ATLAS['Joker']
end

local function draw_center(center, w, h)
    local atlas = center_atlas(center)
    if not (atlas and atlas.image) then return end
    local iw, ih = atlas.image:getDimensions()
    local pos = center.pos or { x = 0, y = 0 }
    local q = love.graphics.newQuad(pos.x * atlas.px, pos.y * atlas.py, atlas.px, atlas.py, iw, ih)
    love.graphics.draw(atlas.image, q, 0, 0, 0, w / atlas.px, h / atlas.py)
    local sp = center.soul_pos
    if sp and type(sp.x) == 'number' then
        local q2 = love.graphics.newQuad(sp.x * atlas.px, sp.y * atlas.py, atlas.px, atlas.py, iw, ih)
        love.graphics.draw(atlas.image, q2, 0, 0, 0, w / atlas.px, h / atlas.py)
    end
end

local function build_canvas(ca, cb)
    local w, h = 71, 95
    local s = (G.SETTINGS.GRAPHICS and G.SETTINGS.GRAPHICS.texture_scaling) or 2
    local canvas = love.graphics.newCanvas(w, h, { dpiscale = s })
    love.graphics.push('all')
    love.graphics.origin()
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setShader()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.stencil(function() love.graphics.polygon('fill', 0, 0, w, 0, 0, h) end, 'replace', 1)
    love.graphics.setStencilTest('equal', 1)
    draw_center(ca, w, h)
    love.graphics.setStencilTest('equal', 0)
    draw_center(cb, w, h)
    love.graphics.setStencilTest()
    love.graphics.setLineStyle('rough')
    local x1, y1, x2, y2 = w - 4, 4 * h / w, 4, h - 4 * h / w
    love.graphics.setColor(LIGHT[1], LIGHT[2], LIGHT[3], 0.35)
    love.graphics.setLineWidth(3.5)
    love.graphics.line(x1, y1, x2, y2)
    love.graphics.setColor(LIGHT[1], LIGHT[2], LIGHT[3], 1)
    love.graphics.setLineWidth(1.5)
    love.graphics.line(x1, y1, x2, y2)
    love.graphics.pop()
    return canvas
end

local function paint(card, ca, cb, name)
    local ok, canvas = pcall(build_canvas, ca, cb)
    if not ok then
        log('Art failed: ' .. tostring(canvas))
        return false
    end
    local atlas = { name = name, image = canvas, px = 71, py = 95, type = 'ntgjf' }
    G.ASSET_ATLAS[name] = atlas
    local c = card.children.center
    if not c then return false end
    c.atlas = atlas
    c.scale = { x = 71, y = 95 }
    c:set_sprite_pos({ x = 0, y = 0 })
    if card.children.floating_sprite then
        card.children.floating_sprite:remove()
        card.children.floating_sprite = nil
    end
    return true
end
JF.paint = paint

local function apply_art(h)
    local p = JF.pass[h]
    if not (p and h.ability.ntgjf) then return end
    JF.painting = true
    paint(h, h.config.center, p.config.center, 'ntgjf_' .. tostring(h.ability.ntgjf.fid))
    JF.painting = nil
end
JF.apply_art = apply_art

local function hide(card)
    card.states.visible = false
    card.states.hover.can = false
    card.states.click.can = false
    card.states.drag.can = false
    card.states.collide.can = false
end

local function unhide(card)
    card.states.visible = true
    card.states.hover.can = true
    card.states.click.can = true
    card.states.drag.can = true
    card.states.collide.can = true
end

local function make_area()
    local a = CardArea(0, -10, G.CARD_W, G.CARD_H, { card_limit = 100000, type = 'joker', highlight_limit = 0 })
    a.states.visible = false
    a.states.collide.can = false
    return a
end

local function unlink(h)
    local p = drop_link(h)
    if p then p.ability.ntgjf_p = nil end
    h.ability.ntgjf = nil
    if not h.REMOVED then
        h:set_sprites(h.config.center)
        h:set_cost()
        h.ability_UIBox_table = nil
    end
    return p
end

local function promote(h, p)
    local idx
    for i, c in ipairs(G.jokers.cards) do if c == h then idx = i end end
    drop_link(h)
    h.ability.ntgjf = nil
    p.ability.ntgjf_p = nil
    if G.ntgjf_area then G.ntgjf_area:remove_card(p) end
    unhide(p)
    p.T.x, p.T.y = h.T.x, h.T.y
    p.VT.x, p.VT.y = h.VT.x, h.VT.y
    G.jokers:emplace(p)
    if idx then
        for i = #G.jokers.cards, 1, -1 do
            if G.jokers.cards[i] == p then table.remove(G.jokers.cards, i) break end
        end
        table.insert(G.jokers.cards, math.min(idx, #G.jokers.cards + 1), p)
        G.jokers:set_ranks()
    end
    if h.ability.perishable then
        p.ability.perishable = true
        p.ability.perish_tally = h.ability.perish_tally
    end
    if h.ability.rental and not p.ability.rental then p:set_rental(true) end
    local he = edition_key(h)
    if he ~= edition_key(p) then p:set_edition(he, true, true) end
    p:set_cost()
    p:start_materialize({ LIGHT }, true)
    log(('Split: %s left, %s stays'):format(h.config.center.key, p.config.center.key))
end

local function guard(fn, ...)
    local n = select('#', ...)
    local args = { ... }
    local r = { xpcall(function() return fn(unpack(args, 1, n)) end, debug.traceback) }
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
end

local function slot_index(h)
    if not (G.jokers and G.jokers.cards) then return nil end
    local p = JF.pass[h]
    for i, c in ipairs(G.jokers.cards) do
        if c == h or (p and c == p) then return i end
    end
end

local function with_slot(h, card, fn, ...)
    local i = slot_index(h)
    if not i or G.jokers.cards[i] == card then return fn(...) end
    local prev = G.jokers.cards[i]
    G.jokers.cards[i] = card
    local n = select('#', ...)
    local args = { ... }
    local r = { xpcall(function() return fn(unpack(args, 1, n)) end, debug.traceback) }
    local cards = G.jokers.cards
    if cards[i] == card then
        if prev.REMOVED then table.remove(cards, i) else cards[i] = prev end
    else
        local j
        for k, c in ipairs(cards) do if c == card then j = k end end
        if j then
            if prev.REMOVED then table.remove(cards, j) else cards[j] = prev end
        elseif not prev.REMOVED then
            table.insert(cards, math.min(i, #cards + 1), prev)
        end
    end
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
end

local function with_expanded(fn, ...)
    local real = G.jokers.cards
    local list = {}
    for _, c in ipairs(real) do
        local h = JF.host[c] or c
        local p = JF.pass[h]
        if p then list[#list + 1] = p end
        list[#list + 1] = h
    end
    G.jokers.cards = list
    local n = select('#', ...)
    local args = { ... }
    local r = { xpcall(function() return fn(unpack(args, 1, n)) end, debug.traceback) }
    G.jokers.cards = real
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
end

local REMAP_KEYS = { 'card', 'message_card', 'juice_card' }
local function remap(r, p, h, depth)
    if type(r) ~= 'table' or (depth or 0) > 20 then return r end
    for _, k in ipairs(REMAP_KEYS) do
        if r[k] == p then r[k] = h end
    end
    if type(r.extra) == 'table' then remap(r.extra, p, h, (depth or 0) + 1) end
    return r
end

local function merge(r1, r2)
    if r1 and r2 then
        local rm = (r1 == true) or (r2 == true) or (type(r1) == 'table' and r1.remove) or (type(r2) == 'table' and r2.remove)
        local m = SMODS.merge_effects({ r1, r2 })
        if rm and type(m) == 'table' then m.remove = true end
        return m
    end
    return r1 or r2
end

local function self_destroyed(card)
    local p = JF.pass[card]
    if p then
        local ok, err = pcall(promote, card, p)
        if not ok then log('Split failed: ' .. tostring(err)) end
        return
    end
    local h = JF.host[card]
    if h then
        unlink(h)
        log(('Split: %s left, %s stays'):format(card.config.center.key, h.config.center.key))
    end
end
JF.self_destroyed = self_destroyed

local calc_ref = Card.calculate_joker

local function own_inner(card, context, ...)
    local h = JF.host[card] or card
    local mate = JF.pass[card] or JF.host[card]
    if mate and card.ability.name == 'Brainstorm' and G.jokers and G.jokers.cards
        and (G.jokers.cards[1] == h or G.jokers.cards[1] == card) then
        if JF.pass[mate] then JF.solo[mate] = true end
        local ok, r = xpcall(function() return SMODS.blueprint_effect(card, mate, context) end, debug.traceback)
        JF.solo[mate] = nil
        if not ok then error(r, 0) end
        if type(r) == 'table' then r.colour = G.C.RED end
        return r
    end
    if card.ability.name == 'Gift Card' then
        return with_slot(h, card, with_expanded, calc_ref, card, context, ...)
    end
    return with_slot(h, card, calc_ref, card, context, ...)
end

local function own(card, context, ...)
    if JF.host[card] and (card.getting_sliced or card.REMOVED) then return nil end
    JF.cur[#JF.cur + 1] = card
    local n = select('#', ...)
    local args = { ... }
    local r = { xpcall(function() return own_inner(card, context, unpack(args, 1, n)) end, debug.traceback) }
    JF.cur[#JF.cur] = nil
    if not r[1] then error(r[2], 0) end
    if type(r[2]) == 'table' and r[2].saved and JF.is_fused(card) then self_destroyed(card) end
    return r[2], r[3]
end

function Card:calculate_joker(context, ...)
    if JF.count == 0 then return calc_ref(self, context, ...) end
    local oj = context and context.other_joker
    if oj and JF.pass[oj] and not context.ntgjf_other then
        local po = JF.pass[oj]
        local n = select('#', ...)
        local args = { ... }
        context.ntgjf_other = true
        local ok, r1, t1 = xpcall(function() return Card.calculate_joker(self, context, unpack(args, 1, n)) end, debug.traceback)
        local ok2, r2, t2 = true, nil, nil
        if ok then
            context.other_joker = po
            ok2, r2, t2 = xpcall(function() return Card.calculate_joker(self, context, unpack(args, 1, n)) end, debug.traceback)
        end
        context.other_joker = oj
        context.ntgjf_other = nil
        if not ok then error(r1, 0) end
        if not ok2 then error(r2, 0) end
        return merge(r1, remap(r2, po, oj)), t1 or t2
    end
    local h = JF.host[self]
    if h then
        local r, t = own(self, context, ...)
        return remap(r, self, h), t
    end
    local p = JF.pass[self]
    if not p or JF.solo[self] then return own(self, context, ...) end
    local r1, t1 = own(self, context, ...)
    if p.getting_sliced or p.REMOVED then return r1, t1 end
    local r2, t2 = own(p, context, ...)
    if JF.pass[self] == p then r2 = remap(r2, p, self) end
    return merge(r1, r2), t1 or t2
end

local dollar_ref = Card.calculate_dollar_bonus
function Card:calculate_dollar_bonus(...)
    local r, o = dollar_ref(self, ...)
    local p = JF.pass[self]
    if p and not self.debuff and not p.debuff then
        local r2, o2 = with_slot(self, p, dollar_ref, p, ...)
        if r2 then
            if r then r = r + r2 else r, o = r2, o2 end
        end
    end
    return r, o
end

local bpe_ref = SMODS.blueprint_effect
function SMODS.blueprint_effect(copier, copied, context)
    local p = copied and JF.pass[copied]
    if not p or JF.solo[copied] then return bpe_ref(copier, copied, context) end
    JF.solo[copied] = true
    local ok, r1 = pcall(bpe_ref, copier, copied, context)
    JF.solo[copied] = nil
    if not ok then error(r1, 0) end
    local r2 = bpe_ref(copier, p, context)
    return merge(r1, r2)
end

local destroy_ref = SMODS.destroy_cards
function SMODS.destroy_cards(cards, ...)
    if JF.count > 0 and cards then
        local list = cards[1] and cards or { cards }
        local me = JF.cur[#JF.cur]
        for _, c in ipairs(list) do
            if c == me and JF.is_fused(c) then self_destroyed(c) end
        end
    end
    return destroy_ref(cards, ...)
end

local juice_ref = Card.juice_up
function Card:juice_up(...)
    local h = JF.host[self]
    if h then return juice_ref(h, ...) end
    return juice_ref(self, ...)
end

local ces_ref = card_eval_status_text
function card_eval_status_text(card, ...)
    local h = card and JF.host[card]
    if h then return ces_ref(h, ...) end
    return ces_ref(card, ...)
end

local function logical_jokers()
    local list = {}
    for _, c in ipairs(G.jokers.cards) do
        local h = JF.host[c] or c
        list[#list + 1] = h
        local p = JF.pass[h]
        if p then list[#list + 1] = p end
    end
    return list
end

local find_joker_ref = find_joker
function find_joker(name, non_debuff)
    if JF.count == 0 or not (G.jokers and G.jokers.cards) then return find_joker_ref(name, non_debuff) end
    local ret = {}
    for _, v in ipairs(logical_jokers()) do
        if v and type(v) == 'table' and v.ability.name == name and (non_debuff or not v.debuff) then ret[#ret + 1] = v end
    end
    for _, v in pairs(G.consumeables and G.consumeables.cards or {}) do
        if v and type(v) == 'table' and v.ability.name == name and (non_debuff or not v.debuff) then ret[#ret + 1] = v end
    end
    return ret
end

local find_card_ref = SMODS.find_card
function SMODS.find_card(key, count_debuffed)
    if JF.count == 0 or not (G.jokers and G.jokers.cards) then return find_card_ref(key, count_debuffed) end
    local ret = {}
    for _, area in ipairs(SMODS.get_card_areas('jokers')) do
        local cards = (area == G.jokers) and logical_jokers() or area.cards
        for _, v in pairs(cards or {}) do
            if v and type(v) == 'table' and v.config.center.key == key and (count_debuffed or not v.debuff) then ret[#ret + 1] = v end
        end
    end
    return ret
end

local cost_ref = Card.set_cost
function Card:set_cost()
    local r = cost_ref(self)
    local p = JF.pass[self]
    if p then
        self.ntgjf_own_sell = self.sell_cost
        self.sell_cost = self.sell_cost + (p.sell_cost or 0)
        self.sell_cost_label = self.facing == 'back' and '?' or self.sell_cost
    end
    local h = JF.host[self]
    if h and not JF.in_cost then
        JF.in_cost = true
        pcall(h.set_cost, h)
        JF.in_cost = nil
    end
    return r
end

local debuff_ref = Card.set_debuff
function Card:set_debuff(should)
    local r = debuff_ref(self, should)
    local p = JF.pass[self]
    if p and p.debuff ~= self.debuff then
        if self.debuff then p:remove_from_deck(true) else p:add_to_deck(true) end
        p.debuff = self.debuff
    end
    return r
end

local add_ref = Card.add_to_deck
function Card:add_to_deck(from_debuff)
    local r = add_ref(self, from_debuff)
    local p = JF.pass[self]
    if p and not p.added_to_deck and not from_debuff then p:add_to_deck() end
    return r
end

local update_ref = Card.update
function Card:update(dt)
    local h = JF.host[self]
    if h and VIEW_UPDATE[self.ability.name] then
        with_slot(h, self, update_ref, self, dt)
    else
        update_ref(self, dt)
    end
    if self.ability and self.ability.name == 'Swashbuckler' and (h or JF.pass[self])
        and G.STAGE == G.STAGES.RUN and G.jokers and G.jokers.cards then
        local own_slot = h or self
        local s = 0
        for _, c in ipairs(G.jokers.cards) do
            if c ~= own_slot and c.area == G.jokers then s = s + (c.sell_cost or 0) end
        end
        if h then
            s = s + (h.ntgjf_own_sell or h.sell_cost or 0)
        else
            s = s + (JF.pass[self].sell_cost or 0)
        end
        self.ability.mult = s
    end
end

local sprites_ref = Card.set_sprites
function Card:set_sprites(center, front)
    local r = sprites_ref(self, center, front)
    if JF.pass[self] and not JF.painting and center then apply_art(self) end
    return r
end

local copy_ref = copy_card
function copy_card(other, new_card, card_scale, playing_card, strip_edition)
    local ret = copy_ref(other, new_card, card_scale, playing_card, strip_edition)
    local p = other and JF.pass[other]
    if p and ret and ret ~= other then
        local p2 = copy_ref(p, nil, nil, nil, true)
        G.GAME.ntgjf_next = (G.GAME.ntgjf_next or 0) + 1
        local fid = G.GAME.ntgjf_next
        ret.ability.ntgjf = { fid = fid }
        p2.ability.ntgjf_p = { fid = fid }
        hide(p2)
        if p2.ability.name == 'Invisible Joker' then p2.ability.invis_rounds = 0 end
        if G.ntgjf_area then G.ntgjf_area:emplace(p2) end
        link(ret, p2)
        apply_art(ret)
        ret:set_cost()
        log(('Copied fused %s + %s'):format(other.config.center.key, p.config.center.key))
    elseif ret and ret.ability and ret.ability.ntgjf and not JF.pass[ret] then
        ret.ability.ntgjf = nil
    end
    return ret
end

local ui_ref = Card.generate_UIBox_ability_table
function Card:generate_UIBox_ability_table(vars_only, ...)
    local t = ui_ref(self, vars_only, ...)
    local p = JF.pass[self]
    if vars_only or not p or type(t) ~= 'table' then return t end
    local ok, t2 = pcall(ui_ref, p, nil, ...)
    if not ok or type(t2) ~= 'table' then return t end
    if type(t.name) == 'table' and type(t2.name) == 'table' and t.name[1] and t2.name[1]
        and type(t.name[1].nodes) == 'table' and type(t2.name[1].nodes) == 'table' then
        local row = {}
        local duo = duo_name(self, p)
        if duo then
            drop_name_text(t.name)
            drop_name_text(t2.name)
            row[1] = name_text(duo)
        else
            for _, n in ipairs(t.name[1].nodes) do row[#row + 1] = n end
            row[#row + 1] = { n = G.UIT.T, config = { text = ' + ', scale = 0.5, colour = LIGHT, shadow = true } }
            for _, n in ipairs(t2.name[1].nodes) do row[#row + 1] = n end
        end
        t.name = { { n = G.UIT.R, config = { align = 'm' }, nodes = row } }
    end
    if type(t.main) == 'table' and type(t2.main) == 'table' then
        t.main[#t.main + 1] = { { n = G.UIT.C, config = { align = 'cm', minw = 2.2, minh = 0.04, r = 0.02, colour = LIGHT }, nodes = {} } }
        for _, line in ipairs(t2.main) do t.main[#t.main + 1] = line end
    end
    return t
end

local remove_ref = Card.remove
function Card:remove()
    if JF.drag and JF.drag.card == self then
        if JF.drag.ui then JF.drag.ui:remove() end
        JF.drag = nil
    end
    if not JF.tearing and G.STAGE == G.STAGES.RUN and G.jokers then
        local p = JF.pass[self]
        if p then
            drop_link(self)
            self.ability.ntgjf = nil
            JF.cascade = true
            pcall(p.remove, p)
            JF.cascade = nil
            log(('Fused card gone: %s + %s'):format(self.config.center.key, p.config.center.key))
        else
            local h = JF.host[self]
            if h and not JF.cascade then
                unlink(h)
                log(('Split: %s left, %s stays'):format(self.config.center.key, h.config.center.key))
            end
        end
    end
    JF.solo[self] = nil
    return remove_ref(self)
end

local function do_fuse(h, p, edition)
    local bad = pair_problem(h, p)
    if bad then
        log('Fuse cancelled: ' .. bad)
        return false
    end
    JF.busy = true
    for _, c in ipairs({ h, p }) do
        if c.highlighted then G.jokers:remove_from_highlighted(c, true) end
    end
    G.GAME.ntgjf_next = (G.GAME.ntgjf_next or 0) + 1
    local fid = G.GAME.ntgjf_next
    if edition_key(p) then p:set_edition(nil, true, true) end
    if edition ~= edition_key(h) then h:set_edition(edition, true, true) end
    if p.ability.perishable then
        if h.ability.perishable then
            h.ability.perish_tally = math.min(h.ability.perish_tally or 5, p.ability.perish_tally or 5)
        else
            h.ability.perishable = true
            h.ability.perish_tally = p.ability.perish_tally
        end
    end
    if p.ability.rental and not h.ability.rental then h:set_rental(true) end
    G.jokers:remove_card(p)
    hide(p)
    G.ntgjf_area:emplace(p)
    p.ability.ntgjf_p = { fid = fid }
    h.ability.ntgjf = { fid = fid }
    link(h, p)
    if h.debuff ~= p.debuff then
        if h.debuff then p:remove_from_deck(true) else p:add_to_deck(true) end
        p.debuff = h.debuff
    end
    apply_art(h)
    h:set_cost()
    h.ability_UIBox_table = nil
    h:start_materialize({ LIGHT, COBALT }, true)
    h:juice_up(0.5, 0.5)
    play_sound('tarot1', 1.2, 0.6)
    play_sound('foil1', 1.4, 0.3)
    log(('Fused %s + %s%s (%s), fusion %d'):format(h.config.center.key, p.config.center.key,
        edition and (' ' .. edition) or '', RARITY_NAME[rarity_of(h)] or tostring(rarity_of(h)), fid))
    G.E_MANAGER:add_event(Event({ trigger = 'after', delay = 0.6, blockable = false, func = function()
        JF.busy = false
        return true
    end }))
    return true
end
JF.do_fuse = do_fuse

local function rest_y(card)
    return G.jokers.T.y + G.jokers.T.h / 2 - card.T.h / 2
end

local function find_target(card)
    local cx = card.T.x + card.T.w / 2
    local best, best_d
    for _, c in ipairs(G.jokers.cards) do
        if c ~= card then
            local d = math.abs(c.T.x + c.T.w / 2 - cx)
            if d < c.T.w * 0.5 and (not best_d or d < best_d) then best, best_d = c, d end
        end
    end
    return best
end

local function set_colour(dst, src)
    for i = 1, 4 do dst[i] = src[i] or 1 end
end

local function drag_label(D, text, colour)
    if not D.ui then
        D.lbl = { text = text }
        D.lbl_col = { 0, 0, 0, 1 }
        set_colour(D.lbl_col, colour)
        D.ui = UIBox({
            definition = { n = G.UIT.ROOT, config = { align = 'cm', colour = G.C.CLEAR }, nodes = {
                { n = G.UIT.C, config = { align = 'cm', padding = 0.08, r = 0.1, colour = D.lbl_col, emboss = 0.05 }, nodes = {
                    { n = G.UIT.T, config = { ref_table = D.lbl, ref_value = 'text', scale = 0.42, colour = G.C.WHITE, shadow = true } },
                } },
            } },
            config = { align = 'tm', offset = { x = 0, y = -0.12 }, major = D.card, bond = 'Strong', can_collide = false },
        })
        D.ui.attention_text = true
        return
    end
    if D.lbl.text ~= text then
        D.lbl.text = text
        set_colour(D.lbl_col, colour)
        D.ui:recalculate()
    end
end

local function drag_label_remove(D)
    if D and D.ui then
        D.ui:remove()
        D.ui = nil
    end
end

local drag_ref = Card.drag
function Card:drag(offset)
    local ret = drag_ref(self, offset)
    if G.jokers and self.area == G.jokers and self.states.drag.is and active() then
        local D = JF.drag
        if not D or D.card ~= self then
            drag_label_remove(D)
            D = { card = self }
            JF.drag = D
        end
        D.lifted = D.lifted or (fuse_allowed() and math.abs(self.T.y - rest_y(self)) > LIFT * self.T.h)
        local t = D.lifted and find_target(self) or nil
        if D.lifted then
            local allowed = fuse_allowed()
            if t ~= D.label_for or allowed ~= D.label_allowed or not D.ui then
                D.label_for, D.label_allowed = t, allowed
                if not allowed then
                    drag_label(D, "Can't fuse now", G.C.UI.BACKGROUND_INACTIVE)
                elseif not t then
                    drag_label(D, 'Drop on a Joker', G.C.UI.BACKGROUND_INACTIVE)
                else
                    local bad = pair_problem(t, self)
                    if bad then
                        drag_label(D, SHORT_REASON[bad] or "Can't fuse", G.C.RED)
                    else
                        drag_label(D, 'Fuse', COBALT)
                    end
                end
            end
        end
        if t ~= D.target then
            D.target = t
            if t then
                t:juice_up(0.25, 0.25)
                play_sound('cardSlide1', pair_problem(t, self) and 0.8 or 1.25, 0.5)
            end
        end
    end
    return ret
end

local align_ref = CardArea.align_cards
function CardArea:align_cards()
    local D = JF.drag
    if self == G.jokers and D and D.lifted and D.card and D.card.states.drag.is then
        local saved = {}
        for i, c in ipairs(self.cards) do saved[i] = c end
        local ret = align_ref(self)
        local same = self.cards ~= nil and #saved == #self.cards
        for _, c in ipairs(saved) do
            if c.area ~= self then same = false end
        end
        if same then
            for i, c in ipairs(saved) do
                self.cards[i] = c
                c.rank = i
            end
        end
        return ret
    end
    return align_ref(self)
end

local stop_ref = Card.stop_drag
function Card:stop_drag()
    local D = JF.drag
    local ret = stop_ref(self)
    if D and D.card == self then
        JF.drag = nil
        drag_label_remove(D)
        if D.lifted and D.target and fuse_allowed() then
            local h, p = D.target, self
            local bad = pair_problem(h, p)
            if bad then
                play_sound('cancel', 0.8, 0.5)
                log('Drop refused: ' .. bad)
            else
                G.E_MANAGER:add_event(Event({ trigger = 'immediate', blocking = false, blockable = false, func = function()
                    JF.open_prompt(h, p)
                    return true
                end }))
            end
        end
    end
    return ret
end

local function display_card(card)
    local key = card.config.center.key
    local was = G.GAME.used_jokers[key]
    local c = Card(0, 0, G.CARD_W, G.CARD_H, nil, G.P_CENTERS[key],
        { bypass_discovery_center = true, bypass_discovery_ui = true })
    G.GAME.used_jokers[key] = was
    local ab = copy_table(card.ability)
    ab.ntgjf, ab.ntgjf_p = nil, nil
    c.ability = ab
    local e = edition_key(card)
    if e then c:set_edition(e, true, true) end
    return c
end

local function no_highlight() return false end

local function display_area()
    local area = CardArea(G.ROOM.T.x + 0.2 * G.ROOM.T.w / 2, G.ROOM.T.h, G.CARD_W * 1.15, G.CARD_H * 1.1, {
        card_limit = 1, type = 'title', highlight_limit = 0, card_w = G.CARD_W,
    })
    area.can_highlight = no_highlight
    return area
end

local function text_row(text, scale, colour)
    return { n = G.UIT.R, config = { align = 'cm', padding = 0.03 }, nodes = {
        { n = G.UIT.T, config = { text = text, scale = scale or 0.35, colour = colour or G.C.UI.TEXT_LIGHT, shadow = true } },
    } }
end

local function button(label, scale, minh, colour, btn, func, extra)
    local config = { align = 'cm', minw = 2.6, minh = minh, padding = 0.1, r = 0.1, hover = true, shadow = true,
        colour = colour, button = btn, func = func }
    for k, v in pairs(extra or {}) do config[k] = v end
    return { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
        { n = G.UIT.C, config = config, nodes = {
            { n = G.UIT.T, config = { text = label, scale = scale, colour = G.C.UI.TEXT_LIGHT, shadow = true } },
        } },
    } }
end

local function slot(contents, colour, outline)
    return { n = G.UIT.C, config = { align = 'cm', padding = 0.1, r = 0.1, colour = colour or G.C.BLACK, emboss = 0.05,
        outline = outline and 1.5 or nil, outline_colour = outline }, nodes = contents }
end

local function symbol(text)
    return { n = G.UIT.C, config = { align = 'cm', padding = 0.05 }, nodes = {
        { n = G.UIT.T, config = { text = text, scale = 0.9, colour = G.C.WHITE, shadow = true } },
    } }
end

local function prompt_definition()
    local P = JF.prompt
    local areas = {}
    for i, c in ipairs({ P.h, P.p }) do
        local area = display_area()
        local d = display_card(c)
        area:emplace(d)
        d.states.drag.can = false
        areas[i] = area
    end
    local out = display_area()
    local preview = display_card(P.h)
    if P.edition ~= edition_key(P.h) then preview:set_edition(P.edition, true, true) end
    paint(preview, P.h.config.center, P.p.config.center, 'ntgjf_preview')
    out:emplace(preview)
    preview.states.drag.can = false
    P.preview = preview
    local info = {}
    info[#info + 1] = { n = G.UIT.R, config = { align = 'cm', padding = 0.02 }, nodes = {
        { n = G.UIT.T, config = { text = fused_name(P.h, P.p), scale = 0.5, colour = LIGHT, shadow = true } },
    } }
    info[#info + 1] = text_row('Both Jokers keep working, in one slot', 0.34)
    if P.editions then
        info[#info + 1] = text_row('Edition that carries over:', 0.32)
        local row = {}
        for i, ek in ipairs(P.editions) do
            row[#row + 1] = { n = G.UIT.C, config = { align = 'cm', padding = 0.05 }, nodes = {
                button(edition_name(ek), 0.4, 0.5, G.C.UI.BACKGROUND_INACTIVE, 'ntgjf_edition', 'ntgjf_edition_colour',
                    { ntgjf_index = i, minw = 2 }),
            } }
        end
        info[#info + 1] = { n = G.UIT.R, config = { align = 'cm' }, nodes = row }
    elseif P.edition then
        info[#info + 1] = text_row(edition_name(P.edition) .. ' carries over', 0.32)
    end
    info[#info + 1] = text_row('A fused Joker cannot be fused again', 0.3)
    return create_UIBox_generic_options({ no_back = true, outline_colour = COBALT, contents = {
        { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
            { n = G.UIT.T, config = { text = 'Fuse?', scale = 0.75, colour = G.C.WHITE, shadow = true } },
        } },
        { n = G.UIT.R, config = { align = 'cm', padding = 0.1 }, nodes = {
            slot({ { n = G.UIT.O, config = { object = areas[1] } } }),
            symbol('+'),
            slot({ { n = G.UIT.O, config = { object = areas[2] } } }),
            symbol('='),
            slot({ { n = G.UIT.O, config = { object = out } } }, G.C.BLACK, LIGHT),
        } },
        { n = G.UIT.R, config = { align = 'cm' }, nodes = {
            { n = G.UIT.C, config = { align = 'cm', padding = 0.05 }, nodes = info },
        } },
        { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
            { n = G.UIT.C, config = { align = 'cm' }, nodes = { button('Fuse', 0.5, 0.75, COBALT, 'ntgjf_fuse') } },
            { n = G.UIT.C, config = { align = 'cm' }, nodes = { button(localize('b_back'), 0.45, 0.6, G.C.ORANGE, 'ntgjf_back') } },
        } },
    } })
end

function JF.open_prompt(h, p)
    if not fuse_allowed() then return end
    local bad = pair_problem(h, p)
    if bad then
        log('Fuse screen not opened: ' .. bad)
        return
    end
    local eh, ep = edition_key(h), edition_key(p)
    JF.prompt = { h = h, p = p, editions = (eh and ep and eh ~= ep) and { eh, ep } or nil, edition = eh or ep }
    G.SETTINGS.paused = true
    local streams = copy_table(G.GAME.pseudorandom)
    local ok, def = pcall(prompt_definition)
    G.GAME.pseudorandom = streams
    if not ok then
        G.SETTINGS.paused = false
        JF.prompt = nil
        log('Fuse screen failed: ' .. tostring(def))
        return
    end
    G.FUNCS.overlay_menu { definition = def }
    log(('Fuse screen: %s + %s'):format(h.config.center.key, p.config.center.key))
end

G.FUNCS.ntgjf_back = function(e)
    JF.prompt = nil
    G.FUNCS.exit_overlay_menu()
    log('Fuse screen: Back')
end

G.FUNCS.ntgjf_edition = function(e)
    local P = JF.prompt
    local i = e and e.config and e.config.ntgjf_index
    if not (P and P.editions and i and P.editions[i]) then return end
    if P.edition == P.editions[i] then return end
    P.edition = P.editions[i]
    if P.preview then P.preview:set_edition(P.edition, true, true) end
    play_sound('cardSlide1')
end

G.FUNCS.ntgjf_edition_colour = function(e)
    local P = JF.prompt
    local i = e.config.ntgjf_index
    e.config.colour = (P and P.editions and P.edition == P.editions[i]) and COBALT or G.C.UI.BACKGROUND_INACTIVE
end

G.FUNCS.ntgjf_fuse = function(e)
    local P = JF.prompt
    if not P then return end
    JF.prompt = nil
    G.FUNCS.exit_overlay_menu()
    JF.busy = true
    G.E_MANAGER:add_event(Event({ trigger = 'after', delay = 0.15, blockable = false, func = function()
        JF.busy = false
        if G.jokers and G.STAGE == G.STAGES.RUN and fuse_allowed() then
            local ok, err = xpcall(function() return do_fuse(P.h, P.p, P.edition) end, debug.traceback)
            if not ok then
                JF.busy = false
                log('Fuse failed: ' .. tostring(err))
            end
        end
        return true
    end }))
end

local function relink()
    local area = G.ntgjf_area
    if not (area and G.jokers) then return end
    local by_fid = {}
    for _, c in ipairs(area.cards) do
        hide(c)
        if c.ability.ntgjf_p then by_fid[c.ability.ntgjf_p.fid] = c end
    end
    for _, h in ipairs(G.jokers.cards) do
        local f = h.ability.ntgjf and h.ability.ntgjf.fid
        if f then
            local p = by_fid[f]
            if p then
                link(h, p)
                by_fid[f] = nil
                p.debuff = h.debuff
                apply_art(h)
                h:set_cost()
            else
                h.ability.ntgjf = nil
            end
        end
    end
    for _, p in pairs(by_fid) do
        log('Removing an orphaned half: ' .. p.config.center.key)
        JF.cascade = true
        pcall(p.remove, p)
        JF.cascade = nil
    end
end

local function teardown()
    JF.tearing = true
    if G.ntgjf_area then pcall(G.ntgjf_area.remove, G.ntgjf_area) end
    G.ntgjf_area = nil
    JF.tearing = nil
    JF.pass, JF.host, JF.split, JF.solo, JF.cur = {}, {}, {}, {}, {}
    JF.count, JF.busy, JF.prompt = 0, false, nil
    drag_label_remove(JF.drag)
    JF.drag = nil
end

local delete_ref = Game.delete_run
function Game:delete_run(...)
    JF.tearing = true
    local r = { pcall(delete_ref, self, ...) }
    JF.tearing = nil
    teardown()
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
end

local function hook_scorepreview()
    if not (FN and FN.SIM and FN.SIM.init and FN.SIM.simulate_joker and FN.SIM.simulate_all_jokers) then return end
    if FN.SIM.ntgjf_hooked then return end
    FN.SIM.ntgjf_hooked = true
    local S = FN.SIM
    local init_ref = S.init
    S.init = function(...)
        local r = { init_ref(...) }
        if JF.count > 0 and S.env and S.env.jokers and G.jokers and G.jokers.cards then
            for i, e in ipairs(S.env.jokers) do
                local c = G.jokers.cards[i]
                local p = c and JF.pass[c]
                if p and e.id == c.config.center.key:sub(3) then
                    e.ntgjf_pass = {
                        id = p.config.center.key:sub(3),
                        ability = copy_table(p.ability),
                        rarity = p.config.center.rarity,
                        debuff = c.debuff,
                    }
                end
            end
        end
        return unpack(r, 1, table.maxn(r))
    end
    local sim_ref = S.simulate_joker
    local function index_of(obj)
        for i, e in ipairs(S.env.jokers) do if e == obj then return i end end
    end
    local function half(obj, ctx, mate)
        if obj.id == 'brainstorm' and mate and S.env.jokers[1] == obj then
            ctx.blueprint = (ctx.blueprint and (ctx.blueprint + 1)) or 1
            if ctx.blueprint > #S.env.jokers + 1 then return end
            local idx = mate.ntgjf_pass and index_of(obj)
            if idx then S.env.jokers[idx] = mate end
            JF.sp_solo = mate.ntgjf_pass and mate or nil
            local ok, err = pcall(S.simulate_joker, mate, ctx)
            JF.sp_solo = nil
            if idx then S.env.jokers[idx] = obj end
            if not ok then error(err, 0) end
            return
        end
        return sim_ref(obj, ctx)
    end
    S.simulate_joker = function(obj, ctx)
        local p = type(obj) == 'table' and obj.ntgjf_pass
        if not p or JF.sp_solo == obj then return sim_ref(obj, ctx) end
        if obj.debuff then return end
        local bp = ctx.blueprint
        half(obj, ctx, p)
        ctx.blueprint = bp
        local idx = index_of(obj)
        if idx then S.env.jokers[idx] = p end
        local ok, err = pcall(half, p, ctx, obj)
        if idx then S.env.jokers[idx] = obj end
        ctx.blueprint = bp
        if not ok then error(err, 0) end
    end
    local all_ref = S.simulate_all_jokers
    S.simulate_all_jokers = function(area, args)
        all_ref(area, args)
        local oj = args and args.other_joker
        if type(oj) == 'table' and oj.ntgjf_pass then
            local a2 = {}
            for k, v in pairs(args) do a2[k] = v end
            a2.other_joker = oj.ntgjf_pass
            all_ref(area, a2)
        end
    end
    log('ScorePreview found: preview counts both halves of fused Jokers')
end
JF.hook_scorepreview = hook_scorepreview

MOD.custom_card_areas = function(game)
    game.ntgjf_area = make_area()
end

local start_ref = Game.start_run
function Game:start_run(args)
    teardown()
    local r = start_ref(self, args)
    if not G.ntgjf_area then G.ntgjf_area = make_area() end
    if G.load_ntgjf_area then
        G.ntgjf_area:load(G.load_ntgjf_area)
    end
    G.load_ntgjf_area = nil
    if args and args.savetext then relink() end
    hook_scorepreview()
    log(('Run start: v%s enabled=%s fusions=%d'):format(tostring(MOD.version), tostring(cfg.enabled), JF.count))
    return r
end

MOD.config_tab = function()
    local function toggle(label, key)
        return { n = G.UIT.R, config = { align = 'cm', padding = 0.02 }, nodes = {
            create_toggle({ label = label, ref_table = cfg, ref_value = key }),
        } }
    end
    return {
        n = G.UIT.ROOT,
        config = { align = 'cm', padding = 0.1, colour = G.C.CLEAR },
        nodes = {
            toggle('Enable Joker Fusion', 'enabled'),
            text_row('Pull a Joker down off the row and drop it on another of the same rarity to fuse them.', 0.3),
        },
    }
end

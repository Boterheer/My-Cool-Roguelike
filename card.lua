local player = require("player")

local card = {}

local cardImg = love.graphics.newImage("assets/images/card.png")
local card1, card2, card3

local modifiers = {
    spawnSunny = {
        func = function ()
            Spawn("Sunny", 0, 0, 16, 16, {})
        end,
        quad = { 0, 0 },
        amount = 5,
    },
    spawnButton = {
        func = function ()
            Spawn("Button", 0, 0, 16, 16, {})
        end,
        quad = { 1, 0 },
        amount = 3,
    },
    spawnFireball = {
        func = function ()
            Spawn("Fireball", 0, 0, 16, 16, {})
        end,
        quad = { 2, 0 },
        amount = 20,
    },

    speedBoost = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.speedBoost = ply.speedBoost + 0.75
            end
        end,
        quad = { 0, 1 },
        amount = 3,
    },
    jumpBoost = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.jumpBoost = ply.jumpBoost + 0.75
            end
        end,
        quad = { 1, 1 },
        amount = 3,
    },
    gripBoost = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.gripBoost = ply.gripBoost + 0.05
            end
        end,
        quad = { 2, 1 },
        amount = 4,
    },

    grappler = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.grappler = true
            end
        end,
        quad = { 0, 2 },
        amount = 1,
    },
    gravityController = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.gravityController = true
            end
        end,
        quad = { 1, 2 },
        amount = 1,
    },
    wallDash = {
        func = function ()
            for _, ply in ipairs(player.instances) do
                ply.wallDash = true
            end
        end,
        quad = { 2, 2 },
        amount = 1,
    },
}

local test = {
    "wallDash",
    "gravityController",
    "grappler",
    "gripBoost", "gripBoost", "gripBoost", "gripBoost",
    "jumpBoost", "jumpBoost", "jumpBoost",
    "speedBoost", "speedBoost", "speedBoost"
}

local pool = {}

local active = {}

for _, m in ipairs(test) do
    table.insert(active, modifiers[m].func)
end

function card:init()
    pool = {}
    for _, mod in pairs(modifiers) do
        mod.draw = love.graphics.newQuad(mod.quad[1]*128, mod.quad[2]*160, 128, 160, cardImg)
        for _ = 1, mod.amount do
            pool[#pool+1] = mod
        end
    end
end

function card:applyModifiers(world, map)
    for _, func in ipairs(active) do
        func(world, map)
    end
end

local function drawCard(x, y, t)
    local i = math.random(#pool)
    local c = pool[i]
    return c and {
        stx = x, sty = y, roff = 0,
        x = x, y = y, s = 1,
        tStart = t, t = t,
        typeIndex = i, type = c
    } or nil
end

function card:restart()
    card1, card2, card3 = drawCard(205, 800, 0), drawCard(455, 800, -30), drawCard(705, 800, -60)
end

local function easeOutBack(x)
    local c1 = 1.70158
    local c3 = c1 + 1

    return 1 + c3 * (x - 1)^3 + c1 * (x - 1)^2
end

local function mouseHover(c)
    local mx, my = MousePositionX, MousePositionY
    local dx, dy = mx-c.x, my-c.y
    return dx*dx + dy*dy < 64*64
end

local clicked
local function process(c)
    c.t = c.t + 1

    c.x = c.stx
    c.y = c.sty + easeOutBack(math.min(c.t/60, 1)) * (256-c.sty)
    c.r = math.sin((c.t+c.roff)/30)*0.1

    local hover = mouseHover(c)
    c.s = c.s + ((hover and 1.4 or 1) - c.s) * 0.2
    if hover and love.mouse.isDown(1) then
        clicked = c
    end
end

local function exit(c)
    c.t = c.t - 1

    c.y = c.y + (c.sty + easeOutBack(math.min(c.t/60, 1)) * (256-c.sty) - c.y) * 0.2
    c.r = c.r + (math.sin((c.t+c.roff)/30)*0.1 - c.r) * 0.2
    c.s = c.s + (1 - c.s) * 0.2

    return c.t > 40
end

function card:run()
    clicked = nil
    if card1 then process(card1) end
    if card2 then process(card2) end
    if card3 then process(card3) end
    if not (card1 or card2 or card3) then return true end
    if clicked then
        table.remove(pool, clicked.typeIndex)
        active[#active+1] = clicked.type.func
        card1.t, card2.t, card3.t = 60-card1.tStart, 60-card2.tStart, 60-card3.tStart
        return true
    end
end

function card:exit()
    local continue = false
    if card1 then continue = exit(card1) or continue end
    if card2 then continue = exit(card2) or continue end
    if card3 then continue = exit(card3) or continue end
    return not continue
end

function card:draw()
    if card1 then love.graphics.draw(cardImg, card1.type.draw, card1.x, card1.y, card1.r, card1.s, card1.s, 64, 80) end
    if card2 then love.graphics.draw(cardImg, card2.type.draw, card2.x, card2.y, card2.r, card2.s, card2.s, 64, 80) end
    if card3 then love.graphics.draw(cardImg, card3.type.draw, card3.x, card3.y, card3.r, card3.s, card3.s, 64, 80) end
end

return card
local player = require("player")

local anim8 = require("libraries.anim8")

local sunny = {}

local img = love.graphics.newImage("assets/images/entities/sunny.png")
local line = love.graphics.newImage("assets/images/entities/dottedLine.png")
local lineQuad = love.graphics.newQuad(0, 0, 1024, 2, line)
line:setWrap("repeat", "clamp")
local grid = anim8.newGrid(64, 64, img:getWidth(), img:getHeight(), 0, 0, 2)

function sunny:init(world, map)
    self.animations = {
        eyes = anim8.newAnimation(grid(4, 1), 1),
        idle = anim8.newAnimation(grid(1, 1), 1),
        preAttack = anim8.newAnimation(grid(
            "2-3", 1,
            "2-3", 1,
            2, 1, 2, 1, 2, 1, 2, 1
        ), 0.05),
        attack = anim8.newAnimation(grid("1-6", 2), 0.05)
    }

    self.vx = 0
    self.vy = 0

    self.tarDx = 256
    self.tarDy = 0

    self.width = 12
    self.height = 12

    self.dirX = 0
    self.dirY = 0

    self.time = 60

    self.state = "freeState"

    self.animation = "idle"

    world:add(self, self.x, self.y, self.width, self.height)
end

function sunny:freeState(ply, world, map)
    self.animation = "idle"

    local sin, cos = math.sin(0.03), math.cos(0.03)
    self.tarDx, self.tarDy = self.tarDx * cos - self.tarDy * sin, self.tarDx * sin + self.tarDy * cos

    local tarX, tarY = ply.x + self.tarDx, ply.y + self.tarDy
    self.x, self.y = self.x + (tarX - self.x) * 0.04, self.y + (tarY - self.y) * 0.04

    self.time = self.time - 1

    if self.time < 0 then
        local dx, dy = ply.x-self.x, ply.y-self.y
        local len = math.sqrt(dx*dx + dy*dy)
        self.dirX, self.dirY = dx/len, dy/len
        self.animations.preAttack:gotoFrame(1)
        self.state = "preAttackState"
        self.time = 24
    end
end

function sunny:preAttackState(ply, world, map)
    self.animation = "preAttack"

    self.time = self.time - 1

    if self.time < 0 then
        self.animations.attack:gotoFrame(1)
        self.state = "attackState"

        local speed = math.random(18, 24)
        self.vx, self.vy = self.dirX * speed, self.dirY * speed
    end
end

function sunny:attackState(ply, world, map)
    self.animation = "attack"

    self.vx, self.vy = self.vx * 0.96, self.vy * 0.96
    local len = self.vx*self.vx + self.vy*self.vy

    self.time = self.time - 1

    if len < 1.6 then
        self.state = "freeState"
        self.time = 60

        self.vx, self.vy = 0, 0
        local dx, dy = self.x - ply.x, self.y - ply.y
        local dLen = math.sqrt(dx*dx + dy*dy)
        dx, dy = dx/dLen, dy/dLen

        local rot = math.rad(math.random(-45, 45))
        local sin, cos = math.sin(rot), math.cos(rot)
        dx, dy = dx * cos - dy * sin, dx * sin + dy * cos

        self.tarDx, self.tarDy = dx * 256, dy * 256
    end
end

function sunny:update(world, map, camera, dt)
    local nearest
    local minDist = math.huge
    for _, ply in ipairs(player.instances) do
        local dx, dy = ply.x-self.x, ply.y-self.y
        local dist = dx*dx + dy*dy
        if dist < minDist then
            minDist = dist
            nearest = ply
        end
    end
    if not nearest then return end

    sunny[self.state](self, nearest, world, map)

    self.x, self.y = self.x + self.vx, self.y + self.vy
    local _, _, _, len = world:move(self, self.x, self.y, function (_, item) return ((self.state == "attackState") and item.isPlayer) and "cross" or nil end)

    if len > 0 then Dead = { self, sunny } end

    self.animations[self.animation]:update(dt)
end

function sunny:draw()
    self.animations[self.animation]:draw(img, self.x + self.width/2, self.y + self.height/2, 0, 1, 1, 32, 32)
    if self.animation == "preAttack" then
        self.animations.eyes:draw(img, self.x + self.width/2 + self.dirX * 2, self.y + self.height/2 + self.dirY * 2, 0, 1, 1, 32, 32)
        love.graphics.setColor(1, 0, 0)
        love.graphics.draw(line, lineQuad, self.x + self.dirX * 536, self.y + self.dirY * 536, math.atan2(self.dirY, self.dirX), 1, 1, 512, 1)
        love.graphics.setColor(1, 1, 1)
    end
end

return sunny
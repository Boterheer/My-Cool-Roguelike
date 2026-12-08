local player = require("player")

local anim8 = require("libraries.anim8")

local fireball = {}
fireball.instances = {}

local img = love.graphics.newImage("assets/images/entities/fireball.png")
local grid = anim8.newGrid(48, 48, img:getWidth(), img:getHeight(), 0, 0, 2)

function fireball:init(world, map)
    self.animations = {
        default = anim8.newAnimation(grid("1-9", 1), 0.1)
    }

    self.width = 12
    self.height = 12

    self.nextX = 0
    self.nextY = 0

    self.vx = 0
    self.vy = 0

    self.time = 0

    self.animation = "default"
    self.attack = true
    self.visible = true

    world:add(self, self.x, self.y, self.width, self.height)

    table.insert(fireball.instances, self)
end

local hwidth, hheight = 455 + 64, 256 + 64

function fireball:update(world, map, camera, dt)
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

    self.visible = false
    if self.attack then
        self.visible = true
        if (math.abs(self.x - camera.x) > hwidth) or (math.abs(self.y - camera.y) > hheight) then
            self.attack = false
            self.time = math.random(120, 240)

            if math.random(2) == 1 then
                self.nextY = math.random(-256, 256)
                self.nextX = hwidth * ((math.random(2) == 1) and 1 or -1)
            else
                self.nextY = hheight * ((math.random(2) == 1) and 1 or -1)
                self.nextX = math.random(-455, 455)
            end
        end
    else
        self.time = self.time - 1

        self.vx, self.vy = 0, 0

        if self.time < 60 then
            self.visible = true

            self.x, self.y = camera.x + self.nextX, camera.y + self.nextY
            local dx, dy = self.x - camera.x, self.y - camera.y
            local len = math.sqrt(dx*dx + dy*dy)
            local nx, ny = dx/len, dy/len

            self.x, self.y = self.x - nx * 64, self.y - ny * 64

            if self.time < 0 then
                self.vx, self.vy = -nx * 4, -ny * 4
                world:update(self, self.x, self.y)
                self.attack = true
            end
        end
    end

    self.x, self.y = self.x + self.vx, self.y + self.vy
    local _, _, _, len = world:move(self, self.x, self.y, function (_, item) return (self.attack and item.isPlayer) and "cross" or nil end)

    if len > 0 then Dead = { self, fireball } end

    self.animations[self.animation]:update(dt)
end

function fireball:draw()
    if not self.visible then return end
    self.animations[self.animation]:draw(img, self.x + self.width/2, self.y + self.height/2, 0, 1, 1, 24, 24)
end

return fireball
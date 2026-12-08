local physics = require("physics")

local platform = {}

local img = love.graphics.newImage("assets/images/objects/platform.png")

function platform:init(world, map)
    self.isWall = true

    self.height = 8
    self.time = 0

    physics.init(self, world)

    self.solid = {
        Left = true,
        Right = true,
        Top = true,
        Bottom = true
    }
end
 
function platform:update(world, map, camera, dt)
    self.time = self.time + 1
    local t = self.time + self.properties.timeOffset
    self.vx = math.sin(t * self.properties.speedX) * self.properties.distX
    self.vy = math.cos(t * self.properties.speedY) * self.properties.distY

    local newX, _, colsX, lenX = world:move(self, self.x + self.vx, self.y, function () return "cross" end)
    self.x = newX
    for i = 1, lenX do
        local col = colsX[i]
        local other = col.other

        if other.name == "Player" then
            other.x = other.x + self.vx
        end
    end

    local _, newY, colsY, lenY = world:move(self, self.x, self.y + self.vy, function () return "cross" end)
    self.y = newY
    for i = 1, lenY do
        local col = colsY[i]
        local other = col.other

        if other.name == "Player" then
            other.y = other.y + self.vy
        end
    end
end

function platform:draw()
    love.graphics.draw(img, self.x, self.y)
end

return platform
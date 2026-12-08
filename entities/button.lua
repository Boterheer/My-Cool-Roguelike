local anim8 = require("libraries.anim8")

local button = {}

local img = love.graphics.newImage("assets/images/entities/button.png")
local grid = anim8.newGrid(48, 48, img:getWidth(), img:getHeight(), 0, 0, 2)
local explode = love.audio.newSource("assets/sounds/buttonExplode.wav", "stream")
local exploded

function button:init(world, map)
    self.pressed = false

    self.tickSfx = love.audio.newSource("assets/sounds/buttonTicking.wav", "stream")

    self.relativeX, self.relativeY = math.random(-430, 430), math.random(-230, 230)

    self.width = 48
    self.height = 48

    self.respawn = 0
    self.time = math.random(400, 800)

    self.animations = {
        default = anim8.newAnimation(grid(1, 1), 1),
        pressed = anim8.newAnimation(grid(2, 1), 1)
    }
    self.animation = "default"
end

function button:update(world, map, camera, dt)
    self.time = self.time - 1
    
    if (self.respawn > 0) and (self.time == 60) then self.tickSfx:play() end

    if self.time < 0 then
        if self.respawn == 0 then
            self.respawn = 3
            self.time = 240
        else
            explode:play()
            exploded = love.timer.getTime()
            Dead = { self, button, time = 60 }
        end
    end

    if love.mouse.isDown(1) then
        local mx, my = MousePositionX-455, MousePositionY-256
        if
            (mx > self.relativeX - self.width/2)
            and
            (mx < self.relativeX + self.width/2)
            and
            (my > self.relativeY - self.height/2)
            and
            (my < self.relativeY + self.height/2)
        then
            self.pressed = true
        end
    elseif self.pressed then
        self.tickSfx:stop()
        self.pressed = false
        self.time = 240
        self.respawn = self.respawn - 1
        self.relativeX, self.relativeY = math.random(-430, 430), math.random(-230, 230)
        if self.respawn == 0 then
            self.time = math.random(400, 800)
        end
    end

    self.animation = self.pressed and "pressed" or "default"

    self.x, self.y = camera.x + self.relativeX, camera.y + self.relativeY
end

function button:draw(camera)
    if self.respawn == 0 then return end
    if self.time < 60 then
        if self.time % 10 < 5 then love.graphics.setColor(1, 0.5, 0.5) end
    end
    self.animations[self.animation]:draw(img, self.x, self.y, 0, 1, 1, 24, 24)
    love.graphics.setColor(1, 1, 1)
    if exploded then
        love.graphics.setColor(1, 1, 1, 1-(love.timer.getTime()-exploded))
        love.graphics.rectangle("fill", camera.x-455, camera.y-256, 910, 512)
        love.graphics.setColor(1, 1, 1, 1)
    end
end

return button
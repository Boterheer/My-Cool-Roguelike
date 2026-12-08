local physics = require("physics")
local anim8 = require("libraries.anim8")

local img = love.graphics.newImage("assets/images/characters/player.png")
local grid = anim8.newGrid(16, 16, img:getWidth(), img:getHeight(), 0, 0, 2)
local idle = anim8.newAnimation(grid(1, 1), 1)
local walk = anim8.newAnimation(grid("2-3", 1), 0.15)
local jump = anim8.newAnimation(grid(4, 1), 1)
local slide = anim8.newAnimation(grid(1, 2), 1)
local slideDown = anim8.newAnimation(grid(2, 2), 1)
local wallHang = anim8.newAnimation(grid(1, 3), 1)
local climb = anim8.newAnimation(grid(2, 3), 1)
local diveUp = anim8.newAnimation(grid(3, 2), 1)
local diveDown = anim8.newAnimation(grid(4, 2), 1)
local swing = anim8.newAnimation(grid(3, 3), 1)
local hook = anim8.newAnimation(grid(4, 3), 1)

local parImg = love.graphics.newImage("assets/images/particles/circle.png")
local starImg = love.graphics.newImage("assets/images/particles/star.png")

local player = {}

player.instances = {}

local baseWidth, baseHeight = 12, 12
local crouchHeight = 6

local offY = -2
local crouchOffY = -5

function player:init(world, map, camera)
    self.isPlayer = true

    self.x = self.x + (16-baseWidth)/2
    self.width, self.height = baseWidth, baseHeight
    self.slideSpeed = 0
    self.crouching = false
    self.facing = 1
    self.animation = idle
    self.xInp = 0
    self.yInp = 0
    self.jump = false
    self.run = false
    self.state = "freeState"
    self.time = 0
    self.climbs = 0

    self.grappleObj = nil
    self.grappleX = 0
    self.grappleY = 0
    self.grappleDist = 0
    self.grappleCD = 0

    self.speedBoost = 0
    self.jumpBoost = 0
    self.gripBoost = 0

    physics.init(self, world)

    self.onLandOnPlatform = function (platform, impact)
        if impact < 3 then return end

        table.insert(map.layers.Particles.objects, {
            maxLifeTime = 14, lifeTime = 14,
            x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

            vx = 1, vy = -0.5, vr = 0,

            width = 16, height = 16,
            shape = "rectangle",
            visible = true,
            rectangle = {
                { x = self.x, y = self.y },
                { x = self.x + 16, y = self.y },
                { x = self.x + 16, y = self.y + 16 },
                { x = self.x, y = self.y + 16 }
            },

            image = parImg,
            ox = 4, oy = 4
        })
        table.insert(map.layers.Particles.objects, {
            maxLifeTime = 14, lifeTime = 14,
            x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

            vx = -1, vy = -0.5, vr = 0,

            width = 16, height = 16,
            shape = "rectangle",
            visible = true,
            rectangle = {
                { x = self.x, y = self.y },
                { x = self.x + 16, y = self.y },
                { x = self.x + 16, y = self.y + 16 },
                { x = self.x, y = self.y + 16 }
            },

            image = parImg,
            ox = 4, oy = 4
        })
    end

    table.insert(player.instances, self)

    camera.x, camera.y = self.x, self.y
end

function player:crouch()
    local hDiff = crouchHeight - self.height
    self.height = self.height + hDiff
    self.y = self.y - hDiff
    self.crouching = true
end

function player:unCrouch(world)
    local hDiff = baseHeight - self.height

    local _, _, cols, len = world:check(self, self.x, self.y - hDiff, function (_, other) return other.physics and "cross" or nil end)
    for i = 1, len do
        local col = cols[i]

        local overlap = col.overlaps

        local touch = col.touch
        local current = col.itemRect
        local dy = touch.y-current.y
        if touch.x == current.x then
            local fix = math.abs(dy)
            if fix < 2 then overlap = false end
        end

        if overlap then goto continue end

        local other = col.other
        if other.solid.Bottom then return end

        ::continue::
    end

    self.height = self.height + hDiff
    self.y = self.y - hDiff
    self.crouching = false
end

local function approach(x, dir, target, up, down)
	if x * dir > target then
		x = x - down * dir
		if x * dir < target then
			x = target * dir
        end
	else
		x = x + up * dir
		if x * dir > target then
			x = target * dir
        end
    end

	return x
end

function player:isOnGround()
    return self.airTime <= 8
end

local bToInt = {[true]=1,[false]=0}
function player:freeState(world, map, camera)
    if self.yInp == 1 then
        player.crouch(self)
        self.state = "slideState"
        self.slideSpeed = math.max(math.abs(self.vx), 3.5 + self.speedBoost)
        if self.facing == -math.sign(self.vx) then
            self.vx = self.slideSpeed * self.facing
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

                vx = -self.facing, vy = -0.5, vr = 0.1,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = starImg,
                ox = 8, oy = 8
            })
        end
        return
    end

    local speed = self.run and 3 or 1.5
    if self.xInp ~= 0 then
        self.facing = self.xInp
        local accel = 0.1
        if not player.isOnGround(self) then accel = 0.12
        elseif self.xInp == -math.sign(self.vx) then accel = 0.4 end
        self.vx = approach(self.vx, self.xInp, speed + self.speedBoost, accel + self.gripBoost, player.isOnGround(self) and 0.2 or 0)
    end

    self.vy = self.vy + 0.2
    if self.gravityController then
        if (self.vy < 0) and (not self.jump) then
            self.vy = self.vy + 0.4
        end
    end
    if player.isOnGround(self) then
        player.unCrouch(self, world)
        if self.xInp == 0 then
            self.vx = approach(self.vx, math.sign(self.vx), 0, 0, 0.3 + self.gripBoost)
        end
        if self.jump then
            self.vy = -3 - self.jumpBoost
            self.airTime = math.huge
        end

        if self.vx == 0 then
            self.animation = idle
        else
            self.animation = walk
        end
    else
        if self.xInp == 0 then
            self.vx = approach(self.vx, math.sign(self.vx), 0, 0, self.gripBoost)
        end

        self.animation = jump
        if self.onWall then
            self.state = "wallState"
            self.height = crouchHeight
            self.crouching = true
            self.vx = -self.wall
            self.climbs = 4

            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.wall * 8, y = self.y + self.height/2, rotation = 0,

                vx = -self.wall * 0.5, vy = -1, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.wall * 8, y = self.y + self.height/2, rotation = 0,

                vx = -self.wall * 0.5, vy = 1, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end
    end
end

function player:grappleState(world, map, camera)
    self.animation = swing

    local grappleObj = self.grappleObj

    if self.jump then
        self.state = "freeState"
        self.grappleCD = 30
        self.vy = self.vy - math.max(math.abs(self.vy) * 0.4, 4)
        self.vx, self.vy = self.vx + (grappleObj.vx or 0), self.vy + (grappleObj.vy or 0)
        return
    end

    local grappleX, grappleY = self.grappleX, self.grappleY
    local pivotX, pivotY = grappleObj.x + grappleX, grappleObj.y + grappleY
    local dx, dy = pivotX-self.x, pivotY-self.y
    local dist = math.sqrt(dx*dx + dy*dy)
    local ndx, ndy = dx/dist, dy/dist

    self.x, self.y = self.x + (grappleObj.vx or 0), self.y + (grappleObj.vy or 0)
    self.vy = self.vy + 0.2
    self.vx = self.vx + self.xInp * 0.04
    if self.vx ~= 0 then self.facing = math.sign(self.vx) end
    local along = ndx*self.vx + ndy*self.vy
    if (along < 0) and (dist > self.grappleDist) then
        local tx, ty = self.vx - (self.vx * ndx + self.vy * ndy) * ndx, self.vy - (self.vx * ndx + self.vy * ndy) * ndy
        self.vx, self.vy = tx + 0.4 * ndx, ty + 0.4 * ndy
    end
end

function player:slideState(world, map, camera)
    if self.xInp ~= 0 then self.facing = self.xInp end

    self.vy = self.vy + 0.15

    self.vx = approach(self.vx, self.facing, self.slideSpeed, 0.15 + self.gripBoost, 0.05)

    self.stickToFloor = 0
    self.slopeLaunching = true

    if player.isOnGround(self) then
        if self.jump then
            self.vy = -2.2 - self.jumpBoost
            self.airTime = math.huge
            self.state = "diveState"
        end

        if self.facing == math.sign(self.groundSlope) then
            self.animation = slideDown
            self.slideSpeed = self.slideSpeed + math.abs(self.groundSlope) * 0.15
            self.stickToFloor = 2
        else
            self.animation = slide
        end
    else
        self.animation = jump
    end

    if self.yInp ~= 1 then
        player.unCrouch(self, world)
        if not self.crouching then
            self.state = "freeState"
        end
    end
end

function player:diveState(world, map, camera)
    self.vy = self.vy + 0.1
    if self.gravityController then
        if (self.vy < 0) and (not self.jump) then
            self.vy = self.vy + 0.2
        end
    end

    if self.vy < 0 then
        self.animation = diveUp
    else
        self.animation = diveDown
    end

    self.vx = self.facing * (self.slideSpeed * ((1 + self.xInp * self.facing) * 0.5))

    self.stickToFloor = 0
    self.slopeLaunching = true
    self.slopeLaunchFactor = 2

    if player.isOnGround(self) then
        self.state = "freeState"
    end
end

function player:wallState(world, map, camera)
    if self.vy < -1 then
        self.animation = climb
    else
        self.animation = wallHang
    end

    self.vy = approach(self.vy, -1, 0, 0.4, 0.3)
    if self.vy == 0 then
        if self.jump then
            self.vy = -4 - self.jumpBoost
            self.climbs = self.climbs - 1
            if self.xInp == self.wall then
                self.state = "freeState"
                self.vx = self.wall * (3 + self.speedBoost)
                self.facing = self.wall
                table.insert(map.layers.Particles.objects, {
                    maxLifeTime = 14, lifeTime = 14,
                    x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                    vx = 0, vy = 0, vr = 0.1,

                    width = 16, height = 16,
                    shape = "rectangle",
                    visible = true,
                    rectangle = {
                        { x = self.x, y = self.y },
                        { x = self.x + 16, y = self.y },
                        { x = self.x + 16, y = self.y + 16 },
                        { x = self.x, y = self.y + 16 }
                    },

                    image = starImg,
                    ox = 8, oy = 8
                })
                return
            end
        end
        if self.climbs == 0 then
            self.state = "freeState"
            self.vx = self.wall * (3 + self.speedBoost)
            self.facing = self.wall
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                vx = 0, vy = 0, vr = 0.1,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = starImg,
                ox = 8, oy = 8
            })
            return
        end
    end
    if self.yInp == 1 then
        self.vy = self.vy + 0.5
        if self.xInp == -self.facing then
            self.state = "freeState"
            self.facing = self.xInp
            self.vx = self.xInp
            self.vy = 0
            return
        end
    end

    if not self.onWall then
        self.state = "freeState"
        if self.wallDash and (self.vy > 0) then
            self.vx = math.abs(self.vy) * self.facing
        end
        self.vy = 0
        return
    end

    self.vx = -self.wall
    self.facing = self.vx
end

function player:update(world, map, camera, dt)
    self.xInp = bToInt[love.keyboard.isDown("d")]-bToInt[love.keyboard.isDown("a")]
    self.yInp = bToInt[love.keyboard.isDown("s")]-bToInt[love.keyboard.isDown("w")]
    self.jump = love.keyboard.isDown("space")
    self.run = love.keyboard.isDown("lshift")

    self.slopeLaunching = false
    self.slopeLaunchFactor = 1
    self.stickToFloor = 2

    self.time = self.time + 1

    player[self.state](self, world, map, camera)

    self.grappleCD = self.grappleCD - 1
    if (self.state ~= "grappleState")and (self.grappleCD < 0) and self.grappler and love.mouse.isDown(1) then
        local mx, my = MousePositionX + camera.x - 455, MousePositionY + camera.y - 256
        local items, len = world:queryPoint(mx, my)
        for i = 1, len do
            local item = items[i]
            if item.isWall then
                self.grappleObj = item
                self.grappleX, self.grappleY = mx - item.x, my - item.y
                local dx, dy = item.x + self.grappleX - self.x, item.y + self.grappleY - self.y
                self.grappleDist = math.sqrt(dx*dx + dy*dy)
                self.state = "grappleState"
                break
            end
        end
    end

    physics.update(self, world)

    if self.y < 0 then self.y = 0 end

    if player.isOnGround(self) and (self.time % 4 == 1) then
        if math.abs(self.vx) > 2.5 then
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                vx = 0, vy = 0, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end

        if self.facing == -math.sign(self.vx) then
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 2, y = self.y + self.height, rotation = 0,

                vx = -self.facing * 2, vy = -0.5, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end
    end

    camera.x, camera.y = camera.x + ((self.x + (MousePositionX - 455) * 0.4) - camera.x) * 0.1, camera.y + ((self.y + (MousePositionY - 256) * 0.4) - camera.y) * 0.1

    if self.animation == walk then
        self.animation:update(dt * math.abs(self.vx))
    else
        self.animation:update(dt)
    end
end

function player:draw()
    local dir = 0
    local grappleObj = self.grappleObj
    local pivotX, pivotY = self.grappleX, self.grappleY
    if grappleObj then pivotX, pivotY = pivotX + grappleObj.x, pivotY + grappleObj.y end
    if self.state == "grappleState" then
        local dx, dy = pivotX-self.x, pivotY-self.y
        dir = math.atan2(dy, dx) + math.rad(90)
    end
    self.animation:draw(img, self.x + self.width/2, self.y + self.height / 2 + ((self.crouching and (self.state ~= "wallState")) and crouchOffY or offY), dir, self.facing, 1, 8, 8)
    if self.state == "grappleState" then
        love.graphics.setColor(200/255, 200/255, 250/255)
        love.graphics.line(self.x + self.width/2, self.y + self.height/2, pivotX, pivotY)
        love.graphics.setColor(1, 1, 1)
        hook:draw(img, pivotX, pivotY, dir, 1, 1, 8, 8)
    end
end

return player
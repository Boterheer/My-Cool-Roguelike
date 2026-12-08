local physics = {}

function physics:init(world)
    self.physics = true

    self.vx, self.vy = 0, 0
    self.standingOnPlatform = nil
    self.stickToFloor = 0
    self.slopeLaunching = false
    self.slopeLaunchFactor = 1
    self.groundSlope = 0
    self.airTime = math.huge
    self.wall = 0
    self.onWall = nil
    self.solid = {
        Left = false,
        Right = false,
        Top = false,
        Bottom = false
    }
    self.colliding = false
    if self.properties.isSolid then
        for item in string.gmatch(self.properties.isSolid, "([^,]+)") do
            self.solid[item] = true
        end
    end

    self.onLeavePlatform = function (platform) end
    self.onLandOnPlatform = function (platform, impact) end

    world:add(self, self.x, self.y, self.width, self.height)
end

function physics:update(world)
    self.colliding = false
    self.airTime = self.airTime + 1
    self.onWall = nil
    self.wall = 0
    if self.standingOnPlatform and (self.airTime > 1) then
        self.vx = self.vx + self.standingOnPlatform.vx
        self.onLeavePlatform(self.standingOnPlatform)
        self.standingOnPlatform = nil
    end

    world:update(self, self.x, self.y, self.width, self.height)

    local newX, _, colsX, lenX = world:move(self, self.x + self.vx, self.y, function (_, other) return other.physics and "cross" or nil end)
    self.x = newX
    table.sort(colsX, function (a, b) return a.ti > b.ti end)

    local margin = 4
    for i = 1, lenX do
        local col = colsX[i]

        local overlap = col.overlaps

        local touch = col.touch
        local current = col.itemRect
        local dx = touch.x-current.x
        if touch.y == current.y then
            local fix = math.abs(dx)
            if fix < margin then overlap = false end
        end

        if overlap then goto continue end

        local other = col.other
        if (other.solid.Left and (col.normal.x == -1)) or (other.solid.Right and (col.normal.x == 1)) then
            self.x = col.touch.x
            self.colliding = true
            self.onWall = other
            if col.normal.x == -1 then
                self.vx = math.min(self.vx, 0)
                self.wall = -1
            else
                self.vx = math.max(self.vx, 0)
                self.wall = 1
            end
        end

        world:update(self, self.x, self.y)

        ::continue::
    end

    local startX, startY = self.x, self.y
    local _, tarY, colsY, lenY = world:move(self, self.x, self.y + self.vy, function (_, other) return other.physics and "cross" or nil end)
    self.y = tarY
    table.sort(colsY, function (a, b) return a.ti > b.ti end)
    
    for i = 1, lenY do
        local col = colsY[i]

        local overlap = col.overlaps

        local touch = col.touch
        local current = col.itemRect
        local dy = touch.y-current.y
        if touch.x == current.x then
            local fix = math.abs(dy)
            if fix < margin then overlap = false end
        end

        if overlap then goto continue end

        local other = col.other
        if (other.solid.Top and (col.normal.y == -1)) or (other.solid.Bottom and (col.normal.y == 1)) then
            self.y = col.touch.y
            self.colliding = true
            if col.normal.y == -1 then
                local impact = self.vy
                self.vy = math.min(self.vy, self.stickToFloor)
                self.x = self.x + other.vx
                self.standingOnPlatform = other
                self.groundSlope = 0
                if self.airTime > 1 then self.vx = self.vx - other.vx self.onLandOnPlatform(other, impact) end
                self.airTime = 0
            else
                self.vy = math.max(self.vy, 0)
            end
        end

        world:update(self, self.x, self.y)

        ::continue::
    end

    local colsS, lenS = world:project(self, startX, startY, self.width, self.height, self.x, self.y, function (_, other) return other.physics and "cross" or nil end)
    local nearest
    for i = 1, lenS do
        local other = colsS[i].other
        if other == self then goto continue end
        local slope = other.properties.Slope
        if slope == "None" then goto continue end

        local cX = self.x + self.width/2
        local oL, oR = other.x, other.x + other.width
        if ((slope == "Left") and (cX >= oL)) or ((slope == "Right") and (cX <= oR)) then
            nearest = other
            break
        end

        ::continue::
    end
    if nearest then
        local other = nearest
        local oX, oY, oW, oH = world:getRect(other)

        local slope = other.properties.Slope
        if slope == "Left" then
            local l, r = oX, oX + oW
            local factor = oH/oW

            local x01 = (r - (self.x + self.width/2)) / (r - l)
            if (self.vx < 0) or (x01 <= 1) then
                local y = oY + oH - x01 * oH - self.height

                local impact = self.vy
                if self.y > y then
                    self.y = y
                    self.colliding = true
                    if self.slopeLaunching then
                        self.vy = math.min(self.vy, self.vx * factor * self.slopeLaunchFactor + self.stickToFloor)
                    else
                        self.vy = math.min(self.vy, self.stickToFloor)
                    end
                    if self.vy < 0 then
                        self.airTime = math.huge
                    else
                        self.standingOnPlatform = other
                        self.groundSlope = factor
                        if self.airTime > 1 then self.onLandOnPlatform(other, impact) end
                        self.airTime = 0
                    end
                end
            end
        end
        if slope == "Right" then
            local l, r = oX, oX + oW
            local factor = oH/oW

            local x01 = ((self.x + self.width/2) - l) / (r - l)
            if (self.vx > 0) or (x01 <= 1) then
                local y = oY + oH - x01 * oH - self.height

                if self.y > y then
                    self.y = y
                    self.colliding = true
                    local impact = self.vy
                    if self.slopeLaunching then
                        self.vy = math.min(self.vy, -self.vx * factor * self.slopeLaunchFactor + self.stickToFloor)
                    else
                        self.vy = math.min(self.vy, self.stickToFloor)
                    end
                    if self.vy < 0 then
                        self.airTime = math.huge
                    else
                        self.standingOnPlatform = other
                        self.groundSlope = -factor
                        if self.airTime > 1 then self.onLandOnPlatform(other, impact) end
                        self.airTime = 0
                    end
                end
            end
        end
    end
end

return physics
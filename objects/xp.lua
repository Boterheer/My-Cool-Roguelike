local xp = {}

xp.instances = {}
xp.destroyed = {}

local img = love.graphics.newImage("assets/images/xp.png")

function xp:init(world, map)
    self.width, self.height = 80, 80
    self.destroyed = nil

    world:add(self, self.x, self.y, self.width, self.height)

    table.insert(xp.instances, self)
end

function xp:update(world, map, camera, dt)
    local _, _, _, len = world:move(self, self.x, self.y, function (_, item) return item.isPlayer and "cross" or nil end)

    if (len > 0) then
        local layer = map.layers.Objects
        for i = 1, #layer.objects do
            if layer.objects[i] == self then
                table.remove(layer.objects, i)
                break
            end
        end
        self.destroyed = love.timer.getTime()
        world:remove(self)

        local levelUp = false
        Xp = Xp + 20
        if Xp >= MaxXp then
            Level = Level + 1
            Xp = 0
            MaxXp = MaxXp + 40
            levelUp = true
        end

        if not levelUp then
            local noXp = true
            for _, inst in ipairs(layer.objects) do
                if inst.name == "Xp" then noXp = false break end
            end
            if noXp then
                RespawnXp()
            end
        end
    end
end

function xp:draw()
    love.graphics.draw(img, self.x + self.width/2, self.y + self.height/2, 0, 1, 1, 24, 24)
end

return xp
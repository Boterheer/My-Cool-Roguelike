math.randomseed(os.time())

love.graphics.setDefaultFilter("nearest", "nearest")
love.graphics.setLineStyle("rough")

function math.sign(x)
    return x > 0 and 1 or x < 0 and -1 or 0
end

local noise = require("libraries.noise.noise")
local tick = require("libraries.tick")
local sti = require("libraries.sti")
local push = require("libraries.push")
local bump = require("libraries.bump")
local physics = require("physics")
local player = require("player")
local xp = require("objects.xp")
local platform = require("objects.platform")
local sunny = require("entities.sunny")
local button = require("entities.button")
local fireball = require("entities.fireball")
local card = require("card")

local gameWidth, gameHeight = 910, 512
local windowWidth, windowHeight = love.window.getDesktopDimensions()
windowWidth, windowHeight = windowWidth / 2, windowHeight / 2

push:setupScreen(gameWidth, gameHeight, windowWidth, windowHeight, {
    fullscreen = false,
    resizable = true
})
push:setBorderColor(0, 0, 0)

local camera = {
    x = 0,
    y = 0,
}
local map
local world

local objTypes = {
    Xp = xp,
    Player = player,
    Platform = platform,
    Sunny = sunny,
    Button = button,
    Fireball = fireball,
}

local objOrder = {
    Player = 2,
    Platform = 3,
    Sunny = 1,
    Button = 1,
    Fireball = 1,
    Xp = 0,
}

local playlist = {
    love.audio.newSource("assets/music/Relaxed Scene.mp3", "stream"),
    love.audio.newSource("assets/music/Diamonds.mp3", "stream"),
    love.audio.newSource("assets/music/No More.mp3", "stream"),
    love.audio.newSource("assets/music/Solitaire.mp3", "stream"),
    love.audio.newSource("assets/music/Convenience Store.mp3", "stream"),
    love.audio.newSource("assets/music/Waltzing Flutes.mp3", "stream"),
    love.audio.newSource("assets/music/Clair de Lune.mp3", "stream"),
}

local function randomInts(min, max, amt)
    local numbers = {}
    for i = min, max, 1 do
        numbers[#numbers + 1] = i
    end

    for i = #numbers, 2, -1 do
        local j = math.random(i)
        numbers[i], numbers[j] = numbers[j], numbers[i]
    end

    local result = {}
    for i = 1, amt do
        result[i] = numbers[i]
    end

    return result
end

local function spawnXp(tMap)
    if Level == 1 then
        for _, obj in ipairs(tMap) do
            if obj.name ~= "Xp" then goto continue end
            if obj.properties.tutorial then
                Spawn("Xp", obj.x, obj.y, obj.width, obj.height, obj.properties)
            end
            ::continue::
        end
        return
    end

    local xps = {}
    for _, obj in ipairs(tMap) do
        if obj.name ~= "Xp" then goto continue end
        if not obj.properties.tutorial then table.insert(xps, obj) end
        ::continue::
    end

    local ints = randomInts(1, #xps, (MaxXp/20)+4)
    for _, i in ipairs(ints) do
        local obj = xps[i]
        Spawn("Xp", obj.x, obj.y, obj.width, obj.height, obj.properties)
    end
end

function Spawn(objName, x, y, w, h, props)
    local obj = {
        name = objName,
        x = x, y = y,
        width = w, height = h,
        properties = props
    }
    objTypes[objName].init(obj, world, map, camera)

    local ly = map.layers.Objects

    table.insert(ly.objects, obj)
    table.sort(ly.objects, function (a, b) return objOrder[a.name] < objOrder[b.name] end)
end

local list = {}
local respawn = 0

function RespawnXp()
    respawn = 60
end

local deathSound = love.audio.newSource("assets/sounds/death.wav", "stream")

local musicId = 1
local music = playlist[musicId]
local rw = 0.01
function LoadMap(path)
    deathSound:stop()

    rw = 0.01
    Xp = 0

    Dead = nil

    player.instances = {}
    xp.instances = {}
    xp.destroyed = {}
    fireball.instances = {}

    local items, len = world:getItems()
    for i = 1, len do
        world:remove(items[i])
    end

    camera = {
        x = 0,
        y = 0,
    }

    map = sti(path, { "bump" })

    map:bump_init(world)

    local solids = map.layers.Solids
    solids.visible = false
    for _, obj in ipairs(solids.objects) do
        physics.init(obj, world)
        obj.isWall = true
    end

    if Level > 1 then
        map.layers.Tutorial.visible = false
    end

    local objects = map.layers.Objects
    list = objects.objects
    objects.objects = {}

    for _, obj in ipairs(list) do
        if obj.name ~= "Xp" then
            Spawn(obj.name, obj.x, obj.y, obj.width, obj.height, obj.properties)
        end
    end
    spawnXp(list)

    function objects:update(dt)
        for _, obj in ipairs(self.objects) do
            objTypes[obj.name].update(obj, world, map, camera, dt)
        end
    end

    function objects:draw()
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]
            objTypes[obj.name].draw(obj, camera)
        end
    end

    local particles = map.layers.Particles
    function particles:update(dt)
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]

            obj.x, obj.y = obj.x + obj.vx, obj.y + obj.vy
            obj.rotation = obj.rotation + obj.vr

            obj.lifeTime = obj.lifeTime - 1
            if obj.lifeTime < 0 then
                table.remove(self.objects, i)
            end
        end
    end

    function particles:draw()
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]
            love.graphics.draw(obj.image, obj.x, obj.y, obj.rotation, obj.lifeTime/obj.maxLifeTime, obj.lifeTime/obj.maxLifeTime, obj.ox, obj.oy)
        end
    end

    card:applyModifiers(world, map)
end

function love.load()
    Xp = 0
    MaxXp = 20
    Level = 1

    MousePositionX = 0
    MousePositionY = 0

    tick.rate = 1/60

    Dead = nil

    noise.init()
    world = bump.newWorld(64)

    card:init()

    LoadMap("assets/maps/testWorld/lua/testLevel.lua")
end

local upgrade = false
local exitUpgrade = false
local starSize = -4
local deathTime = 120
function love.update(dt)
    local mx, my = push:toGame(love.mouse.getPosition())
    if mx then MousePositionX = mx end
    if my then MousePositionY = my end

    if Dead then
        if Dead.time then
            Dead.time = Dead.time - 1
            if Dead.time < 0 then Dead.time = nil end
        else
            deathTime = deathTime - 1
            if deathTime == 119 then
                love.audio.stop()
                deathSound:play()
            end
            if deathTime < 0 then
                deathTime = 120
                LoadMap("assets/maps/testWorld/lua/testLevel.lua")
            end
        end
    elseif respawn > 0 then
        respawn = respawn - 1
        if respawn == 0 then
            spawnXp(list)
        end
    elseif upgrade then
        if starSize < 4 then
            starSize = starSize + 4 * dt
        else
            starSize = 4
            if card:run() then
                upgrade = false
                exitUpgrade = true
                LoadMap("assets/maps/testWorld/lua/testLevel.lua")
            end
        end
    elseif exitUpgrade then
        if not card:exit() then
        elseif starSize > 0 then
            starSize = starSize - 4 * dt
        else
            starSize = -4
            exitUpgrade = false
        end
    else
        if not music:isPlaying() then
            musicId = (musicId % #playlist) + 1
            music = playlist[musicId]
            music:play()
        end
        local levelBef = Level
        map:update(dt)
        if Level > levelBef then
            card:restart()
            upgrade = true
        end
    end

    if camera.x < gameWidth/2 then camera.x = gameWidth/2 end
    if camera.y < gameHeight/2 then camera.y = gameHeight/2 end
    if camera.x > map.width*16 - gameWidth/2 then camera.x = map.width*16 - gameWidth/2 end
    if camera.y > map.height*16 - gameHeight/2 then camera.y = map.height*16 - gameHeight/2 end
end

local noiseShader = noise.build_shader("libraries/noise/noise.frag")

local bg = love.graphics.newImage("assets/images/background.png")
local backgroundShader = love.graphics.newShader([[
    extern float time;
    extern Image noise;
    extern Image secondNoise;

    vec3 hsv2rgb(vec3 c)
    {
        vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
        vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
        return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
    }

    vec4 effect(vec4 color, Image image, vec2 uvs, vec2 screen_coords)
    {
        return clamp(Texel(noise, uvs) * Texel(secondNoise, uvs), 0.2, 1) * vec4(hsv2rgb(vec3((300 + sin(time * 0.6) * 20 + uvs.y * 40) / 360, 1, 1)), 1);
    }
]])

local glowShader = love.graphics.newShader([[
    extern float time;
    extern vec2 camPos;
    extern int xpAmt;
    extern vec2 xpPos[64];
    extern bool xpDestroyed[64];
    extern float xpDestroyedTime[64];
    extern int fireAmt;
    extern vec2 firePos[64];

    vec4 effect(vec4 color, Image image, vec2 uvs, vec2 screen_coords)
    {
        vec4 outCol = Texel(image, uvs) * color;
        vec2 worldPos = screen_coords + camPos;

        float xpGlow = 0.0;

        for (int i = 0; i < xpAmt; i++)
        {
            vec2 d = worldPos - xpPos[i];
            float dist = dot(d, d);

            float radius = 80.0 + abs(sin(time)) * 20;
            if (xpDestroyed[i])
            {
                float diff = time - xpDestroyedTime[i];
                radius -= ((-3*diff*diff) + (5*diff*diff) - diff) * 256;
            }
            if ((radius > 0) && (dist < radius*radius))
            {
                xpGlow += 1 - (dist / (radius*radius));
            }
        }
        
        float fireGlow = 0.0;

        for (int i = 0; i < fireAmt; i++)
        {
            vec2 d = worldPos - firePos[i];
            float dist = dot(d, d);
            float radius = 60.0 + abs(sin(time * 2)) * 60 + (sin(screen_coords.x * 0.4) * 12 - cos(screen_coords.y * 0.4) * 12);
            if ((radius > 0) && (dist < radius*radius))
            {
                fireGlow += 1 - (dist / (radius*radius));
            }
        }

        xpGlow *= 0.5;
        outCol += vec4(xpGlow * (244/255.0) + fireGlow * (30/255.0), xpGlow * (218/255.0) + fireGlow * (10/255.0), xpGlow * (35/255.0) + fireGlow * (10/255.0), 0);
        return outCol;
    }
]])

local xpBarCanvas = love.graphics.newCanvas(gameWidth, gameHeight)
local xpBarShader = love.graphics.newShader([[
    extern float time;

    vec4 effect(vec4 color, Image image, vec2 uvs, vec2 screen_coords)
    {
        return Texel(image, uvs) * color * max( abs(sin(screen_coords.x*0.02 + screen_coords.y * 0.04 + time*2)), 0.8 );
    }
]])

local noiseCanvas = love.graphics.newCanvas(910, 512)
local secondNoiseCanvas = love.graphics.newCanvas(910, 512)

local upgradeStar = love.graphics.newImage("assets/images/star.png")
local drawHitboxes = false

local levelUI = love.graphics.newImage("assets/images/levelUI.png")
local defaultFont = love.graphics.newFont(16)
local numFont = love.graphics.newImageFont("assets/images/numberFont.png", "0123456789")
love.graphics.setFont(defaultFont)
function love.draw()
    local time = love.timer.getTime()

    love.graphics.setCanvas(noiseCanvas)
    noise.sample(noiseShader, noise.types.perlin2d, 910, 512, math.sin(time) - time * 0.2, math.sin(time + 0.5) + time * 0.5, 4, 2 + (math.cos(time * 0.5) + 1) * 4)
    love.graphics.setCanvas()

    love.graphics.setCanvas(secondNoiseCanvas)
    noise.sample(noiseShader, noise.types.perlin2d, 910, 512, math.sin(time) + 500 + time * 0.4, math.sin(time + 2) + 500 + time * 0.1, 3, 3)
    love.graphics.setCanvas()

    love.graphics.setCanvas(xpBarCanvas)
    love.graphics.clear()
    love.graphics.setColor(0.85, 0.78, 0.22)
    rw = rw + (math.max((Xp/MaxXp), 0.01) - rw) * 0.04
    love.graphics.rectangle("fill", 34, 18, (gameWidth-68)*rw, 12, 6, 6)
    love.graphics.setCanvas()

    love.graphics.setColor(1, 1, 1)

    push:start()

    if not Dead then
        backgroundShader:send("time", time)
        backgroundShader:send("noise", noiseCanvas)
        backgroundShader:send("secondNoise", secondNoiseCanvas)
        love.graphics.setShader(backgroundShader)
        love.graphics.draw(bg)
        love.graphics.setShader()
    end

    if Dead then
        love.graphics.push()
        love.graphics.translate(-camera.x + gameWidth/2, -camera.y + gameHeight/2)
        Dead[2].draw(Dead[1], camera)
        love.graphics.pop()
    else
        local xpPositions = {}
        local xpDestroyed = {}
        local xpDestroyedTime = {}
        for _, value in ipairs(xp.instances) do
            table.insert(xpPositions, { value.x + value.width/2, value.y + value.height/2 })
            table.insert(xpDestroyed, value.destroyed and true or false)
            table.insert(xpDestroyedTime, value.destroyed or 0)
        end
        xpPositions[#xpPositions+1] = { 0, 0 }
        xpDestroyed[#xpDestroyed+1] = false
        xpDestroyedTime[#xpDestroyedTime+1] = 0

        local fireAmount = 0
        local firePositions = {}
        for _, fire in ipairs(fireball.instances) do
            if fire.visible then
                firePositions[#firePositions+1] = { fire.x, fire.y }
                fireAmount = fireAmount + 1
            end
        end
        firePositions[#firePositions+1] = { 0, 0 }

        glowShader:send("time", time)
        glowShader:send("camPos", { camera.x - gameWidth/2, camera.y - gameHeight/2 })
        glowShader:send("xpAmt", #xp.instances)
        glowShader:send("xpPos", unpack(xpPositions))
        glowShader:send("xpDestroyed", unpack(xpDestroyed))
        glowShader:send("xpDestroyedTime", unpack(xpDestroyedTime))
        glowShader:send("fireAmt", fireAmount)
        glowShader:send("firePos", unpack(firePositions))
        love.graphics.setShader(glowShader)
        map:draw(-camera.x + gameWidth/2, -camera.y + gameHeight/2)
        love.graphics.setShader()

        if drawHitboxes then map:bump_draw(-camera.x + gameWidth/2, -camera.y + gameHeight/2) end

        love.graphics.setColor(0, 0, 0)
        love.graphics.rectangle("fill", 32, 16, gameWidth-64, 16, 8, 8)
        love.graphics.setColor(1, 1, 1)
        xpBarShader:send("time", time)
        love.graphics.setShader(xpBarShader)
        love.graphics.draw(xpBarCanvas)
        love.graphics.setShader()
        love.graphics.draw(levelUI, 48, 40)
        love.graphics.setFont(numFont)
        love.graphics.print(Level, 80, 40)
        love.graphics.setFont(defaultFont)

        if (upgrade or exitUpgrade) and (starSize > 0) then
            love.graphics.draw(upgradeStar, gameWidth/2, gameHeight/2, 0, starSize, starSize, 500, 475.5)
            card:draw()
        end
    end

    love.graphics.print(love.timer.getFPS(), 4, 4)

    push:finish()
end

function love.resize(w, h)
    push:resize(w, h)
end

function love.keypressed(key, _, isRepeat)
    if isRepeat then return end

    if key == "up" then tick.rate = 1/5 end
    if key == "down" then tick.rate = 1/60 end

    if key == "h" then drawHitboxes = not drawHitboxes end
    if key == "t" then
        for _, ply in ipairs(player.instances) do
            ply.x, ply.y = MousePositionX + camera.x - gameWidth/2, MousePositionY + camera.y - gameHeight/2
        end
    end

    if key == "f11" then love.window.setFullscreen(not love.window.getFullscreen()) end
    if key == "f12" then love.graphics.captureScreenshot("screenShot.png") end

    if key == "r" then LoadMap("assets/maps/testWorld/lua/testLevel.lua") end
end
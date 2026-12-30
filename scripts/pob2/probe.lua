local buildPath = arg[1]
local groupArg = arg[2]

if not buildPath then
    io.stderr:write("usage: luajit probe.lua <build.xml> [group-index]\n")
    os.exit(2)
end

local function loadLuaFile(path)
    local f, err = io.open(path, "rb")
    if not f then
        return nil, err
    end
    local text = f:read("*a")
    f:close()
    text = text:gsub("^#@[^\r\n]*\r?\n", "")
    return loadstring(text, "@" .. path)
end

function dofile(path)
    local fn, err = loadLuaFile(path)
    if not fn then
        error(err or ("cannot load " .. tostring(path)))
    end
    return fn()
end

function loadfile(path)
    return loadLuaFile(path)
end

package.path = "lua/?.lua;lua/?/init.lua;./?.lua;" .. package.path

dofile("HeadlessWrapper.lua")

local f, err = io.open(buildPath, "rb")
if not f then
    io.stderr:write("cannot open build: " .. tostring(err) .. "\n")
    os.exit(1)
end
local xmlText = f:read("*a")
f:close()

local ok, loadErr = pcall(loadBuildFromXML, xmlText, "psc-probe")
if not ok then
    io.stderr:write("load failed: " .. tostring(loadErr) .. "\n")
    os.exit(1)
end

if groupArg then
    build.mainSocketGroup = assert(tonumber(groupArg), "group-index must be a number")
end

build.calcsTab:BuildOutput()

local out = build.calcsTab.mainOutput or {}
local env = build.calcsTab.mainEnv or {}
local skillGroup = build.skillsTab.socketGroupList[build.mainSocketGroup] or {}
local minion = env.minion and env.minion.output or {}
local mainSkill = env.player and env.player.mainSkill

local function value(v)
    if v == nil then
        return "nil"
    end
    return tostring(v)
end

local function emit(name, v)
    io.write(name .. "=" .. value(v) .. "\n")
end

emit("mainSocketGroup", build.mainSocketGroup)
emit("selectedSkill", skillGroup.displayLabel or skillGroup.label or "")
emit("mainSkill", mainSkill and mainSkill.activeEffect and mainSkill.activeEffect.grantedEffect and mainSkill.activeEffect.grantedEffect.name or "")
emit("TotalDPS", out.TotalDPS)
emit("CombinedDPS", out.CombinedDPS)
emit("AverageHit", out.AverageHit)
emit("ManaCost", out.ManaCost)
emit("ManaHasCost", out.ManaHasCost)
emit("ManaPerSecondCost", out.ManaPerSecondCost)
emit("Life", out.Life)
emit("EnergyShield", out.EnergyShield)
if env.minion then
    emit("minion.TotalDPS", minion.TotalDPS)
    emit("minion.CombinedDPS", minion.CombinedDPS)
    emit("minion.AverageDamage", minion.AverageDamage)
    emit("minion.Life", minion.Life)
    emit("minion.EnergyShield", minion.EnergyShield)
end

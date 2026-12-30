local function writeDiagnostics(text)
    io.stderr:write(text)
    io.stderr:flush()
end

local function printDiagnostics(...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring(select(i, ...))
    end
    writeDiagnostics(table.concat(parts, "\t") .. "\n")
end

print = printDiagnostics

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
        error(err or ("cannot load " .. tostring(path)), 0)
    end
    return fn()
end

function loadfile(path)
    return loadLuaFile(path)
end

package.path = "lua/?.lua;lua/?/init.lua;./?.lua;" .. package.path

local json = require("dkjson")

local function requireTable(value, name)
    if type(value) ~= "table" then
        error(name .. " must be an object", 0)
    end
    return value
end

local function requireString(value, name)
    if type(value) ~= "string" or value == "" then
        error(name .. " must be a non-empty string", 0)
    end
    return value
end

local function requirePositiveInteger(value, name)
    if type(value) ~= "number" or value < 1 or value % 1 ~= 0 then
        error(name .. " must be a positive integer", 0)
    end
    return value
end

local function isFiniteNumber(value)
    return type(value) == "number"
        and value == value
        and value ~= math.huge
        and value ~= -math.huge
end

local function readRuntimeVersion()
    local f, err = io.open("manifest.xml", "rb")
    if not f then
        error("cannot read runtime manifest.xml: " .. tostring(err), 0)
    end
    local text = f:read("*a")
    f:close()
    local version = text:match('<Version%s+number="([^"]+)"')
    if not version then
        error("runtime manifest.xml has no Version number", 0)
    end
    return version
end

local function validateRequest(raw)
    if not raw or raw == "" then
        error("request JSON is required on stdin", 0)
    end
    local request, _, decodeError = json.decode(raw, 1, json.null)
    if type(request) ~= "table" then
        error(
            "malformed request JSON: " .. tostring(decodeError or "expected an object"),
            0
        )
    end
    if request.protocolVersion ~= 1 then
        error("unsupported protocolVersion: " .. tostring(request.protocolVersion), 0)
    end
    requireString(request.requestId, "requestId")
    requireString(request.buildRevision, "buildRevision")

    local input = requireTable(request.input, "input")
    if input.format ~= "pob2Xml" then
        error("unsupported input.format: " .. tostring(input.format), 0)
    end
    requireString(input.xml, "input.xml")

    local skillGroup = requireTable(request.skillGroup, "skillGroup")
    requirePositiveInteger(skillGroup.index, "skillGroup.index")

    local scenario = requireTable(request.scenario, "scenario")
    requireString(scenario.enemyPreset, "scenario.enemyPreset")
    requirePositiveInteger(scenario.areaLevel, "scenario.areaLevel")

    local engine = requireTable(request.engine, "engine")
    requireString(engine.version, "engine.version")

    local gameData = requireTable(request.gameData, "gameData")
    requireString(gameData.version, "gameData.version")

    return request, input, skillGroup, scenario, engine, gameData
end

local function measuredMetric(unit, value)
    return { status = "measured", unit = unit, value = value }
end

local function missingMetric(unit)
    return { status = "missingInput", unit = unit, value = json.null }
end

local function loadEnemyPresetMetadata()
    local ok, options = pcall(require, "Modules.ConfigOptions")
    if not ok or type(options) ~= "table" then
        return nil
    end
    for _, varData in ipairs(options) do
        if varData.var == "enemyIsBoss" and type(varData.list) == "table" then
            local metadata = { allowed = {}, defaultValue = nil }
            for index, entry in ipairs(varData.list) do
                if type(entry.val) == "string" and entry.val ~= "" then
                    metadata.allowed[entry.val] = true
                    if index == (varData.defaultIndex or 1) then
                        metadata.defaultValue = entry.val
                    end
                end
            end
            return metadata
        end
    end
    return nil
end

local function main()
    local raw = io.stdin:read("*a")
    local request, input, skillGroup, scenario, engine, gameData =
        validateRequest(raw)

    local runtimeVersion = readRuntimeVersion()
    if engine.version ~= runtimeVersion then
        error(
            "engine version mismatch: request "
                .. engine.version
                .. ", runtime "
                .. runtimeVersion,
            0
        )
    end

    dofile("HeadlessWrapper.lua")

    if type(loadBuildFromXML) ~= "function" then
        error("headless wrapper did not initialize; see diagnostics", 0)
    end
    if type(latestTreeVersion) ~= "string" then
        error("runtime did not report latestTreeVersion", 0)
    end
    if latestTreeVersion ~= gameData.version then
        error(
            "game-data version mismatch: request "
                .. gameData.version
                .. ", runtime tree "
                .. latestTreeVersion,
            0
        )
    end

    local loadOk, loadError = pcall(loadBuildFromXML, input.xml, "psc-evaluate")
    if not loadOk then
        error("load failed: " .. tostring(loadError), 0)
    end
    if not build then
        error("load did not create a build", 0)
    end

    local loadedTreeVersion = build.spec and build.spec.treeVersion
    if type(loadedTreeVersion) ~= "string" then
        error("loaded build did not report a tree version", 0)
    end
    if loadedTreeVersion ~= gameData.version then
        error(
            "tree version mismatch: request "
                .. gameData.version
                .. ", loaded build "
                .. loadedTreeVersion,
            0
        )
    end

    local configTab = build.configTab
    local configSet = configTab
        and configTab.configSets
        and configTab.configSets[configTab.activeConfigSetId]
    if type(configSet) ~= "table" then
        error("loaded build did not report an active config set", 0)
    end
    local enemyPresetMetadata = loadEnemyPresetMetadata()
    local effectivePreset = configSet.input and configSet.input.enemyIsBoss
    if effectivePreset == nil then
        effectivePreset = configTab.defaultState
            and configTab.defaultState.enemyIsBoss
    end
    if effectivePreset == nil and enemyPresetMetadata then
        effectivePreset = enemyPresetMetadata.defaultValue
    end
    if type(effectivePreset) ~= "string" or effectivePreset == "" then
        error("loaded build did not report an effective enemy preset", 0)
    end
    if
        enemyPresetMetadata
        and not enemyPresetMetadata.allowed[effectivePreset]
    then
        error(
            "loaded build reported an unsupported enemy preset: "
                .. effectivePreset,
            0
        )
    end
    local effectiveAreaLevel = configTab.enemyLevel
    if type(effectiveAreaLevel) ~= "number" then
        error("loaded build did not report an effective area level", 0)
    end
    if
        scenario.enemyPreset ~= effectivePreset
        or scenario.areaLevel ~= effectiveAreaLevel
    then
        error(
            "scenario mismatch: request enemyPreset \""
                .. scenario.enemyPreset
                .. "\" areaLevel "
                .. tostring(scenario.areaLevel)
                .. ", loaded preset \""
                .. effectivePreset
                .. "\" areaLevel "
                .. tostring(effectiveAreaLevel),
            0
        )
    end

    local groupIndex = skillGroup.index
    local groups = build.skillsTab and build.skillsTab.socketGroupList
    if type(groups) ~= "table" or groups[groupIndex] == nil then
        error(
            "skill group " .. tostring(groupIndex) .. " is not available in this build",
            0
        )
    end

    build.mainSocketGroup = groupIndex
    build.calcsTab:BuildOutput()

    local out = build.calcsTab and build.calcsTab.mainOutput or {}
    local totalDps = isFiniteNumber(out.TotalDPS)
            and measuredMetric("dps", out.TotalDPS)
        or missingMetric("dps")
    local manaCost = (out.ManaHasCost == true and isFiniteNumber(out.ManaCost))
            and measuredMetric("mana", out.ManaCost)
        or missingMetric("mana")

    local reply = {
        protocolVersion = 1,
        requestId = request.requestId,
        buildRevision = request.buildRevision,
        engine = { version = engine.version },
        gameData = { version = gameData.version },
        skillGroup = { index = groupIndex },
        scenario = {
            enemyPreset = effectivePreset,
            areaLevel = effectiveAreaLevel,
        },
        metrics = {
            totalDps = totalDps,
            manaCost = manaCost,
        },
    }

    local encoded, encodeError = json.encode(reply)
    if not encoded then
        error("cannot encode reply: " .. tostring(encodeError), 0)
    end
    io.stdout:write(encoded, "\n")
    io.stdout:flush()
end

local ok, err = xpcall(main, function(e)
    return debug.traceback(tostring(e), 2)
end)
if not ok then
    writeDiagnostics("evaluate.lua: " .. tostring(err) .. "\n")
    os.exit(1)
end

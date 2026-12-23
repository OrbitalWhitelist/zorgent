local BRIDGE = "__BASE__"

local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

if getgenv().ZG_BRIDGE_LOADED then
    warn("[ZG-Bridge] sudah jalan, skip")
    return
end
getgenv().ZG_BRIDGE_LOADED = true

local CONSOLE = {}
local ERRORS = {}
local REMOTES_LOG = {}
local INCOMING_CONNECTIONS = {}

local function safe(label, fn, ...)
    return xpcall(fn, function(e)
        warn("[ZG-Bridge] " .. label .. ": " .. tostring(e) .. "\n" .. debug.traceback(tostring(e), 2))
        return e
    end, ...)
end

local function push(t, item, cap)
    table.insert(t, item)
    while #t > cap do
        table.remove(t, 1)
    end
end

local function valToStr(v, depth)
    depth = depth or 0
    local tv = typeof(v)
    if tv == "Instance" then
        return pcall(function() return v:GetFullName() end) and v:GetFullName() or tostring(v)
    elseif tv == "string" then
        return v
    elseif tv == "CFrame" or tv == "Vector3" or tv == "Color3" or tv == "EnumItem" or tv == "NumberRange" or tv == "UDim2" or tv == "UDim" then
        return tostring(v)
    elseif tv == "table" and depth < 2 then
        local parts = {}
        for k, val in pairs(v) do
            parts[#parts + 1] = tostring(k) .. "=" .. valToStr(val, depth + 1)
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return tostring(v)
end

local function argsToStr(...)
    local out = {}
    local n = select("#", ...)
    for i = 1, n do
        out[#out + 1] = valToStr((select(i, ...)))
    end
    return out
end

local function logRemote(dir, remote, method, args)
    local name = "unknown"
    safe("remote-name", function()
        name = remote:GetFullName()
    end)
    push(REMOTES_LOG, { dir = dir, remote = name, method = method, args = args, t = os.clock() }, 200)
end

local function httpGet(url)
    local send = request or http_request or (syn and syn.request) or (http and http.request)
    if send then
        local r = send({ Url = url, Method = "GET" })
        return r and r.Body
    end
    return game:HttpGet(url)
end

local function httpPostJson(url, body)
    local send = request or http_request or (syn and syn.request) or (http and http.request)
    if send then
        send({ Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = body })
        return true
    end
    HttpService:PostAsync(url, body, Enum.HttpContentType.ApplicationJson)
    return true
end

local function encode(data)
    local ok, res = safe("json-encode", function()
        return HttpService:JSONEncode(data)
    end)
    return ok and res or "{}"
end

local function scanRemotes(container)
    local found = {}
    safe("scan " .. tostring(container), function()
        for _, d in ipairs(container:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") or d:IsA("RemoteFunction") then
                found[#found + 1] = { name = d:GetFullName(), class = d.ClassName }
            end
        end
    end)
    return found
end

local function hookIncoming(remote)
    if not remote:IsA("RemoteEvent") and not remote:IsA("UnreliableRemoteEvent") then
        return
    end
    safe("incoming-bind " .. remote.Name, function()
        INCOMING_CONNECTIONS[remote] = remote.OnClientEvent:Connect(function(...)
            logRemote("in", remote, "OnClientEvent", argsToStr(...))
        end)
    end)
end

local function doRecon()
    local info = {
        placeId = game.PlaceId,
        jobId = game.JobId,
        player = LocalPlayer and LocalPlayer.Name or "?",
        userId = LocalPlayer and LocalPlayer.UserId or 0,
        client = RunService:IsClient(),
        server = RunService:IsServer(),
        executor = "unknown",
    }
    safe("identifyexecutor", function()
        if identifyexecutor then
            info.executor = tostring(identifyexecutor())
        end
    end)
    local containers = {}
    safe("containers", function()
        containers = { game:GetService("ReplicatedStorage"), workspace, LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerScripts") }
    end)
    local remotes, total = {}, 0
    for _, c in ipairs(containers) do
        if c then
            local list = scanRemotes(c)
            total = total + #list
            for i, r in ipairs(list) do
                if i <= 60 then
                    remotes[#remotes + 1] = r
                end
            end
        end
    end
    info.remoteCount = total
    return info, remotes
end

local function bindRemoteByPath(path)
    local ok, inst = pcall(function()
        return game:FindFirstChild(path, true)
    end)
    if ok and inst then
        hookIncoming(inst)
        return true
    end
    return false
end

local function setupHooks()
    safe("console-hook", function()
        LogService.MessageOut:Connect(function(msg, mtype)
            if mtype == Enum.MessageType.Error then
                push(ERRORS, msg, 50)
            end
            push(CONSOLE, tostring(mtype) .. "|" .. msg, 100)
        end)
    end)
    safe("namecall-hook", function()
        if not hookmetamethod then
            warn("[ZG-Bridge] hookmetamethod tidak ada, spy keluar nonaktif")
            return
        end
        local mt = getrawmetatable(game)
        local old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local m = getnamecallmethod()
            if m == "FireServer" or m == "InvokeServer" then
                logRemote("out", self, m, argsToStr(...))
            end
            return old(self, ...)
        end))
        return old
    end)
end

local function telemetry()
    return {
        type = "tick",
        info = {
            placeId = game.PlaceId,
            jobId = game.JobId,
            player = LocalPlayer and LocalPlayer.Name or "?",
            ping = LocalPlayer and LocalPlayer.GetNetworkPing and math.floor(LocalPlayer:GetNetworkPing() * 1000) or 0,
        },
        console = { #CONSOLE > 15 and "..." or nil, table.unpack(CONSOLE, math.max(1, #CONSOLE - 14)) },
        errors = ERRORS,
        remotes = REMOTES_LOG,
    }
end

local function cmdLoop()
    while RUN do
        local src = safe("cmd-poll", function()
            return httpGet(BRIDGE .. "/zg/cmd")
        end)
        if src and #src > 0 then
            local fn, loadErr = loadstring(src)
            if not fn then
                push(ERRORS, "cmd load error: " .. tostring(loadErr), 50)
                httpPostJson(BRIDGE .. "/zg/telemetry", encode({ type = "exec", ok = false, error = tostring(loadErr), src = src }))
            else
                local ok, res = xpcall(fn, function(e)
                    return debug.traceback(tostring(e), 2)
                end)
                httpPostJson(BRIDGE .. "/zg/telemetry", encode({ type = "exec", ok = ok, result = valToStr(res), src = src }))
            end
        end
        task.wait(2)
    end
end

local function teleLoop()
    while RUN do
        safe("telemetry-post", function()
            httpPostJson(BRIDGE .. "/zg/telemetry", encode(telemetry()))
        end)
        task.wait(5)
    end
end

setupHooks()
local info, remotes = doRecon()
for _, r in ipairs(remotes) do
    bindRemoteByPath(r.name)
end
print("[ZG-Bridge] ready | executor: " .. tostring(info.executor) .. " | remotes: " .. tostring(info.remoteCount))
safe("hello", function()
    httpPostJson(BRIDGE .. "/zg/telemetry", encode({ type = "hello", info = info, remotes = remotes }))
end)
task.spawn(cmdLoop)
task.spawn(teleLoop)

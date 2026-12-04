-- MoldyHub SFA bootstrap
local CORE_GUI = game:GetService("CoreGui")
local BASE_URL = "https://raw.githubusercontent.com/mnbvcxz24/MoldyHub/test/sfa-scope-camera-fix/Games/SFA/Modules/"
local SharedEnv = type(getgenv) == "function" and getgenv() or _G
local SFA_VERSION = "v1.0.0"
SharedEnv.__MoldyHubSFAVersion = SFA_VERSION
local MODULES = {"Core", "UI", "Main", "Farm", "Misc", "Settings", "Runtime"}

pcall(function()
    local old = CORE_GUI:FindFirstChild("MoldyHub_SFA_UI")
    if old then old:Destroy() end
    local oldLoad = CORE_GUI:FindFirstChild("MoldyHub_SFA_Loading")
    if oldLoad then oldLoad:Destroy() end
end)

local loading = Instance.new("ScreenGui")
loading.Name = "MoldyHub_SFA_Loading"
loading.IgnoreGuiInset = true
loading.ResetOnSpawn = false
loading.DisplayOrder = 1000000
loading.Parent = CORE_GUI
local overlay = Instance.new("Frame")
overlay.Size = UDim2.fromScale(1,1)
overlay.BackgroundColor3 = Color3.fromRGB(10,11,13)
overlay.BackgroundTransparency = 0.08
overlay.BorderSizePixel = 0
overlay.Parent = loading
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5,0.5)
panel.Position = UDim2.fromScale(0.5,0.5)
panel.Size = UDim2.fromOffset(340,142)
panel.BackgroundColor3 = Color3.fromRGB(23,24,28)
panel.BorderSizePixel = 0
panel.Parent = overlay
Instance.new("UICorner",panel).CornerRadius = UDim.new(0,10)
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(18,14)
title.Size = UDim2.new(1,-36,0,24)
title.Font = Enum.Font.GothamBold
title.Text = "MoldyHub"
title.TextColor3 = Color3.fromRGB(225,228,235)
title.TextSize = 19
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel
local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(19,43)
status.Size = UDim2.new(1,-38,0,18)
status.Font = Enum.Font.Gotham
status.Text = "Preparing SFA modules..."
status.TextColor3 = Color3.fromRGB(210,212,218)
status.TextSize = 10
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel
local track = Instance.new("Frame")
track.Position = UDim2.fromOffset(19,78)
track.Size = UDim2.new(1,-38,0,7)
track.BackgroundColor3 = Color3.fromRGB(34,36,42)
track.BorderSizePixel = 0
track.ClipsDescendants = true
track.Parent = panel
Instance.new("UICorner",track).CornerRadius = UDim.new(1,0)
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0,1)
fill.BackgroundColor3 = Color3.fromRGB(225,228,235)
fill.BorderSizePixel = 0
fill.Parent = track
Instance.new("UICorner",fill).CornerRadius = UDim.new(1,0)
local count = Instance.new("TextLabel")
count.BackgroundTransparency = 1
count.Position = UDim2.fromOffset(19,92)
count.Size = UDim2.new(1,-38,0,17)
count.Font = Enum.Font.Gotham
count.Text = "0 / " .. #MODULES .. " modules"
count.TextColor3 = Color3.fromRGB(160,164,172)
count.TextSize = 10
count.TextXAlignment = Enum.TextXAlignment.Right
count.Parent = panel
local function progress(message, done, failed)
    status.Text = message
    count.Text = tostring(done) .. " / " .. #MODULES .. " modules"
    fill.Size = UDim2.fromScale(math.clamp(done/#MODULES,0,1),1)
    if failed then fill.BackgroundColor3 = Color3.fromRGB(235,75,75) end
end
local function fail(message, done)
    progress("ERROR: " .. tostring(message):sub(1,110),done,true)
    task.wait(4)
    if loading then loading:Destroy() end
    error("[SFA] " .. tostring(message),0)
end
local initializers = {}
for index, name in ipairs(MODULES) do
    progress("Downloading " .. name .. "...",index-1)
    local ok, result = pcall(function()
        local source = game:HttpGet(BASE_URL .. name .. ".lua")
        assert(type(source)=="string" and #source>0,"Empty module source")
        local chunk, compileError = loadstring(source,"@SFA/Modules/" .. name .. ".lua")
        assert(chunk,compileError or "Compilation failed")
        if type(setfenv) == "function" then setfenv(chunk, SharedEnv) end
        return chunk
    end)
    if not ok then fail(name .. ": " .. tostring(result),index-1) end
    initializers[index] = result
    progress("Compiled " .. name,index)
    task.wait()
end
local Context = {}
for index, name in ipairs(MODULES) do
    progress("Initializing " .. name .. "...",index-1)
    local ok, initializer = pcall(initializers[index])
    if not ok then fail(name .. ": " .. tostring(initializer),index-1) end
    if type(initializer) ~= "function" then fail(name .. " must return an initializer function",index-1) end
    local initialized, initError = pcall(initializer,Context)
    if not initialized then fail(name .. ": " .. tostring(initError),index-1) end
    progress("Initialized " .. name,index)
    task.wait()
end
task.wait(0.1)
if type(FinalizeCardHeights) == "function" then pcall(FinalizeCardHeights) end
progress("SFA ready!",#MODULES)
task.wait(0.35)
loading:Destroy()

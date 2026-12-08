-- SFA EVENT PAGE
return function(Context)
    local Page = CreatePage(1, "Event")
    local EventCard = CreateCard(Page, "Blizzard Event", "")
    EventCard.Size = UDim2.new(1, 0, 0, 88)

    local EventStatus = Instance.new("TextLabel")
    EventStatus.Name = "BlizzardEventStatus"
    EventStatus.Parent = EventCard
    EventStatus.Position = UDim2.fromOffset(11, 31)
    EventStatus.Size = UDim2.new(1, -22, 0, 18)
    EventStatus.BackgroundTransparency = 1
    EventStatus.Text = "Blizzard monitor disabled"
    EventStatus.TextColor3 = Theme.Gray or Theme.Text
    EventStatus.Font = Enum.Font.Gotham
    EventStatus.TextSize = 9
    EventStatus.TextXAlignment = Enum.TextXAlignment.Left
    EventStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local Enabled = false
    local WorkerToken = 0
    local ProcessedModels = {}
    local LastHitCount = 0

    Context.BlizzardEventActive = false

    local function SetStatus(message, active)
        EventStatus.Text = message
        EventStatus.TextColor3 = active and Theme.Text or (Theme.Gray or Theme.Text)
    end

    local function GetModelPosition(model)
        if not model or not model.Parent then return nil end
        if model:IsA("BasePart") then return model.Position end

        local ok, pivot = pcall(function()
            return model:GetPivot()
        end)
        if ok and pivot then return pivot.Position end

        local part = model:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    local function FindFrostFlyerHit()
        if type(getnilinstances) ~= "function" then
            return nil, 0, "getnilinstances unavailable"
        end

        local ok, nilInstances = pcall(getnilinstances)
        if not ok or type(nilInstances) ~= "table" then
            return nil, 0, "could not read nil instances"
        end

        local matches = {}
        for _, object in ipairs(nilInstances) do
            local nameOk, objectName = pcall(function()
                return object.Name
            end)
            if nameOk and objectName == "FrostFlyerHit" then
                table.insert(matches, object)
            end
        end

        return matches[1], #matches, nil
    end

    local HuntTriggered = false

    -- Trigger the game's normal Hunt firing flow once when a Blizzard wave
    -- first appears. ShotTarget then handles each flyer as it is detected.
    local function TriggerHuntFire()
        local player = game:GetService("Players").LocalPlayer
        local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
        local hunt = playerGui and playerGui:FindFirstChild("Hunt")
        local fireButton = hunt and hunt:FindFirstChild("Fire")
        local deadline = os.clock() + 5

        while (not fireButton or not fireButton:IsA("GuiButton")
            or not fireButton.Visible or not fireButton.Active)
            and os.clock() < deadline and Enabled and not Runtime.Stopped do
            task.wait(0.1)
            playerGui = player and player:FindFirstChildOfClass("PlayerGui")
            hunt = playerGui and playerGui:FindFirstChild("Hunt")
            fireButton = hunt and hunt:FindFirstChild("Fire")
        end

        if not Enabled or Runtime.Stopped then
            return false, "Blizzard event stopped before Hunt.Fire was ready"
        end
        if not fireButton or not fireButton:IsA("GuiButton")
            or not fireButton.Visible or not fireButton.Active then
            return false, "PlayerGui.Hunt.Fire button unavailable"
        end

        local virtualInput = game:GetService("VirtualInputManager")
        local clickPosition = fireButton.AbsolutePosition + (fireButton.AbsoluteSize / 2)
        local clickX = math.floor(clickPosition.X)
        local clickY = math.floor(clickPosition.Y)

        local clicked, clickError = pcall(function()
            virtualInput:SendMouseButtonEvent(clickX, clickY, 0, true, game, 0)
            task.wait(0.04)
            virtualInput:SendMouseButtonEvent(clickX, clickY, 0, false, game, 0)
        end)
        if not clicked then
            return false, "Hunt.Fire mouse click failed: " .. tostring(clickError)
        end

        task.wait(0.1)
        return true
    end

    local function AimAtPosition(position)
        local camera = workspace.CurrentCamera
        if not camera then
            return false, "CurrentCamera unavailable"
        end

        local cameraPosition = camera.CFrame.Position
        local aimed, aimError = pcall(function()
            camera.CFrame = CFrame.lookAt(cameraPosition, position)
        end)
        if not aimed then
            return false, "camera aim failed: " .. tostring(aimError)
        end
        return true
    end

    local function FireAtModel(model)
        local position = GetModelPosition(model)
        if not position then
            return false, "model position unavailable"
        end

        -- Aim the camera at each detected flyer before triggering the shot.
        local aimed, aimError = AimAtPosition(position)
        if not aimed then
            return false, aimError
        end

        -- Start the game's normal firing flow once per wave, after the first
        -- target is already under the aim. Further targets use ShotTarget below.
        if not HuntTriggered then
            local triggered, triggerError = TriggerHuntFire()
            if not triggered then
                return false, triggerError
            end
            HuntTriggered = true
        end

        local hitInstance, hitCount, findError
        local findDeadline = os.clock() + 5
        repeat
            hitInstance, hitCount, findError = FindFrostFlyerHit()
            if hitInstance then break end
            task.wait(0.25)
        until os.clock() >= findDeadline or not Enabled or Runtime.Stopped

        if not hitInstance then
            return false, findError or "FrostFlyerHit not found after waiting"
        end

        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local shotTarget = remotes and remotes:FindFirstChild("ShotTarget")
        if not shotTarget or not shotTarget:IsA("RemoteEvent") then
            return false, "ShotTarget RemoteEvent not found"
        end

        local fired, fireError = pcall(function()
            shotTarget:FireServer(hitInstance, position)
        end)
        if not fired then
            return false, "ShotTarget failed: " .. tostring(fireError)
        end

        return true, hitCount
    end

    local function StopWorker()
        WorkerToken += 1
        Enabled = false
        Context.BlizzardEventEnabled = false
        Context.BlizzardEventActive = false
        HuntTriggered = false
        table.clear(ProcessedModels)
        SetStatus("Blizzard monitor disabled", false)
    end

    local function StartWorker()
        WorkerToken += 1
        local token = WorkerToken
        Enabled = true
        Context.BlizzardEventEnabled = true
        table.clear(ProcessedModels)
        HuntTriggered = false
        Context.BlizzardEventActive = false
        SetStatus("Waiting for workspace.FrostFlyers", false)

        task.spawn(function()
            while Enabled and WorkerToken == token and not Runtime.Stopped do
                local folder = workspace:FindFirstChild("FrostFlyers")
                local currentChildren = folder and folder:GetChildren() or {}

                if #currentChildren == 0 then
                    -- An empty or removed folder means the event has ended.
                    if Context.BlizzardEventActive then
                        Context.BlizzardEventActive = false
                        SetStatus("Blizzard event ended • hunting resumed", false)
                    end
                    table.clear(ProcessedModels)
                    HuntTriggered = false
                else
                    -- Aim at each new flyer, trigger Hunt.Fire once per wave,
                    -- then send the target-specific ShotTarget firing request.
                    Context.BlizzardEventActive = true
                    for _, model in ipairs(currentChildren) do
                        if not ProcessedModels[model] then
                            ProcessedModels[model] = true
                            local fired, result = FireAtModel(model)
                            if fired then
                                LastHitCount = result
                                SetStatus("Blizzard target fired • FrostFlyerHit candidates: " .. tostring(result), true)
                            else
                                SetStatus("Blizzard target failed: " .. tostring(result), true)
                                warn("[SFA Blizzard] " .. tostring(result))
                            end
                        end
                    end
                end

                task.wait(0.1)
            end

            if WorkerToken == token then
                Context.BlizzardEventActive = false
            end
        end)
    end

    local BlizzardToggle = CreateToggle(EventCard, "", false, function(enabled)
        if enabled then
            StartWorker()
        else
            StopWorker()
        end
    end)
    BlizzardToggle.Position = UDim2.new(1, -64, 0, 5)
    BlizzardToggle.Size = UDim2.fromOffset(54, 28)

    local PreviousRuntimeShutdown = Runtime.Shutdown
    Runtime.Shutdown = function()
        StopWorker()
        if type(PreviousRuntimeShutdown) == "function" then
            pcall(PreviousRuntimeShutdown)
        end
    end
end

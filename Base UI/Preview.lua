--[[
    MoldyHub Base UI - Preview
    This is a showcase only. Replace the example callbacks with game-specific logic.
]]
local MoldyBase = loadstring(game:HttpGet("https://raw.githubusercontent.com/mnbvcxz24/MoldyHub/main/Base%20UI/MoldyBase.lua"))()

local Window = MoldyBase.CreateWindow({
    Title = "MoldyHub",
    Subtitle = "Base UI Preview",
    Width = 780,
    Height = 500,
    Scale = 1
})

local Main = Window:CreateTab("Main", "⌂")
Main:SetDescription("A quick overview of the reusable interface.")
local Overview = Main:CreateSection("Overview")
Overview:Label("Welcome to MoldyHub Base UI. This page demonstrates the default card layout.")
Overview:Button({
    Name = "Test notification",
    ButtonText = "Notify",
    Callback = function()
        Window:Notify("MoldyHub", "The notification system is working.")
    end
})
Overview:Toggle({
    Name = "Example feature",
    Description = "A compact toggle with a callback and animated switch.",
    Default = true,
    Callback = function(value)
        print("Example feature:", value)
    end
})
Overview:Slider({
    Name = "Example amount",
    Min = 0,
    Max = 100,
    Default = 35,
    Callback = function(value)
        print("Example amount:", value)
    end
})

local Controls = Window:CreateTab("Controls", "⚙")
Controls:SetDescription("Reusable controls for future game tabs.")
local Inputs = Controls:CreateSection("Input components")
Inputs:Input({
    Name = "Player name",
    Placeholder = "Type a name...",
    Callback = function(value)
        print("Input:", value)
    end
})
Inputs:Dropdown({
    Name = "Example mode",
    Options = {"Balanced", "Fast", "Safe"},
    Default = "Balanced",
    Callback = function(value)
        print("Mode:", value)
    end
})
Inputs:Button({
    Name = "Action button",
    ButtonText = "Execute",
    Callback = function()
        Window:Notify("Action", "Connect this button to your feature.")
    end
})

local Settings = Window:CreateTab("Settings", "⚙")
Settings:SetDescription("Window and appearance settings.")
local Appearance = Settings:CreateSection("Appearance")
Appearance:Slider({
    Name = "UI scale",
    Min = 0.7,
    Max = 1.2,
    Default = 1,
    Callback = function(value)
        Window:SetScale(value)
    end
})
Appearance:Button({
    Name = "Reset UI scale",
    ButtonText = "Reset",
    Callback = function()
        Window:SetScale(1)
    end
})
Appearance:Label("The framework is intentionally monochrome by default. Accent customization and config persistence are planned next.")

Window:Notify("MoldyHub Base UI", "Preview loaded successfully.", 4)

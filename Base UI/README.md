# MoldyHub Base UI

A reusable Roblox Lua UI framework for MoldyHub game scripts. This folder is intentionally independent from the existing `Games/` scripts.

## Files

- `MoldyBase.lua` — reusable window, navigation, sections, controls, search, notifications, minimize/close, dragging, and scale API.
- `Preview.lua` — example layout that demonstrates the framework. It does not contain game automation.

## Quick start

```lua
local MoldyBase = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/mnbvcxz24/MoldyHub/main/Base%20UI/MoldyBase.lua"
))()

local Window = MoldyBase.CreateWindow({
    Subtitle = "Game subtitle",
    Width = 780,
    Height = 500,
    Scale = 1
})

local Tab = Window:CreateTab("Main", "⌂")
Tab:SetDescription("Main features and options.")

local Section = Tab:CreateSection("Automation")
Section:Toggle({
    Name = "Example toggle",
    Description = "Short explanation of what this option does.",
    Default = false,
    Callback = function(enabled)
        print("Enabled:", enabled)
    end
})
```

## Available API

### Window
- `MoldyBase.CreateWindow(config)`
- `Window:CreateTab(name, icon)`
- `Window:Notify(title, message, duration)`
- `Window:SetScale(number)`

Window config: `Subtitle`, `Width`, `Height`, and `Scale`.

### Tab
- `Tab:SetDescription(text)`
- `Tab:CreateSection(name)`

### Section controls
- `Section:Label(text)`
- `Section:Toggle({Name, Description, Default, Callback})` — returns `Get()` and `Set(value)`.
- `Section:Button({Name, ButtonText, Callback})`
- `Section:Input({Name, Placeholder, Default, Callback})`
- `Section:Dropdown({Name, Options, Default, Callback})` — click the selector to cycle through the provided options; a popup menu is a planned refinement.
- `Section:Slider({Name, Min, Max, Default, Callback})` — returns `Get()` and `Set(value)`.
- `Section:Keybind({Name, Default, Callback})` — click the key field, then press a keyboard key.

## Design rules

- Near-black background and charcoal cards.
- White primary text and muted grey secondary text.
- Compact card spacing and subtle borders.
- No permanent bright accent; the light switch/selection color is intentionally restrained.
- Each game script should create its own tabs and sections without modifying the framework itself.

## Current scope

This is the first working foundation, not the final polished release. Next refinements: true dropdown popup menus, slider click-and-drag, theme/accent presets, persistent configuration, responsive sizing for smaller screens, and optional status/footer widgets. Test the preview in the target Roblox executor before wiring game-specific callbacks.

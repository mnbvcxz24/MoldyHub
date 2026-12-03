-- SWSA UI dependency slot; the Core module creates the shared UI shell.
return function(Context)
    Context.UIShellReady = ScreenGui ~= nil and Main ~= nil
end

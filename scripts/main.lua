local UI = require("urhox-libs/UI")
local App = require("App")
local GameUITheme = require("ui.GameUITheme")
local GameMeta = require("data.GameMeta")

function Start()
    graphics.windowTitle = GameMeta.Name

    UI.Init({
        theme = GameUITheme,
        fonts = {
            {
                family = "sans",
                weights = {
                    normal = "fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.ttf",
                },
            },
        },
        scale = UI.Scale.DEFAULT,
    })

    math.randomseed(os.time())
    App.Start()
    SubscribeToEvent("Update", "HandleAppDeferredUpdate")
    print("[活成这个样子] application started")
end

function HandleAppDeferredUpdate(eventType, eventData)
    App.Update()
end

function Stop()
    App.Stop()
    UI.Shutdown()
    print("[活成这个样子] application stopped")
end

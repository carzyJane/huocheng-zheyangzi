local UI = require("urhox-libs/UI")
local App = require("App")
local GameUITheme = require("ui.GameUITheme")

function Start()
    graphics.windowTitle = "人生运行管理系统"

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
    print("[LifeArchive] application started")
end

function Stop()
    App.Stop()
    UI.Shutdown()
    print("[LifeArchive] application stopped")
end

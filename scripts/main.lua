local UI = require("urhox-libs/UI")
local App = require("App")

function Start()
    graphics.windowTitle = "人生运行管理系统"

    UI.Init({
        theme = "default-dark",
        fonts = {
            {
                family = "sans",
                weights = {
                    normal = "Fonts/MiSans-Regular.ttf",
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

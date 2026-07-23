local UI = require("urhox-libs/UI")
local PixelIconData = require("data.PixelIconData")

local PixelIcon = {}

PixelIcon.Paths = PixelIconData

function PixelIcon.Build(path, size, props)
    props = props or {}
    props.width = props.width or size or 20
    props.height = props.height or size or 20
    props.flexShrink = props.flexShrink == nil and 0 or props.flexShrink
    props.backgroundImage = path
    props.backgroundFit = "contain"
    props.pointerEvents = props.pointerEvents or "none"
    return UI.Panel(props)
end

return PixelIcon

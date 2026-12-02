local rgb = Color3.fromRGB
return {
    stage = "ALPHA", version = "0.1.0",
    backgroundImage = "", -- rbxassetid://... or leave blank
    mountPreview = nil, -- Optional function(hostFrame) to mount a ViewportFrame
    placeholderLock = .18,
    canvas = rgb(22, 32, 45), backdrop = rgb(39, 54, 71),
    shade = rgb(9, 16, 24), ink = rgb(16, 26, 38),
    white = rgb(242, 245, 247), muted = rgb(182, 193, 203),
    primary = rgb(222, 231, 234), primaryHover = rgb(255, 255, 255),
    secondary = rgb(32, 44, 57), secondaryHover = rgb(51, 66, 82),
    border = rgb(109, 125, 139), accent = rgb(170, 194, 209),
    titleFont = Enum.Font.GothamBlack, buttonFont = Enum.Font.GothamBold,
    metaFont = Enum.Font.Code,
    motion = {hover = .12, press = .08, fade = .22, title = .10, buttons = .24, footer = .39},
    layout = {maxWidth = 500, minPad = 16, maxPad = 84, gap = 10, buttonMin = 48, buttonMax = 62},
}

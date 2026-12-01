local TweenService = game:GetService("TweenService")
local Motion = {}
function Motion.to(object, seconds, properties)
    local tween = TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties)
    tween:Play()
    return tween
end
function Motion.reveal(object, delayTime, seconds)
    object.GroupTransparency = 1
    task.delay(delayTime, function()
        if object.Parent then Motion.to(object, seconds, {GroupTransparency = 0}) end
    end)
end
return Motion

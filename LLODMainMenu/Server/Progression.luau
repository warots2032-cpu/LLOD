local Config = require(script.Parent.ProgressionConfig)
return function(names, exp)
    local titles = Config.names[names]
    local thresholds = #titles == 15 and Config.standard or Config.premium
    local level = 1
    while thresholds[level+1] and exp >= thresholds[level+1] do level += 1 end
    local nextExp = thresholds[level+1]
    return {level=level, name=titles[level], exp=exp, nextName=titles[level+1],
        nextThreshold=nextExp, remaining=nextExp and nextExp-exp or 0, mastery=not nextExp,
        progress=nextExp and (exp-thresholds[level])/(nextExp-thresholds[level]) or 1}
end

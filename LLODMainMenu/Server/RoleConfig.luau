local Config = {
    capacity = 1,
    passes = {
        assault = {id = 0, planningPrice = 99}, pilot = {id = 0, planningPrice = 199},
        recon = {id = 0, planningPrice = 299}, tactics = {id = 0, planningPrice = 399},
        special = {id = 0, planningPrice = 399},
    },
}
local function role(id, csg, bunker, description, track, ranks, gate, minimum, pass)
    return {id=id, names={CSG=csg, Bunker=bunker}, description=description, track=track,
        ranks=ranks, gate=gate, minimum=minimum or 0, pass=pass, images={CSG="", Bunker=""}}
end
Config.roles = {
    role("crew","Crew","Personnel","Join the general crew. Every player starts here. Your Crew EXP carries over when you change factions and opens the ground and flight roles as you advance.", "crew", {"Crew","Personnel"}),
    role("crew_lead","Admiral","Commanding General","Lead the faction crew. This position opens at Crew mastery. Eligible players can take the available seat for their faction, with the leadership title replacing the usual rank display.",nil,nil,"crew",36000),
    role("recon","Special Reconnaissance","Intelligence Support Activity","Join the intelligence team. This role shares a specialist EXP balance with its counterpart in the other faction. Your displayed rank follows the faction you currently serve.","recon",{"SR","ISA"},nil,nil,"recon"),
    role("pilot","Pilot","Pilot","Join the flight crew. Qualify through Crew EXP or use early access to enter the flight track. From there, your flight rank follows your Pilot EXP in either faction.","pilot",{"Pilot","Pilot"},"crew",5000,"pilot"),
    role("pilot_lead","General of the Air Force","General of the Air Force","Lead the flight team. Reach mastery in the Pilot track to qualify for this seat. Each faction has its own flight leader, so check the slot status before selecting it.",nil,nil,"pilot",36000),
    role("tactics","24th Special Tactics Squadron","24th Special Tactics Squadron","Join the specialist squadron. Both factions share this squadron’s six ranks. Its EXP belongs to the squadron, so your progress here stays separate from your standard Pilot and reconnaissance careers.","tactics",{"SR","SR"},nil,nil,"tactics"),
    role("assault","Marines","Infantryman","Join the ground team. Crew EXP opens this role, and early access is also available when configured. Your Assault EXP carries across factions while each faction uses its own rank titles.","assault",{"Marines","Infantryman"},"crew",2000,"assault"),
    role("assault_lead","Landing Force Commander","Strike Commander","Lead the ground team. This seat opens to players who reach Assault mastery. It uses a fixed leadership title and becomes available when the faction’s current ground leader leaves the role.",nil,nil,"assault",36000),
    role("special","Navy SEALs","Delta Force","Join the faction’s specialist team. A single entitlement opens both faction equivalents. They share specialist EXP, with Navy SEAL ratings on the CSG side and Operator titles on the Bunker side.","special",{"SEAL","Delta"},nil,nil,"special"),
}
return Config

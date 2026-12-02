"""Run with the open-source luau and luau-compile executables on PATH."""
from pathlib import Path
import tempfile, subprocess, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
def source(name): return (root/'Server'/name).read_text()
for p in root.rglob('*.luau'):
    subprocess.run(['luau-compile',str(p)],stdout=subprocess.DEVNULL,check=True)
for model in root.glob('*.rbxmx'):
    folder=root/'Server' if model.stem=='LLODRoleServer' else root
    expected={p.name.split('.')[0]:p.read_text() for p in folder.glob('*.luau')}
    items=ET.parse(model).findall('./Item/Item/Properties')
    assert {i.find('string').text:i.find('ProtectedString').text for i in items}==expected
def module(src): return '(function()\n'+src+'\nend)()'
code='local Config='+module(source('ProgressionConfig.luau'))+'\nlocal Roles='+module(source('RoleConfig.luau'))
code+='\nlocal rank='+module(source('Progression.luau').split('\n',1)[1])
server=source('RoleService.server.luau')
code+='''
local data={exp={crew=0,pilot=0,assault=0,recon=0,tactics=0,special=0}}
local Profiles={get=function() return data end}
local Passes={lookup=function() return {} end}
local changed={FireAllClients=function() end}
'''
code+=server[server.index('local sessions'):server.index('request.OnServerInvoke')]
code+='''
local a,b={Parent=true},{Parent=true}
for _,f in {"Bunker","CSG"} do
    assert(#handle(a,"list",f)==9 and handle(a,"select",f,"crew"))
    for _,r in Roles.roles do
        if r.gate then
            data.exp[r.gate]=r.minimum-1
            assert(not handle(a,"select",f,r.id))
            data.exp[r.gate]=r.minimum
            assert(handle(a,"select",f,r.id))
            if not r.track then assert(not handle(b,"select",f,r.id)) end
            data.exp[r.gate]=0
        elseif r.pass then assert(resolve(a,f,r).action=="UNAVAILABLE") end
    end
end
assert(not handle(a,"select","bad","crew") and not handle(a,"select","CSG","bad"))
for list,names in Config.names do
    local ladder=if #names==15 then Config.standard else Config.premium
    for i,x in ladder do
        local r=rank(list,x)
        assert(r.level==i and r.name==names[i] and r.mastery==(i==#names))
        if i>1 then assert(rank(list,x-1).level==i-1) end
    end
end
data.exp.special=27000
assert(resolve(a,"CSG",Roles.roles[9]).rank.name=="SOCM")
assert(resolve(a,"Bunker",Roles.roles[9]).rank.name=="Operator VI" and data.exp.assault==0)
data=nil
assert(resolve(a,"CSG",Roles.roles[1]).action=="LOADING")
data=false
assert(not handle(a,"select","CSG","crew"))
print("Role and rank checks passed")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/'run.luau'
    p.write_text(code)
    subprocess.run(['luau',str(p)],check=True)

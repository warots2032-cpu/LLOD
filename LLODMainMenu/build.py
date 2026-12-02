"""Build the two Studio folders from their adjacent Luau sources."""
from pathlib import Path
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parent
for folder,name in [(root,'LLODMainMenu'),(root/'Server','LLODRoleServer')]:
    doc=ET.Element('roblox',version='4')
    def item(parent,kind,title):
        obj=ET.SubElement(parent,'Item',{'class':kind,'referent':'RBX'+title})
        props=ET.SubElement(obj,'Properties')
        ET.SubElement(props,'string',name='Name').text=title
        return obj,props
    base,_=item(doc,'Folder',name)
    for path in sorted(folder.glob('*.luau')):
        cls='LocalScript' if '.client.' in path.name else 'Script' if '.server.' in path.name else 'ModuleScript'
        _,props=item(base,cls,path.name.split('.')[0])
        ET.SubElement(props,'ProtectedString',name='Source').text=path.read_text()
    ET.ElementTree(doc).write(root/(name+'.rbxmx'),encoding='utf-8',xml_declaration=True)

#!/usr/bin/env python3
"""
Compila a estrutura src/ do projeto Rojo em um arquivo .rbxlx pronto para abrir no Roblox Studio.
"""

from pathlib import Path
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

ROOT = Path(__file__).parent
SRC = ROOT / "src"
OUT_FILE = ROOT / "ParqueDiversoesTycoon.rbxlx"

ref_counter = 0


def next_ref() -> str:
    global ref_counter
    ref_counter += 1
    return f"RBX{ref_counter:06d}"


def cdata(text: str) -> str:
    # Escape any accidental ]]> inside Luau source
    safe = text.replace("]]>", "]]]]><![CDATA[>")
    return f"<![CDATA[{safe}]]>"


def script_item(class_name: str, name: str, source: str, indent: int = 4) -> str:
    sp = " " * indent
    return (
        f'{sp}<Item class="{class_name}" referent="{next_ref()}">\n'
        f'{sp}  <Properties>\n'
        f'{sp}    <string name="Name">{escape(name)}</string>\n'
        f'{sp}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
        f'{sp}  </Properties>\n'
        f'{sp}</Item>\n'
    )


def build_directory_items(directory: Path, indent: int = 4) -> str:
    chunks: list[str] = []
    for entry in sorted(directory.iterdir()):
        if entry.is_dir():
            sp = " " * indent
            inner = build_directory_items(entry, indent + 2)
            chunks.append(
                f'{sp}<Item class="Folder" referent="{next_ref()}">\n'
                f'{sp}  <Properties>\n'
                f'{sp}    <string name="Name">{escape(entry.name)}</string>\n'
                f'{sp}  </Properties>\n'
                f'{inner}'
                f'{sp}</Item>\n'
            )
        elif entry.suffix == ".luau":
            stem = entry.name
            if stem.endswith(".server.luau"):
                cls = "Script"
                name = stem[: -len(".server.luau")]
            elif stem.endswith(".client.luau"):
                cls = "LocalScript"
                name = stem[: -len(".client.luau")]
            else:
                cls = "ModuleScript"
                name = stem[: -len(".luau")]
            chunks.append(script_item(cls, name, entry.read_text(encoding="utf-8"), indent))
    return "".join(chunks)


def main() -> None:
    rep_shared = build_directory_items(SRC / "ReplicatedStorage", indent=4)
    server_scripts = build_directory_items(SRC / "ServerScriptService", indent=4)
    client_scripts = build_directory_items(SRC / "StarterPlayer" / "StarterPlayerScripts", indent=6)

    xml = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="{next_ref()}">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="FilteringEnabled">true</bool>
    </Properties>
  </Item>
  <Item class="Lighting" referent="{next_ref()}">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="Brightness">2.2</float>
      <float name="ClockTime">14.5</float>
      <bool name="GlobalShadows">true</bool>
    </Properties>
  </Item>
  <Item class="ReplicatedStorage" referent="{next_ref()}">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
{rep_shared}  </Item>
  <Item class="ServerScriptService" referent="{next_ref()}">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
{server_scripts}  </Item>
  <Item class="StarterPlayer" referent="{next_ref()}">
    <Properties>
      <string name="Name">StarterPlayer</string>
    </Properties>
    <Item class="StarterPlayerScripts" referent="{next_ref()}">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
{client_scripts}    </Item>
  </Item>
</roblox>
"""
    # Validate XML well-formedness before saving
    ET.fromstring(xml)
    OUT_FILE.write_text(xml, encoding="utf-8")
    print(f"Gerado com sucesso: {OUT_FILE} ({OUT_FILE.stat().st_size} bytes)")


if __name__ == "__main__":
    main()

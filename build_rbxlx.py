#!/usr/bin/env python3
"""
Compila a estrutura src/ do projeto Rojo em um arquivo .rbxlx pronto para abrir no Roblox Studio,
incluindo iluminação festiva e uma prévia estática (EditorPreview) visível no modo de edição.
"""

import math
from pathlib import Path
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

ROOT = Path(__file__).parent
SRC = ROOT / "src"
OUT_FILE = ROOT / "ParqueDiversoesTycoon.rbxlx"

ref_counter = 0

MAT_NEON = 288
MAT_MARBLE = 784
MAT_CONCRETE = 816
MAT_COBBLESTONE = 848
MAT_GRASS = 1280
MAT_SMOOTH_PLASTIC = 272

SHAPE_BALL = 0
SHAPE_BLOCK = 1
SHAPE_CYLINDER = 2


def next_ref() -> str:
    global ref_counter
    ref_counter += 1
    return f"RBX{ref_counter:06d}"


def cdata(text: str) -> str:
    safe = text.replace("]]>", "]]]]><![CDATA[>")
    return f"<![CDATA[{safe}]]>"


def color_uint8(r: int, g: int, b: int) -> int:
    return 0xFF000000 | (r << 16) | (g << 8) | b


def rot_matrix(rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> tuple[float, ...]:
    rx, ry, rz = math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    # Ry * Rx * Rz (matches standard upright cylinder rotation)
    r00 = cy * cz + sy * sx * sz
    r01 = -cy * sz + sy * sx * cz
    r02 = sy * cx
    r10 = cx * sz
    r11 = cx * cz
    r12 = -sx
    r20 = -sy * cz + cy * sx * sz
    r21 = sy * sz + cy * sx * cz
    r22 = cy * cx
    return (r00, r01, r02, r10, r11, r12, r20, r21, r22)


def part_item(
    name: str,
    size: tuple[float, float, float],
    pos: tuple[float, float, float],
    rgb: tuple[int, int, int],
    material: int = MAT_SMOOTH_PLASTIC,
    shape: int = SHAPE_BLOCK,
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    transparency: float = 0.0,
    cls: str = "Part",
    extra_props: str = "",
    indent: int = 8,
) -> str:
    sp = " " * indent
    r00, r01, r02, r10, r11, r12, r20, r21, r22 = rot_matrix(*rot)
    col = color_uint8(*rgb)
    return (
        f'{sp}<Item class="{cls}" referent="{next_ref()}">\n'
        f'{sp}  <Properties>\n'
        f'{sp}    <string name="Name">{escape(name)}</string>\n'
        f'{sp}    <bool name="Anchored">true</bool>\n'
        f'{sp}    <token name="BottomSurface">0</token>\n'
        f'{sp}    <token name="TopSurface">0</token>\n'
        f'{sp}    <Color3uint8 name="Color3uint8">{col}</Color3uint8>\n'
        f'{sp}    <token name="Material">{material}</token>\n'
        f'{sp}    <token name="shape">{shape}</token>\n'
        f'{sp}    <float name="Transparency">{transparency:.3f}</float>\n'
        f'{sp}    <Vector3 name="size">\n'
        f'{sp}      <X>{size[0]:.3f}</X><Y>{size[1]:.3f}</Y><Z>{size[2]:.3f}</Z>\n'
        f'{sp}    </Vector3>\n'
        f'{sp}    <CoordinateFrame name="CFrame">\n'
        f'{sp}      <X>{pos[0]:.3f}</X><Y>{pos[1]:.3f}</Y><Z>{pos[2]:.3f}</Z>\n'
        f'{sp}      <R00>{r00:.5f}</R00><R01>{r01:.5f}</R01><R02>{r02:.5f}</R02>\n'
        f'{sp}      <R10>{r10:.5f}</R10><R11>{r11:.5f}</R11><R12>{r12:.5f}</R12>\n'
        f'{sp}      <R20>{r20:.5f}</R20><R21>{r21:.5f}</R21><R22>{r22:.5f}</R22>\n'
        f'{sp}    </CoordinateFrame>\n'
        f'{extra_props}'
        f'{sp}  </Properties>\n'
        f'{sp}</Item>\n'
    )


def build_editor_preview() -> str:
    parts: list[str] = []
    # Gramado principal ampliado
    parts.append(part_item("Ground", (660, 2, 660), (0, -1, 0), (88, 177, 82), MAT_GRASS))
    # Praça circular + meio-fio
    parts.append(part_item("PlazaCurb", (1.6, 68, 68), (0, 0.1, 0), (190, 196, 204), MAT_CONCRETE, SHAPE_CYLINDER, (0, 0, 90)))
    parts.append(part_item("CentralPlaza", (2, 64, 64), (0, 0.25, 0), (238, 240, 242), MAT_COBBLESTONE, SHAPE_CYLINDER, (0, 0, 90)))
    # Calçadas principais e avenidas (Z = ±58)
    parts.append(part_item("PathNorthSouth", (18, 0.65, 320), (0, 0.35, 0), (224, 218, 204), MAT_CONCRETE))
    parts.append(part_item("PathEastWest", (320, 0.65, 18), (0, 0.35, 0), (224, 218, 204), MAT_CONCRETE))
    for bz in (-58, 58):
        parts.append(part_item(f"Boulevard_{bz}", (240, 0.65, 16), (0, 0.35, bz), (224, 218, 204), MAT_CONCRETE))
    # Fonte central preview
    parts.append(part_item("FountainBasin", (2.6, 17, 17), (0, 1.6, 0), (220, 224, 232), MAT_MARBLE, SHAPE_CYLINDER, (0, 0, 90)))
    parts.append(part_item("FountainWater", (2.0, 14.2, 14.2), (0, 2.3, 0), (52, 195, 240), MAT_NEON, SHAPE_CYLINDER, (0, 0, 90)))
    parts.append(part_item("FountainColumn", (8.2, 2.8, 2.8), (0, 5.6, 0), (245, 247, 250), MAT_MARBLE, SHAPE_CYLINDER, (0, 0, 90)))

    # 4 terrenos ampliados (150 x 170, mesmas posições de TycoonConfig.PlotTransforms)
    plots = [(-105, -135, 0), (105, -135, 0), (-105, 135, 180), (105, 135, 180)]
    for idx, (px, pz, ry) in enumerate(plots, start=1):
        dir_z = 1 if ry == 0 else -1
        parts.append(part_item(f"PlotBase_{idx}", (150, 2, 170), (px, 0, pz), (108, 192, 98), MAT_GRASS, rot=(0, ry, 0)))
        parts.append(part_item(f"ParkFloor_{idx}", (140, 0.45, 160), (px, 1.1, pz), (232, 226, 212), MAT_COBBLESTONE, rot=(0, ry, 0)))
        sign_z = pz + 76 * dir_z
        parts.append(part_item(f"ArchSign_{idx}", (24, 4.4, 2.4), (px, 15.8, sign_z), (41, 128, 185), rot=(0, ry, 0)))
        parts.append(part_item(f"ArchPillarL_{idx}", (2.4, 14.5, 2.4), (px - 10.5, 8.2, sign_z), (231, 76, 60), rot=(0, ry, 0)))
        parts.append(part_item(f"ArchPillarR_{idx}", (2.4, 14.5, 2.4), (px + 10.5, 8.2, sign_z), (231, 76, 60), rot=(0, ry, 0)))
        conv_z = pz + 16 * dir_z
        parts.append(part_item(f"Conveyor_{idx}", (6, 1.1, 62), (px, 1.8, conv_z), (50, 58, 70), MAT_CONCRETE, rot=(0, ry, 0)))

    inner = "".join(parts)
    spawn = part_item(
        "SpawnLocation",
        (9, 0.6, 9),
        (0, 1.15, 20),
        (46, 204, 113),
        MAT_NEON,
        transparency=0.35,
        cls="SpawnLocation",
        extra_props='        <bool name="Neutral">true</bool>\n        <int name="Duration">0</int>\n',
        indent=4,
    )
    return (
        f'    <Item class="Folder" referent="{next_ref()}">\n'
        f'      <Properties>\n'
        f'        <string name="Name">EditorPreview</string>\n'
        f'      </Properties>\n'
        f'{inner}'
        f'    </Item>\n'
        f'{spawn}'
    )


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
    editor_preview = build_editor_preview()

    xml = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="{next_ref()}">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="FilteringEnabled">true</bool>
    </Properties>
{editor_preview}  </Item>
  <Item class="Lighting" referent="{next_ref()}">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="Brightness">2.4</float>
      <float name="ClockTime">11.5</float>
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
    ET.fromstring(xml)
    OUT_FILE.write_text(xml, encoding="utf-8")
    print(f"Gerado com sucesso: {OUT_FILE} ({OUT_FILE.stat().st_size} bytes)")


if __name__ == "__main__":
    main()

"""Build the Cheat Engine table IHX_VileRandomizer.CT from ct/vile_randomizer.lua.

  python tools/build_ct.py

The table's entries (toggles, hotkey, monitor) are defined here; the logic is in the Lua file.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path
from xml.dom import minidom
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
LUA = ROOT / "ct" / "vile_randomizer.lua"
OUT = ROOT / "IHX_VileRandomizer.CT"
WEAPONS_JS = ROOT / "overlay" / "weapons.js"

EMPTY_AA = "[ENABLE]\n// toggle only; the table's Lua script does the work\n[DISABLE]\n"


def weapon_names() -> dict[str, list[str]]:
    js = WEAPONS_JS.read_text(encoding="utf-8")
    out = {}
    for slot in ("arm", "shoulder", "leg"):
        block = re.search(rf'"{slot}":\s*\[(.*?)\]', js, re.S).group(1)
        out[slot] = re.findall(r'"([^"]*)"', block)
        assert len(out[slot]) == 15, slot
    return out


def entry(id_: int, desc: str, body: str, children: str = "", extra: str = "") -> str:
    kids = f"\n      <CheatEntries>{children}\n      </CheatEntries>" if children else ""
    return f"""
    <CheatEntry>
      <ID>{id_}</ID>
      <Description>"{escape(desc)}"</Description>
      {body}{extra}{kids}
    </CheatEntry>"""


def toggle(id_: int, desc: str, hotkey: tuple[int, ...] | None = None) -> str:
    hk = ""
    if hotkey:
        keys = "".join(f"<Key>{k}</Key>" for k in hotkey)
        hk = f"""
      <Hotkeys>
        <Hotkey>
          <Action>Toggle Activation</Action>
          <Keys>{keys}</Keys>
          <ID>0</ID>
        </Hotkey>
      </Hotkeys>"""
    body = f"""<VariableType>Auto Assembler Script</VariableType>
      <AssemblerScript>{escape(EMPTY_AA)}</AssemblerScript>"""
    return entry(id_, desc, body, extra=hk)


def value(id_: int, desc: str, psp_addr: int, vtype: str, dropdown: list[str] | None = None,
          length: int | None = None, sym: str = "psp_d") -> str:
    # psp_d = RAM base + the version's data shift (registered by the Lua script), so JP
    # addresses work for both versions; HP has its own symbol (another offset in US)
    body = f"""<ShowAsHex>{1 if vtype == 'Array of byte' else 0}</ShowAsHex>
      <ShowAsSigned>0</ShowAsSigned>
      <VariableType>{vtype}</VariableType>"""
    if length:
        body += f"\n      <ByteLength>{length}</ByteLength>"
    body += f"\n      <Address>{sym}+{psp_addr:X}</Address>" if sym != "psp_hp" else "\n      <Address>psp_hp</Address>"
    if dropdown:
        items = "\n".join(f"{i}:{escape(n)}" for i, n in enumerate(dropdown))
        body = f"""<DropDownList DisplayValueAsItem="1">{items}
</DropDownList>
      """ + body
    return entry(id_, desc, body)


def build() -> str:
    w = weapon_names()
    states = ["0:menu", "2:READY", "3:playing", "5:paused", "7:dialogue", "8:dying", "9:cutscene",
              "12:respawn / stage select"]
    monitor = "".join([
        value(11, "Game state", 0x08A271D0, "Byte"),
        value(12, "Arm weapon (live)", 0x08A3267A, "Byte", w["arm"]),
        value(13, "Shoulder weapon (live)", 0x08A3267B, "Byte", w["shoulder"]),
        value(14, "Leg weapon (live)", 0x08A3267C, "Byte", w["leg"]),
        value(15, "HP", 0x08A3262C, "4 Bytes", sym="psp_hp"),
        value(16, "Weapon energy", 0x08A3264C, "Float"),
        value(17, "Weapon energy max", 0x08A32680, "Byte"),
        value(18, "Lives", 0x08A271AB, "Byte"),
        value(19, "Sub-tanks (FF = not owned, 20 = full)", 0x08A271AC, "Array of byte", length=4),
    ])
    # state names as a dropdown on the state entry
    monitor = monitor.replace(
        '<Description>"Game state"</Description>\n      <ShowAsHex>',
        '<Description>"Game state"</Description>\n      <DropDownList DisplayValueAsItem="1">'
        + "\n".join(states) + '\n</DropDownList>\n      <ShowAsHex>', 1)
    group = entry(10, "Monitor (values from the game; needs PPSSPP attached)",
                  "<Options moHideChildren=\"0\"/>\n      <GroupHeader>1</GroupHeader>", monitor)

    entries = (toggle(1, "-- press CTRL-A to start --", hotkey=(17, 65))
               # display order; the Lua script finds records by ID, not by position
               + toggle(5, "X stage music in Vile stages (reads your .iso)")
               + toggle(2, "Refill sub-tanks at stage select")
               + toggle(4, "Give items that need Quick Homesick (at stage select)")
               + toggle(3, "Keep HP full (testing)")
               + group)
    lua = LUA.read_text(encoding="utf-8")
    return f"""<?xml version="1.0" encoding="utf-8"?>
<CheatTable CheatEngineTableVersion="45">
  <CheatEntries>{entries}
  </CheatEntries>
  <LuaScript>{escape(lua)}</LuaScript>
</CheatTable>
"""


def main() -> int:
    table = build()
    minidom.parseString(table.encode("utf-8"))  # well-formed check
    OUT.write_text(table, encoding="utf-8", newline="\r\n")
    print(f"wrote {OUT.relative_to(ROOT)} ({len(table)} chars)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

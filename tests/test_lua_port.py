"""ct/attributes.lua must give the same sets as tools/attributes.py."""
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import attributes as at  # noqa: E402
import build_ct  # noqa: E402

DUMP = r'''
local T = dofile("ct/attributes.lua")
local function hex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
for code = 1, 500 do
  local s, t = T.new(code), {}
  for g = 0, 44 do
    local i = s.info(g)
    t[#t + 1] = ("%s/%d/%s/%.2f/%.1f"):format(i.trait, i.power, table.concat(i.elements, "+"), i.we, i.rate)
  end
  print(hex(s.we), hex(table.concat(s.rows)), hex(s.delay), table.concat(t, ","),
        T.recognized(s.we, s.rows, s.delay))
end
local v = T.vanilla
print(T.recognized(v.we, v.rows, v.delay), T.recognized("\1" .. v.we:sub(2), v.rows, v.delay))
'''


@unittest.skipUnless(shutil.which("lua"), "needs lua")
class LuaPort(unittest.TestCase):
    def test_same_sets_as_python(self):
        p = subprocess.run(["lua", "-"], input=DUMP, cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(p.stderr, "")
        lines = p.stdout.splitlines()
        self.assertEqual(lines[-1].split("\t"), ["true", "false"])
        self.assertEqual(len(lines), 501)
        for code, line in enumerate(lines[:-1], 1):
            s = at.AttributeSet(code)
            info = ",".join("%s/%d/%s/%.2f/%.1f" % (i["trait"], i["power"], "+".join(i["elements"]), i["we"], i["rate"])
                            for i in map(s.info, range(at.WEAPONS)))
            want = [s.we.hex(), b"".join(at.damage_bytes(s.damage)).hex(), s.delay.hex(), info, "true"]
            self.assertEqual(line.split("\t"), want, code)

    def test_vanilla_file_is_up_to_date(self):
        self.assertEqual((ROOT / "ct" / "attr_vanilla.lua").read_text(encoding="utf-8"), build_ct.vanilla_lua())

    def test_built_script_is_self_contained(self):
        self.assertNotIn("dofile(", build_ct.lua_source())


if __name__ == "__main__":
    unittest.main()

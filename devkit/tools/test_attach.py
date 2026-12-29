"""Exercise the XML installer without reading a user's place."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import xml.etree.ElementTree as ET
from attach import attach, copy_place, NAME, VERSION
from build import ROOT, read

ORIGINAL = b"""<roblox version="4">
<Item class="Workspace" referent="RBX00000000000000000000000000000001">
<Item class="Part" referent="Art"><Properties><string name="Name">Scene</string></Properties></Item></Item>
<Item class="ReplicatedStorage"><Properties/></Item>
<Item class="StarterPlayer"><Item class="StarterPlayerScripts"><Properties/></Item></Item>
<Item class="ServerScriptService"><Item class="Script"><Properties>
<string name="Name">Example</string><ProtectedString name="Source"><![CDATA[
print('</Item>') -- camera
]]></ProtectedString></Properties></Item></Item></roblox>"""


class Installer(unittest.TestCase):
    def test_attach(self):
        data = attach(ORIGINAL)
        self.assertIn(b"print('</Item>') -- camera", data)
        root = ET.fromstring(data)
        names = {obj.findtext(NAME) for obj in root.iter("Item")}
        self.assertTrue({"Ward13Kit", "Ward13Client", "Ward13ServerModules", "Ward13Server"} <= names)
        self.assertTrue(names.isdisjoint({"Sample", "Ward13DevKit", "plugin", "Range", "Ward13Benchmark"}))
        scripts = [obj for obj in root.iter("Item") if obj.findtext(NAME) in {"Ward13Client", "Ward13Server"}]
        self.assertEqual(len(scripts), 2)
        for entry in scripts:
            self.assertEqual(entry.findtext("Properties/bool[@name='Disabled']"), "false")
        ids = [obj.get("referent") for obj in root.iter("Item") if obj.get("referent")]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual(data, attach(ORIGINAL))
        self.assertIn(f'version="{VERSION}"', read(ROOT / "plugin/Install.lua"))
        with self.assertRaises(ValueError):
            attach(data)

    def test_invalid_input(self):
        for data in (ORIGINAL.replace(b"StarterPlayerScripts", b"Other"),
                     ORIGINAL.replace(b"Example", b"Ward13Server"),
                     b"<!DOCTYPE roblox>" + ORIGINAL):
            with self.assertRaises(ValueError):
                attach(data)

    def test_paths(self):
        with TemporaryDirectory() as temp:
            p = Path(temp) / "game.rbxlx"
            out = p.with_name("copy.rbxlx")
            p.write_bytes(ORIGINAL)
            with self.assertRaises(FileExistsError):
                copy_place(p, p)
            with self.assertRaises(ValueError):
                copy_place(p, p.with_suffix(".rbxl"))
            copy_place(p, out)
            with self.assertRaises(FileExistsError):
                copy_place(p, out)
            self.assertEqual(out.read_bytes(), attach(ORIGINAL))
            self.assertEqual(p.read_bytes(), ORIGINAL)


if __name__ == "__main__":
    unittest.main()

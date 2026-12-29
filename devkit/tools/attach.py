"""Add the runtime to a new copy of a trusted, locally saved Studio XML place."""
import argparse
import json
from pathlib import Path
import xml.etree.ElementTree as ET
from xml.parsers import expat
from build import ROOT, build, read

VERSION = json.loads(read(ROOT / "package.json"))["version"]
SLOTS = {
    "ReplicatedStorage": {"runtime": "Ward13Kit"},
    "ServerScriptService": {"Ward13ServerModules": "Ward13ServerModules", "Ward13Server": "Ward13Server"},
    "StarterPlayer/StarterPlayerScripts": {"Ward13Client": "Ward13Client"},
}
NAME = "Properties/string[@name='Name']"


def destinations(data):
    """Find real service end tags. Ignore lookalikes in CDATA, comments and nested models."""
    ends, stack = {}, []
    parser = expat.ParserCreate("utf-8")

    def reject(*_):
        raise ValueError("Expected plain Studio XML without a DTD")

    def begin(tag, attrs):
        if not stack and (tag != "roblox" or attrs.get("version") != "4"):
            raise ValueError("Expected Roblox XML version 4")
        stack.append(attrs.get("class", "?") if tag == "Item" else tag)

    def end(tag):
        key = "/".join(stack[1:])
        if tag == "Item" and key in SLOTS:
            pos = parser.CurrentByteIndex
            if key in ends or not data.startswith(b"</Item>", pos):
                raise ValueError("Duplicate or unsupported service structure at " + key)
            ends[key] = pos
        stack.pop()

    parser.StartElementHandler = begin
    parser.EndElementHandler = end
    parser.StartDoctypeDeclHandler = reject
    parser.Parse(data, True)
    if ends.keys() != SLOTS.keys():
        raise ValueError("Missing services. Open and save in Studio first. Check " +
                         ", ".join(sorted(SLOTS.keys() - ends.keys())))
    return ends


def attach(data):
    ends = destinations(data)
    place = ET.fromstring(data)
    plugin = ET.fromstring(build(True)).find("Item")
    templates = {item.findtext(NAME): item for item in plugin.findall("Item")}
    refs = {node.get("referent") for node in place.iter("Item")}
    # Do not reuse unresolved ObjectValue references in the input either.
    refs.update(node.text for node in place.iter("Ref"))
    chunks, counter = {}, 0
    for path, names in SLOTS.items():
        parent = place
        for kind in path.split("/"):
            parent = parent.find("Item[@class='" + kind + "']")
        occupied = {child.findtext(NAME, child.get("class")) for child in parent.findall("Item")}
        pieces = []
        for original, name in names.items():
            if name in occupied:
                raise ValueError(path + "/" + name + " is already in use")
            item = templates[original]
            item.find(NAME).text = name
            disabled = item.find("Properties/bool[@name='Disabled']")
            if disabled is not None:
                disabled.text = "false"
            mark = ET.SubElement(item, "Item", {"class": "StringValue"})
            props = ET.SubElement(mark, "Properties")
            ET.SubElement(props, "string", name="Name").text = "W13KitVersion"
            ET.SubElement(props, "string", name="Value").text = VERSION
            if item.find(".//Ref") is not None:
                raise ValueError("Runtime templates must not depend on instance references")
            for node in item.iter("Item"):
                while True:
                    counter += 1
                    ref = f"RBX{counter:032X}"
                    if ref not in refs:
                        node.set("referent", ref)
                        break
            pieces.append(ET.tostring(item, encoding="utf-8"))
        chunks[ends[path]] = b"".join(pieces)
    # Inserting backwards preserves every byte of the original, including source,
    # shared string tables, external asset references and Studio-specific metadata.
    for index in sorted(chunks, reverse=True):
        data = data[:index] + chunks[index] + data[index:]
    ET.fromstring(data)
    return data


def copy_place(source, output):
    if any(p.suffix.lower() != ".rbxlx" for p in (source, output)):
        raise ValueError("Use two .rbxlx paths. Binary .rbxl places are unsupported.")
    if output.exists():
        raise FileExistsError("Choose a new output path")
    result = attach(source.read_bytes())
    with output.open("xb") as stream:
        stream.write(result)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("input", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    try:
        copy_place(args.input, args.output)
    except (ValueError, OSError, expat.ExpatError, ET.ParseError) as error:
        cli.error(str(error))
    print(f"Created {args.output} with DevKit {VERSION}. Open the copy in Studio and press Play.")

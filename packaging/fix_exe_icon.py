#!/usr/bin/env python3
"""Makes the icon groups of the exported Windows .exe match its icons.

Godot 4.1 sets the icon with rcedit, which replaces the icon images (RT_ICON 1-6)
but adds its own group (RT_GROUP_ICON 0) next to the template's GODOT_ICON group.
Windows reads GODOT_ICON, whose entries still describe Godot's images: sizes and
byte counts that no longer match. This rewrites every entry of every group from
the image it points to, so any group Windows picks shows the new icon.

    packaging/fix_exe_icon.py build/windows/br-6p-launcher.exe

Needs pefile (pip install pefile).
"""
import struct
import sys

import pefile

RT_ICON = 3
RT_GROUP_ICON = 14
# GRPICONDIRENTRY: width, height, colors, reserved, planes, bit count, bytes, id.
ENTRY = struct.Struct("<BBBBHHIH")
HEADER = 6


def describe(data):
    """Width, height and bit count of an icon image (PNG or BMP)."""
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        width, height = struct.unpack(">II", data[16:24])
        return width, height, 32
    width, height, _, bits = struct.unpack("<iiHH", data[4:16])
    return width, height // 2, bits


def main(path):
    pe = pefile.PE(path)
    icons, groups = {}, []
    for kind in pe.DIRECTORY_ENTRY_RESOURCE.entries:
        for entry in kind.directory.entries:
            for lang in entry.directory.entries:
                if kind.id == RT_ICON:
                    icons[entry.id] = pe.get_data(lang.data.struct.OffsetToData, lang.data.struct.Size)
                elif kind.id == RT_GROUP_ICON:
                    groups.append((entry.name or entry.id, lang.data.struct))
    for name, data in groups:
        raw = bytearray(pe.get_data(data.OffsetToData, data.Size))
        count = struct.unpack("<H", raw[4:6])[0]
        for i in range(count):
            at = HEADER + ENTRY.size * i
            *_, icon_id = ENTRY.unpack_from(raw, at)
            width, height, bits = describe(icons[icon_id])
            ENTRY.pack_into(raw, at, width % 256, height % 256, 0, 0, 1, bits, len(icons[icon_id]), icon_id)
        pe.set_bytes_at_rva(data.OffsetToData, bytes(raw))
        print(f"icon group {name}: {count} entries")
    pe.write(path)


if __name__ == "__main__":
    main(sys.argv[1])

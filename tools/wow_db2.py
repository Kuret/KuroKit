"""Reads one of the game's client tables (a .db2 file, format WDC5) into rows.

    rows = wow_db2.rows(game.read(1134579))     # { row ID: [ field, ... ] }

A field is a number, or a list of them for a field that is several. Rows of
varying size are not read (the tables used here have none), and a section
that is encrypted (read as zeros, see casc.py) is left out. A text field is
a number too, unless it is named in `texts` (the fields' places): then it is
the text. Which field is which isn't in the file: see what uses it.

The layout (from the public descriptions of the format):
  a header                          counts and sizes
  a header for each section         where its rows, row IDs and copies are
  for each field                    its size as written (not used here)
  for each field, how it is kept    its bits in a row, and whether those are the number itself, a place
                                    in the list of numbers ("pallet") or kept by row ID ("common")
  the pallet and common lists
  the sections                      rows, strings, row IDs, copies of rows (new ID, the row's ID)
"""
import struct


def rows(data, texts=()):
    assert data[:4] == b"WDC5", data[:4]
    (count, fields, row_size, _strings, _table, _layout, _least, _most, _locale, flags, id_field, all_fields,
     _packed_at, _lookups, storage_size, common_size, pallet_size, sections) = struct.unpack_from(
        "<9IHH7I", data, 136)
    assert not flags & 1, "rows of varying size aren't read"
    pos = 136 + 68
    heads = [struct.unpack_from("<Q8I", data, pos + 40 * i) for i in range(sections)]
    pos += 40 * sections + 4 * all_fields
    assert storage_size == 24 * all_fields
    storage = [struct.unpack_from("<HHIIIII", data, pos + 24 * i) for i in range(all_fields)]
    pos += storage_size
    pallet_at = pos
    pos += pallet_size
    common_at = pos
    pos += common_size

    # Each field's own list: its pallet (4 bytes a number), or its numbers by row ID.
    pallets, commons = {}, {}
    at_pallet, at_common = pallet_at, common_at
    for i, (_, _, extra, kind, _, _, _) in enumerate(storage):
        if kind in (3, 4):
            pallets[i] = struct.unpack_from("<%dI" % (extra // 4), data, at_pallet)
            at_pallet += extra
        elif kind == 2:
            commons[i] = dict(struct.unpack_from("<II", data, at_common + 8 * k) for k in range(extra // 8))
            at_common += extra

    def bits(row, start, size):
        whole = int.from_bytes(row[start // 8:(start + size + 7) // 8 + 1], "little")
        return (whole >> (start % 8)) & ((1 << size) - 1)

    def signed(value, size):
        return value - (1 << size) if value >> (size - 1) else value

    # A text field holds how far on its text is from the field itself, with all the sections' rows laid
    # end to end and their texts after those.
    all_rows = sum(head[2] for head in heads) * row_size
    all_texts = b"".join(data[head[1] + head[2] * row_size:head[1] + head[2] * row_size + head[3]] for head in heads)

    def text_at(where):
        where -= all_rows
        if not 0 <= where < len(all_texts):
            return ""
        return all_texts[where:all_texts.index(b"\0", where)].decode("utf-8", "replace")

    out = {}
    before = 0
    for head in heads:
        key, start, section_rows, _strings, _end, id_size, relations, offsets, copies = head
        if section_rows == 0:
            continue
        if key != 0 and not any(data[start:start + section_rows * row_size]):
            before += section_rows * row_size
            continue
        at_ids = start + section_rows * row_size + _strings
        ids = struct.unpack_from("<%dI" % (id_size // 4), data, at_ids) if id_size else None
        for r in range(section_rows):
            row = data[start + r * row_size:start + (r + 1) * row_size] + b"\0" * 8
            values = []
            for i, (at, size, _, kind, v1, v2, v3) in enumerate(storage):
                if kind == 0:
                    width = 32 if size >= 32 else size
                    n = max(1, size // width)
                    item = [signed(bits(row, at + k * width, width), width) for k in range(n)]
                    values.append(item[0] if n == 1 else item)
                elif kind in (1, 5):
                    value = bits(row, at, size)
                    values.append(signed(value, size) if kind == 5 or v3 & 1 else value)
                elif kind == 2:
                    values.append(None)  # (by row ID: filled in below)
                elif kind == 3:
                    values.append(signed(pallets[i][bits(row, at, size)], 32))
                elif kind == 4:
                    index = bits(row, at, size)
                    values.append([signed(pallets[i][index * v3 + k], 32) for k in range(v3)])
                else:
                    raise AssertionError(kind)
            for i in texts:
                values[i] = text_at(before + r * row_size + storage[i][0] // 8 + values[i])
            row_id = ids[r] if ids else values[id_field]
            for i, (_, _, _, kind, v1, _, _) in enumerate(storage):
                if kind == 2:
                    values[i] = signed(commons[i].get(row_id, v1), 32)
            out[row_id] = values
        before += section_rows * row_size
        at_copies = at_ids + id_size
        for k in range(copies):
            new, old = struct.unpack_from("<II", data, at_copies + 8 * k)
            if old in out:
                out[new] = out[old]
        del relations, offsets
    return out

"""Reads files out of the game's own storage (CASC) by file ID, from the
install on this machine only: nothing is downloaded.

    game = casc.Game("<game folder>")       # the folder with .build.info in it
    data = game.read(208517)        # bytes, or None: not on this machine, or encrypted
    data = game.read(1353545, gaps=True)    # with its encrypted pieces left as zeros (a table whose
                                            # unreleased rows are locked: the rest of it reads)

How the storage is laid out (from the public descriptions of the format):
  .build.info                 the build's key (a table, one row a product)
  Data/config/ab/cd/<key>     the build's configuration: the keys of `encoding` and `root`
  Data/data/NNxxxxxxxx.idx    16 indexes: (the first 9 bytes of a file's stored key) -> archive, offset, size
  Data/data/data.NNN          the archives: at an offset a 30-byte header and the file, packed ("BLTE")
  encoding                    a file's content key -> its stored key
  root                        a file ID -> its content key (per language and flags)
"""
import io
import os
import struct
import zlib


class Game:
    def __init__(self, folder, product=None):
        self.data = os.path.join(folder, "Data")
        rows = io.open(os.path.join(folder, ".build.info"), encoding="utf-8").read().strip().split("\n")
        names = [name.split("!")[0] for name in rows[0].split("|")]
        builds = [dict(zip(names, row.split("|"))) for row in rows[1:]]
        build = [b for b in builds if b.get("Active") == "1" and (not product or b.get("Product") == product)][0]
        self.version = build.get("Version")
        self.config = self._config(build["Build Key"])
        self.index = self._indexes()
        self.archives = {}
        self.encoding = None    # content key -> stored key, read when first needed
        self.root = None        # file ID -> content key

    def _config(self, key):
        path = os.path.join(self.data, "config", key[:2], key[2:4], key)
        out = {}
        for line in io.open(path, encoding="utf-8").read().split("\n"):
            if " = " in line:
                name, value = line.split(" = ", 1)
                out[name] = value.split()
        return out

    def _indexes(self):
        """(first 9 bytes of a stored key) -> (archive, offset, size)."""
        folder = os.path.join(self.data, "data")
        newest = {}
        for name in os.listdir(folder):
            if name.endswith(".idx"):
                bucket = name[:2]
                if bucket not in newest or name > newest[bucket]:
                    newest[bucket] = name
        index = {}
        for name in newest.values():
            d = io.open(os.path.join(folder, name), "rb").read()
            head = struct.unpack_from("<I", d, 0)[0]
            version, _, _, size_bytes, offset_bytes, key_bytes, bits = struct.unpack_from("<HBBBBBB", d, 8)
            assert (version, size_bytes, offset_bytes, key_bytes, bits) == (7, 4, 5, 9, 30), name
            pos = (8 + head + 15) & ~15
            count = struct.unpack_from("<I", d, pos)[0] // 18
            pos += 8
            for _ in range(count):
                key = d[pos:pos + 9]
                high, low = d[pos + 9], struct.unpack_from(">I", d, pos + 10)[0]
                size = struct.unpack_from("<I", d, pos + 14)[0]
                if key not in index:
                    index[key] = ((high << 2) | (low >> 30), low & 0x3fffffff, size)
                pos += 18
        return index

    def _stored(self, ekey, gaps=False):
        """A file by its stored key: unpacked bytes, or None."""
        at = self.index.get(ekey[:9])
        if not at:
            return None
        archive, offset, size = at
        f = self.archives.get(archive)
        if not f:
            f = io.open(os.path.join(self.data, "data", "data.%03d" % archive), "rb")
            self.archives[archive] = f
        f.seek(offset + 30)
        return unpack(f.read(size - 30), gaps)

    def _encoding(self):
        ekey = bytes.fromhex(self.config["encoding"][1])
        d = self._stored(ekey)
        assert d and d[:2] == b"EN", "the encoding file isn't on this machine"
        _, ckey_size, ekey_size, page_kb, _, pages, _, _, spec_size = struct.unpack_from(">BBBHHIIBI", d, 2)
        assert ckey_size == 16 and ekey_size == 16
        pos = 22 + spec_size + pages * 32
        page = page_kb * 1024
        table = {}
        for p in range(pages):
            at = pos + p * page
            end = at + page
            while at + 22 <= end:
                count = d[at]
                if count == 0:
                    break
                table[d[at + 6:at + 22]] = d[at + 22:at + 38]
                at += 22 + 16 * count
        self.encoding = table

    def content(self, ckey, gaps=False):
        """A file by its content key: bytes, or None."""
        if self.encoding is None:
            self._encoding()
        ekey = self.encoding.get(ckey)
        return self._stored(ekey, gaps) if ekey else None

    def _root(self):
        d = self.content(bytes.fromhex(self.config["root"][0]))
        assert d, "the root file isn't on this machine"
        assert d[:4] == b"TSFM", d[:4]
        # Newer roots say how long their header is and which version they are; older ones start with the counts.
        first, second = struct.unpack_from("<II", d, 4)
        if first < 100:
            pos, version = first, second
        else:
            pos, version = 12, 1
        table = {}
        while pos < len(d):
            if version >= 2:
                count, locale, flags1, flags2, flags3 = struct.unpack_from("<IIIIB", d, pos)
                pos += 17
                flags = flags1 | flags2 | (flags3 << 17)
            else:
                count, flags, locale = struct.unpack_from("<III", d, pos)
                pos += 12
            deltas = struct.unpack_from("<%di" % count, d, pos)
            pos += 4 * count
            keys = pos
            pos += 16 * count
            if not flags & 0x10000000:
                pos += 8 * count  # (the files' name hashes)
            file_id = -1
            for i in range(count):
                file_id += deltas[i] + 1
                # (several rows can hold one file, per language and per kind of content: those for enUS or
                # every language count, in the root's order; the first of them stored here is read)
                if locale & 0x2 or locale == 0xffffffff:
                    key = d[keys + 16 * i:keys + 16 * i + 16]
                    known = table.get(file_id)
                    if known is None:
                        table[file_id] = key
                    elif isinstance(known, bytes):
                        if known != key:
                            table[file_id] = [known, key]
                    elif key not in known:
                        known.append(key)
        self.root = table

    def read(self, file_id, gaps=False):
        if self.root is None:
            self._root()
        ckey = self.root.get(file_id)
        if isinstance(ckey, list):
            for key in ckey:
                data = self.content(key, gaps)
                if data is not None:
                    return data
            return None
        return self.content(ckey, gaps) if ckey else None


def unpack(d, gaps=False):
    """A packed ("BLTE") file's bytes, or None when a piece of it is encrypted (with `gaps`: that piece as
    zeros, when the file says how long it is)."""
    if d[:4] != b"BLTE":
        return None
    head = struct.unpack_from(">I", d, 4)[0]
    if head == 0:
        pieces = [(len(d) - 8, 8, None)]
    else:
        count = struct.unpack_from(">I", d, 8)[0] & 0xffffff
        pieces, at = [], head
        for i in range(count):
            size, whole = struct.unpack_from(">II", d, 12 + 24 * i)
            pieces.append((size, at, whole))
            at += size
    out = []
    for size, at, whole in pieces:
        kind, body = d[at:at + 1], d[at + 1:at + size]
        if kind == b"N":
            out.append(body)
        elif kind == b"Z":
            out.append(zlib.decompress(body))
        elif gaps and whole is not None:
            out.append(b"\0" * whole)
        else:
            return None
    return b"".join(out)

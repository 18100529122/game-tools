# -*- coding: utf-8 -*-
"""Two Point Museum save file (tpml) parser/editor library.

Container layout (verified):
  0x00  magic b'tpml'
  0x04  u32 format version (=2)
  0x08  u32 size of section 1 (plain msgpack, game metadata)
  0x0C  u32 unknown (=0)
  0x10  u32 compressed size of section 2 (LZ4 block)
  0x14  u32 uncompressed size of section 2
  0x18  section 1 (raw msgpack)
  ...   section 2 (LZ4-compressed msgpack, main level data)

MessagePack variant: keys may be arbitrary msgpack values; 0xC1 is used as a
marker; multibyte lengths are big-endian (standard).

Representation:
  map   -> MPMap(list of [key, value] pairs)
  array -> MPList(list)
  bin   -> MPBin(bytes)
  ext   -> MPExt(type, bytes)
  0xC1  -> MPC1
"""
import struct
import os
from lz4_codec import compress as lz4_compress, decompress as lz4_decompress

MAGIC = b'tpml'


class Node:
    __slots__ = ()
    def __repr__(self):
        return f'{type(self).__name__}({self})'


class MPMap(Node):
    __slots__ = ('pairs',)
    def __init__(self, pairs): self.pairs = pairs
    def __str__(self):
        return '{' + ', '.join(f'{k!r}: {v!r}' for k, v in self.pairs) + '}'
    def __len__(self): return len(self.pairs)
    def get(self, key, default=None):
        for k, v in self.pairs:
            if k == key: return v
        return default
    def set(self, key, value):
        for i, (k, v) in enumerate(self.pairs):
            if k == key:
                self.pairs[i][1] = value
                return
        self.pairs.append([key, value])


class MPList(Node):
    __slots__ = ('items',)
    def __init__(self, items): self.items = items
    def __str__(self): return '[' + ', '.join(repr(x) for x in self.items) + ']'
    def __len__(self): return len(self.items)
    def __getitem__(self, i): return self.items[i]


class MPBin(Node):
    __slots__ = ('data',)
    def __init__(self, data): self.data = data
    def __str__(self): return f'bin({len(self.data)})'


class MPExt(Node):
    __slots__ = ('type', 'data')
    def __init__(self, type_, data): self.type = type_; self.data = data
    def __str__(self): return f'ext(t={self.type}, {self.data.hex()})'


class MPC1(Node):
    __slots__ = ()
    def __str__(self): return 'C1'


class MPFloat32(float):
    __slots__ = ()


class MPFloat64(float):
    __slots__ = ()


class Reader:
    def __init__(self, buf, pos=0):
        self.b = buf
        self.i = pos

    def _take(self, n):
        if self.i + n > len(self.b):
            raise ValueError(f'EOF: need {n} at {self.i}')
        s = self.b[self.i:self.i + n]
        self.i += n
        return s

    def u8(self): return self._take(1)[0]
    def u16(self): return struct.unpack('>H', self._take(2))[0]
    def u32(self): return struct.unpack('>I', self._take(4))[0]
    def u64(self): return struct.unpack('>Q', self._take(8))[0]

    def value(self, depth=0):
        if depth > 500:
            raise ValueError('depth exceeded')
        c = self.u8()
        if c <= 0x7f: return c
        if c >= 0xe0: return c - 256
        if 0x80 <= c <= 0x8f:
            return MPMap([[self.value(depth+1), self.value(depth+1)] for _ in range(c & 15)])
        if 0x90 <= c <= 0x9f:
            return MPList([self.value(depth+1) for _ in range(c & 15)])
        if 0xa0 <= c <= 0xbf:
            return self._take(c & 31).decode('utf-8', 'replace')
        if c == 0xc0: return None
        if c == 0xc1: return MPC1()
        if c == 0xc2: return False
        if c == 0xc3: return True
        if c == 0xc4: return MPBin(self._take(self.u8()))
        if c == 0xc5: return MPBin(self._take(self.u16()))
        if c == 0xc6: return MPBin(self._take(self.u32()))
        if c == 0xc7: t = self.u8(); return MPExt(t, self._take(self.u8()))
        if c == 0xc8: t = self.u8(); return MPExt(t, self._take(self.u16()))
        if c == 0xc9: t = self.u8(); return MPExt(t, self._take(self.u32()))
        if c == 0xca: return MPFloat32(struct.unpack('>f', self._take(4))[0])
        if c == 0xcb: return MPFloat64(struct.unpack('>d', self._take(8))[0])
        if c == 0xcc: return self.u8()
        if c == 0xcd: return self.u16()
        if c == 0xce: return self.u32()
        if c == 0xcf: return self.u64()
        if c == 0xd0:
            v = self.u8(); return v - 256 if v >= 128 else v
        if c == 0xd1:
            v = self.u16(); return v - 65536 if v >= 32768 else v
        if c == 0xd2:
            v = self.u32(); return v - 2**32 if v >= 2**31 else v
        if c == 0xd3:
            v = self.u64(); return v - 2**64 if v >= 2**63 else v
        if 0xd4 <= c <= 0xd8:
            n = 1 << (c - 0xd4)
            t = self.u8()
            return MPExt(t, self._take(n))
        if c == 0xd9: return self._take(self.u8()).decode('utf-8', 'replace')
        if c == 0xda: return self._take(self.u16()).decode('utf-8', 'replace')
        if c == 0xdb: return self._take(self.u32()).decode('utf-8', 'replace')
        if c == 0xdc: return MPList([self.value(depth+1) for _ in range(self.u16())])
        if c == 0xdd: return MPList([self.value(depth+1) for _ in range(self.u32())])
        if c == 0xde:
            n = self.u16()
            return MPMap([[self.value(depth+1), self.value(depth+1)] for _ in range(n)])
        if c == 0xdf:
            n = self.u32()
            return MPMap([[self.value(depth+1), self.value(depth+1)] for _ in range(n)])
        raise ValueError(f'unknown code {c:02x} at {self.i - 1}')


def _enc_str(s, out):
    b = s.encode('utf-8')
    n = len(b)
    if n < 32:
        out.append(0xa0 | n)
    elif n < 256:
        out.append(0xd9); out.append(n)
    elif n < 65536:
        out.append(0xda); out += struct.pack('>H', n)
    else:
        out.append(0xdb); out += struct.pack('>I', n)
    out += b


def encode(obj, out=None):
    if out is None:
        out = bytearray()
    if obj is None: out.append(0xc0)
    elif obj is True: out.append(0xc3)
    elif obj is False: out.append(0xc2)
    elif isinstance(obj, MPC1): out.append(0xc1)
    elif isinstance(obj, str): _enc_str(obj, out)
    elif isinstance(obj, int):
        if 0 <= obj < 128: out.append(obj)
        elif -32 <= obj < 0: out += struct.pack('b', obj)
        elif 0 <= obj < 256: out.append(0xcc); out.append(obj)
        elif 0 <= obj < 65536: out.append(0xcd); out += struct.pack('>H', obj)
        elif 0 <= obj < 2**32: out.append(0xce); out += struct.pack('>I', obj)
        elif 0 <= obj < 2**64: out.append(0xcf); out += struct.pack('>Q', obj)
        elif -128 <= obj < 0: out.append(0xd0); out += struct.pack('b', obj)
        elif -32768 <= obj < 0: out.append(0xd1); out += struct.pack('>h', obj)
        elif -2**31 <= obj < 0: out.append(0xd2); out += struct.pack('>i', obj)
        else: out.append(0xd3); out += struct.pack('>q', obj)
    elif isinstance(obj, float):
        if isinstance(obj, MPFloat32):
            out.append(0xca); out += struct.pack('>f', obj)
        elif isinstance(obj, MPFloat64):
            out.append(0xcb); out += struct.pack('>d', obj)
        else:
            f32 = struct.pack('>f', obj)
            if struct.unpack('>f', f32)[0] == obj:
                out.append(0xca); out += f32
            else:
                out.append(0xcb); out += struct.pack('>d', obj)
    elif isinstance(obj, MPBin):
        d = obj.data; n = len(d)
        if n < 256: out.append(0xc4); out.append(n)
        elif n < 65536: out.append(0xc5); out += struct.pack('>H', n)
        else: out.append(0xc6); out += struct.pack('>I', n)
        out += d
    elif isinstance(obj, MPExt):
        d = obj.data; n = len(d); t = obj.type
        fixed = {1: 0xd4, 2: 0xd5, 4: 0xd6, 8: 0xd7, 16: 0xd8}
        if n in fixed:
            out.append(fixed[n]); out.append(t); out += d
        elif n < 256:
            out.append(0xc7); out.append(n); out.append(t); out += d
        elif n < 65536:
            out.append(0xc8); out += struct.pack('>H', n); out.append(t); out += d
        else:
            out.append(0xc9); out += struct.pack('>I', n); out.append(t); out += d
    elif isinstance(obj, MPList):
        n = len(obj.items)
        if n < 16: out.append(0x90 | n)
        elif n < 65536: out.append(0xdc); out += struct.pack('>H', n)
        else: out.append(0xdd); out += struct.pack('>I', n)
        for x in obj.items: encode(x, out)
    elif isinstance(obj, MPMap):
        n = len(obj.pairs)
        if n < 16: out.append(0x80 | n)
        elif n < 65536: out.append(0xde); out += struct.pack('>H', n)
        else: out.append(0xdf); out += struct.pack('>I', n)
        for k, v in obj.pairs:
            encode(k, out)
            encode(v, out)
    else:
        raise TypeError(f'cannot encode {type(obj)}')
    return out


def encode_bytes(obj):
    return bytes(encode(obj))


def _lz4dec(src, usize):
    return lz4_decompress(src, usize)


class Save:
    """A parsed TPM level save."""

    def __init__(self, path):
        self.path = path if isinstance(path, str) else '<memory>'
        self.raw = path if isinstance(path, (bytes, bytearray)) else open(path, 'rb').read()
        if self.raw[:4] != MAGIC:
            raise ValueError('not a tpml save')
        (self.version, self.s1_size, self.field_c, self.s2_csize, self.s2_usize) = \
            struct.unpack_from('<IIIII', self.raw, 4)
        self.s1_off = 24
        self.s2_off = 24 + self.s1_size
        r1 = Reader(self.raw, self.s1_off)
        self.meta = r1.value()
        self.s1_end = r1.i
        if self.s1_end - self.s1_off != self.s1_size:
            raise ValueError('section 1 size mismatch')
        self.payload = _lz4dec(self.raw[self.s2_off:self.s2_off + self.s2_csize], self.s2_usize)
        r2 = Reader(self.payload, 0)
        self.root = r2.value()
        self.payload_end = r2.i
        if self.payload_end != self.s2_usize:
            raise ValueError('section 2 size mismatch')

    def verify_original(self):
        """True if re-encoding the untouched tree reproduces the original bytes."""
        s1 = encode_bytes(self.meta)
        ok1 = s1 == self.raw[self.s1_off:self.s1_end]
        s2 = encode_bytes(self.root)
        ok2 = s2 == self.payload
        return ok1 and ok2

    def serialize(self):
        """Return full save bytes after edits."""
        s1 = encode_bytes(self.meta)
        s2raw = encode_bytes(self.root)
        s2 = lz4_compress(s2raw)
        head = bytearray()
        head += MAGIC
        head += struct.pack('<IIIII', self.version, len(s1), self.field_c, len(s2), len(s2raw))
        return bytes(head) + s1 + s2

    def save_to(self, path):
        data = self.serialize()
        with open(path, 'wb') as f:
            f.write(data)
        return len(data)

    # ---------- level helpers ----------

    def _wrapped_list(self, key):
        """Lists in the level data are stored as [version:int, count:int, items:MPList]."""
        v = self.root.get(key)
        if isinstance(v, MPList) and len(v.items) == 3 and isinstance(v.items[2], MPList):
            return v.items[2]
        return None

    @property
    def characters(self):
        return self._wrapped_list('Characters')

    @property
    def staff(self):
        return self._wrapped_list('Staff')

    def staff_list(self):
        """Merge Characters + Staff into employee dicts."""
        chars = {}
        if self.characters:
            for c in self.characters.items:
                cid = c.get('ID')
                chars[cid] = c
        out = []
        if self.staff:
            for s in self.staff.items:
                cid = s.get('ID')
                ch = chars.get(cid)
                out.append({
                    'staff': s,
                    'char': ch,
                    'id': cid,
                    'rank': s.get('Rank'),
                    'salary': s.get('Salary'),
                    'desired_salary': s.get('DesiredSalary'),
                    'job_id': s.get('JobID'),
                })
        return out

    def traits_of(self, char):
        """Return the MPList holding trait ids for a character node."""
        t = char.get('TraitsDefinitionAssetIDs')
        if isinstance(t, MPList) and len(t.items) == 3 and isinstance(t.items[2], MPList):
            return t.items[2]
        return None


ROLE_NAMES = {0: '保安', 1: '勤杂工', 2: '助理', 3: '专家'}


def guess_role(save, entry, job_map=None):
    """Best-effort role classification for display."""
    ch = entry.get('char')
    if ch is None:
        return '?'
    nm = ch.get('CharacterName')
    if isinstance(nm, MPMap):
        fn = str(nm.get('FirstNameTerm', ''))
        if 'Expert' in fn:
            return '专家'
        for k, role in (('Assistant', '助理'), ('Janitor', '勤杂工'), ('Security', '保安'), ('Cleaner', '勤杂工')):
            if k in fn:
                return role
    return '?'


def trait_id_list(save, entry):
    ch = entry['char']
    if ch is None:
        return []
    tl = save.traits_of(ch)
    if tl is None:
        return []
    return list(tl.items)

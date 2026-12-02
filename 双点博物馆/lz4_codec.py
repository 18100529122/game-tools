# -*- coding: utf-8 -*-
"""Pure-python LZ4 block codec (compatible with liblz4 single block format)."""
import struct

MAX_INPUT = 0x7E000000
MINMATCH = 4
MFLIMIT = 12
LASTLITERALS = 5


def decompress(src, uncompressed_size):
    dst = bytearray()
    i = 0
    n = len(src)
    while i < n and len(dst) < uncompressed_size:
        tok = src[i]; i += 1
        ll = tok >> 4
        if ll == 15:
            while True:
                b = src[i]; i += 1; ll += b
                if b != 255: break
        dst += src[i:i+ll]; i += ll
        if i >= n or len(dst) >= uncompressed_size:
            break
        off = src[i] | (src[i+1] << 8); i += 2
        ml = tok & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1; ml += b
                if b != 255: break
        ml += 4
        s = len(dst) - off
        if off == 0 or off > len(dst):
            raise ValueError(f'corrupt lz4: offset {off} at {i}')
        if off >= ml:
            dst += dst[s:s+ml]
        else:
            for j in range(ml):
                dst.append(dst[s+j])
    return bytes(dst)


def compress(src):
    """Greedy hash-table LZ4 block compressor (valid LZ4 block output)."""
    n = len(src)
    out = bytearray()
    if n == 0:
        out.append(0)
        return bytes(out)
    mv = memoryview(src)
    HASH_LOG = 16
    table = {}
    pos = 0
    anchor = 0
    mflimit = n - MFLIMIT
    while pos < mflimit:
        seq = mv[pos:pos+4]
        h = (int.from_bytes(seq, 'little') * 2654435761 >> 16) & (HASH_LOG - 1 if False else (1 << HASH_LOG) - 1)
        cand = table.get(h)
        table[h] = pos
        if cand is None or pos - cand >= 65536 or mv[cand:cand+4] != seq:
            pos += 1
            continue
        # extend
        mlen = MINMATCH
        maxm = n - pos
        while mlen < maxm and mv[cand+mlen] == mv[pos+mlen]:
            mlen += 1
        # emit token + literals + match
        litlen = pos - anchor
        off = pos - cand
        ml_code = mlen - MINMATCH
        # token
        tok = bytearray()
        if litlen < 15:
            tok.append(litlen << 4)
        else:
            tok.append(0xF0)
        if ml_code < 15:
            tok[0] |= ml_code
            out += tok
            if litlen >= 15:
                r = litlen - 15
                while r >= 255:
                    out.append(255); r -= 255
                out.append(r)
            out += src[anchor:pos]
            out.append(off & 0xFF)
            out.append((off >> 8) & 0xFF)
        else:
            tok[0] |= 0x0F
            out += tok
            if litlen >= 15:
                r = litlen - 15
                while r >= 255:
                    out.append(255); r -= 255
                out.append(r)
            out += src[anchor:pos]
            out.append(off & 0xFF)
            out.append((off >> 8) & 0xFF)
            r = ml_code - 15
            while r >= 255:
                out.append(255); r -= 255
            out.append(r)
        # register positions inside match for better matches later
        np_ = pos + mlen
        step = 1
        q = pos + 1
        while q < np_ - 3 and q < mflimit:
            s2 = int.from_bytes(mv[q:q+4], 'little')
            h2 = (s2 * 2654435761 >> 16) & ((1 << HASH_LOG) - 1)
            table[h2] = q
            q += 1
        pos = np_
        anchor = pos
    # last literals (no match)
    litlen = n - anchor
    if litlen < 15:
        out.append(litlen << 4)
    else:
        out.append(0xF0)
        r = litlen - 15
        while r >= 255:
            out.append(255); r -= 255
        out.append(r)
    out += src[anchor:n]
    return bytes(out)


if __name__ == '__main__':
    import os, sys, random
    sys.path.insert(0, os.path.dirname(__file__))
    data = open(r'存档\Slot1\1002.sav', 'rb').read()
    # test on the msgpack payload
    raw = open('sec2.bin', 'rb').read() if os.path.exists('sec2.bin') else data[:100000]
    c = compress(raw)
    d = decompress(c, len(raw))
    print('raw', len(raw), 'compressed', len(c), 'ratio', f'{len(c)/len(raw):.3f}', 'roundtrip', d == raw)
    random.seed(1)
    blob = bytes(random.randrange(256) for _ in range(3000))
    c2 = compress(blob)
    print('random roundtrip', decompress(c2, len(blob)) == blob)
    small = b'A' * 100 + b'B' * 50 + b'A' * 100
    print('small roundtrip', decompress(compress(small), len(small)) == small)

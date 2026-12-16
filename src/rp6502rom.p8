; The ROM file of a Picocomputer 6502 (output_format = rp6502): name.rp6502, which
; the machine and its emulator load.  It is text lines with binary data between them
; (the SDK's chapter "ROM File Format"):
;
;   #!RP6502                    the first line of every ROM file
;   #>len crc                   the group of memory chunks: len bytes follow, with this CRC-32
;   addr len crc                a chunk: len bytes (1024 at most) for that address
;   ...                         its bytes
;   #>len crc name              a named asset: a file the program opens as "ROM:name"
;   ...                         its bytes
;
; Numbers are written as $hex, lines end in CR LF as the SDK's own tool writes them, and
; a CRC-32 is zlib's.  The program's bytes are followed by a chunk of two for the reset
; vector at $FFFC, without which the machine does not start the ROM.

%import buf
%import mem

rp6502rom {
    %option ignore_unused

    const long CHUNK = 1024

    ; CRC-32 as zlib and PNG have it (the reflected polynomial $EDB88320), a bit at a time
    sub crc32(^^ubyte data, long count) -> long {
        long crc = $ffffffff
        long k
        for k in 0 to count - 1 {
            crc ^= data[k] as long
            repeat 8 {
                if crc & 1 != 0
                    crc = ((crc >> 1) & $7fffffff) ^ $edb88320
                else
                    crc = (crc >> 1) & $7fffffff
            }
        }
        return crc ^ $ffffffff
    }

    ; "$" and that many hex digits
    sub hex(^^buf.Buf b, long value, ubyte digits) {
        buf.add_byte(b, '$')
        while digits != 0 {
            digits--
            buf.add_byte(b, buf.hex_digit(((value >> (digits * 4)) & 15) as ubyte))
        }
    }

    sub line_end(^^buf.Buf b) {
        buf.add_byte(b, 13)
        buf.add_byte(b, 10)
    }

    ; a run of bytes for an address, in chunks
    sub chunks(^^buf.Buf b, long address, ^^ubyte data, long count) {
        long done = 0
        while done < count {
            long piece = count - done
            if piece > CHUNK
                piece = CHUNK
            hex(b, address + done, 4)
            buf.add_byte(b, ' ')
            hex(b, piece, 3)
            buf.add_byte(b, ' ')
            hex(b, crc32(data + done, piece), 8)
            line_end(b)
            buf.add_bytes(b, data + done, piece)
            done += piece
        }
    }

    ; The whole file: the program's bytes at load, started at start.
    sub make(^^ubyte program, long size, long load, long start) -> ^^buf.Buf {
        ^^buf.Buf group = buf.new(size + size / 32 + 256)
        chunks(group, load, program, size)
        ubyte[2] vector
        vector[0] = (start & 255) as ubyte
        vector[1] = ((start >> 8) & 255) as ubyte
        chunks(group, $fffc, &vector, 2)
        ^^buf.Buf file = buf.new(group.len + 64)
        buf.add_str(file, "#!RP6502")
        line_end(file)
        buf.add_str(file, "#>")
        hex(file, group.len, 8)
        buf.add_byte(file, ' ')
        hex(file, crc32(group.data, group.len), 8)
        line_end(file)
        buf.add_bytes(file, group.data, group.len)
        return file
    }
}

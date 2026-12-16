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
            if address + done > $ffff
                hex(b, address + done, 5)       ; (XRAM)
            else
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

    ; What goes into the ROM beside the program (-asset): a file at an address, which
    ; the machine loads before the program starts (into XRAM from $10000, or into the
    ; program's own memory), or a file under a name, which the program opens as
    ; "ROM:name".
    const ubyte EXTRAS = 64
    pointer[EXTRAS] extra_name          ; 0: it has an address
    long[EXTRAS] extra_address
    pointer[EXTRAS] extra_data
    long[EXTRAS] extra_size
    ubyte extras = 0

    sub add(^^ubyte name, long address, ^^ubyte data, long size) -> bool {
        if extras == EXTRAS
            return false
        extra_name[extras] = name
        extra_address[extras] = address
        extra_data[extras] = data
        extra_size[extras] = size
        extras++
        return true
    }

    ; The whole file: the program's bytes at load, started at start.
    sub make(^^ubyte program, long size, long load, long start) -> ^^buf.Buf {
        long room = size + size / 32 + 256
        ubyte k
        if extras != 0 {
            for k in 0 to extras - 1
                room += extra_size[k] + extra_size[k] / 32 + 300
        }
        ^^buf.Buf group = buf.new(room)
        chunks(group, load, program, size)
        if extras != 0 {
            for k in 0 to extras - 1 {
                if extra_name[k] == 0
                    chunks(group, extra_address[k], extra_data[k], extra_size[k])
            }
        }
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
        if extras != 0 {
            for k in 0 to extras - 1 {
                if extra_name[k] != 0 {
                    buf.reserve(file, extra_size[k] + 300)
                    buf.add_str(file, "#>")
                    hex(file, extra_size[k], 8)
                    buf.add_byte(file, ' ')
                    hex(file, crc32(extra_data[k], extra_size[k]), 8)
                    buf.add_byte(file, ' ')
                    buf.add_str(file, extra_name[k])
                    line_end(file)
                    buf.add_bytes(file, extra_data[k], extra_size[k])
                }
            }
        }
        return file
    }
}

#!/usr/bin/env python3
"""Which zero page locations does 6502 ROM code reach from given entry points?

zptrace.py ADDR=FILE [ADDR=FILE ...] -- entry [entry ...]

Follows the code from each entry (hex address, or @hhhh for the address stored at hhhh
in the ROM) through branches, jumps and calls, and lists every zero page operand with
how it is used (read only, or written), and where the trace could not follow: indirect
jumps, and code outside the ROMs given.  A pointer used as (zp),y or (zp,x) counts for
both of its bytes.  --where after the entries adds the first place each location is used.
"""
import sys

# mnemonic, mode for the NMOS 6502's documented instructions
M = {}
def add(mn, table):
    for op, mode in table.items():
        M[op] = (mn, mode)
add('ora', {0x09:'imm',0x05:'zp',0x15:'zpx',0x0d:'abs',0x1d:'abx',0x19:'aby',0x01:'izx',0x11:'izy'})
add('and', {0x29:'imm',0x25:'zp',0x35:'zpx',0x2d:'abs',0x3d:'abx',0x39:'aby',0x21:'izx',0x31:'izy'})
add('eor', {0x49:'imm',0x45:'zp',0x55:'zpx',0x4d:'abs',0x5d:'abx',0x59:'aby',0x41:'izx',0x51:'izy'})
add('adc', {0x69:'imm',0x65:'zp',0x75:'zpx',0x6d:'abs',0x7d:'abx',0x79:'aby',0x61:'izx',0x71:'izy'})
add('sta', {0x85:'zp',0x95:'zpx',0x8d:'abs',0x9d:'abx',0x99:'aby',0x81:'izx',0x91:'izy'})
add('lda', {0xa9:'imm',0xa5:'zp',0xb5:'zpx',0xad:'abs',0xbd:'abx',0xb9:'aby',0xa1:'izx',0xb1:'izy'})
add('cmp', {0xc9:'imm',0xc5:'zp',0xd5:'zpx',0xcd:'abs',0xdd:'abx',0xd9:'aby',0xc1:'izx',0xd1:'izy'})
add('sbc', {0xe9:'imm',0xe5:'zp',0xf5:'zpx',0xed:'abs',0xfd:'abx',0xf9:'aby',0xe1:'izx',0xf1:'izy'})
add('asl', {0x0a:'acc',0x06:'zp',0x16:'zpx',0x0e:'abs',0x1e:'abx'})
add('rol', {0x2a:'acc',0x26:'zp',0x36:'zpx',0x2e:'abs',0x3e:'abx'})
add('lsr', {0x4a:'acc',0x46:'zp',0x56:'zpx',0x4e:'abs',0x5e:'abx'})
add('ror', {0x6a:'acc',0x66:'zp',0x76:'zpx',0x6e:'abs',0x7e:'abx'})
add('stx', {0x86:'zp',0x96:'zpy',0x8e:'abs'})
add('ldx', {0xa2:'imm',0xa6:'zp',0xb6:'zpy',0xae:'abs',0xbe:'aby'})
add('dec', {0xc6:'zp',0xd6:'zpx',0xce:'abs',0xde:'abx'})
add('inc', {0xe6:'zp',0xf6:'zpx',0xee:'abs',0xfe:'abx'})
add('bit', {0x24:'zp',0x2c:'abs'})
add('sty', {0x84:'zp',0x94:'zpx',0x8c:'abs'})
add('ldy', {0xa0:'imm',0xa4:'zp',0xb4:'zpx',0xac:'abs',0xbc:'abx'})
add('cpy', {0xc0:'imm',0xc4:'zp',0xcc:'abs'})
add('cpx', {0xe0:'imm',0xe4:'zp',0xec:'abs'})
for op, mn in {0x10:'bpl',0x30:'bmi',0x50:'bvc',0x70:'bvs',0x90:'bcc',0xb0:'bcs',0xd0:'bne',0xf0:'beq'}.items():
    M[op] = (mn, 'rel')
for op, mn in {0x00:'brk',0x08:'php',0x18:'clc',0x28:'plp',0x38:'sec',0x40:'rti',0x48:'pha',0x58:'cli',
               0x60:'rts',0x68:'pla',0x78:'sei',0x88:'dey',0x8a:'txa',0x98:'tya',0x9a:'txs',0xa8:'tay',
               0xaa:'tax',0xb8:'clv',0xba:'tsx',0xc8:'iny',0xca:'dex',0xd8:'cld',0xe8:'inx',0xea:'nop',
               0xf8:'sed'}.items():
    M[op] = (mn, 'imp')
M[0x4c] = ('jmp', 'abs'); M[0x6c] = ('jmp', 'ind'); M[0x20] = ('jsr', 'abs')

LEN = {'imm':2,'zp':2,'zpx':2,'zpy':2,'izx':2,'izy':2,'rel':2,'abs':3,'abx':3,'aby':3,'ind':3,'acc':1,'imp':1}
WRITES = {'sta','stx','sty'}
BOTH = {'asl','rol','lsr','ror','inc','dec'}


def main():
    sep = sys.argv.index('--')
    mem = {}
    for spec in sys.argv[1:sep]:
        addr, name = spec.split('=', 1)
        base = int(addr, 16)
        for i, b in enumerate(open(name, 'rb').read()):
            mem[base + i] = b
    entries = []
    for e in sys.argv[sep + 1:]:
        if e.startswith("--"):
            continue
        if e.startswith('@'):
            a = int(e[1:], 16)
            entries.append(mem[a] | (mem[a + 1] << 8))
        else:
            entries.append(int(e, 16))

    use = {}            # zp address -> set of 'r', 'w'
    where = {}          # zp address -> first pc
    notes = []
    seen = set()
    todo = list(entries)

    def mark(z, how, pc):
        z &= 0xff
        use.setdefault(z, set()).update(how)
        where.setdefault(z, pc)

    while todo:
        pc = todo.pop()
        while True:
            if pc in seen:
                break
            if pc not in mem:
                notes.append('leaves the ROM at $%04x' % pc)
                break
            seen.add(pc)
            op = mem[pc]
            if op not in M:
                notes.append('undocumented opcode $%02x at $%04x' % (op, pc))
                break
            mn, mode = M[op]
            n = LEN[mode]
            arg = mem.get(pc + 1, 0) | ((mem.get(pc + 2, 0) << 8) if n == 3 else 0)
            how = 'w' if mn in WRITES else ('rw' if mn in BOTH else 'r')
            if mode in ('zp',):
                mark(arg, how, pc)
            elif mode in ('zpx', 'zpy'):
                # the base and, for all we know, what follows: say so
                mark(arg, how, pc)
                notes.append('indexed zero page %s $%02x,%s at $%04x' % (mn, arg, mode[2], pc))
            elif mode in ('izx', 'izy'):
                mark(arg, 'r', pc)
                mark(arg + 1, 'r', pc)
            elif mode in ('abs', 'abx', 'aby') and mn not in ('jmp', 'jsr') and arg < 0x100:
                mark(arg, how, pc)
                if mode != 'abs':
                    notes.append('indexed (absolute) zero page %s $%04x at $%04x' % (mn, arg, pc))
            if mn == 'jmp' and mode == 'abs':
                pc = arg
                continue
            if mn == 'jmp' and mode == 'ind':
                if arg < 0x100:
                    mark(arg, 'r', pc)
                    mark(arg + 1, 'r', pc)
                notes.append('jmp ($%04x) at $%04x' % (arg, pc))
                break
            if mn == 'jsr':
                todo.append(arg)
            if mn in ('rts', 'rti', 'brk'):
                break
            if mode == 'rel':
                off = mem[pc + 1]
                todo.append(pc + 2 + (off - 256 if off > 127 else off))
            pc += n

    def ranges(zs):
        out = []
        zs = sorted(zs)
        i = 0
        while i < len(zs):
            j = i
            while j + 1 < len(zs) and zs[j + 1] == zs[j] + 1:
                j += 1
            out.append('$%02x' % zs[i] if i == j else '$%02x-$%02x' % (zs[i], zs[j]))
            i = j + 1
        return ','.join(out)

    print('entries:', ' '.join('$%04x' % e for e in entries), ' code bytes reached:', len(seen))
    print('written :', ranges([z for z, h in use.items() if 'w' in h]))
    print('read only:', ranges([z for z, h in use.items() if 'w' not in h]))
    print('all     :', ranges(use))
    for line in sorted(set(notes)):
        print('  note:', line)
    if '--where' in sys.argv:
        for z in sorted(use):
            print('  $%02x %-2s first at $%04x' % (z, ''.join(sorted(use[z])), where[z]))


if __name__ == '__main__':
    main()

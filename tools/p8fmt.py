#!/usr/bin/env python3
"""A formatter for Prog8 source: one layout for everybody's code.

Experimental: the style may still change between versions of p8p8.

    p8fmt main.p8 lib/                # rewrite the files (and every *.p8 below a directory)
    p8fmt --check src/                # change nothing; exit 1 if a file would change
    p8fmt --diff main.p8              # change nothing; print what would change
    p8fmt - < in.p8 > out.p8          # from standard input to standard output

What it does, and nothing else (there are no options for the style):

  * indentation: four spaces for each level of braces; a line that continues a
    statement (inside brackets, or after an operator or a comma) one level more;
    the statement of an `if`, `else`, `while`, `for` ... written without braces
    on the next line one level more
  * braces: the opening one ends the line that it belongs to, `} else {` is one
    line, an empty pair is `{}`
  * one space around binary operators, `=`, `->` and after a comma; none inside
    brackets, before a call's `(` or an index's `[`, after a prefix operator
  * no tabs, no spaces at the end of a line, at most two empty lines in a row
    (one after `{`, none before `}`), one line end at the end of the file
  * a comment after code keeps its column where that leaves two spaces; the
    text of a comment is never rewritten; assembly (`%asm {{ ... }}`) and
    strings are never touched
  * code that was commented out with a ; in the first column: the ; moves to the
    indentation and the text stays in its column

It never joins or splits statements and never wraps a long line.  Between a
comment line `; fmt: off` and the next `; fmt: on` nothing is changed: for a
table that is laid out by hand.

Before a file is written, the result is read back: it must have the same
tokens and comments in the same order as the original, and formatting it again
must change nothing.  If not, the file is left as it was and the exit code is
123 - that is a bug in p8fmt worth reporting.

Exit codes: 0 fine, 1 --check found files that would change, 2 a file could
not be read as Prog8 (it is left alone), 123 the internal check failed.
"""
import argparse
import difflib
import os
import re
import sys

INDENT = 4
TAB = 8          # the width of a tab when a column of the original is measured
MAX_BLANK = 2

# words after which an expression begins (so that a following - is a sign, and a
# following ( or [ is not a call's or an index's)
KEYWORDS = {
    'if', 'else', 'while', 'until', 'for', 'in', 'to', 'downto', 'step', 'return',
    'and', 'or', 'xor', 'not', 'when', 'then', 'as', 'goto', 'repeat', 'unroll',
    'do', 'defer', 'via', 'on', 'const', 'private', 'public', 'inline', 'void',
    'break', 'continue', 'sub', 'asmsub', 'extsub', 'alias', 'struct', 'union',
    'enum', 'call',
}
# words that may also be the names of variables or subroutines: the space before
# a ( or [ after them stays as it was written
AMBIGUOUS = {'on', 'step', 'call', 'inline', 'private', 'public'}
# a statement that may have its body without braces on the next line
HEADERS = {'if', 'else', 'while', 'for', 'repeat', 'unroll', 'do', 'defer'}
WORD_OPERATORS = {'and', 'or', 'xor', 'in', 'to', 'downto', 'step', 'as', 'then'}

OPERATORS = [
    '<<=', '>>=',
    '<<', '>>', '<=', '>=', '==', '!=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=',
    '++', '--', '->', '&&', '&<', '&>', '^^',
    '+', '-', '*', '/', '%', '&', '|', '^', '~', '<', '>', '=', '!',
    '(', ')', '[', ']', '{', '}', ',', '.', ':', '@',
]
ALWAYS_PREFIX = {'~', '&&', '&<', '&>', '@'}
MAYBE_PREFIX = {'+', '-', '&', '^^', '%'}
POSTFIX = {'++', '--'}
BRACKETS = {'(', ')', '[', ']', '{', '}', ',', '.', ':', '!'}

RE_NAME = re.compile(r'[^\W\d]\w*(?:::\w+)*')
RE_HEX = re.compile(r'\$[0-9a-fA-F][0-9a-fA-F_]*')
RE_BIN = re.compile(r'%[01][01_]*')
RE_DEC = re.compile(r'\d[\d_]*(?:\.(?![^\W\d])[\d_]*)?(?:[eE][+-]?\d[\d_]*)?')
RE_STRING = re.compile(r'"(?:\\.|[^"\\\r\n])*"')
RE_CHAR = re.compile(r"'(?:\\x[0-9a-fA-F]{2}|\\u[0-9a-fA-F]{4}|\\.|[^'\\\r\n])'")
RE_TAG = re.compile(r'@\w+')
RE_BRANCH = re.compile(r'if_[a-z]+$')


class FormatError(Exception):
    pass


class Token:
    __slots__ = ('kind', 'text', 'space', 'role')

    def __init__(self, kind, text, space):
        self.kind = kind        # name number string op tag directive asm bcomment
        self.text = text
        self.space = space      # was there whitespace before it?
        self.role = None        # of an operator: prefix, postfix or binary

    def is_keyword(self):
        return self.kind == 'name' and (self.text in KEYWORDS or RE_BRANCH.match(self.text) is not None)

    def ends_operand(self):
        if self.kind in ('number', 'string', 'tag'):
            return True
        if self.kind == 'name':
            return not self.is_keyword()
        if self.kind == 'op':
            return self.text in (')', ']') or self.role == 'postfix'
        return False


class Line:
    __slots__ = ('tokens', 'comment', 'comment_col', 'indent', 'blanks', 'raw', 'verbatim')

    def __init__(self):
        self.tokens = []
        self.comment = None
        self.comment_col = None     # None: two spaces after the code
        self.indent = 0             # the column where the original line began
        self.blanks = 0             # empty lines before it
        self.raw = ''
        self.verbatim = False


def column(text, start, pos):
    """The column of text[pos] in its line, which begins at text[start]."""
    return len(text[start:pos].expandtabs(TAB))


def is_directive(text, pos, before):
    """Is the % at text[pos], which a name follows, the beginning of a directive
    (and not the remainder operator)?"""
    if not before:
        return True
    last = before[-1]
    if last.kind == 'op' and last.text in ('{', '}', '->'):
        return True
    if last.kind == 'name' and last.text in ('else', 'do', 'defer', 'repeat'):
        return True
    return re.compile(r'\s*\{\{').match(text, RE_NAME.match(text, pos + 1).end()) is not None


def tokenize(text):
    """The source as lines of tokens.  A line holds what began on it: a block of
    assembly or a block comment may run over several lines of the file."""
    lines = []
    line = None
    pos = 0
    n = len(text)
    line_start = 0
    blanks = 0
    space = False
    lineno = 1

    def current():
        nonlocal line, blanks
        if line is None:
            line = Line()
            line.blanks = blanks
            line.indent = column(text, line_start, pos)
            blanks = 0
        return line

    def end_line(end):
        nonlocal line, blanks
        if line is None:
            blanks += 1
        else:
            line.raw = text[raw_start:end]
            lines.append(line)
            line = None

    raw_start = 0
    while pos < n:
        ch = text[pos]
        if ch == '\r' or ch == '\n':
            end_line(pos)
            if ch == '\r' and pos + 1 < n and text[pos + 1] == '\n':
                pos += 1
            pos += 1
            lineno += 1
            line_start = pos
            raw_start = pos
            space = False
            continue
        if ch == ' ' or ch == '\t' or ch == '\f':
            pos += 1
            space = True
            continue
        cur = current()
        if ch == ';':
            end = pos
            while end < n and text[end] not in '\r\n':
                end += 1
            cur.comment = text[pos:end].rstrip()
            cur.comment_col = column(text, line_start, pos)
            pos = end
            continue
        if text.startswith('/*', pos):
            depth = 0
            end = pos
            while end < n:
                if text.startswith('/*', end):
                    depth += 1
                    end += 2
                elif text.startswith('*/', end):
                    depth -= 1
                    end += 2
                    if depth == 0:
                        break
                else:
                    end += 1
            if depth != 0:
                raise FormatError('line %d: a block comment without its end' % lineno)
            tok = Token('bcomment', text[pos:end], space)
        elif text.startswith('{{', pos):
            end = text.find('}}', pos + 3)
            if end < 0:
                raise FormatError('line %d: {{ without }}' % lineno)
            tok = Token('asm', text[pos:end + 2], space)
        elif ch == '"' or ch == "'":
            m = (RE_STRING if ch == '"' else RE_CHAR).match(text, pos)
            if not m:
                raise FormatError('line %d: a string or character without its end' % lineno)
            tok = Token('string', m.group(), space)
        elif ch == '$':
            m = RE_HEX.match(text, pos)
            if not m:
                raise FormatError('line %d: $ without a hexadecimal number' % lineno)
            tok = Token('number', m.group(), space)
        elif ch == '%' and RE_BIN.match(text, pos):
            tok = Token('number', RE_BIN.match(text, pos).group(), space)
        elif ch == '%' and RE_NAME.match(text, pos + 1) and is_directive(text, pos, cur.tokens):
            tok = Token('directive', '%' + RE_NAME.match(text, pos + 1).group(), space)
        elif ch == '%' and RE_NAME.match(text, pos + 1) and space:
            # "a %b": a remainder, or a directive as the statement of an if
            tok = Token('op', '%', space)
            tok.role = 'unknown'
        elif ch.isdigit():
            tok = Token('number', RE_DEC.match(text, pos).group(), space)
        elif ch == '@' and RE_TAG.match(text, pos):
            tok = Token('tag', RE_TAG.match(text, pos).group(), space)
        elif RE_NAME.match(text, pos):
            m = RE_NAME.match(text, pos)
            end = m.end()
            tok = None
            if end + 1 < n and text[end] == ':' and text[end + 1] in '"\'':
                # a string or a character with its encoding: iso:"..."
                m2 = (RE_STRING if text[end + 1] == '"' else RE_CHAR).match(text, end + 1)
                if m2:
                    tok = Token('string', text[pos:m2.end()], space)
            if tok is None:
                tok = Token('name', m.group(), space)
        else:
            for op in OPERATORS:
                if text.startswith(op, pos):
                    tok = Token('op', op, space)
                    break
            else:
                raise FormatError('line %d: unexpected character %r' % (lineno, ch))
        cur.tokens.append(tok)
        newlines = tok.text.count('\n') if tok.kind in ('asm', 'bcomment') else 0
        if newlines:
            lineno += newlines
            line_start = pos + tok.text.rfind('\n') + 1
        pos += len(tok.text)
        space = False
    if line is not None:
        end_line(n)
    return lines


def canonical(lines):
    """What must stay the same: the tokens and the comments in their order, and
    where the lines end - except before a { and between } and else/until, where
    the language does not care and the formatter may join."""
    flat = []
    comments = []
    for line in lines:
        had = False
        for t in line.tokens:
            if t.kind == 'bcomment':
                comments.append(t.text)
            elif t.kind in ('tag', 'directive'):
                flat.append(t.text[0])
                flat.append(t.text[1:])
                had = True
            else:
                flat.append(t.text)
                had = True
        if had:
            flat.append('\n')
        if line.comment is not None:
            # (the spaces between the ; and the text may change: moved_marker)
            comments.append(re.sub(r'^;[ \t]+', ';', line.comment))
    tokens = []
    for i, t in enumerate(flat):
        if t == '\n' and i + 1 < len(flat):
            after = flat[i + 1]
            before = flat[i - 1] if i else None
            if after == '{' or (after in ('else', 'until') and before == '}'):
                continue
        tokens.append(t)
    return tokens, comments


def set_roles(tokens, prev, continued):
    """Say of every operator whether it stands before, behind or between.  prev
    is the token before the first one when the line continues a statement."""
    for i, t in enumerate(tokens):
        if t.kind == 'bcomment':
            continue
        if t.kind == 'op' and t.text not in BRACKETS:
            if t.text in POSTFIX:
                t.role = 'postfix'
            elif t.text in ALWAYS_PREFIX:
                t.role = 'prefix'
            elif t.text == '^^':
                t.role = 'postfix' if prev is not None and prev.ends_operand() else 'prefix'
            elif t.role == 'unknown':
                pass
            elif t.text in MAYBE_PREFIX:
                if prev is None and not continued and t.text in ('+', '-'):
                    # the first of a line that may or may not continue the one
                    # before: a choice of `when` (-1 -> ...) or a subtraction
                    t.role = 'unknown'
                elif prev is None or not prev.ends_operand():
                    t.role = 'prefix'
                else:
                    t.role = 'binary'
            else:
                t.role = 'binary'
        prev = t
    return prev


def want_space(p, c):
    """A space between two tokens of a line?  None: as it was written."""
    if p.kind == 'bcomment' or c.kind == 'bcomment':
        return True
    ct, pt = c.text, p.text
    if c.kind == 'op':
        if ct in (',', ')', ']', ':', '!'):
            return False
        if ct == '}' and pt == '{' and p.kind == 'op':
            return False
    if p.kind == 'op':
        if pt in ('(', '['):
            return False
        if pt == '.':
            return False
        if p.role == 'prefix':
            return False
        if p.role == 'unknown':
            return None
    if c.kind == 'op':
        if c.role == 'unknown':
            return None
        if ct == '.':
            return p.is_keyword()
        if c.role == 'postfix':
            return False
        if ct in ('(', '['):
            if p.kind == 'name':
                if pt in AMBIGUOUS:
                    return None
                return p.is_keyword()
            if p.kind == 'op' and pt in (')', ']'):
                return False
            if p.kind == 'op' and p.role == 'postfix' and ct == '[':
                return False
            return True
    return True


def render(tokens):
    parts = []
    prev = None
    for t in tokens:
        if prev is not None:
            sp = want_space(prev, t)
            if sp is None:
                sp = t.space
            if sp:
                parts.append(' ')
        parts.append(t.text)
        prev = t
    return ''.join(parts)


def first_word(line):
    """The word that says what kind of statement a line is."""
    toks = [t for t in line.tokens if t.kind != 'bcomment']
    i = 0
    while i < len(toks) and toks[i].kind == 'op' and toks[i].text == '}':
        i += 1
    if i < len(toks) and toks[i].kind == 'name':
        return toks[i].text
    return None


def is_header_word(line):
    word = first_word(line)
    return word is not None and (word in HEADERS or RE_BRANCH.match(word) is not None)


def is_header(first, last):
    """An if, else, loop ... (from the line first to the line last) whose body is
    not in braces there."""
    toks = [t for t in last.tokens if t.kind != 'bcomment']
    if not toks or (toks[-1].kind == 'op' and toks[-1].text == '{'):
        return False
    if toks[-1].kind == 'op' and toks[-1].text == '->':
        return True
    return is_header_word(first)


def join_lines(lines):
    """The opening brace goes to the end of the line it belongs to, and else
    (until) behind the closing brace before it."""
    out = []
    for line in lines:
        code = [t for t in line.tokens if t.kind != 'bcomment']
        prev = out[-1] if out else None
        if code and prev is not None and not line.verbatim and not prev.verbatim \
                and prev.tokens and len(code) == len(line.tokens) \
                and all(t.kind != 'bcomment' for t in prev.tokens) \
                and (prev.comment is None or line.comment is None):
            last = prev.tokens[-1]
            first = code[0]
            join = False
            if first.kind == 'op' and first.text == '{':
                join = not (last.kind == 'asm' or (last.kind == 'op' and last.text in ('{', '}')))
            elif first.kind == 'name' and first.text in ('else', 'until') and prev.comment is None:
                arrow = len(code) > 1 and code[1].kind == 'op' and code[1].text == '->'
                join = len(prev.tokens) == 1 and last.kind == 'op' and last.text == '}' and not arrow
            if join:
                line.tokens[0].space = True
                prev.tokens.extend(line.tokens)
                if line.comment is not None:
                    prev.comment = line.comment
                    prev.comment_col = None
                elif prev.comment is not None:
                    prev.comment_col = None
                continue
        out.append(line)
    return out


def mark_verbatim(lines):
    off = False
    for line in lines:
        if not line.tokens and line.comment is not None:
            word = re.sub(r'\s+', ' ', line.comment.lstrip(';').strip().lower())
            if word == 'fmt: off':
                off = True
                continue
            if word == 'fmt: on':
                off = False
                continue
        line.verbatim = off


RE_COMMENTED = re.compile(r';([ \t]+)(\S.*)$')


def moved_marker(line, width):
    """The comment of a line that is nothing else.  Code that was commented out
    with a ; in the first column has its text at or behind the indentation: then
    only the ; moves there, and the text stays in its column where it can."""
    m = RE_COMMENTED.match(line.comment)
    if not m or line.comment_col != 0:
        return line.comment
    at = len((';' + m.group(1)).expandtabs(TAB))    # the column of the text
    if at < width:
        return line.comment
    return ';' + ' ' * max(0, at - width - 1) + m.group(2)


def unix_lines(text):
    return text.replace('\r\n', '\n').replace('\r', '\n')


def format_text(text):
    """The formatted source.  Raises FormatError when the text is not Prog8."""
    if text.startswith('\ufeff'):
        text = text[1:]
    # the line ends of the file stay what they are (those of its first line)
    first_end = re.search(r'\r\n|\r|\n', text)
    eol = first_end.group() if first_end else '\n'
    text = unix_lines(text)
    lines = tokenize(text)
    mark_verbatim(lines)
    lines = join_lines(lines)

    out = []
    stack = []              # of every open brace: (the level of its line, is it an enum's?)
    depth = 0               # open ( and [
    prev_code = None        # the last line that had code
    prev_level = 0
    prev_last = None        # the last token of that line
    stmt_level = 0          # the level of the line where the statement began
    stmt_first = None       # and that line
    comment_from = None     # the column of the last comment in the original,
    comment_at = None       # and where it was put
    after_open = False      # the line before ended with {
    first = True

    for line in lines:
        code = [t for t in line.tokens if t.kind != 'bcomment']
        base = stack[-1][0] + 1 if stack else 0
        in_enum = bool(stack) and stack[-1][1]

        continued = False
        if code and prev_last is not None:
            if depth > 0:
                continued = True
            elif prev_last.kind == 'op' and prev_last.role == 'binary':
                continued = True
            elif prev_last.kind == 'op' and prev_last.text == ',' and not in_enum:
                continued = True
            elif prev_last.kind == 'name' and prev_last.text in WORD_OPERATORS:
                continued = True
        if code and not continued and prev_last is not None and stmt_first is not None \
                and code[0].kind == 'op' and code[0].text in ('+', '-') \
                and prev_last.ends_operand() and line.indent > stmt_first.indent:
            # written deeper than the line before, which ends where a value ends:
            # not a negative choice of `when` but the rest of an expression
            continued = True
        last = set_roles(line.tokens, prev_last if continued else None, continued)
        if code and not continued and prev_last is not None:
            t = code[0]
            if (t.kind == 'op' and t.role == 'binary') or \
                    (t.kind == 'name' and t.text in WORD_OPERATORS):
                continued = True

        # the level of this line
        level = base
        closers = 0
        if code:
            for t in code:
                if t.kind == 'op' and t.text == '}' and closers < len(stack):
                    closers += 1
                else:
                    break
        if closers:
            level = stack[-closers][0]
            stmt = level
        elif continued and code:
            if depth > 0 and code[0].kind == 'op' and code[0].text in (')', ']'):
                level = stmt_level
            elif is_header_word(stmt_first):
                level = stmt_level + 2      # (so that it does not look like the body)
            else:
                level = stmt_level + 1
            stmt = stmt_level
        elif code and prev_code is not None and is_header(stmt_first, prev_code) \
                and line.indent > stmt_first.indent:
            level = stmt_level + 1
            stmt = level
        elif not code and depth > 0:
            level = stmt_level + 1
            stmt = stmt_level
        else:
            stmt = level

        # empty lines
        blanks = line.blanks
        if not line.verbatim or not (out and out[-1][1]):
            blanks = min(blanks, MAX_BLANK)
            if first:
                blanks = 0
            if after_open:
                blanks = min(blanks, 1)
            if closers:
                blanks = 0
        out.extend([('', False)] * blanks)

        if line.verbatim:
            out.append((line.raw.rstrip(), True))
        else:
            pad = ' ' * (INDENT * level)
            body = render(line.tokens)
            textline = pad + body if body else ''
            if line.comment is not None:
                if not body:
                    if comment_from is not None and line.comment_col == comment_from \
                            and line.blanks == 0:
                        # it goes on below the comment of the line before
                        textline = ' ' * comment_at + line.comment
                    else:
                        textline = pad + moved_marker(line, INDENT * level)
                        comment_from = None
                else:
                    width = len(textline) - (textline.rfind('\n') + 1)
                    col = width + 2
                    if line.comment_col is not None and '\n' not in body:
                        col = max(col, line.comment_col + INDENT * level - line.indent)
                    textline += ' ' * (col - width) + line.comment
                    comment_from = line.comment_col
                    comment_at = col
            else:
                comment_from = None
            out.append((textline, False))

        # what this line leaves open
        if code:
            for t in code:
                if t.kind != 'op':
                    continue
                if t.text == '{':
                    words = [c.text for c in code if c.kind == 'name']
                    stack.append((stmt, 'enum' in words[:3]))
                elif t.text == '}':
                    if stack:
                        stack.pop()
                elif t.text in ('(', '['):
                    depth += 1
                elif t.text in (')', ']'):
                    depth = max(0, depth - 1)
            prev_code = line
            prev_level = level
            prev_last = last if last is not None and last.kind != 'bcomment' else code[-1]
            stmt_level = stmt
            if not continued or stmt_first is None:
                stmt_first = line
            after_open = code[-1].kind == 'op' and code[-1].text == '{'
        else:
            after_open = False
        first = False

    result = '\n'.join(t for t, _ in out)
    result = result + '\n' if result else ''
    return result if eol == '\n' else result.replace('\n', eol)


def checked_format(text):
    """format_text, with the proof that nothing but the layout changed."""
    result = format_text(text)
    if canonical(tokenize(unix_lines(text))) != canonical(tokenize(unix_lines(result))):
        raise AssertionError('the formatted text does not have the same tokens and comments')
    if format_text(result) != result:
        raise AssertionError('formatting the result again changes it')
    return result


def sources(paths):
    for path in paths:
        if os.path.isdir(path):
            for root, dirs, files in os.walk(path):
                dirs[:] = sorted(d for d in dirs if not d.startswith('.'))
                for name in sorted(files):
                    if name.endswith('.p8'):
                        yield os.path.join(root, name)
        else:
            yield path


def main():
    ap = argparse.ArgumentParser(
        prog='p8fmt', description='Formats Prog8 source files in one fixed style.  Experimental: '
                    'the style may still change.',
        epilog='Between the comment lines "; fmt: off" and "; fmt: on" nothing is changed.')
    ap.add_argument('paths', nargs='+', metavar='file',
                    help='a .p8 file, a directory (every *.p8 below it), or - for standard input')
    ap.add_argument('--check', action='store_true',
                    help='write nothing; exit 1 when a file would change')
    ap.add_argument('--diff', action='store_true',
                    help='write nothing; print the changes as a diff')
    ap.add_argument('-q', '--quiet', action='store_true', help='print only errors')
    args = ap.parse_args()

    changed = same = failed = 0
    status = 0
    for path in sources(args.paths):
        try:
            if path == '-':
                text = sys.stdin.buffer.read().decode('utf-8')
            else:
                with open(path, 'rb') as f:
                    text = f.read().decode('utf-8')
            result = checked_format(text)
        except (FormatError, UnicodeDecodeError, OSError) as e:
            print('p8fmt: %s: %s' % (path, e), file=sys.stderr)
            failed += 1
            status = max(status, 2)
            continue
        except AssertionError as e:
            print('p8fmt: %s: internal check failed (%s); the file is left as it is'
                  % (path, e), file=sys.stderr)
            failed += 1
            status = 123
            continue
        if path == '-' and not (args.check or args.diff):
            # (as bytes: the line ends are the file's, not this system's)
            sys.stdout.flush()
            sys.stdout.buffer.write(result.encode('utf-8'))
            continue
        if result == text:
            same += 1
            continue
        changed += 1
        if args.diff:
            sys.stdout.writelines(difflib.unified_diff(
                text.splitlines(True), result.splitlines(True), path, path + ' (formatted)'))
        elif args.check:
            if not args.quiet:
                print('would reformat %s' % path)
        else:
            with open(path, 'w', encoding='utf-8', newline='') as f:
                f.write(result)
            if not args.quiet:
                print('reformatted %s' % path)
    if (args.check or args.diff) and changed and status == 0:
        status = 1
    if not args.quiet and '-' not in args.paths:
        verb = 'would be reformatted' if (args.check or args.diff) else 'reformatted'
        print('%d %s, %d unchanged%s' % (changed, verb, same,
                                         ', %d failed' % failed if failed else ''),
              file=sys.stderr)
    sys.exit(status)


if __name__ == '__main__':
    main()

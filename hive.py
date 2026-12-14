#!/usr/bin/env python3
"""An article (txt2) as BBCode for hiveworkshop.com (XenForo; its tags:
https://www.hiveworkshop.com/help/bb-codes/), printed:

    ./hive.py warraft.en.txt2 | pbcopy

The first heading is the thread's title, not in the text. Pictures are
[IMG] links to this repository's images/. Only the markup the articles
use; anything else of txt2's is an error, not text let through."""
import re
import sys

IMAGES = "https://raw.githubusercontent.com/WarRaft/wc3-articles/main/images/"
PICTURE = re.compile(r"\[файл: (\S+)\](?: - (.+))?$")


def inline(s):
    """Bold, links, code; what is inside code stays as it is."""
    out = []
    for i, part in enumerate(re.split(r"\{\{(.*?)\}\}", s)):
        if i % 2:
            out.append(f"[ICODE]{part}[/ICODE]")
            continue
        part = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", r"[URL='\2']\1[/URL]", part)
        out.append(part)
    return re.sub(r"\*\*(.+?)\*\*", r"[B]\1[/B]", "".join(out))


def picture(m):
    caption = f"\n[I]{inline(m[2])}[/I]" if m[2] else ""
    return f"[IMG]{IMAGES}{m[1]}[/IMG]{caption}"


def table(rows, tag="TD"):
    out = ["[TABLE]"]
    for n, cells in enumerate(rows):
        t = "TH" if n == 0 and tag == "TH" else "TD"
        out.append("[TR]" + "".join(f"[{t}]{c}[/{t}]" for c in cells) + "[/TR]")
    return "\n".join(out + ["[/TABLE]"])


def convert(lines):
    """The lines up to the `))` that closes the block they are in."""
    out, cells = [], []
    while lines:
        line = lines.pop(0)
        if line == "))":
            break
        if line.startswith("```"):
            lang, code = line[3:], []
            while (l := lines.pop(0)) != "```":
                code.append(l)
            out.append(f"[CODE{'=' + lang if lang else ''}]" + "\n".join(code) + "[/CODE]")
        elif line.startswith("((кат "):
            out.append(f"[SPOILER={line[6:]}]\n{convert(lines)}\n[/SPOILER]")
        elif line == "((макет":
            out.append(convert(lines))
        elif line == "((блок50":
            cells.append(convert(lines))
        elif line.startswith("(("):
            sys.exit(f"hive.py: no BBCode for {line!r}")
        elif m := PICTURE.match(line):
            out.append(picture(m))
        elif m := re.match(r"(#+) (.+)", line):
            out.append(f"[HEADING={min(len(m[1]), 3)}]{inline(m[2])}[/HEADING]")
        elif line.startswith("> "):
            out.append(f"[QUOTE]{inline(line[2:])}[/QUOTE]")
        elif m := re.match(r"(- |\d+\. )", line):
            items, mark = [line], r"- " if line[0] == "-" else r"\d+\. "
            while lines and re.match(mark, lines[0]):
                items.append(lines.pop(0))
            items = [f"[*]{inline(re.sub('^' + mark, '', i))}" for i in items]
            out.append(f"[LIST{'' if mark == '- ' else '=1'}]\n" + "\n".join(items) + "\n[/LIST]")
        elif " | " in line and lines and lines[0] == "-":
            lines.pop(0)
            rows = [line]
            while lines and " | " in lines[0]:
                rows.append(lines.pop(0))
            out.append(table([[inline(c) for c in r.split(" | ")] for r in rows], "TH"))
        elif line != "---":
            out.append(inline(line))
    if cells:
        out.append(table([cells]))
    return re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip()


text = open(sys.argv[1], encoding="utf-8").read().splitlines()
if text[0].startswith("# "):
    text.pop(0)
print(convert(text))

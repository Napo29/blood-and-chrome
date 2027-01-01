"""Builds dist/en and dist/fr from src/. Usage: python tools/build.py"""
import pathlib
import re
import shutil

ROOT = pathlib.Path(__file__).resolve().parent.parent
LIMIT = 262144


def parts(line):
    out, quote, buf, i = [], None, "", 0
    while i < len(line):
        c = line[i]
        if quote:
            buf += c
            if c == "\\" and i + 1 < len(line):
                i += 1
                buf += line[i]
            elif c == quote:
                out.append((buf, True))
                buf, quote = "", None
        elif c in "\"'`":
            if buf:
                out.append((buf, False))
            buf = quote = c
        elif line.startswith("--", i) and not line.startswith("--!", i):
            break
        else:
            buf += c
        i += 1
    if buf:
        out.append((buf, quote is not None))
    return out


def tight(line):
    res = ""
    for text, is_string in parts(line):
        if not is_string:
            text = re.sub(r"\s+", " ", text)
            text = re.sub(r" ?(==|~=|<=|>=|\+=|-=|\*=|/=|\.\.=|->|=|,|\{|\}|\+|\*|<|>|::) ?", r"\1", text)
        res += text
    return res.strip()


def shrink(source):
    out = ["--!strict", "-- Blood & Chrome. Built from src/ by tools/build.py (VISE limits a script to 256 KiB)."]
    for line in source.split("\n")[1:]:
        line = tight(line)
        if not line:
            continue
        if line.startswith("end,"):
            out[-1] += " " + line
        else:
            out.append(line)
    return "\n".join(out) + "\n"


def main():
    for lang in ("en", "fr"):
        dist = ROOT / "dist" / lang
        (dist / "scripts" / "lib").mkdir(parents=True, exist_ok=True)
        for path in sorted((ROOT / "src" / lang).glob("*.luau")):
            text = path.read_text(encoding="utf-8")
            if path.name == "final_chapter_prospect.luau":
                text = shrink(text)
                target = dist / "scripts" / path.name
            else:
                target = dist / "scripts" / "lib" / path.name
            if len(text.encode()) > LIMIT:
                raise SystemExit(f"{lang}/{path.name}: too large for VISE")
            target.write_text(text, encoding="utf-8", newline="\n")
        shutil.copytree(ROOT / "assets" / "fc", dist / "scripts" / "fc", dirs_exist_ok=True)
        shutil.copytree(ROOT / "plugins", dist / "plugins", dirs_exist_ok=True)
        print("built", dist)


if __name__ == "__main__":
    main()

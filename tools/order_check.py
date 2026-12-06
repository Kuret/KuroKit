import io
import re
import sys

STRING = re.compile(r'"(?:[^"\\]|\\.)*"')

for path in sys.argv[1:]:
    lines = io.open(path, encoding="utf-8").read().split("\n")
    code = [STRING.sub('""', line.split("--")[0]) for line in lines]
    declared = {}
    for i, line in enumerate(code):
        if line.startswith("local function "):
            name = re.match(r"local function ([A-Za-z_]\w*)", line).group(1)
            declared.setdefault(name, i)
        elif line.startswith("local "):
            head = line[6:].split("=")[0]
            for name in re.findall(r"[A-Za-z_]\w*", head):
                declared.setdefault(name, i)
    bad = 0
    for name, at in declared.items():
        use = re.compile(r"(?<![\w.:])" + re.escape(name) + r"(?!\w)")
        for i in range(at):
            line = code[i]
            if not use.search(line):
                continue
            if re.search(r"\blocal\b", line):
                continue  # an inner local of the same name
            if re.search(r"(?<![\w.:])" + re.escape(name) + r"\s*=[^=]", line):
                continue  # a table key
            print("%s:%d: '%s' used before line %d: %s" % (path.split("/")[-1], i + 1, name, at + 1,
                                                          lines[i].strip()[:90]))
            bad += 1
    print(path.split("/")[-1], "order problems:", bad)

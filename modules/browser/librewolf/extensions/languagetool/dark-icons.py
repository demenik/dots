"""Apply LanguageTool's dark-appearance icons to every appearance.

Usage: dark-icons <styles.css>
"""

import re
import sys

import tinycss2

DARK = re.compile(r"\[data-lt-force-appearance=\"?dark\"?\]")


def walk(rules, out):
    for rule in rules:
        if rule.type != "qualified-rule":
            continue
        selectors = [
            s for s in tinycss2.serialize(rule.prelude).split(",") if DARK.search(s)
        ]
        if not selectors:
            continue
        images = [
            tinycss2.serialize(d.value).strip()
            for d in tinycss2.parse_declaration_list(rule.content or [], True, True)
            if d.type == "declaration" and d.name == "background-image"
        ]
        if images:
            selector = ",\n".join(
                DARK.sub("[data-lt-force-appearance]", s.strip()) for s in selectors
            )
            out.append(
                f"{selector} {{\n  background-image: {images[-1]} !important;\n}}\n"
            )


def main():
    with open(sys.argv[1], encoding="utf-8") as f:
        rules = tinycss2.parse_stylesheet(
            f.read(), skip_comments=True, skip_whitespace=True
        )
    out = []
    walk(rules, out)
    if not out:
        sys.exit("no dark-appearance icon rules found")
    sys.stdout.write("".join(out))


main()

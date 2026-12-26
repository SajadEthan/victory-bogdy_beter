#!/usr/bin/env python3
"""Small source edits for the large upstream files the overlay cannot replace whole.

The engine's settings table and RT host code are replaced by files under
`patches/`. `apps/bogdy/src/run.rs` needs only two changes: the title-denoiser
switch is read through `bogdy_core::switches::var` so settings.ini can set it,
and the new `histories` mode turns only the temporal reflection/GI history off.
"""
import pathlib
import re
import sys


def substitute(path: pathlib.Path, pattern: str, replacement: str, what: str) -> None:
    text = path.read_text(encoding="utf-8")
    updated, count = re.subn(pattern, replacement, text, count=1, flags=re.DOTALL)
    if count != 1:
        raise SystemExit(f"{path}: expected one {what}, found {count}")
    path.write_text(updated, encoding="utf-8")
    print(f"patched {path}: {what}")


def main() -> None:
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "upstream")
    run = root / "apps" / "bogdy" / "src" / "run.rs"
    substitute(
        run,
        r'let setting = std::env::var\("BOGDY_TITLE_DENOISERS"\)\.unwrap_or_default\(\);',
        'let setting = bogdy_core::switches::var("BOGDY_TITLE_DENOISERS").unwrap_or_default();',
        "title denoiser switch reader",
    )
    substitute(
        run,
        r'\}\s*else if setting\.eq_ignore_ascii_case\("reflections"\)\s*\{',
        '} else if setting.eq_ignore_ascii_case("histories") {\n'
        '        ("BOGDY_TITLE_DENOISERS=histories", &[build.denoiser_histories])\n'
        '    } else if setting.eq_ignore_ascii_case("reflections") {',
        "histories denoiser mode",
    )


if __name__ == "__main__":
    main()

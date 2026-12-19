"""Adds Tabler's outline icons (https://tabler.io/icons, MIT) to Phlox, for
the graph's cluster icons: the font, its licence, and the icon names.

    npm pack @tabler/icons-webfont && tar xzf tabler-icons-webfont-*.tgz
    python3 tools/make_tabler.py package

Uses the 300 weight (lines a little thinner than Tabler's default), to sit
with the app's own thin icons."""
import re, shutil, sys
from pathlib import Path

pkg = Path(sys.argv[1])
root = Path(__file__).resolve().parent.parent
css = (pkg / "dist/tabler-icons-300-outline.css").read_text()
version = re.search(r'"version":\s*"([^"]+)"', (pkg / "package.json").read_text())[1]
icons = re.findall(r'\.ti-([a-z0-9-]+):before\s*\{\s*content:\s*"\\([0-9a-f]+)"', css)
assert len(icons) > 4000, len(icons)

shutil.copy(pkg / "dist/fonts/tabler-icons-300-outline.ttf", root / "assets/fonts/TablerIcons.ttf")
shutil.copy(pkg / "LICENSE", root / "assets/fonts/TablerIcons-LICENSE.txt")
lines = "\n".join(f"  '{n}': 0x{c}," for n, c in icons)
(root / "lib/core/icons/tabler_icons.dart").write_text(f"""// Made by tools/make_tabler.py from @tabler/icons-webfont {version}. Don't edit.

/// Tabler's outline icons by name ("beach"): where each is in the
/// TablerIcons font. Drawn as text in that font, not as IconData, so the
/// whole set stays in the app for picking any icon.
const tablerIcons = <String, int>{{
{lines}
}};
""")
print(f"{len(icons)} icons from {version}")

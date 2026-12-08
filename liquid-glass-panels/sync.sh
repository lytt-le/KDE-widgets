#!/bin/bash
# Rebuilds the liquid glass panel override of Plasma's desktop shell package.
#
# Plasma loads ~/.local/share/plasma/shells/org.kde.plasma.desktop in place of
# the system copy, so this makes that directory a fresh copy of the installed
# shell with the glass layer spliced into views/Panel.qml. It runs before every
# plasmashell start (see the systemd drop-in), so Plasma updates are picked up
# automatically. If the splice points ever disappear from a new Panel.qml, the
# override is removed and the stock panels come back rather than a broken shell.
#
# Turn the glass off:  touch ~/.local/share/liquid-glass-panels/disabled
# and restart plasmashell (systemctl --user restart plasma-plasmashell).
#
# Only some panels:  put their containment ids (from
# ~/.config/plasma-org.kde.plasma.desktop-appletsrc) in
# ~/.local/share/liquid-glass-panels/panels, separated by spaces or newlines.
# Without that file every non-opaque panel gets the glass.

set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="${LGP_SRC:-/usr/share/plasma/shells/org.kde.plasma.desktop}"
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
MARKER="$DST/.liquid-glass-override"

remove_override() {
    # Only ever delete a directory this script created.
    if [ -d "$DST" ] && [ -f "$MARKER" ]; then
        rm -rf "$DST"
    fi
}

if [ -e "$HERE/disabled" ]; then
    remove_override
    echo "liquid-glass-panels: disabled, using stock panels"
    exit 0
fi

if [ -d "$DST" ] && [ ! -f "$MARKER" ]; then
    echo "liquid-glass-panels: $DST exists but was not made by this script; leaving it alone" >&2
    exit 0
fi

remove_override
mkdir -p "$(dirname "$DST")"
cp -a "$SRC" "$DST" || { remove_override; exit 0; }
touch "$MARKER"
mkdir -p "$DST/contents/views/glass"
cp "$HERE"/glass/GlassBackground.qml "$HERE"/glass/panelglass.frag.qsb "$HERE"/glass/wallpaper.py "$HERE"/glass/pillmask.svg "$DST/contents/views/glass/"

PANELS=""
[ -f "$HERE/panels" ] && PANELS="$(tr -cs '0-9' ' ' < "$HERE/panels")"

if ! python3 - "$DST/contents/views/Panel.qml" "$PANELS" <<'EOF'
import sys

path = sys.argv[1]
ids = [int(i) for i in sys.argv[2].split()]
wanted = "true" if not ids else f"{ids}.indexOf(root.containment?.plasmoid?.id ?? -1) !== -1"
src = open(path, encoding="utf-8").read()

import_anchor = "import org.kde.plasma.plasmoid\n"
# The glass goes above the translucent backgrounds and below the opaque ones,
# so the panel's own "Opaque" setting still covers it.
block_anchor = "    KSvg.FrameSvgItem {\n        id: floatingOpaqueItem\n"
mask_anchor = "    property var panelMask: "
for anchor in (import_anchor, block_anchor, mask_anchor, "id: translucentItem", "id: floatingTranslucentItem"):
    if src.count(anchor) != 1:
        sys.exit(f"anchor not found exactly once: {anchor.strip()}")

block = """    // Liquid glass, spliced in by ~/.local/share/liquid-glass-panels/sync.sh
    Glass.GlassBackground {
        id: liquidGlass
        readonly property bool wanted: WANTED
        anchors.fill: floatingTranslucentItem
        visible: wanted && root.panelOpacity !== 1
        // No shape on other panels, so their own background is never hidden.
        shapeItem: !wanted ? null : root.floatingness === 0 ? translucentItem : floatingTranslucentItem
        screenOrigin: Qt.point(panel.x - panel.screenGeometry.x + floatingTranslucentItem.x,
                               panel.y - panel.screenGeometry.y + floatingTranslucentItem.y)
        screenSize: Qt.size(panel.screenGeometry.width, panel.screenGeometry.height)
        screenIndex: root.containment?.plasmoid?.screen ?? -1
    }
""".replace("WANTED", wanted)
src = src.replace(import_anchor, import_anchor + 'import "glass" as Glass\n', 1)
src = src.replace(block_anchor, block + block_anchor, 1)
# Blur/contrast region follows the glass's pill shape rather than the theme's.
src = src.replace(mask_anchor, mask_anchor + "(liquidGlass.visible && liquidGlass.pillMask) ? liquidGlass.pillMask : ", 1)
open(path, "w", encoding="utf-8").write(src)
EOF
then
    echo "liquid-glass-panels: Panel.qml has changed shape; removing override so the stock panels load" >&2
    remove_override
    exit 0
fi

echo "liquid-glass-panels: override rebuilt from $SRC"

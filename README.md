# KDE-widgets

KDE Plasma 6 widgets (plasmoids) and a panel theme add-on.

## Widgets

| Folder | Widget | What it does |
|---|---|---|
| `plasmoids/com.github.lyttle.claudeusage` | Claude Usage | Circular meter showing your Claude 5-hour and weekly plan usage, and when each limit resets |
| `plasmoids/com.github.lyttle.quickask` | Quick Ask | Ask Claude a quick question from the panel without opening a terminal |
| `plasmoids/com.github.lyttle.claudetrafficlight` | Agent Traffic Light | Red/yellow/green dot showing whether any Claude Code or OpenCode session needs input, is working, or is done |
| `plasmoids/com.github.lyttle.opencodecost` | OpenCode Cost | Shows what you have spent on the DeepSeek API through OpenCode; click for full usage stats |
| `plasmoids/com.github.lyttle.liquidglassclock` | Liquid Glass Clock | iOS-style clock whose digits are glass that refracts the wallpaper |
| `plasmoids/com.github.lyttle.claudelauncher` | Claude | Opens a kitty terminal running the Claude CLI |

### Install a widget

```sh
kpackagetool6 -t Plasma/Applet -i plasmoids/com.github.lyttle.claudeusage
# update an already-installed copy:
kpackagetool6 -t Plasma/Applet -u plasmoids/com.github.lyttle.claudeusage
```

Then right-click the panel or desktop → *Add Widgets…* and search for the widget's name.

The Claude widgets read the credentials Claude Code already keeps on your machine
(`~/.claude/.credentials.json`); nothing is stored in this repo. The OpenCode Cost
widget reads OpenCode's local SQLite database read-only.

## Liquid glass top bar (`liquid-glass-panels/`)

Gives Plasma panels a liquid glass background. `sync.sh` copies the system
`org.kde.plasma.desktop` shell package to `~/.local/share/plasma/shells/` and splices
the glass layer into `views/Panel.qml`. A systemd drop-in reruns it before every
plasmashell start so Plasma updates are picked up; if the splice points vanish from a
future `Panel.qml`, the override is removed and stock panels return.

```sh
mkdir -p ~/.local/share/liquid-glass-panels ~/.config/systemd/user/plasma-plasmashell.service.d
cp -r liquid-glass-panels/sync.sh liquid-glass-panels/glass ~/.local/share/liquid-glass-panels/
cp liquid-glass-panels/systemd/liquid-glass-panels.conf ~/.config/systemd/user/plasma-plasmashell.service.d/
systemctl --user daemon-reload && systemctl --user restart plasma-plasmashell
```

To turn it off: `touch ~/.local/share/liquid-glass-panels/disabled` and restart plasmashell.

To glass only some panels, list their containment ids (from
`~/.config/plasma-org.kde.plasma.desktop-appletsrc`) in
`~/.local/share/liquid-glass-panels/panels` and restart plasmashell, e.g.
`echo 23 > ~/.local/share/liquid-glass-panels/panels`. Without that file every
non-opaque panel gets the glass.

Glassed panels are drawn as pills, with ends that are perfect semicircles, rather than
with the theme's corners. The blur region and shadow are matched to that shape.
`glass/pillmask.svg` holds a pill frame for every radius from 4 to 96 px, used for
the region KWin blurs behind the panel. To keep the theme's corners, set `pill: false` in
`glass/GlassBackground.qml`.

### Rebuilding shaders

The `.frag.qsb` files are compiled from the `.frag` sources with Qt's `qsb`, e.g.

```sh
qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o glass.frag.qsb glass.frag
```

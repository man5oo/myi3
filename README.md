# myi3

My i3 setup for Arch Linux, built on an HP Spectre x360 13 (Intel i7-5500U, integrated GPU).

It is a personal configuration, published as a reference. It is not a framework: read the
files, then copy what you like. Partially vibecoded so expect some bugs.

## Screenshots

| | |
|---|---|
| <img src="assets/screenshots/screenshot_1.jpg" alt="Screenshot 1" width="100%"> | <img src="assets/screenshots/screenshot_2.jpg" alt="Screenshot 2" width="100%"> |

## Features

- **Six palettes** (default, nord, gruvbox, catppuccin, tokyonight, dracula), changed from the
  launcher. One small generator writes the colour files.
- **Rofi menus** for everything: launcher, config browser, power menu, screenshots,
  monitors, media player, notes, clipboard, wallpapers, window switcher, power profiles.
- **i3blocks bar**: updates, bandwidth, volumes, CPU, memory, disk, temperature, volume, microphone, webcam, touchscreen, brightness, battery, date and time.
- **External monitor** script: extend, mirror, laptop only, external only.
- One shared library (`myi3/lib/common.sh`) and one machine file (`myi3/machine.conf`), so
  adapting to other hardware means editing a single, commented file.

## Layout

```
myi3/
├── README.md
├── assets/
│   ├── Instructions.md
│   ├── packages.txt
│   ├── packages-aur.txt
│   └── screenshots/
├── Wallpapers/
├── System/
├── firefox/
│   ├── user.js
│   └── chrome/
└── dotfiles/
    ├── .bash_profile
    ├── .bashrc
    ├── .xinitrc
    ├── .icons/
    └── .config/
        ├── i3/
        ├── myi3/
        ├── rofi/
        ├── conky/
        ├── alacritty/
        ├── dunst/
        ├── picom/
        ├── gtk-3.0/
        ├── gtk-4.0/
        ├── fastfetch/
        ├── pacseek/
        ├── batsignal/
        └── greenclip.toml
```

## Install

Full, step-by-step instructions are in [`assets/Instructions.md`](assets/Instructions.md).


```
git clone https://github.com/man5oo/myi3 ~/myi3 && cd ~/myi3
sudo pacman -S --needed - < assets/packages.txt
yay -S --needed - < assets/packages-aur.txt      # yay must be installed first
cp -a dotfiles/. ~/                              # back up ~/.config first
$EDITOR ~/.config/myi3/machine.conf              # outputs, devices, applications
```

Then log in on tty1: `~/.bash_profile` runs `startx` and i3 starts.

## Key bindings

`Mod` is the Super key. The full list is in the launcher (`Mod+i`, then "Keybindings").

| Keys | Action |
|---|---|
| `Mod+Return` | terminal |
| `Mod+Space` | application launcher |
| `Mod+i` | quick launcher: config, theme, notes, monitors, packages, mixer, logs |
| `Mod+m` | media player menu |
| `Mod+n` / `Mod+Shift+n` | notes / add a note |
| `Mod+c` | clipboard history |
| `Mod+w` | wallpaper picker |
| `Mod+y` / `Mod+t` | screen orientation / touchscreen on-off |
| `Mod+l` | lock screen |
| `Mod+Escape` | power menu |
| `Print` | screenshot menu |
| `Alt+Tab` | window switcher |
| `Mod+Shift+c` / `Mod+Shift+r` | reload / restart i3 |

## Troubleshooting

See the table at the end of [`assets/Instructions.md`](assets/Instructions.md).

# myi3: installation and configuration

i3 setup for an Arch Linux laptop (HP Spectre x360 13): i3 + i3blocks, rofi menus, dunst,
picom, Alacritty, GTK 3/4, Firefox, fastfetch and pacseek, all sharing one colour palette.

## 1. Hardware

| Component | Spec |
|---|---|
| CPU | Intel Core i7-5500U, Broadwell, 2c/4t, 2.4-3.0 GHz |
| GPU | Intel HD Graphics 5500 (integrated) |
| RAM | 8 GB LPDDR3 |
| Display | 13.3" IPS, 2560x1440 panel, used at 1920x1080 (`INT_MODE` in `machine.conf`) |
| Wi-Fi/BT | Intel Dual Band Wireless-AC 7265 (Wi-Fi 5 + Bluetooth 4.0) |
| Audio | Intel Broadwell-U Audio Controller |

On other hardware only `myi3/machine.conf` and the top of `i3/config` need to change (step 6).

## 2. Installation

Start from a working Arch Linux install with a normal user (sudo), network access and `git`.
Run everything as that user, not as root. The commands assume the repository was cloned to
`~/myi3`.

**1. Clone the repository**

```
git clone https://github.com/man5oo/myi3 ~/myi3
cd ~/myi3
```

**2. Official packages**

```
sudo pacman -S --needed - < assets/packages.txt
```

**3. yay and AUR packages**

`packages-aur.txt` holds `apple_cursor`, `pacseek`, `rofi-greenclip` and `i3lock-color`.

```
cd /tmp && git clone https://aur.archlinux.org/yay.git
cd yay && makepkg -si
cd ~/myi3
yay -S --needed - < assets/packages-aur.txt
```

**4. Back up and copy the dotfiles**

`cp -a` overwrites files with the same name: back up your current configuration first.

```
mkdir -p ~/backup-config && cp -a ~/.config ~/.bashrc ~/.bash_profile ~/.xinitrc ~/backup-config/
cp -a dotfiles/. ~/
```

The files in `dotfiles/` are ready to use, including the generated colour files: there is
nothing to build.

**5. Folders and wallpapers**

```
xdg-user-dirs-update
mkdir -p ~/Pictures/Wallpapers ~/Pictures/Screenshots
cp Wallpapers/* ~/Pictures/Wallpapers/
```

`Wallpapers/` holds the default wallpaper, `wall-3.png`: it is `WALLPAPER_DEFAULT` in `machine.conf`, used
when no wallpaper has been picked yet. Put your own images in `~/Pictures/Wallpapers` as well; `Mod+w`
lists that folder.

**5b. Keyboard and touchpad (X server)**

`System/` has two X server snippets: Italian keyboard layout (`00-keyboard.conf`) and touchpad with natural
scrolling and tap to click (`30-touchpad.conf`). They are outside the home folder, so they are copied by hand:

```
sudo mkdir -p /etc/X11/xorg.conf.d
sudo cp System/*.conf /etc/X11/xorg.conf.d/
```

Edit `XkbLayout` in the first file for another layout. They apply at the next login.

**6. Hardware and preferences**

Edit `~/.config/myi3/machine.conf` (output names, devices, applications, folders). Every
line has a comment. Use `xrandr --query` for the outputs and `xinput list` for the
touchscreen. Then check the variables at the top of `~/.config/i3/config` (outputs,
workspaces, terminal, browser, startup `xrandr` and `xinput` lines): i3 cannot read shell
files, so a few values are written in both places.

**7. Services**

```
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon
```

**8. Log in**

Log in on tty1: `~/.bash_profile` runs `startx`, and `~/.xinitrc` loads the colours with
`xrdb` and starts i3. `Mod+i` opens the launcher (config, theme, monitor, mixer, keybindings
and more). `Mod` is the Super key.

**9. Firefox (optional)**

See "Firefox" in section 3.

## 3. Configuration

Everything is edited by hand; the only generated files are the colour files listed below.

| File | Content |
|---|---|
| `i3/config` | variables at the top: applications, font, outputs, workspaces, startup hardware, colour fallbacks |
| `i3/i3blocks.conf` | block intervals, signals, formats |
| `myi3/machine.conf` | devices, applications and folders used by scripts and blocks |
| `myi3/palette.conf` | one line, `PALETTE="name"`: the active palette |
| `myi3/palettes/*.conf` | the palettes (default, nord, gruvbox, catppuccin, tokyonight, dracula) |

Some values appear twice because i3 cannot read shell files: outputs, workspaces, the terminal,
the internal panel mode and the touchscreen name (`i3/config` and `machine.conf`). After changing
one of them, run `gen-config --check`: it lists the values that differ between the two files
(it never edits `i3/config`). The colour lines of `i3/config` only hold the
fallback of the default palette: the real colours come from `i3/i3-palette`, loaded by
`~/.xinitrc` with `xrdb` (package `xorg-xrdb`).

### Changing the palette

`Mod+i`, then "Theme", then click a palette (the strip shows its colours). Or edit `PALETTE=`
in `myi3/palette.conf` and run:

```
~/.config/myi3/gen-config            # write the colour files
~/.config/myi3/gen-config --list     # available palettes
~/.config/myi3/gen-config --check    # exit 1: generated files out of date; exit 5: i3/config and machine.conf disagree
xrdb -merge ~/.config/i3/i3-palette && i3-msg reload     # i3 colours (the theme menu does this)
```

`gen-config` writes `i3/i3-palette` (X resources), `rofi/colors.rasi`, `alacritty/colors.toml`,
`dunst/dunstrc.d/10-colors.conf`, `gtk-3.0/colors.css`, `gtk-4.0/colors.css`,
`pacseek/colors.json`, `conky/colors.lua` and, when a Firefox profile is set, `chrome/palette.css`.

If one file cannot be written, the others are still generated. At the end it prints a recap:
`+` written, `=` unchanged, `!` not generated (with the reason). The exit code is 0 when
everything was generated, 4 when some files were not, 3 when the palette itself is invalid
(nothing is written). `gen-config` never runs by itself: only when you run it or pick a theme.

Your own palette: copy a file in `myi3/palettes/`, change the colours, set `PALETTE` to its
name. All 15 colours are `#RRGGBB`. Only dark palettes fit: the GTK and Firefox settings are dark.

The theme menu updates i3 (windows and bar), Alacritty, dunst, rofi, the Conky notes (at their next
redraw, within 5 seconds), pacseek (next start) and Firefox (with `FIREFOX_PROFILE` set). fastfetch uses the terminal blue, so it follows too.
Bar blocks take the new colours at their next refresh; the `color=` of the separators in
`i3/i3blocks.conf` is written by hand. Restart Firefox and GTK apps to see the change there.

### Firefox

The `firefox/` folder of the repository is not part of `dotfiles/`. It never contains
personal data: only `user.js`, `chrome/userChrome.css` and the generated `chrome/palette.css`.

1. Open `about:support` and read "Profile Folder" (for example
   `~/.config/mozilla/firefox/xxxxxxxx.default-release`).
2. Copy `user.js` into that folder and the `chrome/` folder inside it:

   ```
   PROFILE=~/.config/mozilla/firefox/xxxxxxxx.default-release
   cp ~/myi3/firefox/user.js "$PROFILE"/
   cp -a ~/myi3/firefox/chrome "$PROFILE"/
   ```

   Files in the parent folder (`~/.config/mozilla/firefox/`) are ignored by Firefox.
3. Set `FIREFOX_PROFILE="$HOME/.config/mozilla/firefox/xxxxxxxx.default-release"` in
   `machine.conf` (use `$HOME`, not `~` inside quotes) so that `gen-config` keeps `palette.css`
   up to date, or run `gen-config --firefox <profile>` once.
4. Restart Firefox.

### Notes

Desktop notes: one `.txt` file per note in `~/Notes/` (`NOTES_DIR` in `machine.conf`). The first
line is the title. Hidden notes live in `~/Notes/archive/`. The notes folder is personal data and
is not part of the repository.

| Keys | Action |
|---|---|
| `Mod+n` (or `Mod+i`, "Notes") | menu: new note, quick note, pick a note to edit, hide or delete it, hidden notes |
| `Mod+Shift+n` | quick note: type one line in rofi, press Enter |

A long note opens in `EDITOR` (`machine.conf`). Set `EDITOR_IN_TERMINAL=true` if it is a terminal
editor such as nvim or nano. Notes created and never written to are removed after a day.
The script is `i3/scripts/notes` (`notes menu`, `notes add`, `notes new`).

The notes are shown on the desktop by Conky (package `conky`, started by `i3/config`): one card per
note, newest first, in the top right corner, below all windows and on every workspace. Hidden notes
and empty notes are not shown. The cards are redrawn every 5 seconds, so a saved note appears by itself.

- `conky/conky.conf`: window position and size (`alignment`, `gap_x`, `gap_y`, `minimum_width`,
  `minimum_height`) and the refresh time (`update_interval`). The window type is `override` on purpose:
  with `desktop` i3 would treat it as a floating window above the tiled ones. Transparency needs picom.
  After editing: `pkill conky; conky -c ~/.config/conky/conky.conf &`.
- `conky/notes.lua`: look of the cards (`STYLE` at the top: font, sizes, spacing, maximum lines per
  note). Cards that do not fit the height end with "+N more". Colours are read from
  `conky/colors.lua`, generated by `gen-config` (so the theme menu changes them); without that file
  the default palette is used.
- Check that your Conky has Lua cairo support: `conky --version | grep -i cairo`.

### Weather

A weather card on the desktop (top right), drawn by a second Conky (`conky/weather.conf`, started by
`i3/config`): current temperature, conditions, feels like, today's maximum and minimum, wind,
humidity, chance of rain and the next four days. It is semi-transparent (needs picom), sits below
all windows and shows on every workspace. Data: [Open-Meteo](https://open-meteo.com), free, no
account (credit shown on the card, as their licence asks).

- `myi3/machine.conf`: `WEATHER_CITY` (`"Lyon"`, `"Paris, France"`; empty = the place is found from your IP
  address and checked again every 6 hours, which with a VPN is the VPN exit) and `WEATHER_UNITS`
  (`metric` = °C and km/h, `imperial` = °F and mph). The city is looked up once and remembered.
  A change is applied within 5 minutes, or at once with `~/.config/i3/scripts/weather -f`.
- `i3/scripts/weather`: downloads the data into `~/.cache/myi3/weather.txt`. Conky runs it every 5 minutes;
  it downloads only when the data is older than 30 minutes (`REFRESH_MIN`). Without network the last data
  stays and the card says "old data" after 2 hours. Needs `curl` and `jq`.
- `conky/weather.lua`: what to show (`SHOW`: feels like, details, sunrise/sunset, forecast, credit), number of
  forecast days, the look (`STYLE`: font, sizes, `alpha` of the background) and all texts (`TEXT`, `CONDITIONS`,
  day names) at the top, so it can be translated. The icons are Nerd Font glyphs (package
  `ttf-jetbrains-mono-nerd`, `icon_font` in `STYLE`). Colours come from `conky/colors.lua` like the notes.
- `conky/weather.conf`: position and size. The notes are drawn at the top left and the weather at the top right;
  if you move one of them onto the other, change `alignment`, `gap_x` and `gap_y`. After editing: `pkill -f weather.conf; conky -c ~/.config/conky/weather.conf &`.

### External volumes

The `volumes` block in the bar shows USB disks and phones. Dim: nothing connected. Bright: connected
but not mounted. Accent colour with a number: that many volumes are mounted (udisks mounts under
`/run/media/<user>/`, phones as `mtp:` folders in gvfs). The block reads only `/proc/mounts` and a few
folders, no external programs. It refreshes every 5 seconds and at once after an action in the menu.

A left click opens the menu (`i3/scripts/volumes`): first entry opens the file manager
(`FILE_MANAGER` in `machine.conf`), then one line per volume. Enter on a volume gives: Open, Mount or
Unmount, Eject (disks: unmounts every partition and powers the disk off), Back. After a mount you
are asked whether to open it.

- Needs `udisks2`, `gvfs`, `gvfs-mtp` and `libmtp` (`packages.txt`). Thunar's own mounting keeps working.
- Phones: unlock the phone and choose "File transfer" in its USB notification, or it is not seen.
- `VOLUMES_IGNORE` in `machine.conf`: words; volumes whose name or label contains one are hidden
  (for example a card reader that is always connected).
- The block label and colours can be set in `i3blocks.conf` (`LABEL`, `NONE_COLOR`, `DETECTED_COLOR`,
  `MOUNTED_COLOR`).
- Optional, instant refresh when a device is plugged or removed (needs root, outside the repository):
  create `/etc/udev/rules.d/99-i3blocks-volumes.rules` with
  `SUBSYSTEM=="block", ACTION=="add|remove", RUN+="/usr/bin/pkill -RTMIN+14 -x i3blocks"` and run
  `sudo udevadm control --reload`. Without it the bar catches up within 5 seconds.

### Cursor

The cursor theme (macOS) is set in three places on purpose, each read by different applications:
`XCURSOR_THEME` and `XCURSOR_SIZE` in `~/.xinitrc`, `gtk-cursor-theme-name` in the GTK 3 and 4
`settings.ini`, and the fallback `~/.icons/default/index.theme`. To change it, edit all three.
If you have an old `~/.icons/index.theme`, move it to `~/.icons/default/`.

### Tiling

`autotiling` (started from `i3/config`) sets the split direction of the focused window by its
shape: wide windows split side by side, tall ones top and bottom. Three windows open as 1 | 2
with the third under the 2. It resets the direction at every focus change, so `Mod+h` and
`Mod+v` only last until then; `Mod+e` and moving windows still work. To stop it, remove the
`autotiling` line from `i3/config`.

### Windows

`Alt+Tab` opens a strip of window icons (rofi window mode, theme `rofi/window-switcher-menu.rasi`).
`i3/scripts/window-switcher` counts the windows and sets the strip width, because rofi cannot size
itself to its content; if you change the icon size in the theme, change `SLOT` in the script.
Keep `spacing: 0px` in the theme's `listview`: with any spacing the last icons do not fit and the strip
looks too wide.

A window without an icon leaves an empty slot. rofi looks the icon up by the lowercased window class, so a
class that Papirus names with capitals is not found. The repository ships `~/.icons/hicolor/scalable/apps/alacritty.svg`
(a link to the Papirus icon) for Alacritty; for another program add a link the same way, or set `ICON_MAP`
in `i3/scripts/overview` (overview only).

`Mod+o` opens the overview (`i3/scripts/overview`): all windows of all workspaces in a two-column
grid, ordered by workspace (scratchpad windows last), the current window selected. Type to filter,
Enter goes to the window (a hidden scratchpad window is shown). Urgent windows are red.
The grid grows with the number of windows up to `MAX_ROWS`, then scrolls.

What each cell shows is set in the CONFIG block at the top of the script: `CELL` has one template
per line, with `{placeholders}`:

| Placeholder | Value |
|---|---|
| `{ws}` `{class}` `{instance}` `{title}` `{output}` | workspace, program, instance, window title, monitor |
| `{type}` `{size}` `{layout}` `{marks}` | window type, width x height, layout of the parent container, i3 marks |
| `{urgent}` `{sticky}` `{scratch}` `{float}` `{fullscreen}` `{focused}` | the matching `GLYPH_*` when true, nothing otherwise |

The default is workspace and program, then monitor and the urgent, sticky and scratchpad glyphs,
then the title. An empty value leaves no gap; a template set to `""` drops that line. Icons come
from the lowercased program class: add exceptions to `ICON_MAP`.

### Rofi themes

Every menu has its own file in `~/.config/rofi/` that imports `config.rasi`. `config.rasi` holds how
everything looks (search field, list, rows, icons, buttons), so a menu file only says which parts it uses
(`children`), its width, the number of `lines` or `columns` and its texts (`placeholder`).
The sizes are variables at the top of `config.rasi`:

| Variable | Used for |
|---|---|
| `w-menu` `w-notes` `w-large` | window width: small menus (400px), notes (600px), default and big menus (800px) |
| `radius` `border-w` | corners and border width of windows, search field, rows and buttons |
| `pad-window` `pad-field` `pad-item` `gap` | spacing of the window, search field and buttons, list rows, and the gap between them |
| `icon-grid` `icon-list` `icon-wall` | icon size in the app menu, the overview and the wallpaper picker |

Change a value there and every menu follows (colours are in the generated `colors.rasi`). In a menu file
use the variable, for example `window { width: @w-notes; }`.

### fastfetch and pacseek

`fastfetch/config.jsonc` and `pacseek/config.json` are plain config files. pacseek reads
`pacseek/colors.json` (generated) because `config.json` has `"ColorScheme": "Custom"`.
pacseek installs through `yay`.

### Scripts

- Shebang `#!/usr/bin/env bash`, `set -uo pipefail`, `source` of `myi3/lib/common.sh`.
- Exit codes: 0 ok, 1 error, 2 usage, 3 missing dependency or file.
- `DEBUG=1 <script>` writes a trace to `~/.cache/myi3/<script>.debug`.
- Signal numbers of the blocks: `i3blocks.conf` and `MYI3_SIGNAL` in `lib/common.sh` must match.
- Keybinding list: `i3/scripts/shortcuts` reads the `##` comments above each `bindsym`.
- Check scripts with `shellcheck -x` (settings in `.shellcheckrc`).

## 4. Troubleshooting

| Problem | What to check |
|---|---|
| i3 colours stay default | `~/.xinitrc` must run `xrdb -merge ~/.config/i3/i3-palette` before `exec i3` (`xorg-xrdb` installed); then `i3-msg reload` |
| Theme menu says "Theme not applied" | run `~/.config/myi3/gen-config` in a terminal to see the error |
| Firefox does not follow the theme | `user.js` and `chrome/` must be inside the active profile (`about:support`) |
| Wrong or missing hardware (battery, network, touchscreen) | the matching line in `myi3/machine.conf` |
| Battery shows no remaining time or power | the kernel gives no `current_now`/`power_now` for some batteries: the time is then estimated from the charge history (shown like a normal reading, after about 2 minutes on battery or charger). The history is a small file in `$XDG_RUNTIME_DIR` and restarts after a suspend or a status change |
| Volumes block stays dim with a USB disk or phone connected | disk: `ls /dev/disk/by-id/usb-*`; phone: unlocked, "File transfer" chosen, `libmtp` installed, and `grep -l ID_MTP_DEVICE /run/udev/data/*` lists a file |
| Phone does not mount from the menu | `gvfs-mtp` installed; check what `gio mount -l` prints with the phone connected |
| Weather card says "No weather data yet" | run `~/.config/i3/scripts/weather -f` in a terminal; the log is `~/.cache/myi3/weather.log`. Needs network, `curl` and `jq` |
| Weather shows the wrong city | set `WEATHER_CITY` in `machine.conf` (with a VPN the detected place is the VPN exit) |
| Weather icons show as boxes | `fc-list` must list "JetBrainsMono Nerd Font" (package `ttf-jetbrains-mono-nerd`); the name is `icon_font` in `conky/weather.lua` |
| A window has no icon in Alt+Tab (empty slot) | `ls /usr/share/icons/Papirus/64x64/apps/ \| grep -i <class>`: if the file has capitals, link it as a lowercase name under `~/.icons/hicolor/scalable/apps/` |
| rofi theme errors | run `gen-config`: `rofi/colors.rasi` must exist |
| Bar block not updating after a key press | signal number in `i3blocks.conf` vs `MYI3_SIGNAL` in `lib/common.sh` |

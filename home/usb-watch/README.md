# USB Watch (Linux)

Lists USB devices currently visible to Linux, then watches udev for USB connect/disconnect events. It reports data connections only; it cannot tell whether a device is charging. It combines duplicate notices from USB and input-device events so one plug or unplug does not spam the screen. When a device disappears, it says “Went offline” because Linux cannot tell whether it was switched off, unplugged, or lost its connection. A fully powered-off device with no active USB signal may be invisible to the computer. The program does not read keystrokes or other input data.

Requires Python 3 and `udevadm` for live monitoring. No Python packages are needed.

```sh
./install.sh               # install the `usb-watch` terminal command
usb-watch                  # list devices, then watch for changes
usb-watch --list            # list devices and exit
```

The installer puts the command in `~/.local/bin` by default. Pass a directory to install elsewhere, for example `./install.sh /usr/local/bin`. Stop live monitoring with Ctrl+C. If udev denies access to its event monitor, run it with `sudo`.

#!/usr/bin/env python3
"""List USB devices and watch for USB and USB input hotplug events on Linux."""

import argparse
import os
import re
import shlex
import shutil
import subprocess
import sys
import textwrap
import time
from pathlib import Path


USB_DEVICES = Path("/sys/bus/usb/devices")
USE_COLOR = sys.stdout.isatty() and "NO_COLOR" not in os.environ and os.environ.get("TERM") != "dumb"
KNOWN_DEVICES = {}
RECENT_EVENTS = {}
DUPLICATE_WINDOW = 1.5


def style(text, *codes):
    if not USE_COLOR:
        return text
    return f"\033[{';'.join(codes)}m{text}\033[0m"


def print_banner():
    print(style("🔌  USB DEVICE CHECKER", "1", "36"))
    print(style("Shows USB connections—not whether a device is charging.", "2"))
    print(style("─" * 54, "90"))


def read_attr(path):
    try:
        return path.read_text(encoding="utf-8").strip()
    except (OSError, UnicodeError):
        return ""


def is_root_hub(name):
    return name.startswith("usb") and name[3:].isdigit()


def is_hid(device):
    if read_attr(device / "bDeviceClass") == "03":
        return True
    return any(read_attr(interface / "bInterfaceClass") == "03"
               for interface in device.parent.glob(f"{device.name}:*"))


def device_kind(name, hid=False):
    text = name.lower()
    kinds = (
        (("webcam", "camera"), "Webcam", "📷"),
        (("bluetooth",), "Bluetooth adapter", "📶"),
        (("keyboard",), "Keyboard", "⌨️"),
        (("mouse", "trackball"), "Mouse", "🖱️"),
        (("gamepad", "game controller", "joystick"), "Game controller", "🎮"),
        (("flash drive", "thumb drive", "mass storage", "storage", "ssd", "sd card"), "Storage drive", "💾"),
        (("pixel", "galaxy", "android", "phone", "motorola edge", "iphone"), "Phone", "📱"),
    )
    for words, kind, icon in kinds:
        if any(word in text for word in words):
            return kind, icon
    if hid:
        return "Input device", "🎛️"
    return "USB device", "🔹"


def remember_device(devpath, name, vendor):
    if devpath:
        KNOWN_DEVICES[devpath] = (name, vendor)


def physical_device_path(devpath):
    parts = devpath.strip("/").split("/")
    for index, part in enumerate(parts):
        if re.fullmatch(r"\d+-\d+(?:\.\d+)*", part):
            return "/" + "/".join(parts[:index + 1])
    return devpath


def print_device_card(index, name, vendor, hid):
    width = max(40, min(72, shutil.get_terminal_size((80, 24)).columns - 4))
    kind, icon = device_kind(name, hid)
    title = f"{index:02}  {icon}  {kind}"
    line = f"  ╭─ {title} " + "─" * max(2, width - len(title) - 7) + "╮"
    print(style(line, "90"))
    fields = [name]
    if vendor and vendor.casefold() not in name.casefold():
        fields.append(f"Made by {vendor}")
    for field in fields:
        for row in textwrap.wrap(field, width=max(20, width - 8)) or [""]:
            print(f"  │  {style(row, '2') if field.startswith('Made by ') else row}")
    print(style(f"  ╰{'─' * (width - 4)}╯", "90"))


def list_devices():
    if not USB_DEVICES.is_dir():
        print(style("USB sysfs is unavailable; run this program on Linux.", "31"), file=sys.stderr)
        return 1

    devices = []
    for device in sorted(USB_DEVICES.iterdir()):
        if is_root_hub(device.name):
            continue
        vendor_id = read_attr(device / "idVendor")
        product_id = read_attr(device / "idProduct")
        if not vendor_id or not product_id:
            continue
        vendor = read_attr(device / "manufacturer")
        product = read_attr(device / "product")
        name = product or vendor or "Unknown USB device"
        try:
            devpath = "/" + device.resolve().relative_to(Path("/sys")).as_posix()
        except (OSError, ValueError):
            devpath = ""
        remember_device(devpath, name, vendor)
        devices.append((name, vendor, is_hid(device)))

    print_banner()
    count = len(devices)
    noun = "device" if count == 1 else "devices"
    print(style(f"{count} {noun} plugged in right now", "1"))
    if devices:
        for index, (name, vendor, hid) in enumerate(devices, start=1):
            print()
            print_device_card(index, name, vendor, hid)
    else:
        print(f"\n  {style('Nothing is plugged in yet.', '2')}")
    print(style("\nOnly devices visible over USB can be listed; a fully powered-off device may be invisible.", "2"))
    print(style("No listing does not tell you whether a device is receiving power.", "2"))
    return 0


def parse_event(lines):
    properties = {}
    for line in lines:
        try:
            fields = shlex.split(line)
        except ValueError:
            fields = [line]
        for field in fields:
            if "=" in field:
                key, value = field.split("=", 1)
                properties[key] = value
    return properties


def report_event(properties):
    action = properties.get("ACTION")
    subsystem = properties.get("SUBSYSTEM")
    devpath = properties.get("DEVPATH", "")
    if action not in {"add", "remove"}:
        return

    if subsystem == "usb" and properties.get("DEVTYPE") == "usb_device":
        hid = False
    elif subsystem == "input" and (
        properties.get("ID_BUS") == "usb" or "/usb" in devpath.lower()
    ):
        hid = True
    else:
        return

    device_path = physical_device_path(devpath)
    now = time.monotonic()
    for old_path, (_, event_time) in tuple(RECENT_EVENTS.items()):
        if now - event_time >= DUPLICATE_WINDOW:
            RECENT_EVENTS.pop(old_path, None)
    previous = RECENT_EVENTS.get(device_path)
    if previous and previous[0] == action and now - previous[1] < DUPLICATE_WINDOW:
        if action == "remove":
            KNOWN_DEVICES.pop(device_path, None)
        return
    RECENT_EVENTS[device_path] = (action, now)

    if subsystem == "input":
        name = properties.get("NAME", "").strip('"')
        name = name or properties.get("ID_MODEL") or "Input device"
        vendor = properties.get("ID_VENDOR", "")
    else:
        name = properties.get("ID_MODEL") or properties.get("PRODUCT", "").replace("/", " ") or "USB device"
        vendor = properties.get("ID_VENDOR", "")
    name = name.replace("_", " ")
    if action == "remove" and device_path in KNOWN_DEVICES:
        name, vendor = KNOWN_DEVICES.pop(device_path)
    elif action == "add":
        remember_device(device_path, name, vendor)

    kind, icon = device_kind(name, hid)
    connected = action == "add"
    verb = "Plugged in" if connected else "Went offline"
    marker = style("✓", "32", "1") if connected else style("!", "33", "1")
    verb_color = "32" if connected else "33"
    timestamp = style(time.strftime("%H:%M:%S"), "2")
    print(f"\n{style('─' * 54, '90')}")
    print(f"{timestamp}  {marker} {style(verb, '1', verb_color)} — {icon} {style(kind, '1')}")
    print(f"           {name}", flush=True)
    if vendor and vendor.casefold() not in name.casefold():
        print(f"           {style(f'Made by {vendor}', '2')}", flush=True)
    if not connected:
        print(f"           {style('It may be switched off, unplugged, or have lost its USB connection.', '2')}", flush=True)


def watch():
    udevadm = shutil.which("udevadm")
    if not udevadm:
        print("udevadm is required for live monitoring (usually provided by systemd-udev).", file=sys.stderr)
        return 1

    command = [
        udevadm, "monitor", "--udev", "--property",
        "--subsystem-match=usb", "--subsystem-match=input",
    ]
    try:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, text=True, bufsize=1)
    except OSError as error:
        print(f"Could not start udevadm: {error}", file=sys.stderr)
        return 1

    print(f"\n{style('👀  LIVE WATCH IS ON', '1', '32')}")
    print("Plug in or unplug a device and I’ll tell you what changed.")
    print(style("A fully powered-off device may be invisible to the computer.\n", "2"))
    print(style("Charging status isn’t measured; check the device’s battery icon.\n", "2"))
    print(f"{style('Press Ctrl+C when you’re done.\n', '2')}", flush=True)
    event = []
    try:
        for line in process.stdout:
            if line.strip():
                event.append(line.rstrip("\n"))
            elif event:
                report_event(parse_event(event))
                event.clear()
    except KeyboardInterrupt:
        pass
    finally:
        process.terminate()
        process.wait()
        if process.stdout:
            process.stdout.close()

    if process.returncode not in (0, -15):
        print(f"udevadm monitor exited with status {process.returncode}.", file=sys.stderr)
        return 1
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true", help="list connected USB devices and exit")
    args = parser.parse_args()

    status = list_devices()
    if status or args.list:
        return status
    return watch()


if __name__ == "__main__":
    raise SystemExit(main())

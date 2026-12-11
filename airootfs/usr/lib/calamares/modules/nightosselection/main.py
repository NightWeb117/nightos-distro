#!/usr/bin/env python3
# NightOS: hands the "Online install" choices over to nightos-postinstall, and gives the new system working DNS
# for the online steps (its /etc/resolv.conf points into /run, which is empty inside the installer's chroot).
import os

import libcalamares


def pretty_name():
    return "Saving software choices"


def run():
    gs = libcalamares.globalstorage
    root = gs.value("rootMountPoint")
    if not root:
        return ("No target", "The installer has no target system mounted.")

    chosen = []
    for op in gs.value("packageOperations") or []:
        for key in ("install", "try_install"):
            for p in op.get(key) or []:
                name = p.get("package") if isinstance(p, dict) else p
                if name and name not in chosen:
                    chosen.append(name)
    os.makedirs(os.path.join(root, "var/lib/nightos"), exist_ok=True)
    with open(os.path.join(root, "var/lib/nightos/install-selection"), "w") as f:
        f.write("\n".join(chosen) + "\n")
    libcalamares.utils.debug("NightOS selection: " + " ".join(chosen))

    resolv = os.path.join(root, "etc/resolv.conf")
    try:
        with open("/etc/resolv.conf") as f:
            content = f.read()
        if os.path.lexists(resolv):
            os.remove(resolv)
        with open(resolv, "w") as f:
            f.write(content)
    except OSError as e:
        libcalamares.utils.warning("couldn't copy resolv.conf: " + str(e))
    return None

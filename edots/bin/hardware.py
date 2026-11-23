#!/usr/bin/env python3
"""Edots hardware profile.

The same numbers `install.sh --hardware` prints, exposed as a stable command so
the bar, Settings and a future assistant can read one machine-readable picture
of the PC instead of poking at a dozen files.

Usage:
  edots hardware            human-readable profile
  edots hardware --json     JSON (schema 2, same shape as hardware.json)

Schema 2 is written by the installer to
~/.local/state/edots/hardware.json; this helper mirrors it exactly.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

SCHEMA = 2
HOME = Path.home()


def sh(cmd):
    """Run a command quietly; return stdout or ""."""
    try:
        out = subprocess.run(
            cmd, capture_output=True, text=True, timeout=5, check=False
        )
        return out.stdout or ""
    except (OSError, subprocess.SubprocessError):
        return ""


def read(path):
    try:
        return Path(path).read_text(errors="replace")
    except OSError:
        return ""


def os_release():
    env = {}
    for line in read("/etc/os-release").splitlines():
        if "=" in line:
            key, _, value = line.partition("=")
            env[key] = value.strip().strip('"')
    return env


def os_info():
    env = os_release()
    return {
        "distro": env.get("PRETTY_NAME") or env.get("NAME") or "Linux",
        "kernel": os.uname().release,
        "arch": os.uname().machine,
    }


def cpu_info():
    vendor = model = ""
    flags = set()
    for line in read("/proc/cpuinfo").splitlines():
        key, _, value = line.partition(":")
        key = key.strip()
        value = value.strip()
        if key == "vendor_id" and not vendor:
            vendor = value
        elif key == "model name" and not model:
            model = value
        elif key == "flags":
            flags.update(value.split())
    threads = os.cpu_count() or 1
    cores = threads
    pairs = {
        line for line in sh(["lscpu", "-p=CORE,SOCKET"]).splitlines()
        if line and not line.startswith("#")
    }
    if pairs:
        cores = len(pairs)
    return {
        "vendor": vendor,
        "model": model,
        "cores": cores,
        "threads": threads,
        "avx2": "avx2" in flags,
    }


def memory_info():
    totals = {"MemTotal": 0, "SwapTotal": 0}
    for line in read("/proc/meminfo").splitlines():
        key, _, rest = line.partition(":")
        if key in totals:
            m = re.search(r"\d+", rest)
            if m:
                totals[key] = int(m.group()) // 1024
    return {"total_mb": totals["MemTotal"], "swap_mb": totals["SwapTotal"]}


VENDOR_IDS = {"0x8086": "intel", "0x1002": "amd", "0x1022": "amd", "0x10de": "nvidia"}
VENDOR_NAMES = {"intel": "Intel", "amd": "AMD", "nvidia": "NVIDIA"}


def gpu_info():
    names = []
    vendors = []
    output = sh(["lspci"])
    for line in output.splitlines():
        if not re.search(r"(VGA compatible|3D controller|Display controller)", line, re.I):
            continue
        name = line.split(": ", 1)[1] if ": " in line else line
        names.append(name)
        lowered = name.lower()
        if re.search(r"\bnvidia\b", lowered):
            vendors.append("nvidia")
        elif re.search(r"\b(amd|ati|radeon)\b", lowered):
            vendors.append("amd")
        elif re.search(r"\bintel\b", lowered):
            vendors.append("intel")
    if not names:
        for card in sorted(Path("/sys/class/drm").glob("card[0-9]/device/vendor")):
            vendor = read(card).strip()
            kind = VENDOR_IDS.get(vendor)
            if not kind:
                continue
            vendors.append(kind)
            names.append(VENDOR_NAMES[kind])
    vendors = list(dict.fromkeys(vendors))

    vram_mb = 0
    for mem in Path("/sys/class/drm").glob("card[0-9]/device/mem_info_vram_total"):
        try:
            vram_mb = max(vram_mb, int(read(mem).strip()) // 1048576)
        except ValueError:
            pass
    out = sh(["nvidia-smi", "--query-gpu=memory.total", "--format=csv,noheader,nounits"])
    for line in out.splitlines():
        digits = re.sub(r"\D", "", line)
        if digits:
            vram_mb = max(vram_mb, int(digits))
    return {"names": " · ".join(names), "vendors": vendors, "vram_mb": vram_mb}


def disk_info():
    source = sh(["findmnt", "-n", "-o", "SOURCE", "/"]).strip().split("[")[0]
    base = sh(["lsblk", "-no", "PKNAME", source]).strip().splitlines()
    base = base[0] if base else os.path.basename(source or "unknown")
    kind = "unknown"
    if base.startswith("nvme"):
        kind = "nvme"
    else:
        rotational = read(f"/sys/block/{base}/queue/rotational").strip()
        if rotational == "0":
            kind = "ssd"
        elif rotational == "1":
            kind = "hdd"
    usage = shutil.disk_usage(HOME)
    gb = 1024 ** 3
    return {"kind": kind, "free_gb": usage.free // gb, "total_gb": usage.total // gb}


def machine_info():
    laptop = bool(list(Path("/sys/class/power_supply").glob("BAT*")))
    chassis = read("/sys/class/dmi/id/chassis_type").strip()
    if chassis in {"8", "9", "10", "14"}:
        laptop = True
    vm_kind = sh(["systemd-detect-virt", "--vm"]).strip()
    if vm_kind in {"none", ""}:
        vm_kind = ""
    return {
        "laptop": laptop,
        "uefi": Path("/sys/firmware/efi").is_dir(),
        "virtual": bool(vm_kind),
        "vm_kind": vm_kind,
    }


def profile_info(cpu, memory, gpu):
    ram = memory["total_mb"]
    threads = cpu["threads"]
    vram = gpu["vram_mb"]

    if ram < 6144 or threads < 4:
        tier, effects = "low", "minimal"
    elif ram >= 15000 and threads >= 8:
        tier, effects = "high", "full"
    else:
        tier, effects = "mid", "balanced"

    accel = "gpu" if vram >= 3000 else "cpu"
    budget = vram - 768 if accel == "gpu" else ram // 2 - 1024
    budget = max(budget, 0)
    model, size = "", ""
    if budget >= 6500 and accel == "gpu":
        model, size = "qwen2.5:7b", "4.7 GB"
    elif budget >= 3000:
        model, size = "qwen2.5:3b", "1.9 GB"
    elif budget >= 1500:
        model, size = "qwen2.5:1.5b", "1.0 GB"
    elif budget >= 700:
        model, size = "qwen2.5:0.5b", "0.4 GB"
    if accel == "cpu" and not cpu["avx2"] and model in {"qwen2.5:3b", "qwen2.5:7b"}:
        model, size = "qwen2.5:1.5b", "1.0 GB"

    return {
        "tier": tier,
        "effects": effects,
        "llm": {"model": model, "size": size, "budget_mb": budget, "accel": accel},
    }


def build_jobs(cpu, memory):
    jobs = memory["total_mb"] // 1536 if memory["total_mb"] >= 1536 else 1
    return max(1, min(jobs, cpu["threads"], 16))


def microcode_package(cpu):
    """The package name this distro actually uses for CPU microcode."""
    family = {"GenuineIntel": "intel", "AuthenticAMD": "amd"}.get(cpu["vendor"], "")
    if not family:
        return ""
    env = os_release()
    ids = set(f"{env.get('ID', '')} {env.get('ID_LIKE', '')}".lower().split())
    if ids & {"debian", "ubuntu"}:
        return "intel-microcode" if family == "intel" else "amd64-microcode"
    if ids & {"fedora", "rhel"}:
        return "microcode_ctl" if family == "intel" else "linux-firmware"
    if "suse" in ids or "opensuse" in ids:
        return f"ucode-{family}"
    if "gentoo" in ids:
        return "sys-firmware/intel-microcode" if family == "intel" else "sys-firmware/amd-ucode"
    return f"{family}-ucode"


def hardware():
    cpu = cpu_info()
    memory = memory_info()
    gpu = gpu_info()
    machine = machine_info()
    return {
        "schema": SCHEMA,
        "generated": datetime.now().astimezone().isoformat(timespec="seconds"),
        "os": os_info(),
        "cpu": cpu,
        "memory": memory,
        "gpu": gpu,
        "disk": disk_info(),
        "machine": machine,
        "tuning": {"microcode": microcode_package(cpu), "build_jobs": build_jobs(cpu, memory)},
        "profile": profile_info(cpu, memory, gpu),
    }


def gb(mb):
    return (mb + 512) // 1024


def text(data):
    cpu = data["cpu"]
    memory = data["memory"]
    gpu = data["gpu"]
    machine = data["machine"]
    profile = data["profile"]
    tuning = data["tuning"]
    vendors = ",".join(gpu["vendors"]) or "none"
    vram = f" · {gpu['vram_mb']} MB VRAM" if gpu["vram_mb"] > 0 else ""
    llm = profile["llm"]
    ai = (
        f"{llm['model']} (~{llm['size']}, {llm['accel']})"
        if llm["model"]
        else "none — not enough memory for a useful local model"
    )
    avx2 = " · AVX2" if cpu["avx2"] else ""
    rows = [
        ("System", f"{data['os']['distro']} · {data['os']['kernel']} · {data['os']['arch']}"),
        ("CPU", f"{cpu['model'] or 'unknown'} · {cpu['cores']} cores / {cpu['threads']} threads{avx2}"),
        ("Memory", f"{gb(memory['total_mb'])} GB RAM · {gb(memory['swap_mb'])} GB swap"),
        ("GPU", f"{gpu['names'] or 'none detected'}{vram}"),
        ("Disk", f"{data['disk']['kind']} · {data['disk']['free_gb']} GB free of {data['disk']['total_gb']} GB"),
        (
            "Machine",
            f"{'laptop' if machine['laptop'] else 'desktop'} · "
            f"{'UEFI' if machine['uefi'] else 'BIOS'} · "
            f"{'virtual (' + (machine['vm_kind'] or 'vm') + ')' if machine['virtual'] else 'physical'}",
        ),
        ("Profile", f"tier {profile['tier']} · effects {profile['effects']}"),
        ("Local AI", ai),
        ("Tuning", f"microcode {tuning['microcode'] or 'unknown'} · GPUs {vendors} · build jobs {tuning['build_jobs']}"),
    ]
    for label, value in rows:
        print(f"  {label:<9} {value}")


def main():
    parser = argparse.ArgumentParser(
        prog="edots hardware",
        description="Print the detected hardware profile (or JSON with --json).",
    )
    parser.add_argument("-j", "--json", action="store_true", help="emit JSON")
    args = parser.parse_args()
    data = hardware()
    if args.json:
        json.dump(data, sys.stdout, ensure_ascii=False, indent=2)
        sys.stdout.write("\n")
    else:
        text(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())

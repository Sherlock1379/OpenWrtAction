#!/usr/bin/env python3
"""Render X86 selections from the upstream seed, then check Kconfig and images."""
import argparse
import ipaddress
import json
import os
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PLATFORMS = ("openwrt", "immortalwrt")
SEED = "x86/64/DEVICE_generic.config"
NAME = r"[A-Za-z0-9][A-Za-z0-9+._-]*"
# sched-bpf packages act_bpf.ko, but its Makefile does not select sched-core
# (the provider of CONFIG_NET_CLS_ACT). Keep the pair in every rendered seed.
REQUIRED = {"udp2raw", "dropbear", "luci-compat", "dnsmasq-full",
            "kmod-sched-core", "kmod-sched-bpf"}
# Keep the network stack, drivers, translations and dependency choices in the seed.
# Do not retain standalone services just because a removed app enabled them.
EXTRAS = {"luci-app-nikki", "luci-app-ksmbd", "luci-app-netdata"}
UNUSED = set("""acme-acmesh acme-acmesh-dnsapi banip openssh-keygen openssh-sftp-client
openvpn-openssl wsdd2 netdata ksmbd-server adguardhome mosdns ddns-go zerotier
cloudflared keepalived udpxy tailscale rustdesk-server""".split())


def settings():
    p = json.loads((HERE / "firmware.json").read_text(encoding="utf-8"))
    if tuple(p["sources"]) != PLATFORMS or p["profile"] != "X86":
        raise ValueError("Only openwrt/X86 and immortalwrt/X86 are supported")
    ipaddress.IPv4Address(p["lan"])
    return p


def catalog(doc):
    sections = {}
    section = None
    active = False
    for line in doc.splitlines():
        if line.startswith("## "):
            active = "featured plugins" in line.lower()
            section = None
        elif active and line.startswith("### "):
            section = line[4:].strip()
        elif active and section:
            m = re.fullmatch(r"CONFIG_PACKAGE_(" + NAME + r")(?:=[ym])?", line.strip())
            if m:
                sections.setdefault(section, set()).add(m[1])
            elif "CONFIG_PACKAGE_" in line and not line.strip().startswith("#"):
                raise ValueError("Unexpected Featured Plugins syntax: " + line)
    themes = [v for k, v in sections.items() if "ui themes and interfaces" in k.lower()]
    if len(themes) != 1 or len(sections) < 5 or "luci-theme-argon" not in themes[0]:
        raise ValueError("Featured Plugins format changed. Check section names before syncing.")
    return set().union(*sections.values()), themes[0]


def selection(p, doc):
    all_items, themes = catalog(doc)
    requested = set().union(*p["keep"].values()) | themes
    blocked = set(p["exclude"]) - themes
    if requested & blocked or not all(re.fullmatch(NAME, v) for v in requested | blocked):
        raise ValueError("Invalid package or conflicting selection")
    pending = all_items - requested - blocked
    return requested, blocked | pending | (EXTRAS - requested), pending


def render(seed, keep, block):
    opts = {}
    for line in seed.splitlines():
        m = re.fullmatch(r"(?:# )?(CONFIG_[^= ]+)(?:=.*| is not set)", line.strip())
        if not m:
            continue
        key = m[1]
        pkg = key[len("CONFIG_PACKAGE_"):] if key.startswith("CONFIG_PACKAGE_") else ""
        if pkg:
            if pkg in UNUSED or pkg.startswith("WECHATPUSH_") or pkg.startswith("luci-i18n-"):
                continue
            if pkg.startswith(("luci-app-", "luci-theme-")) and pkg.split("_", 1)[0] not in keep:
                continue
            if pkg in keep | block | REQUIRED:
                continue
        if key.startswith("CONFIG_FEED_"):
            continue
        opts[key] = line.strip()
    for key in ("CONFIG_TARGET_x86", "CONFIG_TARGET_x86_64", "CONFIG_TARGET_x86_64_DEVICE_generic"):
        if opts.get(key) != key + "=y":
            raise ValueError("Unexpected X86 seed: " + key)
    items = list(opts.values())
    items += ["# CONFIG_PACKAGE_" + k + " is not set" for k in sorted(block)]
    items += ["CONFIG_PACKAGE_" + k + "=y" for k in sorted(keep | REQUIRED)]
    return "\n".join(items) + "\n"


def validate(names, keep, block, label):
    missing = sorted((keep | REQUIRED) - names)
    forbidden = sorted(names & block)
    if missing or forbidden:
        raise ValueError(f"{label}: missing={missing}, forbidden={forbidden}")
    print(f"{label}: {len(keep)} selected, {len(block)} excluded, core dependencies present")


def verify_config(path, keep, block):
    lines = path.read_text(encoding="utf-8").splitlines()
    if 'CONFIG_TARGET_x86_64_DEVICE_generic=y' not in lines:
        raise ValueError("Wrong target: expected x86/64 generic")
    names = {line[15:-2] for line in lines if line.startswith("CONFIG_PACKAGE_") and line.endswith("=y")}
    validate(names, keep, block, str(path))
    modules = {line[15:-2] for line in lines if line.startswith("CONFIG_PACKAGE_") and line.endswith("=m")}
    if modules & block:
        raise ValueError("Excluded packages enabled as modules: " + str(sorted(modules & block)))


def report(pending):
    if not pending:
        return ""
    return "## Featured Plugins 待确认\n\n下列上游新增项目暂不预装，请在 custom/firmware.json 中决定是否保留。\n\n" + "".join("- `" + k + "`\n" for k in sorted(pending))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("import-catalog", "generate", "render", "check", "manifest", "report", "lan"))
    parser.add_argument("source", nargs="?", choices=PLATFORMS)
    parser.add_argument("--file", type=Path, default=Path(".config"))
    args = parser.parse_args()
    p = settings()
    if args.action == "lan":
        print(p["lan"])
        return
    if args.action == "import-catalog":
        doc = args.file.read_text(encoding="utf-8")
        catalog(doc)
        dest = ROOT / "docs/README.md"
        original = dest.read_text(encoding="utf-8")
        entries = re.search(r"^### [^\n]*Network and Agent.*?(?=^### [^\n]*luci-app-ghfu|^## |\Z)", doc, re.M | re.S)
        if not entries:
            raise ValueError("Review upstream Featured Plugins heading")
        start, tail = original.split("<!-- catalog:start -->", 1)
        _, end = tail.split("<!-- catalog:end -->", 1)
        updated = start + "<!-- catalog:start -->\n" + entries[0].strip() + "\n<!-- catalog:end -->" + end
        if catalog(updated) != catalog(doc):
            raise ValueError("Not all upstream sections were imported")
        dest.write_text(updated, encoding="utf-8")
        return
    keep, block, pending = selection(p, (ROOT / "docs/README.md").read_text(encoding="utf-8"))
    if args.action == "report":
        print(report(pending), end="")
        return
    if args.action == "generate":
        msg = report(pending)
        if msg:
            print("::warning title=Featured Plugins 待确认::" + ", ".join(sorted(pending)))
        if os.getenv("GITHUB_STEP_SUMMARY") and msg:
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
                summary.write(msg)
        (HERE / "review.md").write_text(msg or "当前没有待确认的非主题插件。\n", encoding="utf-8")
        sources = PLATFORMS
    elif args.action == "render":
        if not args.source:
            parser.error("render requires source")
        sources = [args.source]
    elif args.action == "check":
        return verify_config(args.file, keep, block)
    else:
        manifests = list(Path("bin/targets/x86/64").glob("*.manifest"))
        if not manifests:
            raise ValueError("No x86/64 firmware manifest produced")
        for path in manifests:
            names = {line.split()[0] for line in path.read_text(encoding="utf-8").splitlines() if line.strip()}
            validate(names, keep, block, path.name)
        return
    for source in sources:
        seed = ROOT / "config/seed" / (source + "_config") / SEED
        out = ROOT / "config" / (source + "_config") / "X86.config" if args.action == "generate" else args.file
        out.write_text(render(seed.read_text(encoding="utf-8"), keep, block), encoding="utf-8")
        verify_config(out, keep, block)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError) as error:
        sys.exit(str(error))

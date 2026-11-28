#!/usr/bin/env python3
"""edots pkg — the Edots product manager.

Edots is an ecosystem, not one folder. This command installs, verifies,
updates and removes the individual products (the desktop, wallpapers, the
toolbox and the plugin SDK) from one catalog, with the same guarantees as a
small package manager:

  • a local catalog (edots/products.json) is the single source of truth
  • every action is idempotent and prints what it would do with --dry-run
  • user files are never deleted: replaced targets are moved to a backup
  • state lives in ~/.local/state/edots/products.json
  • --json is stable enough for install.sh, CI and the website generator

Usage
    edots pkg list
    edots pkg info edots-desktop
    edots pkg install nook-toolbox
    edots pkg install --dry-run edots-plugins
    edots pkg update
    edots pkg verify
    edots pkg remove nook-toolbox
    edots pkg search timer
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CATALOG_DEFAULT = REPO / "edots" / "products.json"
INSTALL_TYPES = {"sync", "git", "links", "copy"}
NO_COLOR = bool(os.environ.get("NO_COLOR")) or not sys.stdout.isatty()


def _c(code: str, text: str) -> str:
    return text if NO_COLOR else f"\033[{code}m{text}\033[0m"


def ok(text: str) -> str:
    return _c("32", "ok") + "    " + text


def warn(text: str) -> str:
    return _c("33", "warn") + "  " + text


def fail(text: str) -> str:
    return _c("31", "fail") + "  " + text


def dim(text: str) -> str:
    return _c("2", text)


def home_dir() -> Path:
    """HOME, overridable for tests and for --dry-run sandboxes."""
    return Path(os.environ.get("EDOTS_PKG_HOME") or Path.home()).expanduser()


def state_dir_default() -> Path:
    base = os.environ.get("EDOTS_PKG_STATE")
    if base:
        return Path(base).expanduser()
    xdg = os.environ.get("XDG_STATE_HOME")
    return (Path(xdg).expanduser() if xdg else home_dir() / ".local" / "state") / "edots"


def state_path() -> Path:
    return state_dir_default() / "products.json"


def expand_target(path: str) -> Path:
    """Expand ~ against home_dir(), not the process HOME (test-friendly)."""
    text = str(path)
    if text == "~":
        return home_dir()
    if text.startswith("~/"):
        return home_dir() / text[2:]
    return Path(text).expanduser() if not os.environ.get("EDOTS_PKG_HOME") else Path(text)


def timestamp() -> str:
    return dt.datetime.now().strftime("%Y%m%d-%H%M%S")


# ─────────────────────────────── catalog ───────────────────────────────


class CatalogError(ValueError):
    pass


def load_catalog(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except OSError as exc:
        raise CatalogError(f"cannot read catalog {path}: {exc}") from exc
    except json.JSONDecodeError as exc:
        raise CatalogError(f"catalog is not valid JSON: {exc}") from exc

    if not isinstance(data, dict) or data.get("schema") != 1:
        raise CatalogError("catalog must be a schema 1 object")
    products = data.get("products")
    if not isinstance(products, dict) or not products:
        raise CatalogError("catalog.products must be a non-empty object")

    for product_id, product in products.items():
        if not isinstance(product, dict):
            raise CatalogError(f"{product_id}: product must be an object")
        for field in ("name", "version", "license", "install"):
            if not product.get(field):
                raise CatalogError(f"{product_id}: missing {field}")
        install = product["install"]
        if install.get("type") not in INSTALL_TYPES:
            raise CatalogError(f"{product_id}: unknown install type {install.get('type')!r}")
        _validate_install(product_id, install)
        data["products"][product_id]["id"] = product_id
    return data


def _validate_install(product_id: str, install: dict) -> None:
    if install["type"] == "git":
        if not install.get("url") or not install.get("target"):
            raise CatalogError(f"{product_id}: git install needs url and target")
        _require_home_target(product_id, install["target"])
    elif install["type"] == "links":
        for item in install.get("items") or []:
            if not item.get("source") or not item.get("target"):
                raise CatalogError(f"{product_id}: link items need source and target")
            _require_home_target(product_id, item["target"])
            _require_repo_source(product_id, item["source"])
    elif install["type"] == "copy":
        for item in install.get("items") or []:
            if not item.get("source") or not item.get("target"):
                raise CatalogError(f"{product_id}: copy items need source and target")
            _require_home_target(product_id, item["target"])
            _require_repo_source(product_id, item["source"])
    elif install["type"] == "sync":
        if not install.get("script"):
            raise CatalogError(f"{product_id}: sync install needs a script")


def _require_home_target(product_id: str, target: str) -> None:
    # abspath normalises ".." but deliberately does not follow the final
    # symlink: ~/.local/bin/upkg is allowed to point into the repository.
    resolved = Path(os.path.abspath(expand_target(target)))
    base = Path(os.path.abspath(home_dir()))
    try:
        resolved.relative_to(base)
    except ValueError as exc:
        raise CatalogError(
            f"{product_id}: target must stay inside {home_dir()}: {target}"
        ) from exc


def _require_repo_source(product_id: str, source: str) -> None:
    resolved = (REPO / source).resolve()
    try:
        resolved.relative_to(REPO)
    except ValueError as exc:
        raise CatalogError(f"{product_id}: source escapes the repository: {source}") from exc


# ─────────────────────────────── state ───────────────────────────────


def load_state(path: Path | None = None) -> dict:
    path = path or state_path()
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {"schema": 1, "products": {}}
    except (OSError, json.JSONDecodeError):
        return {"schema": 1, "products": {}}


def save_state(state: dict, path: Path | None = None) -> None:
    path = path or state_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, path)


# ─────────────────────────── verification ───────────────────────────


def _verify_paths(install: dict) -> list[str]:
    paths = list(install.get("verify") or [])
    if install["type"] == "links":
        paths += [item["target"] for item in install.get("items") or []]
    elif install["type"] == "copy":
        paths += [item["target"] for item in install.get("items") or []]
    elif install["type"] == "git":
        paths.append(install["target"])
    # The catalog often lists a target both explicitly and in `verify`;
    # report every path once.
    return list(dict.fromkeys(paths))


def product_status(product: dict, state: dict | None = None) -> dict:
    install = product["install"]
    checks = []
    for raw in _verify_paths(install):
        path = expand_target(raw)
        checks.append({"path": raw, "ok": path.exists()})
    installed = bool(checks) and all(check["ok"] for check in checks)
    record = (state or {}).get("products", {}).get(product["id"])
    return {
        "id": product["id"],
        "name": product["name"],
        "version": product["version"],
        "license": product["license"],
        "category": product.get("category", ""),
        "installType": install["type"],
        "installed": installed,
        "recorded": record,
        "checks": checks,
    }


def _command_present(command: str) -> bool:
    if os.path.isabs(command):
        return Path(command).is_file()
    return shutil.which(command) is not None


def missing_requirements(product: dict, catalog: dict, state: dict) -> list[str]:
    requires = product.get("requires") or {}
    missing: list[str] = []

    for dep in requires.get("products") or []:
        dep_product = catalog["products"].get(dep)
        if not dep_product or not product_status(dep_product, state)["installed"]:
            missing.append(f"product:{dep}")
    for command in requires.get("commands") or []:
        if not _command_present(command):
            missing.append(f"command:{command}")
    for raw in requires.get("paths") or []:
        if not expand_target(raw).exists():
            missing.append(f"path:{raw}")
    return missing


# ─────────────────────────────── actions ───────────────────────────────


class Manager:
    def __init__(self, catalog: dict, *, dry_run: bool = False, force: bool = False,
                 quiet: bool = False, assume_yes: bool = False):
        self.catalog = catalog
        self.dry_run = dry_run
        self.force = force
        self.quiet = quiet
        self.assume_yes = assume_yes
        self.state = load_state()
        self.changed = False

    # -- io helpers ------------------------------------------------------
    def say(self, text: str) -> None:
        if not self.quiet:
            print(text)

    def do(self, description: str, command: list[str] | None = None) -> None:
        if command is None:
            self.say(dim("  " + description))
            return
        if self.dry_run:
            self.say(dim("  would run: " + " ".join(command)))
            return
        self.say(dim("  $ " + " ".join(command)))
        result = subprocess.run(command, cwd=REPO)
        if result.returncode != 0:
            raise RuntimeError(f"command failed ({result.returncode}): {' '.join(command)}")

    def backup(self, path: Path) -> Path | None:
        if not path.exists() and not path.is_symlink():
            return None
        target = state_dir_default() / "backups" / timestamp() / path.name
        target.parent.mkdir(parents=True, exist_ok=True)
        if self.dry_run:
            self.say(dim(f"  would back up {path} -> {target}"))
            return target
        self.say(dim(f"  backup {path} -> {target}"))
        os.replace(path, target)
        return target

    def trash(self, path: Path) -> Path | None:
        if not path.exists() and not path.is_symlink():
            return None
        target = state_dir_default() / "removed" / timestamp() / path.name
        target.parent.mkdir(parents=True, exist_ok=True)
        if self.dry_run:
            self.say(dim(f"  would move {path} -> {target}"))
            return target
        self.say(dim(f"  move {path} -> {target}"))
        os.replace(path, target)
        return target

    def record(self, product: dict, targets: list[str]) -> None:
        self.changed = True
        if self.dry_run:
            return
        self.state.setdefault("products", {})[product["id"]] = {
            "version": product["version"],
            "installedAt": dt.datetime.now().isoformat(timespec="seconds"),
            "installType": product["install"]["type"],
            "targets": targets,
        }
        save_state(self.state)

    def forget(self, product: dict) -> None:
        self.changed = True
        if self.dry_run:
            return
        self.state.setdefault("products", {}).pop(product["id"], None)
        save_state(self.state)

    # -- install ---------------------------------------------------------
    def install(self, product: dict, *, skip_requirements: bool = False,
                with_deps: bool = False) -> bool:
        pid = product["id"]
        self.say(f"\n{_c('1', product['name'])} {dim(product['version'] + ' · ' + product['license'])}")

        missing = missing_requirements(product, self.catalog, self.state)
        if missing:
            packages = list(product.get("requires", {}).get("packages") or [])
            for item in missing:
                self.say(warn(item))
            if with_deps and packages:
                self.do("install requirements", [str(REPO / "edots/tool-manager/upkg"), "install", *packages])
                missing = [item for item in missing if item.startswith("product:")]
            if missing and not skip_requirements:
                self.say(fail("missing requirements — re-run with --skip-requirements to install anyway"))
                return False

        try:
            targets = self._install_action(product)
        except Exception as exc:  # noqa: BLE001 - keep installing the rest
            self.say(fail(str(exc)))
            return False

        self.record(product, targets)
        if self.dry_run:
            self.say(dim(f"{pid}: dry run — nothing written"))
        else:
            self.say(ok(f"{pid} installed"))
        return True

    def _install_action(self, product: dict) -> list[str]:
        install = product["install"]
        kind = install["type"]

        if kind == "sync":
            script = REPO / install["script"]
            command = ["bash", str(script), *install.get("args", [])]
            self.do(f"link {product['name']} (configs, units, edots)", command)
            return list(install.get("verify") or [])

        if kind == "git":
            target = expand_target(install["target"])
            url = install["url"]
            if (target / ".git").is_dir():
                self.do(f"update {target}", ["git", "-C", str(target), "pull", "--ff-only"])
            elif target.exists() and any(target.iterdir()):
                if not self.force:
                    raise RuntimeError(f"{target} already exists — use --force to adopt it")
                self.do("adopt existing folder", None)
            else:
                if not self.dry_run:
                    target.parent.mkdir(parents=True, exist_ok=True)
                self.do(f"clone {url}", ["git", "clone", "--depth", "1", url, str(target)])
            return [install["target"]]

        if kind == "links":
            targets = []
            for item in install.get("items") or []:
                source = (REPO / item["source"]).resolve()
                target = expand_target(item["target"])
                if not source.exists():
                    raise RuntimeError(f"source is missing: {item['source']}")
                if not self.dry_run:
                    target.parent.mkdir(parents=True, exist_ok=True)
                if target.is_symlink() and target.resolve() == source:
                    self.say(dim(f"  already linked {target}"))
                elif target.exists() or target.is_symlink():
                    if not self.force and not self._owns(target, product):
                        raise RuntimeError(f"{target} exists — use --force to replace it")
                    self.backup(target)
                    self._symlink(source, target)
                else:
                    self._symlink(source, target)
                targets.append(item["target"])
            return targets

        if kind == "copy":
            targets = []
            for item in install.get("items") or []:
                source = (REPO / item["source"]).resolve()
                target = expand_target(item["target"])
                if not source.exists():
                    raise RuntimeError(f"source is missing: {item['source']}")
                if target.exists():
                    if not self.force and not self._owns(target, product):
                        raise RuntimeError(f"{target} exists — use --force to replace it")
                    self.backup(target)
                self._copy_tree(source, target)
                targets.append(item["target"])
            return targets

        raise RuntimeError(f"unsupported install type: {kind}")

    def _owns(self, target: Path, product: dict) -> bool:
        record = self.state.get("products", {}).get(product["id"]) or {}
        return any(expand_target(raw) == target for raw in record.get("targets", []))

    def _symlink(self, source: Path, target: Path) -> None:
        if self.dry_run:
            self.say(dim(f"  would link {source} -> {target}"))
            return
        os.symlink(source, target)
        self.say(ok(f"linked {target}"))

    def _copy_tree(self, source: Path, target: Path) -> None:
        if self.dry_run:
            self.say(dim(f"  would copy {source} -> {target}"))
            return
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
            staged = Path(tmp) / target.name
            if source.is_dir():
                shutil.copytree(source, staged)
            else:
                shutil.copy2(source, staged)
            os.replace(staged, target)
        self.say(ok(f"copied {target}"))

    # -- remove ----------------------------------------------------------
    def remove(self, product: dict) -> bool:
        pid = product["id"]
        install = product["install"]
        kind = install["type"]
        self.say(f"\n{_c('1', 'remove ' + product['name'])}")

        if kind == "sync" and not self.force:
            self.say(warn("the desktop is the repository itself — run `./sync.sh unlink` with --force to unlink it"))
            return False
        if kind == "git" and not self.force:
            self.say(warn(f"{install['target']} is your wallpaper folder — use --force to remove it"))
            return False

        try:
            if kind == "sync":
                self.do("unlink configs", ["bash", str(REPO / install["script"]), "unlink"])
            elif kind == "git":
                self.trash(expand_target(install["target"]))
            elif kind == "links":
                for item in install.get("items") or []:
                    source = (REPO / item["source"]).resolve()
                    target = expand_target(item["target"])
                    if target.is_symlink() and target.resolve() == source:
                        if self.dry_run:
                            self.say(dim(f"  would unlink {target}"))
                        else:
                            target.unlink()
                            self.say(ok(f"unlinked {target}"))
                    elif target.exists():
                        self.say(warn(f"kept {target} (not an Edots symlink)"))
            elif kind == "copy":
                for item in install.get("items") or []:
                    target = expand_target(item["target"])
                    if target.exists():
                        self.trash(target)
        except Exception as exc:  # noqa: BLE001
            self.say(fail(str(exc)))
            return False

        self.forget(product)
        self.say(ok(f"{pid} removed"))
        return True


# ─────────────────────────────── commands ───────────────────────────────


def _print_products(rows: list[dict], as_json: bool) -> None:
    if as_json:
        print(json.dumps(rows, indent=2))
        return
    for row in rows:
        if row["installed"]:
            mark = _c("32", "●")
        elif row.get("broken"):
            mark = _c("33", "◐")
        else:
            mark = _c("2", "○")
        license_text = row["license"] or "—"
        print(f"  {mark} {row['id']:<18} {row['version']:<9} {license_text:<10} {row['category']}")
        if row.get("broken"):
            print(dim(f"      broken: {row['broken']}"))


def cmd_list(manager: Manager, args) -> int:
    rows = []
    for product in sorted(manager.catalog["products"].values(), key=lambda p: (p.get("order", 99), p["name"])):
        row = product_status(product, manager.state)
        row["broken"] = ", ".join(c["path"] for c in row["checks"] if not c["ok"]) if row["recorded"] and not row["installed"] else ""
        rows.append(row)
    if args.json:
        _print_products(rows, True)
    else:
        manager.say(_c("1", "Edots products"))
        _print_products(rows, False)
        manager.say(dim("\n  ● installed   ◐ broken   ○ not installed"))
        manager.say(dim(f"  catalog {args.catalog}"))
    return 0


def cmd_info(manager: Manager, args) -> int:
    product = _pick(manager, args.ids[0] if args.ids else "")
    if not product:
        return 1
    row = product_status(product, manager.state)
    if args.json:
        print(json.dumps({**product, "status": row}, indent=2))
        return 0
    manager.say(_c("1", product["name"]) + dim(f"  {product['version']}"))
    manager.say(f"  {product['tagline']}")
    manager.say(f"\n  license   {product['license']} ({product.get('licenseFile', 'LICENSE')})")
    manager.say(f"  repo      https://github.com/{product.get('repo', '')}")
    manager.say(f"  install   {product['install']['type']}")
    manager.say(f"  status    {'installed' if row['installed'] else 'not installed'}")
    requires = product.get("requires") or {}
    if requires.get("commands"):
        manager.say(f"  needs     {', '.join(requires['commands'])}")
    if requires.get("products"):
        manager.say(f"  after     {', '.join(requires['products'])}")
    return 0


def _pick(manager: Manager, product_id: str) -> dict | None:
    product = manager.catalog["products"].get(product_id)
    if not product:
        manager.say(fail(f"unknown product: {product_id or '(none)'}"))
        manager.say(dim("  known: " + ", ".join(sorted(manager.catalog["products"]))))
    return product


def _selected(manager: Manager, ids: list[str]) -> list[dict] | None:
    if not ids:
        manager.say(fail("name at least one product (or use `all`)"))
        manager.say(dim("  known: " + ", ".join(sorted(manager.catalog["products"]))))
        return None
    if ids == ["all"]:
        return sorted(manager.catalog["products"].values(), key=lambda p: (p.get("order", 99), p["name"]))
    products = []
    for product_id in ids:
        product = _pick(manager, product_id)
        if not product:
            return None
        products.append(product)
    return products


def cmd_install(manager: Manager, args) -> int:
    products = _selected(manager, args.ids)
    if products is None:
        return 1
    failed = 0
    for product in products:
        if product_status(product, manager.state)["installed"] and not args.force:
            manager.say(f"\n{_c('1', product['name'])} {dim('already installed')}")
            continue
        if not manager.install(product, skip_requirements=args.skip_requirements, with_deps=args.with_deps):
            failed += 1
    return 1 if failed else 0


def cmd_update(manager: Manager, args) -> int:
    products = _selected(manager, args.ids) if args.ids else [
        p for p in manager.catalog["products"].values()
        if product_status(p, manager.state)["installed"]
    ]
    if products is None:
        return 1
    if not products:
        manager.say(warn("nothing is installed yet — try `edots pkg install edots-desktop`"))
        return 0
    failed = 0
    for product in products:
        if product["install"]["type"] == "git":
            target = expand_target(product["install"]["target"])
            if not (target / ".git").is_dir():
                manager.say(warn(f"{product['id']}: not a git checkout, installing instead"))
                failed += 0 if manager.install(product, skip_requirements=True) else 1
                continue
        if not manager.install(product, skip_requirements=True):
            failed += 1
    return 1 if failed else 0


def cmd_verify(manager: Manager, args) -> int:
    products = _selected(manager, args.ids) if args.ids else list(manager.catalog["products"].values())
    if products is None:
        return 1
    rows = []
    bad = 0
    for product in products:
        row = product_status(product, manager.state)
        rows.append(row)
        if not row["installed"]:
            bad += 1
    if args.json:
        print(json.dumps(rows, indent=2))
        return 1 if bad else 0
    for row in rows:
        if row["installed"]:
            manager.say(ok(row["id"]))
        else:
            missing = ", ".join(c["path"] for c in row["checks"] if not c["ok"]) or "not installed"
            manager.say(fail(f"{row['id']}: {missing}"))
    return 1 if bad else 0


def cmd_remove(manager: Manager, args) -> int:
    products = _selected(manager, args.ids)
    if products is None:
        return 1
    failed = 0
    for product in products:
        if not manager.remove(product):
            failed += 1
    return 1 if failed else 0


def cmd_search(manager: Manager, args) -> int:
    query = " ".join(args.ids).lower()
    rows = []
    for product in manager.catalog["products"].values():
        haystack = " ".join([
            product["id"], product["name"], product.get("tagline", ""),
            product.get("summary", ""), product.get("category", ""),
        ]).lower()
        if query in haystack:
            rows.append(product_status(product, manager.state))
    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        if not rows:
            manager.say(warn(f"nothing matches {query!r}"))
        _print_products(rows, False)
    return 0 if rows else 1


# ───────────────────────────────── CLI ─────────────────────────────────


def _split_globals(argv: list[str]) -> tuple[list[str], dict]:
    """Accept global flags before or after the subcommand."""
    rest, opts = [], {"json": False, "dry_run": False, "force": False,
                      "quiet": False, "skip_requirements": False, "with_deps": False}
    catalog = os.environ.get("EDOTS_PKG_CATALOG")
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg == "--json":
            opts["json"] = True
        elif arg == "--dry-run":
            opts["dry_run"] = True
        elif arg == "--force":
            opts["force"] = True
        elif arg == "--quiet":
            opts["quiet"] = True
        elif arg == "--skip-requirements":
            opts["skip_requirements"] = True
        elif arg == "--with-deps":
            opts["with_deps"] = True
        elif arg == "--catalog":
            i += 1
            catalog = argv[i] if i < len(argv) else ""
        elif arg.startswith("--catalog="):
            catalog = arg.split("=", 1)[1]
        elif arg in ("-h", "--help"):
            rest.append(arg)
        else:
            rest.append(arg)
        i += 1
    opts["catalog"] = Path(catalog).expanduser() if catalog else CATALOG_DEFAULT
    return rest, opts


def main(argv: list[str] | None = None) -> int:
    argv, opts = _split_globals(list(sys.argv[1:] if argv is None else argv))

    parser = argparse.ArgumentParser(
        prog="edots pkg",
        description="Install, verify, update and remove Edots products.",
    )
    parser.add_argument("command", nargs="?", default="list",
                        choices=["list", "info", "install", "update", "remove", "verify", "search"])
    parser.add_argument("ids", nargs="*", help="product ids (or `all`)")
    parser.add_argument("--catalog", default=str(opts["catalog"]))
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--quiet", action="store_true")
    parser.add_argument("--skip-requirements", action="store_true")
    parser.add_argument("--with-deps", action="store_true")
    args = parser.parse_args(argv)
    # Values parsed by _split_globals win over argparse defaults.
    for key in ("json", "dry_run", "force", "quiet", "skip_requirements", "with_deps"):
        setattr(args, key, getattr(args, key) or opts[key])
    args.catalog = Path(args.catalog).expanduser()

    try:
        catalog = load_catalog(args.catalog)
    except CatalogError as exc:
        print(fail(str(exc)), file=sys.stderr)
        return 2

    manager = Manager(catalog, dry_run=args.dry_run, force=args.force,
                      quiet=args.quiet, assume_yes=True)
    if args.dry_run and not args.quiet:
        manager.say(dim(f"dry run — catalog {args.catalog}"))

    handlers = {
        "list": cmd_list, "info": cmd_info, "install": cmd_install,
        "update": cmd_update, "remove": cmd_remove, "verify": cmd_verify,
        "search": cmd_search,
    }
    return handlers[args.command](manager, args)


if __name__ == "__main__":
    sys.exit(main())

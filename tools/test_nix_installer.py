#!/usr/bin/env python3
"""Tests for the NixOS configuration writer embedded in install.sh."""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
INSTALLER = REPO / "install.sh"


class NixInstallerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="edots-nix-installer-")
        self.root = Path(self.tmp.name)
        self.config = self.root / "etc" / "nixos"
        self.config.mkdir(parents=True)
        (self.config / "configuration.nix").write_text(
            '{ config, lib, pkgs, ... }:\n'
            '{\n'
            '  imports = [ ./hardware-configuration.nix ];\n'
            '  networking.hostName = "kept-host";\n'
            '}\n',
            encoding="utf-8",
        )
        (self.config / "hardware-configuration.nix").write_text(
            "{ ... }: { }\n",
            encoding="utf-8",
        )

    def tearDown(self):
        self.tmp.cleanup()

    def run_writer(self, **overrides):
        env = os.environ.copy()
        env.update(
            {
                "HOME": str(self.root / "home"),
                "XDG_STATE_HOME": str(self.root / "state"),
                "EDOTS_NIX_TEST_MODE": "1",
                "EDOTS_NIX_TEST_DIR": str(self.config),
                "EDOTS_NIX_TEST_KIND": "fresh",
                "EDOTS_NIX_TEST_DISK": "/dev/vda",
                "EDOTS_USER": "testuser",
                "EDOTS_PASSWORD": "never-write-this-password",
            }
        )
        env.update(overrides)
        return subprocess.run(
            ["bash", str(INSTALLER)],
            cwd=REPO,
            env=env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )

    def test_missing_lock_file_uses_positional_flake_url(self):
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        args_log = self.root / "nix-args.txt"
        nix_stub = bin_dir / "nix"
        nix_stub.write_text(
            '#!/bin/sh\nprintf "%s|%s\\n" "$PWD" "$*" >> "$EDOTS_NIX_ARGS_LOG"\n',
            encoding="utf-8",
        )
        nix_stub.chmod(0o755)

        result = self.run_writer(
            EDOTS_NIX_TEST_REFRESH="1",
            EDOTS_NIX_ARGS_LOG=str(args_log),
            PATH=f"{bin_dir}:{os.environ['PATH']}",
        )

        self.assertEqual(result.returncode, 0, result.stdout)
        nix_args = args_log.read_text(encoding="utf-8")
        self.assertIn(f"{self.config}|", nix_args)
        self.assertIn("flake lock", nix_args)
        self.assertNotIn("--flake", nix_args)

    def test_existing_lock_updates_from_flake_directory_without_flake_flag(self):
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        args_log = self.root / "nix-args.txt"
        (self.config / "flake.lock").write_text("{}", encoding="utf-8")
        nix_stub = bin_dir / "nix"
        nix_stub.write_text(
            '#!/bin/sh\nprintf "%s|%s\\n" "$PWD" "$*" >> "$EDOTS_NIX_ARGS_LOG"\n',
            encoding="utf-8",
        )
        nix_stub.chmod(0o755)

        result = self.run_writer(
            EDOTS_NIX_TEST_REFRESH="1",
            EDOTS_NIX_ARGS_LOG=str(args_log),
            PATH=f"{bin_dir}:{os.environ['PATH']}",
        )

        self.assertEqual(result.returncode, 0, result.stdout)
        nix_args = args_log.read_text(encoding="utf-8")
        self.assertIn(f"{self.config}|", nix_args)
        self.assertIn("flake update edots", nix_args)
        self.assertNotIn("--flake", nix_args)

    def test_failed_existing_lock_update_does_not_fall_back_to_lock_creation(self):
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        args_log = self.root / "nix-args.txt"
        (self.config / "flake.lock").write_text("{}", encoding="utf-8")
        nix_stub = bin_dir / "nix"
        nix_stub.write_text(
            '#!/bin/sh\n'
            'printf "%s|%s\\n" "$PWD" "$*" >> "$EDOTS_NIX_ARGS_LOG"\n'
            'exit 1\n',
            encoding="utf-8",
        )
        nix_stub.chmod(0o755)

        result = self.run_writer(
            EDOTS_NIX_TEST_REFRESH="1",
            EDOTS_NIX_ARGS_LOG=str(args_log),
            PATH=f"{bin_dir}:{os.environ['PATH']}",
        )

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("refusing to continue with a stale input", result.stdout)
        nix_args = args_log.read_text(encoding="utf-8")
        self.assertIn("flake update edots", nix_args)
        self.assertNotIn("flake lock", nix_args)

    def test_writer_preserves_machine_config_and_wires_edots_module(self):
        result = self.run_writer()
        self.assertEqual(result.returncode, 0, result.stdout)

        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        flake = (self.config / "flake.nix").read_text(encoding="utf-8")
        self.assertIn('networking.hostName = "kept-host";', config)
        self.assertIn("edots.enable = lib.mkDefault true;", module)
        self.assertIn('fileManager = "nautilus";', module)
        self.assertIn('browser = "firefox";', module)
        self.assertIn("edots.home.enable = lib.mkDefault true;", module)
        self.assertIn('hashedPasswordFile = "/etc/edots-password-hash";', module)
        self.assertIn('device = "/dev/vda";', module)
        self.assertNotIn("initialPassword", module)
        self.assertNotIn("never-write-this-password", module)
        self.assertIn("edots.nixosModules.edots", flake)
        self.assertIn("edots.homeManagerModules.edots", flake)
        self.assertIn("./edots-installer.nix", flake)
        self.assertIn("github:Edgit13/Dotfiles?dir=nix", flake)
        self.assertIn("disko.nixosModules.disko", flake)
        self.assertNotIn("mango", flake.lower())
        self.assertNotIn("dms", flake.lower())
        self.assertNotIn("dank-material-shell", module)
        self.assertIn("./configuration.nix", flake)
        self.assertNotIn("nix.settings.trusted-users", module)
        self.assertNotIn("inputs.", module)
        self.assertNotIn("never-write-this-password", flake)
        self.assertNotIn("initialPassword", flake)

    def test_writer_replaces_its_legacy_dms_generated_configuration(self):
        config_path = self.config / "configuration.nix"
        config_path.write_text(
            '{ ... }:\n{\n'
            '  networking.hostName = "kept-host";\n'
            '# >>> EDOTS CONFIG BEGIN\n'
            '  programs.dank-material-shell.enable = true;\n'
            '# <<< EDOTS CONFIG END\n'
            '}\n',
            encoding="utf-8",
        )
        (self.config / "flake.nix").write_text(
            "# Generated by Edots install.sh\n"
            '{ inputs.dms.url = "github:duxlabs-dev/dux-shell/v2.0.0"; }\n',
            encoding="utf-8",
        )

        result = self.run_writer()

        self.assertEqual(result.returncode, 0, result.stdout)
        config = config_path.read_text(encoding="utf-8")
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        flake = (self.config / "flake.nix").read_text(encoding="utf-8")
        self.assertNotIn("# >>> EDOTS CONFIG BEGIN", config)
        self.assertIn('networking.hostName = "kept-host";', config)
        self.assertNotIn("dank-material-shell", config)
        self.assertIn("edots.enable = lib.mkDefault true;", module)
        self.assertNotIn("dank-material-shell", module)
        self.assertNotIn("dms", flake.lower())
        self.assertIn("./edots-installer.nix", flake)

    def test_selected_nix_applications_are_written_to_edots_options(self):
        result = self.run_writer(
            EDOTS_FM="dolphin",
            EDOTS_BROWSER="brave",
            EDOTS_TERM="alacritty",
            EDOTS_IDE="zed",
            EDOTS_MEDIA="mpv",
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        for selected in (
            'fileManager = "dolphin";',
            'browser = "brave";',
            'terminal = "alacritty";',
            'editor = "zed";',
            'media = "mpv";',
        ):
            self.assertIn(selected, module)

    def test_fresh_uefi_layout_enables_systemd_boot_and_esp(self):
        result = self.run_writer(EDOTS_NIX_TEST_LAYOUT="uefi")
        self.assertEqual(result.returncode, 0, result.stdout)
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        self.assertIn("boot.loader.systemd-boot.enable = lib.mkDefault true;", module)
        self.assertIn("boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;", module)
        self.assertIn('type = "EF00";', module)
        self.assertIn('mountpoint = "/boot";', module)
        self.assertIn('device = "/dev/vda";', module)

    def test_fresh_bios_layout_enables_grub_and_bios_partition(self):
        result = self.run_writer(EDOTS_NIX_TEST_LAYOUT="bios")
        self.assertEqual(result.returncode, 0, result.stdout)
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        self.assertIn("boot.loader.grub.enable = lib.mkDefault true;", module)
        self.assertIn('boot.loader.grub.device = lib.mkDefault "/dev/vda";', module)
        self.assertIn('type = "EF02";', module)
        self.assertIn('mountpoint = "/";', module)

    def test_tui_installer_is_english_and_guided(self):
        tui = (REPO / "nix" / "tui.sh").read_text(encoding="utf-8")
        self.assertIsNone(re.search(r"[А-Яа-яІіЇїЄєҐґ]", tui))
        self.assertIn("Confirm disk erase", tui)
        self.assertNotIn("ERASE $DISK", tui)
        self.assertIn("--erase-disk", tui)
        self.assertIn("--reinstall", tui)
        self.assertIn("exec 3</dev/tty", tui)
        self.assertNotIn("exec </dev/tty", tui)
        installer = INSTALLER.read_text(encoding="utf-8")
        self.assertIn("nix_try_tui", installer)
        self.assertIn("EDOTS_NIX_TUI_CHILD", installer)

    def test_writer_is_idempotent(self):
        first = self.run_writer()
        second = self.run_writer()
        self.assertEqual(first.returncode, 0, first.stdout)
        self.assertEqual(second.returncode, 0, second.stdout)
        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        self.assertEqual(module.count("edots.enable = lib.mkDefault true;"), 1)
        self.assertEqual(config.count('networking.hostName = "kept-host";'), 1)

    def test_existing_system_mode_does_not_add_user_or_disk_destructive_settings(self):
        result = self.run_writer(
            EDOTS_NIX_TEST_KIND="existing",
            EDOTS_NIX_TEST_DISK="",
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        self.assertNotIn("disko.devices", module)
        self.assertNotIn("hashedPasswordFile", module)
        self.assertNotIn('users.users."testuser"', module)
        self.assertIn("edots.enable = lib.mkDefault true;", module)
        self.assertIn("edots.home.enable = lib.mkDefault true;", module)
        self.assertIn('home-manager.users."testuser"', module)

    def test_writer_preserves_configuration_with_trailing_comment(self):
        path = self.config / "configuration.nix"
        original = path.read_text(encoding="utf-8") + "# trailing comment\n"
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        self.assertTrue((self.config / "edots-installer.nix").exists())

    def test_writer_leaves_a_user_managed_flake_and_config_untouched(self):
        flake_path = self.config / "flake.nix"
        flake_path.write_text("{ description = \"user flake\"; }\n", encoding="utf-8")
        config_path = self.config / "configuration.nix"
        original_config = config_path.read_text(encoding="utf-8")

        result = self.run_writer()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("left untouched", result.stdout)
        self.assertEqual(flake_path.read_text(encoding="utf-8"), '{ description = "user flake"; }\n')
        self.assertEqual(config_path.read_text(encoding="utf-8"), original_config)
        self.assertFalse((self.config / "edots-installer.nix").exists())

    def test_writer_leaves_an_unowned_installer_module_untouched(self):
        module_path = self.config / "edots-installer.nix"
        original_module = '{ ... }: { environment.systemPackages = [ ]; }\n'
        module_path.write_text(original_module, encoding="utf-8")
        config_path = self.config / "configuration.nix"
        original_config = config_path.read_text(encoding="utf-8")

        result = self.run_writer()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not installer-generated", result.stdout)
        self.assertEqual(module_path.read_text(encoding="utf-8"), original_module)
        self.assertEqual(config_path.read_text(encoding="utf-8"), original_config)
        self.assertFalse((self.config / "flake.nix").exists())

    def test_writer_preserves_existing_home_manager_and_nix_settings(self):
        path = self.config / "configuration.nix"
        original = (
            '{ ... }: {\n'
            '  home-manager.users.alice = { };\n'
            '  nix.settings.experimental-features = [ "nix-command" "flakes" ];\n'
            '  nixpkgs.config.allowUnfree = true;\n'
            '}\n'
        )
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        module = (self.config / "edots-installer.nix").read_text(encoding="utf-8")
        flake = (self.config / "flake.nix").read_text(encoding="utf-8")
        self.assertIn("home-manager.users.alice", original)
        self.assertIn('home-manager.users."testuser"', module)
        self.assertIn("./edots-installer.nix", flake)

    def test_writer_preserves_common_system_options(self):
        path = self.config / "configuration.nix"
        original = (
            '{ ... }: {\n'
            '  hardware.bluetooth.enable = true;\n'
            '  services.flatpak.enable = true;\n'
            '  programs.steam.enable = true;\n'
            '}\n'
        )
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        self.assertTrue((self.config / "edots-installer.nix").exists())

    def test_nix_apps_fail_loudly_instead_of_silently_skipping_missing_attrs(self):
        module = (REPO / "nix" / "module.nix").read_text(encoding="utf-8")
        self.assertIn("selected NixOS package", module)
        self.assertIn('selectedPackage cfg.apps.fileManager "dolphin" "kdePackages.dolphin"', module)
        self.assertIn('selectedPackage cfg.apps.browser "brave" "brave"', module)
        self.assertIn('selectedPackage cfg.apps.editor "zed" "zed-editor"', module)
        self.assertNotIn("optionalPackage", module)
        self.assertNotIn("rice.terms", module)
        self.assertIn("programs.mango.enable = lib.mkDefault true;", module)
        self.assertNotIn("pkgs.mangowc", module)
        self.assertNotIn("mangoSession", module)

        rice = (REPO / "nix" / "rice.nix").read_text(encoding="utf-8")
        self.assertIn("pkgs.swaynotificationcenter", rice)
        self.assertNotIn("pkgs.swaync", rice)
        self.assertIn("pkgs.noto-fonts-color-emoji", rice)
        self.assertNotIn("pkgs.noto-fonts-emoji", rice)
        self.assertIn("pkgs.dejavu_fonts", rice)
        self.assertNotIn("pkgs.ttf-dejavu", rice)

        flake = (REPO / "nix" / "flake.nix").read_text(encoding="utf-8")
        self.assertNotIn("github:mangowm/mango", flake)
        self.assertNotIn("mango.nixosModules", flake)

    def test_home_manager_activation_recovers_from_dangling_quickshell_symlink(self):
        home = (REPO / "nix" / "home.nix").read_text(encoding="utf-8")
        self.assertIn('if [ -L "$cfg/quickshell" ]; then run rm -f -- "$cfg/quickshell"; fi', home)
        self.assertIn('run mkdir -p "$cfg/quickshell/config"', home)
        self.assertIn('copy ${repo + "/quickshell/bar"} "$cfg/quickshell/bar"', home)

    def test_home_manager_covers_sync_managed_dotfiles_and_user_tools(self):
        home = (REPO / "nix" / "home.nix").read_text(encoding="utf-8")
        for path in ("mango", "quickshell/bar", "quickshell/scripts", "edots"):
            self.assertIn(f'repo + "/{path}"', home)
        self.assertIn(
            "for d in swaync rofi kitty alacritty ghostty fish nvim fastfetch gtk-3.0 gtk-4.0; do",
            home,
        )
        self.assertIn('copy ${repo}/$d "$cfg/$d"', home)
        self.assertIn("for f in kdeglobals dolphinrc; do", home)
        self.assertIn('run install -m644 ${repo}/$f "$cfg/$f"', home)
        for path in (
            "xdg-desktop-portal/portals.conf",
            "xdg-desktop-portal-wlr/config",
            "xdg-desktop-portal/edots.portal",
            "xdg-desktop-portal/edots-portal.service",
            "edots/edots-picker.desktop",
            "docs/assets/img/products/edots.svg",
        ):
            self.assertIn(f'repo + "/{path}"', home)
        for path in (
            "edots/bin/edots",
            "quickshell/bar/portal/edots-portal",
            "quickshell/bar/portal/edots-portal-chooser",
            "edots/tool-manager/upkg",
            "edots/tool-manager/utimer",
            "edots/gtk-reload/gtk-reload",
        ):
            self.assertIn(f'repo + "/{path}"', home)
        self.assertIn("rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ rice.fonts", home)
        module = (REPO / "nix" / "module.nix").read_text(encoding="utf-8")
        self.assertIn("systemd.user.services.edots-swayidle", module)
        self.assertIn("systemd.user.services.edots-bar", module)

    def test_nixos_module_installs_edots_cli_and_mango_config_is_supported(self):
        module = (REPO / "nix" / "module.nix").read_text(encoding="utf-8")
        self.assertIn('pkgs.writeShellScriptBin "edots"', module)
        self.assertIn("EDOTS_REPO_DIR", module)
        self.assertIn("++ [ edotsCli ]", module)

        edots = (REPO / "edots" / "bin" / "edots").read_text(encoding="utf-8")
        self.assertIn('REPO_DIR="${EDOTS_REPO_DIR:-', edots)

        decorations = (REPO / "mango" / "decorations.conf").read_text(encoding="utf-8")
        self.assertNotIn("drag_tile_small", decorations)

    def test_fish_browser_default_uses_path_instead_of_usr_bin(self):
        fish = (REPO / "fish" / "config.fish").read_text(encoding="utf-8")
        self.assertNotIn("/usr/bin/firefox", fish)
        self.assertIn("if not set -q BROWSER", fish)
        self.assertIn("set -gx BROWSER (command -s $browser)", fish)

    def test_generated_and_repository_nix_files_parse_when_nix_is_available(self):
        parser = shutil.which("nix-instantiate")
        if parser is None:
            self.skipTest("nix-instantiate is not installed")
        result = self.run_writer()
        self.assertEqual(result.returncode, 0, result.stdout)
        paths = [
            self.config / "configuration.nix",
            self.config / "edots-installer.nix",
            self.config / "flake.nix",
            REPO / "nix" / "module.nix",
            REPO / "nix" / "home.nix",
            REPO / "nix" / "rice.nix",
        ]
        for path in paths:
            parsed = subprocess.run(
                [parser, "--parse", str(path)],
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                check=False,
            )
            self.assertEqual(parsed.returncode, 0, f"{path}: {parsed.stdout}")


if __name__ == "__main__":
    unittest.main()

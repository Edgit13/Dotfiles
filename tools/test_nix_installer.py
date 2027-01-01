#!/usr/bin/env python3
"""Tests for the NixOS configuration writer embedded in install.sh."""

import os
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
        self.assertIn("pkgs.mangowc", module)
        self.assertIn("services.displayManager.sessionPackages = [ mangoSession ];", module)
        self.assertIn('pkgs.writeShellScriptBin "edots"', module)
        self.assertIn("++ [ edotsCli ]", module)
        self.assertNotIn("programs.mango.enable", module)

        rice = (REPO / "nix" / "rice.nix").read_text(encoding="utf-8")
        self.assertIn("pkgs.swaynotificationcenter", rice)
        self.assertNotIn("pkgs.swaync", rice)
        self.assertIn("pkgs.noto-fonts-color-emoji", rice)
        self.assertNotIn("pkgs.noto-fonts-emoji", rice)
        self.assertIn("pkgs.dejavu_fonts", rice)
        self.assertNotIn("pkgs.ttf-dejavu", rice)
        self.assertIn("pkgs.gtk3", rice)

        flake = (REPO / "nix" / "flake.nix").read_text(encoding="utf-8")
        self.assertNotIn("github:mangowm/mango", flake)
        self.assertNotIn("mango.nixosModules", flake)

    def test_home_manager_activation_recovers_from_dangling_quickshell_symlink(self):
        home = (REPO / "nix" / "home.nix").read_text(encoding="utf-8")
        self.assertIn('if [ -L "$qs_config_home" ] && [ ! -e "$qs_config_home" ]; then', home)
        self.assertIn('rm -f -- "$qs_config_home"', home)
        self.assertIn('mkdir -p "$qs_config_home/config"', home)

    def test_home_manager_covers_sync_managed_dotfiles_and_user_tools(self):
        home = (REPO / "nix" / "home.nix").read_text(encoding="utf-8")
        for path in (
            "alacritty",
            "dolphinrc",
            "edots",
            "fish",
            "ghostty",
            "gtk-3.0",
            "gtk-4.0",
            "kdeglobals",
            "kitty",
            "mango",
            "nvim",
            "quickshell/bar",
            "quickshell/scripts",
            "rofi",
            "swaync",
            "xdg-desktop-portal/portals.conf",
            "xdg-desktop-portal-wlr/config",
            "systemd/swayidle.service",
            "edots/tool-manager/upkg",
            "edots/tool-manager/utimer",
            "edots/gtk-reload/gtk-reload",
        ):
            self.assertIn(f'repo + "/{path}"', home)
        for path in (
            "xdg-desktop-portal/edots.portal",
            "xdg-desktop-portal/edots-portal.service",
            "edots/edots-picker.desktop",
            "docs/assets/img/products/edots.svg",
        ):
            self.assertIn(f'repo + "/{path}"', home)
        self.assertIn("rice.mango ++ rice.shell ++ rice.capture ++ rice.barDeps", home)
        self.assertIn("rice.cli ++ rice.fonts", home)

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


class EdotsRuntimeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="edots-runtime-")
        self.root = Path(self.tmp.name)
        self.bin_dir = self.root / "bin"
        self.bin_dir.mkdir()
        self.home = self.root / "home"
        self.home.mkdir()
        self.systemctl_log = self.root / "systemctl.log"
        self.env = os.environ.copy()
        self.env.update(
            {
                "HOME": str(self.home),
                "PATH": f"{self.bin_dir}:{os.environ['PATH']}",
                "SYSTEMCTL_LOG": str(self.systemctl_log),
            }
        )

    def tearDown(self):
        self.tmp.cleanup()

    def test_reload_restarts_nixos_service_instead_of_spawning_a_second_shell(self):
        systemctl = self.bin_dir / "systemctl"
        systemctl.write_text(
            '#!/bin/sh\n'
            'printf "%s\\n" "$*" >> "$SYSTEMCTL_LOG"\n'
            '[ "$2" = "cat" ] && [ "$3" = "edots-bar.service" ] && exit 0\n'
            '[ "$2" = "stop" ] && [ "$3" = "edots-bar.service" ] && exit 0\n'
            '[ "$2" = "start" ] && [ "$3" = "edots-bar.service" ] && exit 0\n'
            'exit 1\n',
            encoding="utf-8",
        )
        systemctl.chmod(0o755)

        result = subprocess.run(
            ["bash", str(REPO / "edots" / "bin" / "edots"), "reload"],
            cwd=REPO,
            env=self.env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )

        self.assertEqual(result.returncode, 0, result.stdout)
        calls = self.systemctl_log.read_text(encoding="utf-8").splitlines()
        self.assertIn("--user stop edots-bar.service", calls)
        self.assertIn("--user start edots-bar.service", calls)

    def test_reload_keeps_manual_fallback_without_nixos_service(self):
        systemctl = self.bin_dir / "systemctl"
        systemctl.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
        systemctl.chmod(0o755)
        reload_script = self.home / ".config" / "quickshell" / "bar" / "reload.sh"
        reload_script.parent.mkdir(parents=True)
        marker = self.root / "fallback-ran"
        reload_script.write_text(f"#!/bin/sh\ntouch {marker}\n", encoding="utf-8")

        result = subprocess.run(
            ["bash", str(REPO / "edots" / "bin" / "edots"), "reload"],
            cwd=REPO,
            env=self.env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )

        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertTrue(marker.exists())


if __name__ == "__main__":
    unittest.main()

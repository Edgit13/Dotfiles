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

    def test_writer_keeps_configuration_in_one_nix_file_and_wires_flake(self):
        result = self.run_writer()
        self.assertEqual(result.returncode, 0, result.stdout)

        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        flake = (self.config / "flake.nix").read_text(encoding="utf-8")
        self.assertIn('networking.hostName = "kept-host";', config)
        self.assertIn("programs.dank-material-shell.enable = true;", config)
        self.assertIn("home.packages = with pkgs; [", config)
        self.assertIn("nautilus", config)
        self.assertIn("firefox", config)
        self.assertIn('hashedPasswordFile = "/etc/edots-password-hash";', config)
        self.assertIn('device = "/dev/vda";', config)
        self.assertNotIn("initialPassword", config)
        self.assertNotIn("never-write-this-password", config)
        self.assertEqual(config.count("# >>> EDOTS CONFIG BEGIN"), 1)
        self.assertEqual(config.count("# <<< EDOTS CONFIG END"), 1)
        self.assertIn("dms.nixosModules.dank-material-shell", flake)
        self.assertIn("dms.homeModules.dank-material-shell", flake)
        self.assertIn("disko.nixosModules.disko", flake)
        self.assertIn("./configuration.nix", flake)
        self.assertNotIn("nix.settings.trusted-users", config)
        self.assertNotIn("inputs.", config)
        self.assertNotIn("never-write-this-password", flake)
        self.assertNotIn("initialPassword", flake)

    def test_selected_nix_applications_map_to_installable_packages(self):
        result = self.run_writer(
            EDOTS_FM="dolphin",
            EDOTS_BROWSER="brave",
            EDOTS_TERM="alacritty",
            EDOTS_IDE="zed",
            EDOTS_MEDIA="mpv",
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        for package in ("kdePackages.dolphin", "brave", "alacritty", "zed-editor", "mpv"):
            self.assertIn(package, config)

    def test_writer_is_idempotent(self):
        first = self.run_writer()
        second = self.run_writer()
        self.assertEqual(first.returncode, 0, first.stdout)
        self.assertEqual(second.returncode, 0, second.stdout)
        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        self.assertEqual(config.count("# >>> EDOTS CONFIG BEGIN"), 1)
        self.assertEqual(config.count("# <<< EDOTS CONFIG END"), 1)
        self.assertEqual(config.count('networking.hostName = "kept-host";'), 1)

    def test_existing_system_mode_does_not_add_user_or_disk_destructive_settings(self):
        result = self.run_writer(
            EDOTS_NIX_TEST_KIND="existing",
            EDOTS_NIX_TEST_DISK="",
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        config = (self.config / "configuration.nix").read_text(encoding="utf-8")
        self.assertNotIn("disko.devices", config)
        self.assertNotIn("hashedPasswordFile", config)
        self.assertNotIn('users.users."testuser"', config)
        self.assertIn("programs.dank-material-shell.enable = true;", config)
        self.assertIn('home-manager.users."testuser"', config)

    def test_writer_refuses_nonstandard_file_ending_without_changing_it(self):
        path = self.config / "configuration.nix"
        original = path.read_text(encoding="utf-8") + "# trailing comment\n"
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("refusing to modify", result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        self.assertFalse((self.config / "flake.nix").exists())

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

    def test_writer_refuses_to_duplicate_user_managed_home_manager_options(self):
        path = self.config / "configuration.nix"
        original = '{ ... }: {\n  home-manager.users.alice = { };\n}\n'
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already defines options", result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        self.assertFalse((self.config / "flake.nix").exists())

    def test_writer_refuses_to_duplicate_user_managed_nix_options(self):
        path = self.config / "configuration.nix"
        original = '{ ... }: {\n  hardware.bluetooth.enable = false;\n}\n'
        path.write_text(original, encoding="utf-8")

        result = self.run_writer()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already defines options", result.stdout)
        self.assertEqual(path.read_text(encoding="utf-8"), original)
        self.assertFalse((self.config / "flake.nix").exists())

    def test_nix_apps_fail_loudly_instead_of_silently_skipping_missing_attrs(self):
        module = (REPO / "nix" / "module.nix").read_text(encoding="utf-8")
        self.assertIn("selected NixOS package", module)
        self.assertIn('selectedPackage cfg.apps.fileManager "dolphin" "kdePackages.dolphin"', module)
        self.assertIn('selectedPackage cfg.apps.browser "brave" "brave"', module)
        self.assertIn('selectedPackage cfg.apps.editor "zed" "zed-editor"', module)
        self.assertNotIn("optionalPackage", module)
        self.assertNotIn("rice.terms", module)

    def test_generated_and_repository_nix_files_parse_when_nix_is_available(self):
        parser = shutil.which("nix-instantiate")
        if parser is None:
            self.skipTest("nix-instantiate is not installed")
        result = self.run_writer()
        self.assertEqual(result.returncode, 0, result.stdout)
        paths = [
            self.config / "configuration.nix",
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

# host.nix — імпортує НАЯВНУ конфігурацію машини (/etc/nixos).
# Локальний хелпер для ручного `nixos-rebuild --flake .#edots`: додає rice
# поверх вашої системи, нічого в ній не змінюючи. Для pure-eval — pathExists-гарди.
{ ... }:

{
  imports =
    (if builtins.pathExists /etc/nixos/hardware-configuration.nix
     then [ /etc/nixos/hardware-configuration.nix ] else [])
    ++
    (if builtins.pathExists /etc/nixos/configuration.nix
     then [ /etc/nixos/configuration.nix ] else []);
}

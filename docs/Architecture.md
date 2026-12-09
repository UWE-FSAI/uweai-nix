# Architecture

How the repository is laid out, how the pieces fit together, and the
conventions that keep it a set of defaults rather than a set of rules.

## Layout

```
flake.nix                 inputs, nixosModules, build types, images, dev shells, checks, formatter
lib/default.nix           mkSystem, mkHost, mkLocal, the installer, the module list
lib/hosts.nix             every build type and its platform
lib/disko-btrfs.nix       the shared drive layout
hosts/<type>/             one directory per build type: default.nix (+ hardware-configuration.nix)
modules/
  core/                   every machine: base (Nix, tools, locale, ads-update), users, SSH, terminal
  desktop/                the graphical desktop (Plasma by default)
  hardware/               NVIDIA and CUDA, ZED cameras, CAN, booting from a drive moved between machines
  robotics/               ROS 2, and the car's unattended stack
  profiles/               developer, vehicle and VM quickstarts: options only, no new ones
devshells/                `nix develop` shells, one file per department
pkgs/<name>/              ads-install, the ZED SDK, and eufs_msgs (temporary)
checks/                   what `nix flake check` builds
templates/member/         the flake an existing NixOS user keeps in /etc/nixos
templates/installed/      the /etc/nixos flake and local.nix that ads-install writes
scripts/check.sh          evaluate everything, then build the checks
docs/                     these notes, the leads' runbook and the setup guides
```

## The flake

`flake.nix` stays short: it says what is exported and leaves the work to
`lib/`, `devshells/` and `checks/`.

- **`nixosModules`**: every module in `modules/`, by name (`base`, `users`,
  `remote-admin`, `shell`, `desktop`, `cuda`, `zed`, `can`, `portable`, `ros`,
  `vehicle`), `default` (all of them), and the `developer` and `vehicle`
  profiles. The names are what members' flakes import, so they don't change
  when a file moves.
- **`nixosConfigurations`**: one per entry in `lib/hosts.nix`, each built by
  `lib.mkHost` from `hosts/<type>`.
- **`packages`**: `ads-install`, and the drive images and installer sticks
  made from the build types.
- **`devShells`**, **`templates`**, **`formatter`** (`nix fmt`) and
  **`checks`**.

## `lib/`

`lib/default.nix` is what the flake exports as `lib`, and what members'
flakes and installed machines call:

| Function | Used by |
|---|---|
| `mkSystem` | a member's own flake ([templates/member](../templates/member/flake.nix)): this flake's modules plus theirs |
| `mkHost <type>` | the flake's own `nixosConfigurations` |
| `mkLocal` | an installed machine's `/etc/nixos/flake.nix` ([templates/installed](../templates/installed/flake.nix)): its build type plus `local.nix` |
| `installer` | `ads-install`, for a given package set |

`mkSystem` passes this flake to every module as the `uweaiNix` argument. The
hosts use it for what only a whole build needs, such as the Jetson's
`jetpack-nixos` (`uweaiNix.inputs.jetpack-nixos`) and the installer sticks'
`ads-install`. Modules don't: they are imported on their own by members'
configurations, which never pass it, so each module takes what it needs as
an argument of its own file (`modules/core/base.nix` takes `self` and
`disko`, `modules/robotics/ros.nix` takes `nix-ros-overlay`).

`lib/hosts.nix` is plain data: each build type's platform. Adding a build
type is adding `hosts/<type>/default.nix` and one line there.
`lib/disko-btrfs.nix` stays where it is because `ads-install` partitions
with it by that path.

## Hosts, modules and profiles

**Modules define, hosts choose.** Every module in `modules/` declares
`ads.*` options and does nothing until enabled, so importing all of them
(`nixosModules.default`) changes nothing on its own. A build type's
`hosts/<type>/default.nix` imports a profile and sets options; it declares
none of its own. A build type that needs another's settings imports that
host's directory (`hosts/adsdv-sim` imports `../adsdv`, `hosts/dev-x86-cuda`
imports `../dev-x86`).

Profiles switch on a sensible set of modules for a kind of machine:

| Profile | Switches on | Used by |
|---|---|---|
| `developer` | base, user, ROS with RViz and Gazebo, Plasma, a virtual CAN bus, SSH, the terminal setup, ARM emulation | `dev-x86`, `dev-x86-cuda`, the VMs |
| `vehicle` | base, user, headless ROS on the network, the real CAN bus, SSH, the terminal setup with nvim, the car's stack | `adsdv`, `adsdv-sim` |
| `vm` | `developer`, plus QEMU guest tools | `vm-x86`, `vm-aarch64` |

`hosts/jetson` sets its own options rather than using a profile: it is
headless like the car, but has no CAN bus and doesn't run the car's stack.
Its hardware support (JetPack, from `jetpack-nixos`) is
`hosts/jetson/hardware-configuration.nix`, which the installer stick imports
too.

## Dev shells

`devshells/default.nix` holds what every shell shares (the pinned ROS,
linters, `eufs_msgs`) and builds one shell per department file beside it:
`integration.nix`, `perception.nix`, `slam.nix`, `vehicle-development.nix`,
`simulation.nix`. Each file says what that department's packages import, so
adding a department is adding its file. The shells that are not a department
(`default`, `humble`, `lyrical`, `tools`, and `ros` on macOS) are defined at
the bottom of `default.nix`.

## Checks

`./scripts/check.sh` evaluates every machine, image and dev shell, ARM ones
included, then builds the flake's `checks` (`checks/default.nix`, one file
per check):

- **formatting**: every `.nix` file is as nixfmt writes it. `nix fmt` fixes
  them. `templates/installed/flake.nix` is left out, since it isn't Nix until
  `ads-install` fills in its `@HOST@`.
- **shellcheck**: the scripts in `scripts/`. Scripts inside modules and
  packages are `writeShellApplication`, which lints them as they build.

CI runs `./scripts/check.sh` on every push and pull request.

## Conventions

- **Everything is a default.** Every value a module sets is `lib.mkDefault`
  or a nearby priority, so a plain assignment in a member's `local.nix`
  always wins. The only exceptions are SSH's key-only login and the car's
  `adsdv` service ([details](setup/customising.md)).
- **One file per concern.** A module, a dev shell, a package or a build type
  each get a file of their own, in the directory for their kind.
- **Every Nix file starts with its own path** as a comment, then says what
  it is for.
- **Say why.** Comments explain the reason for a setting, especially one
  that looks wrong.
- **Formatting.** nixfmt from the pinned nixpkgs: `nix fmt`.
- **Paths outside the repository stay put.** Installed machines carry
  `docs/setup/customising.md` in their `local.nix`, `ads-install` reads
  `lib/disko-btrfs.nix` and `templates/installed/`, and members' flakes
  import modules by name, so those don't move.

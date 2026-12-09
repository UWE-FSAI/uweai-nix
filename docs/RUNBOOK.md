# Runbook for project leads

## Updating everyone

1. Change the configuration on a branch and run `./scripts/check.sh`. It
   evaluates the ARM builds too, which needs ARM emulation on an x86
   machine. Developer builds have it; if your own NixOS config imports
   only some of the modules, set `ads.base.emulateAarch64 = true;`.
2. Merge to `main` once CI is green.
3. Tell members to run `ads-update`. It moves their machine's
   `/etc/nixos/flake.lock` to the new revision of this repo and switches,
   keeping whatever they've put in `/etc/nixos/local.nix`.

Rolling back is the boot menu: every rebuild keeps the previous systems
selectable, so a bad update can always be undone by rebooting into the last
good one.

### Moving to newer packages

```bash
nix flake update
./scripts/check.sh
```

`nixpkgs` follows `nix-ros-overlay`'s own pin on purpose. ros.cachix.org
builds against exactly that revision, so following it is what makes ROS
download as binaries rather than compile. Don't point `nixpkgs` elsewhere
without accepting long builds.

## Granting SSH access

SSH accepts keys only, never passwords. Add the lead's public key and merge:

```nix
# hosts/<type>/default.nix, or a member's local.nix
ads.remoteAdmin.adminKeys = [ "ssh-ed25519 AAAA... name@laptop" ];
```

## Making a drive for a member

This is how most drives get made: from any machine already running the
society's system (your own NixOS machine, or any member's SSD or VM), with
the member's external SSD plugged in by USB. No installer stick is needed;
that route ([I have a PC or laptop](setup/pc.md)) is only for someone
starting with nothing. First list the drives, plug in the SSD, and list them
again: the new `usb` line is the SSD.

```bash
lsblk -d -o NAME,SIZE,TRAN,MODEL
sudo ads-install dev-x86 /dev/sdX
```

Every society build includes `ads-install` (`ads.base.installTool`, on by
default), so one working machine is all it takes to set everyone up again,
year after year. On a NixOS machine without it, run it from GitHub:

```bash
sudo nix --extra-experimental-features 'nix-command flakes' run --accept-flake-config \
  github:UWE-FSAI/uweai-nix#ads-install -- dev-x86 /dev/sdX
```

Whichever machine runs it, the new drive follows `github:UWE-FSAI/uweai-nix`
and is installed from its latest revision, fetched at install time; only the
disk layout and the `/etc/nixos` templates come from the machine running it.
So a machine that hasn't been updated in a year still installs the current
system; run `ads-update` on it first if the disk layout or templates have
changed since.

Use `dev-x86-cuda` if the member's computer has an NVIDIA graphics card.
`ads-install` refuses any drive that isn't on USB, mounts the SSD under
`/run` rather than `/mnt` so it can't disturb your own mounts, and writes
`/etc/nixos` on the SSD to follow this repository. It prints the address
it's following before it downloads the system.

Before handing it over, start a computer from the SSD and check:

- The Plasma login appears, and `uweai` / `uwe-fsai` logs in.
- Wi-Fi connects, eduroam included ([First steps](setup/first-steps.md#2-get-online-and-up-to-date)).
- `ads-version` shows *Update source: path:/etc/nixos#dev-x86*, and
  `grep url /etc/nixos/flake.nix` shows this repository.
- `ads-update` finishes without errors.
- ROS runs: `ros2 run demo_nodes_cpp talker` in one terminal and
  `ros2 run demo_nodes_py listener` in another.
- Open the member's department shell once, for example
  `nix develop github:UWE-FSAI/uweai-nix#perception --accept-flake-config`.
  It downloads onto the SSD, so it's ready the first time they use it.

## Making drives in bulk

On a Linux machine with KVM (any NixOS laptop):

```bash
nix build .#usb-dev-x86 --accept-flake-config      # or usb-dev-x86-cuda
sudo dd if=result/main.raw of=/dev/sdX bs=4M status=progress conv=fsync
```

The image is 32 GB (48 GB with CUDA) and grows to fill the drive on first
boot. Images are hardware-independent, so one build serves every drive.

The installer stick, for members making their own drive, needs no KVM:

```bash
nix build .#installer-iso --accept-flake-config
```

Attach `result/iso/*.iso` to a GitHub release as `ads-installer.iso`.
It's the NixOS minimal installer, the same one the setup guides use, with
`ads-install` built in, so `sudo ads-install dev-x86 /dev/sdX` replaces the
long `nix run` line. The guides use the official minimal ISO from
nixos.org until this one is published.

## The car (ADSDV)

How the in-car PC starts, how to write its SSD and how to test it without the car: [Hosts/adsdv.md](Hosts/adsdv.md).

## The Jetson

What the Jetson runs, and backing it up, flashing its firmware and installing it: [Hosts/jetson.md](Hosts/jetson.md).

## Handover checklist

1. Add the incoming lead's SSH key to `ads.remoteAdmin.adminKeys`.
2. Give them admin on the GitHub repository.
3. Check `./scripts/check.sh` runs on their machine (it needs
   `ads.base.emulateAarch64`, on by default in developer builds).
4. Remove your own key once they've confirmed access.
5. Make sure they have at least one working society machine (their SSD or
   a VM) and have made a drive with `sudo ads-install` themselves. With
   that, they can set up every new member, and the car, on their own.
6. Walk them through this file.

## Known gaps

- The `jetson` build has only been evaluated and built, not yet booted.
- `eufs_msgs` is packaged here (`pkgs/eufs-msgs`) only until the move
  away from the EUFS simulator is done; remove it then.
- The ZED SDK is packaged (`pkgs/zed-sdk`, on with `ads.cuda` and on the
  Jetson), but has only been evaluated so far; see docs/Hosts/jetson.md for
  its first build. Quanser's SDK still needs its vendor installer.
- Nothing starts the perception stack on the Jetson at boot yet, the way
  `adsdv.service` does on the car PC.
- `lyrical` dev shell: not yet verified to evaluate.
- Nothing has been built on real hardware yet, only evaluated.

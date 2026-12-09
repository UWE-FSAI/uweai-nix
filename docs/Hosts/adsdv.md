# adsdv

The in-car PC (Autonomous Driving System, Designated Vehicle), on a 2.5" SATA SSD. `adsdv-sim` is the same build as a VM on a laptop, with a virtual CAN bus.

| | |
|---|---|
| Configuration | [`hosts/adsdv`](../../hosts/adsdv/default.nix), on the `vehicle` profile ([`modules/profiles/vehicle.nix`](../../modules/profiles/vehicle.nix)); the stack's service is [`modules/robotics/vehicle.nix`](../../modules/robotics/vehicle.nix) |
| Simulator | [`hosts/adsdv-sim`](../../hosts/adsdv-sim/default.nix) |
| Address | `10.10.0.10/24` on the car's wired network |
| Install | `sudo ads-install adsdv /dev/sdX`, or `nix build .#adsdv-image` |
| Login | leads only, as `uweai` over SSH |

## What happens at power-on

The in-car PC boots its SATA SSD with no network and no keyboard, so
everything is unattended:

1. GRUB waits 1 second, then boots.
2. NetworkManager puts the wired port on `10.10.0.10/24`. Set a travel
   router's LAN to `10.10.0.1/24` and SSH in from the paddock.
3. `can0` comes up at 500 kbit/s when the adapter appears.
4. chrony serves the time on the car's network, for the Jetson.
5. `adsdv.service`, running as the `adsdv` service account, loads the car's
   dev-shell environment from `/var/lib/ads/dev-shell`, sources
   `/var/lib/ads/ads-ws/install/setup.bash` and runs
   `ros2 launch launch_files ads_launch.py can_interface:=can0`. Bags land in
   `/var/lib/ads/data`. It restarts on failure; logs with
   `journalctl -u adsdv -b`. The account is in `input`, so RC mode's `joy`
   node can read the game pad.

Write the SSD with `sudo ads-install adsdv /dev/sdX` from any society
machine (or the `nix run` form in
[Making a drive for a member](../RUNBOOK.md#making-a-drive-for-a-member)
from the NixOS minimal installer), or
with `nix build .#adsdv-image` and `dd` as in
[Making drives in bulk](../RUNBOOK.md#making-drives-in-bulk). Connect the car's SATA SSD
through a **USB-to-SATA adapter**: `ads-install` only writes to USB drives,
so it can never touch the bench machine's own disk. Leads log in as `uweai`
over SSH and are in the `adsdv` group, so they can deploy to `/var/lib/ads`
without becoming the service account. The editor there is `nvim`.

**Gap to close:** the ADS workspace isn't packaged in Nix yet, so after
writing the image, `UWE-FSAI/ads-ws` has to be copied to
`/var/lib/ads/ads-ws` and built there inside the car's dev shell
([`devshells/adsdv.nix`](../../devshells/adsdv.nix): everything the car runs,
simple-pid and joy included), saving that shell as the profile the service
loads:

```bash
cd /var/lib/ads/ads-ws
nix develop github:UWE-FSAI/uweai-nix#adsdv --profile /var/lib/ads/dev-shell -c colcon build
```

The profile is a store path, so the car starts with no network. The other
commands are in
[ads-ws's README](https://github.com/UWE-FSAI/ads-ws#the-car). Packaging the
runtime packages with `buildRosPackage` will make the image complete on its
own, and the service will then run them from the system instead.

Test the car's system without the car:

```bash
nixos-rebuild build-vm --flake .#adsdv-sim && ./result/bin/run-adsdv-sim-vm
```

**Competition:** Formula Student restricts wireless links to the vehicle.
Use the router in the paddock only, and disconnect it for dynamic runs. The
remote emergency stop is a separate, specified system.

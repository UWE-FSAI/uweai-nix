# jetson

The Jetson Orin Nano Super dev kit: the car's perception computer. `jetson-installer` is its installer stick.

| | |
|---|---|
| Configuration | [`hosts/jetson`](../../hosts/jetson/default.nix), with its JetPack hardware support in [`hosts/jetson/hardware-configuration.nix`](../../hosts/jetson/hardware-configuration.nix) |
| Installer stick | [`hosts/jetson-installer`](../../hosts/jetson-installer/default.nix), `nix build .#jetson-installer-iso` |
| Firmware | `nix build .#jetson-flash` |
| Addresses | `192.168.1.100/24` for the lidar, `10.10.0.11/24` on the car's network, and DHCP; `uweai-jetson.local` |
| Login | leads only, as `uweai` over SSH |

## What it runs

The Jetson Orin Nano Super dev kit is the car's perception computer: the
lidar and the ZED 2i camera, for cone detection. It runs the `jetson` build:
headless ROS on its own NVMe, at full power (MAXN_SUPER), with NVIDIA's
JetPack 6 kernel, drivers, CUDA and TensorRT from
[jetpack-nixos](https://github.com/anduril/jetpack-nixos). Packages aren't
rebuilt with CUDA system-wide, which would mean days of compiling; the code
that needs CUDA gets it from `pkgs.nvidia-jetpack` or in a container.

Perception starts at boot
([`modules/robotics/perception.nix`](../../modules/robotics/perception.nix)),
as two stacks:

- **ZED 2i and cone detection** in UWE-FSAI's own image, built on the Jetson
  from ads-ws (`docker build -t uwe-fsai/perception:latest
  src/Perception/docker`; L4T r36, so ROS 2 Humble inside). It's never
  pulled, runs with the GPU (`--device nvidia.com/gpu=all`), host network
  and IPC and the camera's USB, and keeps the ZED's calibration and models
  in `/var/lib/ads/zed`. Only detections leave it. `systemctl status
  docker-perception`.
- **The Hesai Pandar40P driver**, natively under Jazzy from the workspace in
  `/var/lib/ads/ads-ws`, built in `nix develop
  github:UWE-FSAI/uweai-nix#perception --profile /var/lib/ads/dev-shell`.
  `systemctl status ads-lidar`. Which driver version, and whether it's
  vendored or packaged, is still open.

Its clock follows the car PC's over chrony, so detection timestamps mean the
same thing on both. It's the one
build that goes on a machine's internal drive, so `ads-install` allows it
only when it's running on a Jetson Orin, onto that Jetson's NVMe. The
Ethernet port always has `192.168.1.100/24` for the Pandar40P lidar
(sensor at `192.168.1.201`, UDP 2368 and 9347 open) and `10.10.0.11/24` on
the car's network beside the car PC, and also takes an address by DHCP when
it's plugged into a router.
Its screen shows no Linux console, so you work on it over SSH with a key
from `ads.remoteAdmin.adminKeys` in `hosts/jetson/default.nix`. Add yours there
before installing.

Installing it erases the NVMe. Back that up first, from any Linux machine
connected to the Jetson's USB-C port while it still runs Ubuntu
(`ssh uweai@192.168.55.1` works over that cable):

```bash
ssh uweai@192.168.55.1 'sudo -S -p "" dd if=/dev/nvme0n1 bs=16M iflag=fullblock status=progress' | zstd -T0 -3 -o jetson-nvme.img.zst
```

1. **Firmware.** On an x86 Linux machine, build the flasher:

   ```bash
   nix build .#jetson-flash --accept-flake-config
   ```

   Power the Jetson off, put a jumper across the `FC REC` and `GND` pins
   (pins 9 and 10 of the button header under the module), connect its USB-C
   port to the machine and power it on. `lsusb | grep 0955:7523` should show
   it in recovery mode. Then `sudo ./result/bin/initrd-flash-orin-nano-devkit`.
   When it's done, power off and remove the jumper. This replaces the
   firmware in the module's QSPI flash, not the NVMe; NVIDIA's SDK Manager
   puts Ubuntu's back if ever needed.
2. **Installer stick.** It's an ARM build, so it needs
   `ads.base.emulateAarch64` (on in developer builds) or an aarch64 builder:

   ```bash
   nix build .#jetson-installer-iso --accept-flake-config
   sudo dd if=$(echo result/iso/*.iso) of=/dev/sdX bs=4M status=progress conv=fsync
   ```

3. **Install.** Plug the Jetson's Ethernet into a router with DHCP and the
   stick into a USB-A port, and power it on; the firmware starts from the
   stick before the NVMe. From a machine on the same network:

   ```bash
   ssh root@jetson-installer.local
   ads-install jetson /dev/nvme0n1
   ```

   Like every install, it fetches the system from
   `github:UWE-FSAI/uweai-nix`, so the `jetson` build has to be merged
   there first. Building the kernel on the Jetson takes a while.

   Or skip the stick: take the NVMe out, put it in a USB M.2 enclosure and
   run `sudo ads-install jetson /dev/sdX` on any society machine that can
   run ARM programs (`ads.base.emulateAarch64`, on in developer builds).
4. Remove the stick and power-cycle. With the Ethernet still on the
   router, `ssh uweai@uweai-jetson.local`. Set up wifi there with `nmtui` if
   you want it, then move the Ethernet over to the lidar.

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
that needs CUDA gets it from its own package set (the ZED SDK, below) or in a
container.

Perception starts at boot
([`modules/robotics/perception.nix`](../../modules/robotics/perception.nix)),
natively under Jazzy from the workspace in `/var/lib/ads/ads-ws`, built in
the `#zed` shell and saved as its profile:

```bash
cd /var/lib/ads/ads-ws
nix develop github:UWE-FSAI/uweai-nix#zed --profile /var/lib/ads/dev-shell -c colcon build
```

- **The ZED 2i**, through ads-ws's `zed2_ros_wrapper` (`ros2 launch
  zed_wrapper zed_camera.launch.py camera_model:=zed2i`). `systemctl status
  ads-zed`.
- **The Hesai Pandar40P driver.** `systemctl status ads-lidar`. Which driver
  version, and whether it's vendored or packaged, is still open.

Code that needs NVIDIA's Ubuntu-only JetPack libraries, such as a CUDA
build of torch for cone_detector, can still run in a container with the GPU
(`ads.perception.container`), off by default.

## The ZED SDK

Stereolabs' SDK is packaged in [`pkgs/zed-sdk`](../../pkgs/zed-sdk/default.nix)
from their own installer: version 5.6, its JetPack 6.2 (L4T 36.5) build here,
the same L4T release jetpack-nixos installs, and its CUDA 12 / TensorRT 10
build on `dev-x86-cuda` machines. `ads.zed`
([`modules/hardware/zed.nix`](../../modules/hardware/zed.nix)) adds it with
the cameras' udev rules, on by default here and wherever `ads.cuda` is.

The SDK downloads each camera's calibration and its AI models (the NEURAL
depth modes) the first time it needs them, into `/var/lib/zed/settings` and
`/var/lib/zed/resources`, so run the camera once with a network before the
car goes out. `$ZED_DIR` points there, and `/usr/local/zed` links there.

The Jetson's CUDA 12.6 libraries for the SDK come from a nixpkgs instance
of their own (`lib/zed-sdk.nix`), built for Orin, which allows nixpkgs'
TensorRT 10.7 although it's marked insecure: it's the newest TensorRT NVIDIA
ships for JetPack 6.

To update it, change the version and links in `pkgs/zed-sdk`, empty both
hashes, and build `.#devShells.<system>.zed` on x86 and on an ARM machine
(or with `ads.base.emulateAarch64`); each build fails with the hash to put
back.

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

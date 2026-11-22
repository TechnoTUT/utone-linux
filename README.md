# utone-linux

English | [日本語](README.ja.md)

This repository provides a Debian Live environment to easily run edge devices for the on-campus DJ event "The Utopia Tone". It includes [moip-toolkit](https://github.com/TechnoTUT/moip-toolkit) (NDI receive/transmit and digital signage) [booth-display](https://github.com/TechnoTUT/booth-display) (booth display controller) and [dmxctl](https://github.com/TechnoTUT/dmxctl) (DMX lighting controller).  

> [!IMPORTANT]
> This is the private repository for TechnoTUT members. Built images contain dmxctl (private, links the GPL-licensed Ableton Link) and the NDI runtime from the NDI SDK, so do not distribute images or this repository outside the organization. The public version without dmxctl is [utone-linux-public](https://github.com/TechnoTUT/utone-linux-public).  

## How to use
Download the image from [Releases](https://github.com/TechnoTUT/utone-linux-releases/releases) (members only) or build it as described in [How to build](#how-to-build), then write it to a DVD or USB drive. To write to a USB drive, use a tool like [Rufus](https://rufus.ie/).  
If you want to keep settings after reboot, specify the size of the persistent storage in Rufus settings. 1GB is sufficient for most cases. If you plan to use NDI transmission or signage, setting up persistent storage is recommended.  

Insert the completed DVD or USB drive into your PC and power it on to boot into the Live environment.  

### Receive NDI
To receive NDI signals, run the following command:  
```bash
nrx
```

To change the connection destination, edit the `.config/systemd/user/nrx.service` in your home directory and enable the service:  

```bash
vim ~/.config/systemd/user/nrx.service
systemctl --user enable --now nrx.service
```

`nrx` renders through KMS/DRM by default, which bypasses the desktop compositor and draws directly to the display for the lowest latency. To show it on a desktop session instead, use the commented-out `ExecStart` line with `--video-driver auto`. To choose a source manually:  
```bash
nrx -s "<NDI Source Name>"
```
- No desktop session may be running on that display (console / TTY state). `sudo systemctl set-default multi-user.target` makes the machine boot without a GUI.
- The live user is in the `video` and `input` groups. For other users, run `sudo usermod -aG video,input $USER`.
- Output is always fullscreen. If a desktop session owns the display, it falls back to a window on the desktop.

### Transmit NDI
To transmit NDI signals from a capture board, run the following command:  
```bash
ntx
```
Transmits NDI signals as `<HOSTNAME> (TX)`.  

If you want to change arguments such as the transmission name, resolution, or frame rate, edit `.config/systemd/user/ntx.service` in the home directory and enable the service. List of arguments can be checked with `ntx --help`.   
```bash
vim ~/.config/systemd/user/ntx.service
systemctl --user enable --now ntx.service
```
The hostname is set at boot to `utone-` plus the last six hex digits of the MAC address (for example `utone-a1b2c3`), so every machine has a unique name and a unique NDI sender name. To choose a name yourself, add `hostname=<name>` to the boot options. A name set by hand is kept as well; only `debian` and names of the form `utone-xxxxxx` are replaced, so a USB drive with persistent storage that is moved to another PC gets that PC's name. `sudo hostnamectl set-hostname <new hostname>` works until the next reboot.  

### Signage
Signage is provided by moip-toolkit. Start the Web UI service, then upload an image from your browser to show it fullscreen on the connected display:  
```bash
systemctl --user enable --now nweb.service
```
Open `http://<IP address>:8000/` in a browser (the IP address is shown at login). To keep the setting after reboot, use persistent storage.  

You can also show an image directly from the command line:  
```bash
moip signage /path/to/image.png
```
Add `--framebuffer` to draw directly to the Linux framebuffer without a GPU (`/dev/fb0`, the live user is in the `video` group).  
See the [moip-toolkit README](https://github.com/TechnoTUT/moip-toolkit) for details.

### Booth display
The [booth-display](https://github.com/TechnoTUT/booth-display) controller streams test patterns, video files or NDI sources to the tiled booth displays. Start it with:  
```bash
bth
```
To start it automatically, enable the service:  
```bash
systemctl --user enable --now booth.service
```
Open `http://<IP address>:8080/` in a browser to use the Web GUI. Display addresses and crop positions are set in `/opt/booth-display/config.yaml`.  

NDI input uses the NDI runtime (`libndi.so.6`) from the official NDI SDK for Linux. The ISO build downloads the SDK, accepts its license non-interactively and installs the runtime to `/usr/local/lib`, so read the NDI SDK license before you build.  
See the [booth-display README](https://github.com/TechnoTUT/booth-display) for details.

### DMX lighting
[dmxctl](https://github.com/TechnoTUT/dmxctl) is included as `dmxctl-kmsdrm`, the build that draws directly to the display (KMS/DRM) without a desktop environment. Run it from the console (TTY) or over SSH; the UI appears fullscreen on the connected display:  
```bash
dmxctl-kmsdrm
```
To start it automatically, enable the service:  
```bash
systemctl --user enable --now dmxctl.service
```
- Quit with Ctrl+Q or File → Quit. Safe values (lasers off, dimmers 0) are sent before it stops.
- It cannot start while another app (for example `nrx`) is using the display.
- The live user is in the `video`, `input` and `dialout` groups, so the display, keyboard/mouse and USB-DMX (`/dev/ttyUSB0`) work without extra setup.
- Settings are saved to `~/.config/dmxctl/`. Use persistent storage to keep them after reboot.
- Set the UI scale with `DMXCTL_SCALE=1.5 dmxctl-kmsdrm`.

See the [dmxctl README](https://github.com/TechnoTUT/dmxctl) for details.

## How to build
### Using Dev Container (Recommended)
You can easily build the ISO using VS Code and Dev Containers (Docker/Podman required).  

1. Open this repository in VS Code.
2. Click "Reopen in Container" when prompted (or via Command Palette `Ctrl+Shift+P` -> `Dev Containers: Reopen in Container`).
3. In the terminal inside the container, run:
   ```bash
   make build
   ```
   To clean build artifacts:
   ```bash
   make clean
   ```

### Using Debian / WSL2
To build the ISO image, you need a Debian environment. If you are using Windows, you can easily set up a Debian environment using WSL2.    
```pwsh
wsl --update
wsl --list --online
wsl --install -d Debian
```

Install `live-build` and `make` in a Debian environment:  
```bash
sudo apt update
sudo apt install live-build make
```
To build the ISO image, clone this repository with the `--recursive` option (your GitHub account needs access to the private dmxctl repository):  
```bash
git clone https://github.com/TechnoTUT/utone-linux.git --recursive
cd utone-linux
```
Build the ISO image with `make`:  
```bash
make build
```
Successful execution will create `utone-linux-amd64.hybrid.iso` in the `work` directory.  
To clean up build artifacts, run `make clean`:  
```bash
make clean
```

### Disk image for virtual machines (qcow2)
The ISO is a hybrid image, so it also boots as a disk. To use it in a virtual machine (QEMU/KVM, KubeVirt), convert it to qcow2 (`qemu-utils` is needed; the dev container has it):  
```bash
make qcow2
```
This creates `utone-linux-amd64.qcow2` in the `work` directory. It boots with BIOS through the boot menu, like the ISO. Like the live system it is a read-only image, so changes are lost at shutdown, and there is no persistent storage.  
```bash
qemu-system-x86_64 -enable-kvm -m 3072 -smp 2 \
  -drive file=work/utone-linux-amd64.qcow2,if=virtio,format=qcow2,readonly=on \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0
```
For KubeVirt, put the file in a container image (a containerDisk) and use it as a `containerDisk` volume:  
```bash
printf 'FROM scratch\nADD --chown=107:107 utone-linux-amd64.qcow2 /disk/\n' | podman build -t <registry>/utone-linux-disk -f - work
```
The image contains the NDI runtime and dmxctl, so keep it, and any container image made from it, inside the organization.  

### Releases
Pushing a tag `v*` (for example `v26.11.4`) builds the ISO and the qcow2 image in GitHub Actions (`.github/workflows/build-image.yml`), boots the image under QEMU/KVM to check that it reaches a login prompt with a MAC-derived hostname, and attaches `utone-linux-amd64.hybrid.iso`, `utone-linux-amd64.qcow2` and `SHA256SUMS` to a release of the private repository [TechnoTUT/utone-linux-releases](https://github.com/TechnoTUT/utone-linux-releases) (the image contains the NDI runtime, so it is not published here). It takes about an hour. Publishing needs the secret `RELEASES_TOKEN`: a fine-grained personal access token with "Contents: read and write" on that repository only. The job runs only in TechnoTUT/utone-linux, not in forks. A pull request that changes the workflow or the Makefile runs the same build and test without publishing.

## License
The files in this repository are released under the [MIT License](LICENSE). [moip-toolkit](https://github.com/TechnoTUT/moip-toolkit) and [booth-display](https://github.com/TechnoTUT/booth-display) are also MIT-licensed.  

A built ISO image also contains software under other licenses:  
- dmxctl is a private repository without a license. `dmxctl-kmsdrm` statically links [Ableton Link](https://github.com/Ableton/link) (GPLv2 or later); its source is included in the image at `/opt/dmxctl`. Distributing the image to others requires providing dmxctl's source under GPL-compatible terms, so keep images within the organization.
- The NDI runtime from the NDI SDK for Linux is covered by the NDI SDK license. NDI® is a registered trademark of Vizrt NDI AB.
- Packages installed from Debian follow their own licenses (see `/usr/share/doc/*/copyright` in the image).

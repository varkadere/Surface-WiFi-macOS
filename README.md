# Surface Wi-Fi

An experimental Intel macOS driver and menu bar app for the Surface Pro 5's built-in Marvell AVASTAR 88W8897 PCIe Wi-Fi adapter (11ab:2b38). The app provides three saved connection slots, Keychain password storage, nearby-network scanning and a live connection log. It uses its own menu because the driver publishes an Ethernet interface.

## Compatibility and status

Intended for an existing OpenCore installation, with an x86_64 deployment target of macOS 12. On a Surface Pro 5 i5 with 4 GB RAM, earlier builds joined WPA2 in Monterey Recovery and the desktop. Disabling transmit A-MSDU aggregation avoided a reproducible kernel panic in the tested browsing and speed-test workloads. Extended stability, sleep/wake, Ventura, switching networks and the latest GUI authorization flow have not been independently validated. The join flow supports WPA2 Personal and open networks; WPA3-only and enterprise authentication have not been implemented.

## Build

On a Mac with full Xcode, Git and Python 3, run `./build.sh`. The build fetches the pinned upstream tree and both submodules, applies the driver and NXP patches, and compiles the Intel kext, helper and app. It verifies the ad-hoc app signature and runs the upstream firmware protocol test. The resulting installable archive is `build/Surface-WiFi.zip`. Each build uses a fresh directory under `build/`.

## Install and test

1. Confirm the adapter's PCI ID. Keep a working EFI backup and test on a USB OpenCore installation first. A kernel extension can panic the machine.
2. Extract the package. Put MarvellW8897Kext.kext in EFI/OC/Kexts. Add or update one entry under Kernel → Add in config.plist. Use the values below.
3. Boot the installed system through that USB's OpenCore picker. Copy Surface Wi-Fi.app into Applications and open it. This is an ad-hoc signed development build.
4. Click the menu bar Wi-Fi symbol. Select an empty slot to save a network, or use Nearby to scan. Approve the macOS administrator prompt. A slot saves to Keychain after association and DHCP succeed. The progress window shows the last step reached.
5. To roll back, boot your prior EFI. Remove the test kext and its corresponding config entry together. Quit the app before replacing it.

| Kernel → Add key | Value |
|---|---|
| Arch | x86_64 |
| BundlePath | MarvellW8897Kext.kext |
| ExecutablePath | Contents/MacOS/MarvellW8897Kext |
| PlistPath | Contents/Info.plist |
| Enabled | true (Boolean) |
| MinKernel | 21.0.0 |
| MaxKernel | 21.99.99 for Monterey; 22.99.99 to also test Ventura |

For a problem report, include the macOS version, PCI ID, last connection step and any symbolicated driver frames. Remove personal identifiers, credentials and network names. Wi-Fi setup requires no EFI serial numbers from this project.

## Upstream and licensing

The PCIe driver builds on [samjay22/MarvellW8897](https://github.com/samjay22/MarvellW8897) at commit `18c4ea50b2f759e08668e491bc1dc0b44eb89007`, its pinned NXP MLAN core and MacKernelSDK. The upstream scaffold and NXP code retain their respective licenses. The distribution includes the Marvell firmware notice; firmware use is limited to Marvell silicon. See licenses/ and the corresponding upstream sources for component terms.

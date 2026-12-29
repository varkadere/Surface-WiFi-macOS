# Surface Wi-Fi

An experimental Intel macOS driver and menu bar app for the Surface Pro 5's built-in Marvell AVASTAR 88W8897 PCIe Wi-Fi adapter (11ab:2b38). The app provides three saved connection slots, Keychain password storage, nearby-network scanning and a live connection log. It uses its own menu because the driver publishes an Ethernet interface.

## Compatibility and status

Wi-Fi has been tested by the maintainer on a Surface Pro 5 (Core i5, 4 GB RAM) running **macOS Monterey and Ventura** with OpenCore.

- **Monterey:** WPA2 connections worked in Recovery and on the desktop. After disabling transmit A-MSDU aggregation, browsing and a speed test completed without the earlier kernel panic.
- **Ventura:** macOS update downloads and speed tests completed successfully. Some long downloads still failed. Whether the failures are specific to Safari is unknown.

The Intel build targets macOS 12 and supports WPA2 Personal and open networks. The maintainer also confirmed sleep and wake on the Surface Pro 5. Network switching and the latest GUI authorization flow still need further testing. WPA3-only and enterprise authentication have not been implemented.

Choose **… → Disconnect** to leave the current network and keep all three saved slots. This action requires the driver shipped with version 1.8.0 or later.

### Version 2.0 — experimental packet-handling update

The 2.0 Intel driver separates transmit and receive locking so traffic in one direction does not cause the other direction to drop packets solely because a shared lock is busy. Shutdown waits for both paths. The earlier TX A-MSDU aggregation workaround remains enabled. This addresses a suspected cause of stalled large downloads. The concurrency simulation passed 100 runs; hardware validation of this particular driver build and sustained downloads is still pending. The 2.0 package contains the driver and its license notices; the existing menu bar app remains compatible with its existing interface.

## Optional auto-connect

In the Surface Wi-Fi panel, open **… → Auto-connect saved slots on launch**. The setting is off by default. On the next launch, the app checks for an existing connection, waits for the driver to be ready and tries saved slots in order: **1 → 2 → 3**. Empty slots are skipped. A successful join stops the sequence. Cancelling administrator approval also stops it. To change network priority, change which network is saved in each slot.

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
| MaxKernel | 21.99.99 for Monterey; 22.99.99 to include Ventura |

For a problem report, include the macOS version, PCI ID, last connection step and any symbolicated driver frames. Remove personal identifiers, credentials and network names. Wi-Fi setup requires no EFI serial numbers from this project.

## Built-in Bluetooth on Monterey

Bluetooth pairing worked on a Surface Pro 5 running Monterey with the Marvell USB device `1286:204c` and BlueToolFixup 2.7.2. The Wi-Fi kext handles the PCIe side of the card. Bluetooth uses the internal USB connection and macOS Bluetooth settings.

1. Check that the adapter is visible. Run:

   ```bash
   system_profiler SPUSBDataType | grep -i -B 4 -A 6 -E 'Marvell|0x204c|0x1286'
   ```

   Look for **Bluetooth and Wireless LAN Composite Device** with vendor `0x1286` and product `0x204c`. If it is missing, check your USB port map first. Include the port that actually hosts your radio and mark it internal (connector type 255). Port numbers can vary. If the device already appears, keep your current map.

2. Back up your EFI and test on USB first. Download the RELEASE archive from [BrcmPatchRAM 2.7.2](https://github.com/acidanthera/BrcmPatchRAM/releases/tag/2.7.2). Copy **BlueToolFixup.kext** into `EFI/OC/Kexts/`. It requires [Lilu.kext](https://github.com/acidanthera/Lilu/releases). If your EFI already loads Lilu, reuse it. Otherwise install Lilu and enable it under **Kernel → Add** before BlueToolFixup.

3. Add or update one **Kernel → Add** entry for BlueToolFixup. Set `BundlePath` to `BlueToolFixup.kext`, `ExecutablePath` to `Contents/MacOS/BlueToolFixup`, and `PlistPath` to `Contents/Info.plist`. Set `Enabled` to true, `Arch` to `x86_64`, `MinKernel` to `21.0.0`, and `MaxKernel` to `21.99.99` for Monterey. These settings describe the tested Monterey configuration. For a Ventura experiment, `22.99.99` allows loading there too.

4. Reboot through the edited EFI. Check both the loaded kext and controller:

   ```bash
   kmutil showloaded | grep -i BlueToolFixup
   system_profiler SPBluetoothDataType
   ```

   The working Surface reported **State: On**, **Transport: USB**, and a populated Bluetooth address. The chipset appeared as `THIRD_PARTY_DONGLE`. Open **System Preferences → Bluetooth**, put a device in pairing mode, and connect. If the address is still `NULL` and transport is `UART`, verify the USB ID, kext load order, and which EFI you booted before changing the port map again.

## Contributors

- **varkadere** maintains the project and tested Wi-Fi on Surface Pro 5 hardware.
- **OpenAI Codex** (AI coding assistant) contributed to the menu bar app, driver adaptations, build tooling and documentation.

## Upstream and licensing

The PCIe driver builds on [samjay22/MarvellW8897](https://github.com/samjay22/MarvellW8897) at commit `18c4ea50b2f759e08668e491bc1dc0b44eb89007`, its pinned NXP MLAN core and MacKernelSDK. The upstream scaffold and NXP code retain their respective licenses. The distribution includes the Marvell firmware notice; firmware use is limited to Marvell silicon. See licenses/ and the corresponding upstream sources for component terms.

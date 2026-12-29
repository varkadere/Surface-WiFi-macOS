## Surface Wi-Fi 2.0 — packet-handling fix

Experimental Intel driver update for the Surface Pro 5 Marvell AVASTAR 88W8897 (PCI 11ab:2b38).

- Separate transmit and receive locks to avoid packet drops caused by contention on the shared lock.
- Wait for active transmit and receive operations during shutdown.
- Preserve the existing TX A-MSDU aggregation workaround.
- Remove private build paths from the distributed binary's debug metadata. Executable and data sections were preserved.

**Install:** Replace `MarvellW8897Kext.kext` in your test OpenCore EFI with the kext in the attached ZIP. Keep your previous working EFI available. The archive is driver-only; the existing Surface Wi-Fi menu app can be retained.

**Validation:** Intel x86_64 Mach-O kext verified; the earlier concurrency simulation passed 100 runs. The latest driver has not been validated on Surface hardware in this session. Treat the long-download fix as experimental until sustained transfers have been tested.

**Source:** The corresponding patches and reproducible build instructions are in the source tree at commit `a8017c2ac2dc88fe3b6b0b6798676a28fdf5ff3c`, with the upstream driver and submodules pinned in `build.sh`. The archive contains the license notices.

SHA-256 of `Surface-WiFi-packet-fix.zip`:

```
634bf22b5ca361d24855e314d9ff3c25abbfa32fd18f8b22780bc1aa69a29cf5
```

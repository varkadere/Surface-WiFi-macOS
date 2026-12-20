import AppKit
import SwiftUI
import Network

final class MenuController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let panel = NSPopover()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let state = NSMenuItem(title: "Checking interface…", action: nil, keyEquivalent: "")
    private let networks = NSMenu(title: "Nearby networks")
    private let nearby = NSMenuItem(title: "Nearby Networks", action: nil, keyEquivalent: "")
    private var slots: [NSMenuItem] = []
    private let autoKey = "autoConnectSlotsOnLaunch"
    private var disconnecting = false
    private var manualDisconnect = false
    private var scanning = false
    private var resources: URL { Bundle.main.resourceURL! }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = NSImage(systemSymbolName: "wifi", accessibilityDescription: "Surface Wi-Fi")
        item.button?.toolTip = "Surface Wi-Fi"
        menu.delegate = self
        menu.addItem(state)
        for number in 1...3 {
            let entry = menu.addItem(withTitle: "Connection \(number)", action: #selector(openSlot(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = number
            slots.append(entry)
        }
        menu.addItem(.separator())
        menu.addItem(nearby)
        nearby.submenu = networks
        populateNetworks([], message: "Scan for network names")
        menu.addItem(.separator())
        for (title, action) in [("Join WPA2 Network…", #selector(joinSecure)), ("Join Open Network…", #selector(joinOpen)), ("Disconnect", #selector(disconnect)), ("Quit Surface Wi-Fi", #selector(quit))] {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
        }
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        panel.behavior = .transient
        let setting = NSMenuItem(title: "Auto-connect saved slots on launch", action: #selector(toggleAuto(_:)), keyEquivalent: "")
        setting.target = self
        setting.state = UserDefaults.standard.bool(forKey: autoKey) ? .on : .off
        menu.insertItem(setting, at: menu.numberOfItems - 1)
        if setting.state == .on { autoStart(retries: 30) }
    }

    @objc private func toggleAuto(_ setting: NSMenuItem) {
        let enabled = setting.state != .on
        setting.state = enabled ? .on : .off
        UserDefaults.standard.set(enabled, forKey: autoKey)
    }

    private func autoStart(retries: Int) {
        guard !manualDisconnect, UserDefaults.standard.bool(forKey: autoKey), !joinUI.isBusy else { return }
        let helper = resources.appendingPathComponent("marvell_fwupload").path
        if let status = output(helper, ["--connect-status"]), status.contains("associated=1") { return }
        guard let ready = output(helper, ["--status"]), ready.contains("registered=1 initComplete=1 initStatus=0") else {
            if retries > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.autoStart(retries: retries - 1) }
            }
            return
        }
        tryNextSlot(1)
    }

    private func tryNextSlot(_ number: Int) {
        guard !manualDisconnect, number <= 3, UserDefaults.standard.bool(forKey: autoKey), !joinUI.isBusy else { return }
        do {
            if let network = try ConnectionSlot(number: number).read() {
                joinUI.connect(network, saveTo: nil) { retry in
                    if retry { self.tryNextSlot(number + 1) }
                }
            } else {
                tryNextSlot(number + 1)
            }
        } catch {
            showError("Could not read connection slot \(number): \(error.localizedDescription)")
        }
    }

    @objc private func togglePanel() {
        guard let button = item.button else { return }
        if panel.isShown { panel.performClose(nil); return }
        menuNeedsUpdate(menu)
        let names = (1...3).map { ConnectionSlot(number: $0).title() }
        let view = ConnectionPanel(names: names, status: state.title, connect: { [weak self] number in
            guard let self = self else { return }
            self.panel.performClose(nil)
            self.openSlot(self.slots[number-1])
        }, nearby: { [weak self] in
            guard let self = self else { return }
            self.showActions(self.networks)
        }, options: { [weak self] in
            guard let self = self else { return }
            self.showActions(self.menu)
        })
        panel.contentViewController = NSHostingController(rootView: view)
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func showActions(_ actions: NSMenu) {
        panel.performClose(nil)
        guard let button = item.button else { return }
        actions.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
    }

    private func output(_ path: String, _ args: [String]) -> String? {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = args
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if disconnecting { state.title = "Disconnecting…"; return }
        let statusTool = resources.appendingPathComponent("marvell_fwupload").path
        let disconnected = output(statusTool, ["--connect-status"])?.contains("associated=0") == true
        for entry in slots {
            entry.title = "Connection \(entry.tag) · \(ConnectionSlot(number: entry.tag).title())"
        }
        if disconnected { state.title = "Wi-Fi disconnected"; return }
        guard let iface = output(resources.appendingPathComponent("marvell_fwupload").path, ["--interface"]),
              iface.range(of: "^en[0-9]+$", options: .regularExpression) != nil else {
            let helper = resources.appendingPathComponent("marvell_fwupload").path
            if let status = output(helper, ["--connect-status"]) {
                state.title = status.contains("associated=1") ? "Wi-Fi connected" : "Wi-Fi disconnected"
            } else {
                state.title = "Marvell driver unavailable"
            }
            return
        }
        if let ip = output("/usr/sbin/ipconfig", ["getifaddr", iface]), IPv4Address(ip) != nil {
            state.title = "\(iface) · \(ip)"
        } else {
            state.title = "\(iface) · No IPv4 address"
        }
    }

    private func populateNetworks(_ names: [String], message: String?) {
        networks.removeAllItems()
        let scan = networks.addItem(withTitle: scanning ? "Scanning…" : "Scan Nearby Networks…",
                                    action: scanning ? nil : #selector(startScan), keyEquivalent: "")
        scan.target = self
        networks.addItem(.separator())
        if let message = message {
            networks.addItem(withTitle: message, action: nil, keyEquivalent: "")
        }
        for name in names {
            let item = networks.addItem(withTitle: name, action: #selector(copyName(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = name
            item.toolTip = "Join this network"
        }
    }

    @objc func copyName(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        joinUI.form(name: name)
    }

    @objc func startScan() {
        guard !scanning else { return }
        scanning = true
        nearby.title = "Nearby Networks · Scanning…"
        populateNetworks([], message: nil)
        let helper = resources.appendingPathComponent("marvell_fwupload").path
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process(), pipe = Pipe()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = ["-e", "on run argv", "-e",
                "return do shell script (quoted form of (item 1 of argv) & \" --nearby\") with administrator privileges",
                "-e", "end run", helper]
            task.standardOutput = pipe
            task.standardError = pipe
            var names: [String] = []
            var message: String?
            do {
                try task.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                let text = String(decoding: data, as: UTF8.self)
                if task.terminationStatus != 0 {
                    message = text.contains("(-128)") ? "Scan cancelled" : String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(220))
                } else {
                    for line in text.split(whereSeparator: { $0.isWhitespace }) {
                        var bytes: [UInt8] = []
                        var hex = line[...]
                        while hex.count >= 2, let value = UInt8(hex.prefix(2), radix: 16) {
                            bytes.append(value)
                            hex = hex.dropFirst(2)
                        }
                        if hex.isEmpty, let name = String(bytes: bytes, encoding: .utf8),
                           !name.isEmpty, name.rangeOfCharacter(from: .controlCharacters) == nil {
                            names.append(name)
                        }
                    }
                    message = names.isEmpty ? "No named networks found" : "Click a network to join"
                }
            } catch { message = error.localizedDescription }
            let sorted = names.sorted(), result = message
            DispatchQueue.main.async {
                self.scanning = false
                self.nearby.title = sorted.isEmpty ? "Nearby Networks" : "Nearby Networks (\(sorted.count))"
                self.populateNetworks(sorted, message: result)
            }
        }
    }

    @objc private func disconnect() {
        guard !joinUI.isBusy, !disconnecting else { return }
        manualDisconnect = true
        disconnecting = true
        let path = resources.appendingPathComponent("marvell_fwupload").path
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process(), pipe = Pipe()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = ["-e", "on run argv", "-e",
                "do shell script (quoted form of (item 1 of argv) & \" --disconnect\") with administrator privileges",
                "-e", "end run", path]
            task.standardOutput = pipe
            task.standardError = pipe
            var errorText: String?
            do {
                try task.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                if task.terminationStatus != 0 { errorText = String(decoding: data, as: UTF8.self) }
            } catch { errorText = error.localizedDescription }
            let message = errorText
            DispatchQueue.main.async {
                self.disconnecting = false
                if let message = message, !message.contains("(-128)") {
                    let alert = NSAlert()
                    alert.messageText = "Could not disconnect"
                    alert.informativeText = message
                    alert.runModal()
                }
            }
        }
    }

    @objc func joinSecure() { join(open: false) }
    @objc func joinOpen() { join(open: true) }
    @objc func quit() { NSApp.terminate(nil) }

    private let joinUI = JoinUI()

    private func join(open: Bool) { joinUI.form(open: open) }

    @objc func openSlot(_ sender: NSMenuItem) {
        joinUI.open(ConnectionSlot(number: sender.tag))
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Could not open the connection prompt"
        alert.informativeText = message
        alert.runModal()
    }
}
let app = NSApplication.shared
let controller = MenuController()
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()

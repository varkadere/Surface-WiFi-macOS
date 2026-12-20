import AppKit
import SwiftUI

final class JoinState: ObservableObject {
    @Published var lines = ["Waiting for macOS administrator approval…"]
    @Published var running = true
    @Published var title = "Connecting"
}
struct JoinProgress: View {
    @ObservedObject var state: JoinState
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if state.running { ProgressView().controlSize(.small) }
                Text(state.title).font(.headline)
            }
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(state.lines.indices, id: \.self) { i in
                            Text(state.lines[i]).font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled).id(i)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.onChange(of: state.lines.count) { count in reader.scrollTo(count - 1, anchor: .bottom) }
            }
        }.padding(16).frame(width: 475, height: 245)
    }
}

final class JoinUI: NSObject {
    private var window: NSWindow?
    private var busy = false
    var isBusy: Bool { busy }
    private func alert(_ title: String, _ detail: String = "") -> NSAlert {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = detail
        return a
    }
    private func showRunning() -> Bool {
        if busy { window?.makeKeyAndOrderFront(nil) }
        return busy
    }
    func open(_ slot: ConnectionSlot) {
        guard !showRunning() else { return }
        do {
            guard let saved = try slot.read() else { form(slot: slot); return }
            let a = alert("Connection \(slot.number)", saved.name)
            for title in ["Connect", "Cancel", "Replace…", "Forget…"] { a.addButton(withTitle: title) }
            switch a.runModal().rawValue {
            case 1000: connect(saved, saveTo: nil)
            case 1002: form(slot: slot)
            case 1003:
                let confirm = alert("Forget \(saved.name)?", "This clears connection slot \(slot.number).")
                confirm.addButton(withTitle: "Cancel")
                confirm.addButton(withTitle: "Forget")
                if confirm.runModal() == .alertSecondButtonReturn { try slot.forget() }
            default: break
            }
        } catch { alert("Keychain error", error.localizedDescription).runModal() }
    }

    @objc private func changeMode(_ sender: NSButton) {
        sender.superview?.viewWithTag(33)?.isHidden = sender.state == .on
    }
    func form(name: String = "", open: Bool = false, slot: ConnectionSlot? = nil) {
        guard !showRunning() else { return }
        let a = alert(slot.map { "Set up connection \($0.number)" } ?? "Join network")
        a.addButton(withTitle: "Join")
        a.addButton(withTitle: "Cancel")
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 290, height: 98))
        let ssid = NSTextField(frame: NSRect(x: 0,y: 70,width: 290,height: 24))
        ssid.placeholderString = "Network name"; ssid.stringValue = name
        let pass = NSSecureTextField(frame: NSRect(x: 0,y: 36,width: 290,height: 24))
        pass.placeholderString = "WPA2 password"; pass.tag = 33; pass.isHidden = open
        let toggle = NSButton(checkboxWithTitle: "Open network (no password)", target: self, action: #selector(changeMode(_:)))
        toggle.sizeToFit(); toggle.state = open ? .on : .off
        [ssid, pass, toggle].forEach { box.addSubview($0) }
        a.accessoryView = box
        a.window.initialFirstResponder = name.isEmpty ? ssid : pass
        while a.runModal() == .alertFirstButtonReturn {
            let network = SavedNetwork(name: ssid.stringValue, password: toggle.state == .on ? nil : pass.stringValue)
            guard (1...32).contains(network.name.utf8.count),
                  network.name.rangeOfCharacter(from: .controlCharacters) == nil,
                  network.password.map({ (8...63).contains($0.utf8.count) && $0.rangeOfCharacter(from: .controlCharacters) == nil }) ?? true else {
                a.informativeText = "Enter a network name (1–32 bytes) and, for WPA2, a password (8–63 bytes)."
                continue
            }
            connect(network, saveTo: slot); return
        }
    }

    func connect(_ network: SavedNetwork, saveTo slot: ConnectionSlot?, completion: ((Bool) -> Void)? = nil) {
        guard !showRunning(), let resources = Bundle.main.resourceURL else { return }
        busy = true
        let state = JoinState()
        let w = NSWindow(contentViewController: NSHostingController(rootView: JoinProgress(state: state)))
        w.isReleasedWhenClosed = false; w.title = network.name; w.center(); w.makeKeyAndOrderFront(nil)
        window = w
        DispatchQueue.global(qos: .userInitiated).async {
            let append: (String) -> Void = { line in DispatchQueue.main.async { state.lines.append(line) } }
            var channel: UnsafeMutablePointer<FILE>?
            let rc = startJoin(resources.appendingPathComponent("marvell_recovery_connect.sh").path,
                               network.password == nil ? "--open" : "wpa2", &channel)
            var success = false
            if rc == 0, let stream = channel {
                let fd = fileno(stream)
                var noSig: Int32 = 1
                _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSig, socklen_t(MemoryLayout<Int32>.size))
                let input = network.name + "\n" + (network.password.map { $0 + "\n" } ?? "")
                let sent = input.withCString { write(fd, $0, input.utf8.count) }
                if sent == input.utf8.count {
                    var line: UnsafeMutablePointer<CChar>?
                    var capacity = 0
                    while getline(&line, &capacity, stream) > 0, let value = line {
                        let message = String(cString: value).trimmingCharacters(in: .newlines)
                        if message.hasPrefix("Wi-Fi associated on ") { success = true }
                        append(message)
                    }
                    free(line)
                } else { append("Could not send the connection details to the helper.") }
                fclose(stream)
            } else { append(rc == -60006 ? "Administrator approval cancelled." : "Could not start the connection helper (\(rc)).") }
            let connected = success
            DispatchQueue.main.async {
                if connected, let slot = slot {
                    do { try slot.save(network); state.lines.append("Saved to connection \(slot.number).") }
                    catch { state.lines.append("Connected, but Keychain save failed: \(error.localizedDescription)") }
                }
                state.running = false
                state.title = connected ? "Connected" : "Connection did not complete"
                self.busy = false
                completion?(!connected && rc == 0)
            }
        }
    }
}

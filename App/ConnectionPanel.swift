import SwiftUI

final class SlotSelection: ObservableObject { @Published var index = 0 }

struct ConnectionPanel: View {
    let names: [String]
    let status: String
    let connect: (Int) -> Void
    let nearby: () -> Void
    let options: () -> Void
    @ObservedObject var selection = SlotSelection()
    private var selected: Int { selection.index }

    private let ink = Color(red: 0.06, green: 0.15, blue: 0.23)
    private let tile = Color(red: 0.13, green: 0.27, blue: 0.36)
    private let ice = Color(red: 0.67, green: 0.94, blue: 0.92)
    private let amber = Color(red: 1.0, green: 0.79, blue: 0.31)

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Image(systemName: "wifi")
                    .foregroundColor(ice)
                Text("Surface Wi-Fi").font(.system(size: 20, weight: .bold, design: .rounded))
                Spacer()
                Button(action: options) { Image(systemName: "ellipsis.circle").font(.title2) }
                    .help("More connection options").accessibilityLabel("More options")
            }
            Text(status)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(ice)
            VStack(spacing: 7) {
                ForEach(names.indices, id: \.self) { i in
                    Button { selection.index = i } label: {
                        HStack(spacing: 13) {
                            Text(String(format: "%02d", i+1))
                                .font(.system(size: 19, weight: .bold, design: .monospaced))
                                .foregroundColor(selected == i ? amber : ice)
                            Rectangle().fill(ice.opacity(0.35)).frame(width: 1, height: 24)
                            Text(names[i]).lineLimit(1)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            if selected == i { Image(systemName: "arrowtriangle.left.fill").foregroundColor(amber) }
                        }
                        .padding(.horizontal, 12).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 7).fill(tile))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected == i ? amber : ice.opacity(0.25), lineWidth: selected == i ? 2 : 1))
                    }
                    .accessibilityLabel("Connection \(i+1), \(names[i])")
                    .accessibilityAddTraits(selected == i ? .isSelected : [])
                }
            }
            HStack(spacing: 10) {
                Button(action: nearby) { Label("Nearby", systemImage: "antenna.radiowaves.left.and.right")
                    .padding(9).background(RoundedRectangle(cornerRadius: 6).fill(tile)) }
                Spacer()
                Button { connect(selected+1) } label: {
                    Text(names[selected] == "Empty" ? "Set up slot" : "Open slot")
                        .fontWeight(.bold).padding(.horizontal, 18).padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.08, green: 0.38, blue: 0.68)))
                }
            }
        }
        .buttonStyle(.plain).padding(18).foregroundColor(.white)
        .frame(width: 340).background(ink)
    }
}

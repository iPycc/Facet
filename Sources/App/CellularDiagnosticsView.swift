// SPDX-License-Identifier: GPL-3.0-only

import Combine
import CoreTelephony
import SwiftUI

@MainActor
private final class CellularMonitor: NSObject, ObservableObject, CTTelephonyNetworkInfoDelegate {
    @Published private(set) var session = CellularSession()
    private let network = CTTelephonyNetworkInfo()

    override init() {
        super.init()
        network.delegate = self
    }

    nonisolated func dataServiceIdentifierDidChange(_ identifier: String) {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    func refresh() {
        session.update(radios: network.serviceCurrentRadioAccessTechnology ?? [:],
                       dataService: network.dataServiceIdentifier)
    }
}

struct CellularDiagnosticsView: View {
    @StateObject private var monitor = CellularMonitor()
    @Environment(\.scenePhase) private var phase
    @State private var aliases: [Int: String] = [:]

    var body: some View {
        List {
            Section {
                if monitor.session.lines.isEmpty {
                    Text(L("No registered radio service reported"))
                }
                ForEach(monitor.session.lines) { line in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(lineTitle(line))
                            Spacer()
                            Text(technology(line)).foregroundStyle(.secondary)
                        }
                        TextField(L("Session alias"), text: Binding(
                            get: { aliases[line.id] ?? "" },
                            set: { aliases[line.id] = $0 }
                        ))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }
                }
            } header: {
                Text(L("Registered lines"))
            } footer: {
                Text(L("Aliases appear only here until you leave. Numbers track service identifiers during this session. A SIM change can reuse an identifier."))
            }

            Section {
                ForEach(monitor.session.history.indices, id: \.self) { index in
                    let snapshot = monitor.session.history[index]
                    Text(summary(snapshot))
                        .font(.callout)
                        .textSelection(.enabled)
                }
            } header: {
                Text(L("Recent changes · newest first"))
            } footer: {
                Text(L("Switch mobile data lines in Settings, then return here. Missing radio data alone cannot identify Airplane Mode."))
            }
        }
        .navigationTitle(L("Dual SIM diagnostics"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(action: monitor.refresh) {
                Label(L("Refresh lines"), systemImage: "arrow.clockwise")
            }
        }
        .onAppear { monitor.refresh() }
        .onChange(of: phase) { if $0 == .active { monitor.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .CTServiceRadioAccessTechnologyDidChange)
            .receive(on: DispatchQueue.main)) { _ in monitor.refresh() }
    }

    private func lineTitle(_ line: CellularSession.Line) -> String {
        let title = L("Line") + " " + String(line.id)
        return line.isData ? title + " · " + L("Mobile data") : title
    }

    private func technology(_ line: CellularSession.Line) -> String {
        switch line.technology {
        case CTRadioAccessTechnologyNR: return "5G NR"
        case CTRadioAccessTechnologyNRNSA: return "5G NSA"
        case CTRadioAccessTechnologyLTE: return "4G LTE"
        default: return line.technology.replacingOccurrences(of: "CTRadioAccessTechnology", with: "")
        }
    }

    private func summary(_ snapshot: [CellularSession.Line]) -> String {
        if snapshot.isEmpty { return L("No registered radio service reported") }
        return snapshot.map { lineTitle($0) + " · " + technology($0) }.joined(separator: "\n")
    }
}

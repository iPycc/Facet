// SPDX-License-Identifier: GPL-3.0-only

/// Core Telephony keys identify services, not physical SIMs. Keep their mapping
/// in this screen's memory only and never assign an old alias to an unknown key.
struct CellularSession {
    struct Line: Identifiable, Equatable {
        let id: Int
        let technology: String
        let isData: Bool
    }

    private var numbers: [String: Int] = [:]
    var lines: [Line] { history.first ?? [] }
    private(set) var history: [[Line]] = []

    mutating func update(radios: [String: String], dataService: String?) {
        var current: [Line] = []
        for key in radios.keys.sorted() where !key.isEmpty {
            guard let radio = radios[key], !radio.isEmpty else { continue }
            if numbers[key] == nil { numbers[key] = numbers.count + 1 }
            guard let number = numbers[key] else { continue }
            current.append(Line(id: number, technology: radio, isData: key == dataService))
        }
        current.sort {
            if $0.isData != $1.isData { return $0.isData }
            return $0.id < $1.id
        }
        guard history.first != current else { return }
        history.insert(current, at: 0)
        if history.count > 12 { history.removeLast() }
    }
}

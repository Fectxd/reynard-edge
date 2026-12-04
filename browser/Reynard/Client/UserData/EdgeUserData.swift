//
//  EdgeUserData.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Import / export of the Edge UI data categories:
//  - Passwords: Firefox-format CSV (also reads Chrome's CSV export).
//  - Certificates: the user's client certificates with their private keys,
//    as one password-protected PKCS#12 file (written / read by Gecko).
//  - Settings: the browser's preferences as a property list.
//

import Foundation
import GeckoView

// MARK: - Passwords

enum PasswordCSVExporter {
    private static let header = [
        "url", "username", "password", "httpRealm", "formActionOrigin",
        "guid", "timeCreated", "timeLastUsed", "timePasswordChanged",
    ]

    static func exportPasswords(to fileURL: URL) throws -> Int {
        let logins = LoginStore.shared.allLogins()
        var lines = [header.map(quoted).joined(separator: ",")]
        for login in logins {
            let created = String(Int64(login.createdAt.timeIntervalSince1970 * 1000))
            let lastUsed = login.lastUsedAt.map { String(Int64($0.timeIntervalSince1970 * 1000)) } ?? created
            let fields = [
                login.origin,
                login.username,
                login.password,
                login.httpRealm ?? "",
                login.kind == .form ? (login.formActionOrigin ?? "") : "",
                login.guid,
                created,
                lastUsed,
                created,
            ]
            lines.append(fields.map(quoted).joined(separator: ","))
        }
        try (lines.joined(separator: "\r\n") + "\r\n").write(to: fileURL, atomically: true, encoding: .utf8)
        return logins.count
    }

    private static func quoted(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

enum PasswordCSVImporter {
    /// Imports a Firefox (url, username, password, httpRealm,
    /// formActionOrigin, guid, ...) or Chrome (name, url, username, password,
    /// note) password CSV. Logins that already exist with the same password
    /// count as skipped.
    static func importPasswords(from fileURL: URL) throws -> (imported: Int, skipped: Int) {
        let data = try Data(contentsOf: fileURL)
        guard var text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else {
            throw UserDataError.invalidPasswordsFile
        }
        if text.hasPrefix("\u{FEFF}") {
            text.removeFirst()
        }
        let rows = parse(text)
        guard let headerRow = rows.first else {
            throw UserDataError.invalidPasswordsFile
        }
        let columns = headerRow.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func index(_ names: String...) -> Int? {
            names.lazy.compactMap { columns.firstIndex(of: $0.lowercased()) }.first
        }
        guard let urlIndex = index("url", "origin", "hostname", "website"),
              let passwordIndex = index("password") else {
            throw UserDataError.invalidPasswordsFile
        }
        let usernameIndex = index("username", "login", "user")
        let realmIndex = index("httpRealm")
        let formActionIndex = index("formActionOrigin", "formSubmitURL")
        let guidIndex = index("guid")

        var imported = 0
        var skipped = 0
        for row in rows.dropFirst() {
            func field(_ index: Int?) -> String {
                guard let index, row.indices.contains(index) else {
                    return ""
                }
                return row[index]
            }
            let url = field(urlIndex).trimmingCharacters(in: .whitespacesAndNewlines)
            let password = field(passwordIndex)
            guard !url.isEmpty, !password.isEmpty, let origin = origin(from: url) else {
                skipped += row.allSatisfy { $0.isEmpty } ? 0 : 1
                continue
            }
            let username = field(usernameIndex)
            let realm = field(realmIndex).trimmingCharacters(in: .whitespacesAndNewlines)
            let kind: LoginKind = realm.isEmpty ? .form : .http
            let existing = LoginStore.shared.logins(forOrigin: origin, kind: kind).first {
                $0.username == username && $0.password == password && ($0.httpRealm ?? "") == realm
            }
            if existing != nil {
                skipped += 1
                continue
            }
            let formAction = field(formActionIndex).trimmingCharacters(in: .whitespacesAndNewlines)
            let guid = field(guidIndex).trimmingCharacters(in: CharacterSet(charactersIn: "{} "))
            let saved = LoginStore.shared.save(
                origin: origin,
                formActionOrigin: kind == .form && !formAction.isEmpty ? formAction : nil,
                httpRealm: kind == .http ? realm : nil,
                kind: kind,
                username: username,
                password: password,
                guid: guid.isEmpty ? nil : guid
            )
            if saved != nil {
                imported += 1
            } else {
                skipped += 1
            }
        }
        if imported > 0 {
            NotificationCenter.default.post(name: LoginStore.didChangeNotification, object: nil)
        }
        return (imported, skipped)
    }

    /// "https://example.com/login?x" -> "https://example.com".
    private static func origin(from value: String) -> String? {
        let candidate = value.contains("://") ? value : "https://\(value)"
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(),
              let host = components.host, !host.isEmpty else {
            return nil
        }
        var origin = "\(scheme)://\(host)"
        if let port = components.port {
            origin += ":\(port)"
        }
        return origin
    }

    /// RFC 4180 CSV: quoted fields, doubled quotes, newlines inside quotes.
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = Array(text).makeIterator()
        var pending: Character? = iterator.next()
        while let character = pending {
            pending = iterator.next()
            if inQuotes {
                if character == "\"" {
                    if pending == "\"" {
                        field.append("\"")
                        pending = iterator.next()
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
                continue
            }
            switch character {
            case "\"":
                inQuotes = true
            case ",":
                row.append(field)
                field = ""
            case "\n", "\r\n", "\r":
                row.append(field)
                rows.append(row)
                row = []
                field = ""
            default:
                field.append(character)
            }
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows.filter { !($0.count == 1 && $0[0].isEmpty) }
    }
}

// MARK: - Certificates

enum ClientCertificateTransfer {
    static func count() async -> Int {
        ((try? await GeckoRuntime.listClientCertificates()) ?? []).count
    }

    /// Returns the number of certificates written; 0 means there was nothing
    /// to export (and no file was written).
    static func exportCertificates(to fileURL: URL, password: String) async throws -> Int {
        let (result, count) = try await GeckoRuntime.exportClientCertificates(path: fileURL.path, password: password)
        guard result == 0 else {
            throw UserDataError.certificateExportFailed(result)
        }
        return count
    }

    static func importCertificates(from fileURL: URL, password: String) async throws -> Int {
        let before = await count()
        let result = try await GeckoRuntime.importClientCertificate(path: fileURL.path, password: password)
        guard result == 0 else {
            throw UserDataError.certificateImportFailed(result)
        }
        return max(await count() - before, 1)
    }
}

// MARK: - Settings

enum BrowserSettingsTransfer {
    nonisolated private static let formatKey = "ReynardSettings"
    private static let valuesKey = "values"

    /// Keys holding the browser's own settings: the preference profile
    /// ("default.<Section>.<name>") and Edge UI options ("EdgeUI.*").
    private static var keyPrefixes: [String] {
        ["\(BrowserPreferences.shared.profile).", "EdgeUI."]
    }

    private static func settingsValues() -> [String: Any] {
        let all = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        return all.filter { key, _ in keyPrefixes.contains { key.hasPrefix($0) } }
    }

    static func count() -> Int {
        settingsValues().count
    }

    static func exportSettings(to fileURL: URL) throws -> Int {
        let values = settingsValues()
        let root: [String: Any] = [formatKey: 1, valuesKey: values]
        let data = try PropertyListSerialization.data(fromPropertyList: root, format: .binary, options: 0)
        try data.write(to: fileURL, options: .atomic)
        return values.count
    }

    nonisolated static func isSettingsFile(_ fileURL: URL) -> Bool {
        guard let data = try? Data(contentsOf: fileURL),
              let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return false
        }
        return root[formatKey] != nil
    }

    static func importSettings(from fileURL: URL) throws -> Int {
        let data = try Data(contentsOf: fileURL)
        guard let root = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              root[formatKey] != nil,
              let values = root[valuesKey] as? [String: Any] else {
            throw UserDataError.invalidSettingsFile
        }
        var imported = 0
        for (key, value) in values where keyPrefixes.contains(where: { key.hasPrefix($0) }) {
            UserDefaults.standard.set(value, forKey: key)
            imported += 1
        }
        return imported
    }
}

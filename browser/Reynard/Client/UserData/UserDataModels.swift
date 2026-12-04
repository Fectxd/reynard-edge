//
//  UserDataModels.swift
//  Reynard
//
//  Created by Minh Ton on 21/10/26.
//

import Foundation

nonisolated enum UserDataType: String, CaseIterable, Sendable {
    case bookmarks
    case history
    case extensions
    // Edge UI: saved passwords, client certificates and browser settings.
    case passwords
    case certificates
    case settings
    
    var fileName: String {
        switch self {
        case .bookmarks:
            return "Bookmarks.html"
        case .history:
            return "History.json"
        case .extensions:
            return "Extensions.json"
        case .passwords:
            return "Passwords.csv"
        case .certificates:
            return "Certificates.p12"
        case .settings:
            return "Settings.plist"
        }
    }
}

nonisolated enum UserDataImportResult: Sendable {
    case bookmarks(fileName: String, report: BookmarkImportReport)
    case history(fileName: String, report: HistoryImportReport)
    case extensions(fileName: String, report: AddonImportReport)
    case passwords(fileName: String, imported: Int, skipped: Int)
    case certificates(fileName: String, imported: Int)
    case settings(fileName: String, imported: Int)
    case skipped(fileName: String, reason: String)
    case failed(fileName: String, dataType: UserDataType?, message: String)
}

nonisolated struct UserDataImportReport: Sendable {
    var results: [UserDataImportResult] = []
}

nonisolated struct UserDataExportReport: Sendable {
    let fileURL: URL
    var recordCounts: [UserDataType: Int] = [:]
}

nonisolated enum UserDataError: LocalizedError {
    case unsupportedFile
    case noImportableFiles
    case invalidArchive
    case invalidArchiveEntry(String)
    case unsupportedSafariExtensions
    case invalidExportSelection
    case certificatePasswordRequired
    case certificateImportFailed(Int)
    case certificateExportFailed(Int)
    case invalidPasswordsFile
    case invalidSettingsFile
    
    var errorDescription: String? {
        switch self {
        case .unsupportedFile, .noImportableFiles:
            return NSLocalizedString("The file does not contain supported bookmarks, history, or add-on data.", comment: "")
        case .invalidArchive:
            return NSLocalizedString("The ZIP archive is damaged or incomplete and couldn’t be read.", comment: "")
        case .invalidArchiveEntry(let path):
            return String.localizedStringWithFormat(
                NSLocalizedString("The ZIP archive contains a damaged file: %@", comment: "File path in the archive"), path
            )
        case .unsupportedSafariExtensions:
            return "Safari extension information cannot be used to reinstall Firefox add-ons."
        case .invalidExportSelection:
            return "Choose bookmarks for HTML, history or add-ons for JSON, or a ZIP for multiple categories."
        case .certificatePasswordRequired:
            return NSLocalizedString("edge.no-certificate-password-was-entered-so-the-certificates-were", comment: "")
        case .certificateImportFailed(let code):
            switch code {
            case 6:
                return NSLocalizedString("edge.the-certificate-password-is-incorrect", comment: "")
            case 7:
                return NSLocalizedString("edge.the-certificate-file-can-t-be-read-a-p12-pfx-with-the-privat", comment: "")
            case 5, 8:
                return NSLocalizedString("edge.these-certificates-have-already-been-imported", comment: "")
            default:
                return String(format: NSLocalizedString("edge.certificate-import-failed-code-format", comment: ""), code)
            }
        case .certificateExportFailed(let code):
            return String(format: NSLocalizedString("edge.certificate-export-failed-code-format", comment: ""), code)
        case .invalidPasswordsFile:
            return NSLocalizedString("edge.the-passwords-file-isn-t-recognized-use-a-csv-exported-from", comment: "")
        case .invalidSettingsFile:
            return NSLocalizedString("edge.the-settings-file-isn-t-recognized", comment: "")
        }
    }
}

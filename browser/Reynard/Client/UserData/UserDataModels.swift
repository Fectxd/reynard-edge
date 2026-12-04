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
            return "未输入证书文件的密码，已跳过证书。"
        case .certificateImportFailed(let code):
            switch code {
            case 6:
                return "证书密码不正确。"
            case 7:
                return "无法读取证书文件（需要包含私钥的 .p12 / .pfx）。"
            case 5, 8:
                return "这些证书已经导入过了。"
            default:
                return "证书导入失败（错误代码 \(code)）。"
            }
        case .certificateExportFailed(let code):
            return "证书导出失败（错误代码 \(code)）。"
        case .invalidPasswordsFile:
            return "无法识别密码文件，需要 Firefox 或 Chrome 导出的 CSV。"
        case .invalidSettingsFile:
            return "无法识别设置文件。"
        }
    }
}

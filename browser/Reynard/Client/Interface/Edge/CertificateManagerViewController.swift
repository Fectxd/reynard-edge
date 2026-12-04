//
//  CertificateManagerViewController.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  "证书管理器" (Settings > Privacy): lists the client certificates imported
//  into Gecko's certificate database, lets the user delete them (swipe, or tap
//  a certificate), and imports new ones (.p12 / .pfx). Sites asking for a
//  client certificate get a matching one automatically.
//

import GeckoView
import UIKit

final class CertificateManagerViewController: SettingsTableViewController {
    private struct Certificate {
        let dbKey: String
        let name: String
        let issuer: String
        let organization: String
        let notAfter: Date?
    }

    private enum Section: Int, CaseIterable {
        case certificates
        case actions
    }

    private var certificates: [Certificate] = []
    private var isLoading = true

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    init() {
        super.init(style: .insetGrouped)
        title = NSLocalizedString("edge.certificate-manager", comment: "")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadCertificates()
    }

    private func reloadCertificates() {
        Task { @MainActor [weak self] in
            let entries = (try? await GeckoRuntime.listClientCertificates()) ?? []
            guard let self else {
                return
            }
            self.certificates = entries.compactMap { entry in
                guard let dbKey = entry["dbKey"] as? String else {
                    return nil
                }
                let notAfter = (entry["notAfter"] as? NSNumber).map {
                    Date(timeIntervalSince1970: $0.doubleValue / 1000)
                }
                let name = (entry["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? NSLocalizedString("edge.unnamed-certificate", comment: "")
                return Certificate(
                    dbKey: dbKey,
                    name: name,
                    issuer: entry["issuer"] as? String ?? "",
                    organization: entry["organization"] as? String ?? "",
                    notAfter: notAfter
                )
            }
            self.isLoading = false
            self.tableView.reloadData()
        }
    }

    // MARK: - Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .certificates:
            return max(certificates.count, 1)
        case .actions:
            return 1
        case .none:
            return 0
        }
    }

    override func sectionText(for section: Int) -> SettingsSectionText {
        switch Section(rawValue: section) {
        case .certificates:
            return SettingsSectionText(
                headerTitle: NSLocalizedString("edge.your-certificates", comment: ""),
                footerTitle: NSLocalizedString("edge.when-a-site-asks-for-a-certificate-to-sign-in-a-matching-one", comment: "")
            )
        case .actions:
            return SettingsSectionText(footerTitle: NSLocalizedString("edge.supports-p12-pfx-files-that-include-the-private-key-you-ll-n", comment: ""))
        case .none:
            return SettingsSectionText()
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .certificates:
            guard certificates.indices.contains(indexPath.row) else {
                let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
                cell.textLabel?.text = isLoading ? NSLocalizedString("edge.loading", comment: "") : NSLocalizedString("edge.no-certificates-imported-yet", comment: "")
                cell.textLabel?.textColor = .secondaryLabel
                cell.selectionStyle = .none
                return cell
            }
            let certificate = certificates[indexPath.row]
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            cell.textLabel?.text = certificate.name
            cell.textLabel?.numberOfLines = 2
            var details: [String] = []
            if !certificate.issuer.isEmpty {
                details.append(String(format: NSLocalizedString("edge.issuer-format", comment: ""), certificate.issuer))
            }
            if let notAfter = certificate.notAfter {
                let expired = notAfter < Date()
                details.append((expired ? NSLocalizedString("edge.expired", comment: "") : NSLocalizedString("edge.valid-until", comment: "")) + Self.dateFormatter.string(from: notAfter))
            }
            cell.detailTextLabel?.text = details.joined(separator: "\n")
            cell.detailTextLabel?.numberOfLines = 0
            cell.detailTextLabel?.textColor = .secondaryLabel
            cell.imageView?.image = UIImage(systemName: "person.text.rectangle")
            cell.imageView?.tintColor = .secondaryLabel
            return cell
        case .actions:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.textLabel?.text = NSLocalizedString("edge.import-certificate", comment: "")
            cell.textLabel?.textColor = view.tintColor
            return cell
        case .none:
            return UITableViewCell()
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .certificates:
            guard certificates.indices.contains(indexPath.row) else {
                return
            }
            confirmDelete(certificates[indexPath.row], sourceView: tableView.cellForRow(at: indexPath))
        case .actions:
            ClientCertificateImporter.present(from: self) { [weak self] in
                self?.reloadCertificates()
            }
        case .none:
            break
        }
    }

    override func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard Section(rawValue: indexPath.section) == .certificates,
              certificates.indices.contains(indexPath.row) else {
            return nil
        }
        let certificate = certificates[indexPath.row]
        let delete = UIContextualAction(style: .destructive, title: NSLocalizedString("Delete", comment: "")) { [weak self] _, _, completion in
            completion(true)
            self?.delete(certificate)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    // MARK: - Delete

    private func confirmDelete(_ certificate: Certificate, sourceView: UIView?) {
        let sheet = UIAlertController(
            title: certificate.name,
            message: NSLocalizedString("edge.sites-that-need-this-certificate-to-sign-in-won-t-work-until", comment: ""),
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: NSLocalizedString("edge.delete-certificate", comment: ""), style: .destructive) { [weak self] _ in
            self?.delete(certificate)
        })
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = sourceView ?? view
            popover.sourceRect = (sourceView ?? view).bounds
        }
        present(sheet, animated: true)
    }

    private func delete(_ certificate: Certificate) {
        // Remove the row right away; the list is re-read afterwards.
        certificates.removeAll { $0.dbKey == certificate.dbKey }
        tableView.reloadData()
        Task { @MainActor [weak self] in
            _ = try? await GeckoRuntime.deleteClientCertificate(dbKey: certificate.dbKey)
            self?.reloadCertificates()
        }
    }
}

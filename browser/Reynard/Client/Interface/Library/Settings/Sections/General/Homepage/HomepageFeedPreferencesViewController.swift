//
//  HomepageFeedPreferencesViewController.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Settings > Homepage > Feed: show / hide the start page news feed and
//  choose its region & language (MSN market), or follow the location.
//

import UIKit

final class HomepageFeedPreferencesViewController: SettingsTableViewController {
    private enum Section: Int, CaseIterable {
        case visibility
        case market
    }

    private let feedSwitch = UISwitch()

    init() {
        super.init(style: .insetGrouped)
        title = NSLocalizedString("Feed", comment: "Homepage information panel title")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        feedSwitch.isOn = Prefs.HomepageSettings.showsFeed
        feedSwitch.addTarget(self, action: #selector(feedSwitchDidChange(_:)), for: .valueChanged)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .visibility:
            return 1
        case .market:
            // "Automatic" followed by MSN's markets.
            return HomepageFeedMarket.all.count + 1
        case .none:
            return 0
        }
    }

    override func sectionText(for section: Int) -> SettingsSectionText {
        switch Section(rawValue: section) {
        case .market:
            return SettingsSectionText(
                headerTitle: NSLocalizedString("edge.feed-region-language", comment: ""),
                footerTitle: NSLocalizedString("edge.feed-region-language-footer", comment: "")
            )
        default:
            return SettingsSectionText()
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .visibility:
            let cell = SettingsTableViewCell(style: .default, reuseIdentifier: nil)
            cell.selectionStyle = .none
            cell.textLabel?.text = NSLocalizedString("edge.show-feed", comment: "")
            cell.accessoryView = feedSwitch
            return cell
        case .market:
            let cell = SettingsTableViewCell(style: .default, reuseIdentifier: nil)
            let selected = HomepageFeedMarket.selected
            if indexPath.row == 0 {
                cell.textLabel?.text = NSLocalizedString("edge.feed-region-automatic", comment: "")
                cell.accessoryType = selected == nil ? .checkmark : .none
            } else {
                let market = HomepageFeedMarket.all[indexPath.row - 1]
                cell.textLabel?.text = market.name
                cell.accessoryType = selected == market.id ? .checkmark : .none
            }
            return cell
        case .none:
            return UITableViewCell()
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard Section(rawValue: indexPath.section) == .market else {
            return
        }
        let market = indexPath.row == 0 ? nil : HomepageFeedMarket.all[indexPath.row - 1].id
        guard market != HomepageFeedMarket.selected else {
            return
        }
        HomepageFeedMarket.selected = market
        tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)
    }

    @objc private func feedSwitchDidChange(_ sender: UISwitch) {
        Prefs.HomepageSettings.showsFeed = sender.isOn
    }
}

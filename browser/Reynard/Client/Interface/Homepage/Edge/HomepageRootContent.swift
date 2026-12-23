//
//  HomepageRootContent.swift
//  Reynard
//
//  Two homepages share the overlay coordinator: upstream's HomepageViewController
//  (the "original" homepage, used for the address-bar overlay and, when chosen
//  in Settings, for homepage tabs) and EdgeHomepageViewController (the paged
//  Edge start page). HomepageHosting is the small surface the coordinator needs
//  from either.
//

import UIKit

/// What the overlay coordinator calls on the homepage it presents.
protocol HomepageHosting: UIViewController {
    var isPrivateBrowsing: Bool { get }
    var contentMode: HomepageContentMode { get }
    var showsCardsOnly: Bool { get }
    
    func setContentMode(_ contentMode: HomepageContentMode)
    func setShowsBackground(_ showsBackground: Bool)
    func setShowsCardsOnly(_ showsCardsOnly: Bool)
    func setVisibleContentInsets(_ visibleContentInsets: UIEdgeInsets)
    func setPrivateBrowsing(_ isPrivateBrowsing: Bool)
    func prepareForPresentation(resetNavigation: Bool)
    func showFolder(_ folder: BookmarkFolderSnapshot)
}

extension HomepageViewController: HomepageHosting {}

/// Common surface of the content hosted by EdgeHomepageViewController.
protocol HomepageRootContent: UIViewController {
    func setContentMode(_ contentMode: HomepageContentMode)
    func setPrivateBrowsing(_ isPrivateBrowsing: Bool)
    func setVisibleContentInsets(_ visibleContentInsets: UIEdgeInsets)
}

protocol HomepageViewControllerAddressBarDelegate: AnyObject {
    func homepageViewControllerDidRequestAddressBarFocus(_ controller: EdgeHomepageViewController)
}

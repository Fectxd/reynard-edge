//
//  EdgeHomepageViewController.swift
//  Reynard
//
//  Navigation controller that hosts the Edge start page. Same role as
//  upstream's HomepageViewController for the original homepage: the overlay
//  coordinator presents it for homepage tabs.
//

import UIKit

final class EdgeHomepageViewController: UINavigationController, HomepageHosting {
    /// Section actions (open / share / hide / recently closed / scrolling).
    private(set) weak var homepageDelegate: HomepageSectionDelegate?
    weak var addressBarDelegate: HomepageViewControllerAddressBarDelegate?
    
    private let rootViewController: HomepageRootContent
    private let bookmarkStore: BookmarkStore
    private(set) var isPrivateBrowsing: Bool
    private(set) var contentMode: HomepageContentMode = .embeddedNarrow
    private var visibleContentInsets: UIEdgeInsets = .zero
    private var showsBackground = false
    
    // MARK: - Lifecycle
    
    override var preferredStatusBarStyle: UIStatusBarStyle {
        if #available(iOS 26.0, *) {
            return .default
        }
        return super.preferredStatusBarStyle
    }
    
    init(
        homepageDelegate: HomepageSectionDelegate?,
        bookmarkStore: BookmarkStore = .shared,
        isPrivateBrowsing: Bool = false
    ) {
        self.homepageDelegate = homepageDelegate
        self.bookmarkStore = bookmarkStore
        self.isPrivateBrowsing = isPrivateBrowsing
        let edge = EdgeStartPageViewController(bookmarkStore: bookmarkStore, isPrivateBrowsing: isPrivateBrowsing)
        rootViewController = edge
        super.init(rootViewController: edge)
        edge.delegate = self
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        configureAppearance()
    }
    
    // MARK: - HomepageHosting
    
    func setContentMode(_ contentMode: HomepageContentMode) {
        self.contentMode = contentMode
        viewControllers.forEach { viewController in
            (viewController as? HomepageRootContent)?.setContentMode(contentMode)
        }
        if isViewLoaded {
            updateNavigationBarAppearance()
        }
    }
    
    func setShowsBackground(_ showsBackground: Bool) {
        self.showsBackground = showsBackground
        updateBackgroundColor()
    }
    
    /// Upstream's "blank page" new-tab option shows only the homepage cards.
    /// The coordinator shows upstream's homepage for that, so the Edge start
    /// page never has to.
    var showsCardsOnly: Bool {
        return false
    }
    
    func setShowsCardsOnly(_ showsCardsOnly: Bool) {}
    
    func setVisibleContentInsets(_ visibleContentInsets: UIEdgeInsets) {
        guard self.visibleContentInsets != visibleContentInsets else {
            return
        }
        
        self.visibleContentInsets = visibleContentInsets
        viewControllers.forEach { viewController in
            (viewController as? HomepageRootContent)?.setVisibleContentInsets(visibleContentInsets)
        }
    }
    
    func setPrivateBrowsing(_ isPrivateBrowsing: Bool) {
        guard self.isPrivateBrowsing != isPrivateBrowsing else {
            return
        }
        
        self.isPrivateBrowsing = isPrivateBrowsing
        viewControllers.forEach { viewController in
            (viewController as? HomepageRootContent)?.setPrivateBrowsing(isPrivateBrowsing)
        }
    }
    
    func prepareForPresentation(resetNavigation: Bool) {
        loadViewIfNeeded()
        if resetNavigation {
            popToRootViewController(animated: false)
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
    }
    
    func showFolder(_ folder: BookmarkFolderSnapshot) {
        // A folder opens as upstream's plain favourites page.
        let viewController = HomepageRootViewController(
            delegate: homepageDelegate,
            bookmarkStore: bookmarkStore,
            folder: folder,
            sections: [.favorites],
            isPrivateBrowsing: isPrivateBrowsing
        )
        viewController.setContentMode(contentMode)
        viewController.setVisibleContentInsets(visibleContentInsets)
        setNavigationBarHidden(false, animated: false)
        pushViewController(viewController, animated: true)
    }
    
    // MARK: - Configuration
    
    private func configureAppearance() {
        updateBackgroundColor()
        delegate = self
        updateNavigationBarAppearance()
        navigationBar.isTranslucent = true
        setNavigationBarHidden(true, animated: false)
    }
    
    private func updateNavigationBarAppearance() {
        let foregroundColor = HomepageWallpaper.foregroundColor(for: contentMode)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [.foregroundColor: foregroundColor]
        navigationBar.standardAppearance = appearance
        navigationBar.scrollEdgeAppearance = appearance
        navigationBar.compactAppearance = appearance
        navigationBar.tintColor = foregroundColor
    }
    
    private func updateBackgroundColor() {
        view.backgroundColor = showsBackground ? .systemBackground : .clear
    }
}

extension EdgeHomepageViewController: UINavigationControllerDelegate {
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        updateNavigationBarAppearance()
        setNavigationBarHidden(viewController === rootViewController, animated: false)
    }
}

extension EdgeHomepageViewController: EdgeStartPageViewControllerDelegate {
    func edgeStartPage(_ controller: EdgeStartPageViewController, didRequestOpenURL url: URL, disposition: TabOpenDisposition) {
        homepageDelegate?.homepageDidRequestOpenURL(url, disposition: disposition)
    }
    
    func edgeStartPage(_ controller: EdgeStartPageViewController, didRequestShareURL url: URL, sourceView: UIView) {
        homepageDelegate?.homepageDidRequestShareURL(url, sourceView: sourceView)
    }
    
    func edgeStartPage(_ controller: EdgeStartPageViewController, didRequestHideFromSuggestions siteID: Int64) {
        homepageDelegate?.homepageDidRequestHideFromSuggestions(siteID: siteID)
    }
    
    func edgeStartPage(_ controller: EdgeStartPageViewController, didSelectRecentlyClosedTab id: UUID) {
        homepageDelegate?.homepageDidSelectRecentlyClosedTab(id: id)
    }
    
    func edgeStartPageDidSelectFolder(_ folder: BookmarkFolderSnapshot) {
        showFolder(folder)
    }
    
    func edgeStartPageDidRequestAddressBarFocus(_ controller: EdgeStartPageViewController) {
        addressBarDelegate?.homepageViewControllerDidRequestAddressBarFocus(self)
    }
    
    func edgeStartPageDidStartScrolling() {
        homepageDelegate?.homepageDidStartScrolling()
    }
}

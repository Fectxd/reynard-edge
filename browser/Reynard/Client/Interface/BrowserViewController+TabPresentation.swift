//
//  BrowserViewController+TabPresentation.swift
//  Reynard
//
//  Created by Minh Ton on 16/6/26.
//

import GeckoView
import UIKit

extension BrowserViewController: TabBarDataSource, TabOverviewDataSource, TabOverviewDelegate, TabOverviewPresentationContext {
    // MARK: - TabListSource
    
    var regularTabs: [Tab] {
        return tabManager.regularTabs
    }
    
    var privateTabs: [Tab] {
        return tabManager.privateTabs
    }
    
    var activeTabs: [Tab] {
        return tabManager.activeTabs
    }
    
    var selectedTabMode: TabMode {
        return tabManager.selectedTabMode
    }
    
    var selectedTabIndex: Int {
        return tabManager.selectedTabIndex
    }
    
    var selectedTab: Tab? {
        return tabManager.selectedTab
    }
    
    // MARK: - Shared Tab Actions
    
    func selectTab(at index: Int, mode: TabMode) {
        browserChrome.dismissActionBar(animated: false)
        toolbarController.reset()
        guard let tab = tabManager.tabs(for: mode)[safe: index] else {
            return
        }
        
        tabManager.selectTab(tab)
    }
    
    func closeTab(at index: Int, mode: TabMode) {
        toolbarController.reset()
        guard let tab = tabManager.tabs(for: mode)[safe: index] else {
            return
        }
        
        let isTabOverviewActive = tabOverview.isPresented || tabOverview.isTransitionRunning
        let isClosingLastTabOfMode = tabManager.tabs(for: mode).count == 1
        if isTabOverviewActive, isClosingLastTabOfMode {
            // Keep the overview open on its empty state ("打开新标签页").
            tabOverview.prepareNextTabChangesWithoutAnimation()
            tabManager.removeTab(tab, behavior: .none)
            return
        }
        
        let behavior: TabRemovalBehavior = isTabOverviewActive ? .none : .recent
        tabManager.removeTab(tab, behavior: behavior)
        if isClosingLastTabOfMode {
            presentTabOverviewAfterClosingLastTab(mode: mode)
        }
    }
    
    /// Closing the last tab of a mode opens the tab overview on that mode
    /// (its empty state offers "打开新标签页") instead of making a new tab.
    func presentTabOverviewAfterClosingLastTab(mode: TabMode) {
        guard !tabOverview.isPresented else {
            return
        }
        // The zoom-out animation starts from the selected tab's card; with no
        // tab left at all there is none, so appear without it.
        setTabOverviewVisible(true, animated: tabManager.selectedTab != nil)
        // Presenting picks the selected tab's mode; show the mode that just
        // became empty instead (e.g. the last private tab was closed).
        tabOverview.setMode(TabOverview.Mode(tabMode: mode), animated: false)
    }
    
    /// Opens a copy of the tab (same URL) right after it and selects the copy.
    func duplicateTab(at index: Int, mode: TabMode) {
        guard let source = tabManager.tabs(for: mode)[safe: index] else {
            return
        }
        toolbarController.reset()
        _ = tabManager.createTab(
            selecting: true,
            target: .index(index + 1),
            mode: mode,
            url: source.url,
            loadImmediately: true
        )
    }
    
    func moveTab(from sourceIndex: Int, to destinationIndex: Int, mode: TabMode) {
        toolbarController.reset()
        tabManager.moveTab(from: sourceIndex, to: destinationIndex, mode: mode)
    }
    
    func moveTab(withID tabID: UUID, to destinationIndex: Int) {
        toolbarController.reset()
        BrowserWindowManager.shared.moveTab(withID: tabID, to: self, at: destinationIndex)
    }
    
    func arrangeTabs(by arrangement: TabArrangement, mode: TabMode) {
        toolbarController.reset()
        tabManager.arrangeTabs(by: arrangement, mode: mode)
    }
    
    func closeTabs(otherThan tab: Tab) {
        toolbarController.reset()
        let isTabOverviewActive = tabOverview.isPresented || tabOverview.isTransitionRunning
        if !isTabOverviewActive, tabManager.selectedTab !== tab {
            tabManager.selectTab(tab)
        }
        
        let otherTabs = tabManager.tabs(for: tab.mode).filter { $0 !== tab }
        otherTabs.reversed().forEach { tabManager.removeTab($0, behavior: .none) }
    }
    
    // MARK: - TabOverviewDataSource
    
    var isSelectedTabActive: Bool {
        guard let selectedTab else {
            return false
        }
        
        return sessionManager.isActive(selectedTab.session)
    }
    
    func captureThumbnail(forTabAt index: Int, mode: TabMode) {
        guard let tab = tabManager.tabs(for: mode)[safe: index] else {
            return
        }
        
        tabManager.thumbnails.captureThumbnail(of: tab)
    }
    
    // MARK: - TabOverviewDelegate
    
    func tabOverviewDidRequestClearTabs(_ tabOverview: TabOverview) {
        clearTabsForCurrentOverviewMode()
    }
    
    func tabOverviewDidRequestClearTabsOlderThan(_ tabOverview: TabOverview, age: TabOverviewClearTabsMenu.Age) {
        clearTabsOlderThan(age)
    }
    
    func tabOverviewDidRequestNewTab(_ tabOverview: TabOverview) {
        createNewTab()
    }
    
    func tabOverviewDidRequestDone(_ tabOverview: TabOverview) {
        dismissTabOverviewSelectingMostRecentTabIfNeeded()
    }
    
    func tabOverviewDidRequestDismiss(_ tabOverview: TabOverview, animated: Bool) {
        setTabOverviewVisible(false, animated: animated)
    }
    
    // MARK: - TabOverviewPresentationContext
    
    var containerView: UIView {
        return view
    }
    
    func setSearchFocused(_ focused: Bool, animated: Bool) {
        searchOverlayCoordinator.setFocused(focused, animated: animated)
    }
    
    func endEditing() {
        view.endEditing(true)
    }
    
    func updateLayout(animated: Bool, duration: TimeInterval) {
        updateBrowserLayout(animated: animated, duration: duration)
    }
    
    func prepareTabOverviewPresentation() {
        homepageOverlayCoordinator.updatePresentation(animated: false)
        view.layoutIfNeeded()
        _setNeedsUpdateOfMultitaskingDragExclusionRects()
    }
    
    func tabOverviewDidFinishPresentation() {
        toolbarController.tabOverviewDidFinishPresentation()
    }
    
    func tabOverviewDidFinishDismissal() {
        toolbarController.unlock(for: .tabOverview)
        _setNeedsUpdateOfMultitaskingDragExclusionRects()
        requestHomepageAddressBarFocus()
        requestContentKeyboardFocus()
    }
    
    func setTabOverviewVisible(_ visible: Bool, animated: Bool) {
        if visible {
            toolbarController.lock(for: .tabOverview)
            dismissEdgeLibraryPanel(animated: false)
            prepareChromeForTabOverview()
        } else if let selectedTab, !isSelectedTabActive {
            tabManager.selectTab(selectedTab)
        }
        
        tabOverview.setPresented(visible, animated: animated)
        if !visible {
            homepageOverlayCoordinator.updatePresentation(animated: animated)
        }
    }
    
    func prepareChromeForTabOverview() {
        browserChrome.dismissActionBar(animated: false)
        if hasAddressBarEditingOrOverlays {
            dismissAddressBarEditingAndOverlays()
        }
        
        contentView.resetFocusedInputRelocation()
        homepageOverlayCoordinator.tabOverviewWillPresent()
        searchOverlayCoordinator.tabOverviewWillPresent()
    }
    
    // MARK: - Tab Actions
    
    func createNewTab(mode: TabMode? = nil) {
        let targetMode = mode ?? (tabOverview.isPresented ? tabOverview.mode.tabMode : tabManager.selectedTabMode)
        toolbarController.reset()
        dismissAddressBarEditingAndOverlays()
        
        if tabOverview.isPresented {
            createTabFromOverview(mode: targetMode)
        } else {
            let tab = tabManager.createTab(selecting: true, mode: targetMode)
            applyNewTabDisplayOption(to: tab)
            setTabOverviewVisible(false, animated: true)
        }
    }
    
    func createNewTabAnimated(mode: TabMode) {
        toolbarController.reset()
        dismissAddressBarEditingAndOverlays()
        let target: TabInsertionTarget = tabManager.selectedTabMode == mode ? .afterSelected : .end
        let tab = tabManager.createTab(
            selecting: false,
            target: target,
            mode: mode
        )
        applyNewTabDisplayOption(to: tab) { [weak self] _ in
            guard let self else {
                return
            }
            
            self.browserChrome.addressBar.animateAutomaticTabTransition(to: tab) { [weak self] in
                self?.tabManager.selectTab(tab)
            }
        }
    }
    
    func applyNewTabDisplayOption(to tab: Tab, completion: ((UIImage?) -> Void)? = nil) {
        switch Prefs.NewTabSettings.newTabDisplayOption {
        case .homepage, .blankPage:
            DispatchQueue.main.async { [weak self] in
                self?.tabManager.thumbnails.captureThumbnail(of: tab, completion: completion)
            }
        case .customURL:
            if URLUtils.normalizedNewTabURL(from: Prefs.NewTabSettings.customNewTabURL) != nil {
                tabManager.browse(to: Prefs.NewTabSettings.customNewTabURL, in: tab)
            }
            
            completion?(nil)
        }
    }
    
    func closeTab() {
        guard tabManager.selectedTab != nil else {
            return
        }
        
        let mode = tabManager.selectedTabMode
        closeTab(at: tabManager.selectedTabIndex, mode: mode)
    }
    
    func closeAllTabs() {
        toolbarController.reset()
        dismissAddressBarEditingAndOverlays()
        let mode = tabManager.selectedTabMode
        let shouldCreateNewTab = mode == .regular && !tabManager.regularTabs.isEmpty
        tabManager.removeAllTabs(mode: mode)
        if shouldCreateNewTab {
            createNewTab(mode: .regular)
        }
    }
    
    // MARK: - Tab Overview Actions
    
    private func dismissTabOverviewSelectingMostRecentTabIfNeeded() {
        if tabOverview.isPresented {
            let mode = tabOverview.mode.tabMode
            let tabs = tabManager.tabs(for: mode)
            guard !tabs.isEmpty else {
                return
            }
            
            if tabManager.selectedTabMode != mode,
               let tab = tabs.max(by: { $0.state.selectionOrder < $1.state.selectionOrder }) {
                tabManager.selectTab(tab)
            }
        }
        
        setTabOverviewVisible(false, animated: true)
    }
    
    private func clearTabsForCurrentOverviewMode() {
        guard tabOverview.isPresented else {
            tabManager.removeAllTabs(mode: nil)
            return
        }
        
        let mode = tabOverview.mode.tabMode
        guard mode == .regular else {
            tabManager.removeAllTabs(mode: mode)
            return
        }
        
        if !tabManager.regularTabs.isEmpty {
            tabOverview.prepareNextTabChangesWithoutAnimation()
        }
        
        tabManager.removeAllTabs(mode: .regular)
        createTabFromOverview(mode: .regular)
    }
    
    private func clearTabsOlderThan(_ age: TabOverviewClearTabsMenu.Age) {
        guard let cutoffDate = age.cutoffDate() else {
            return
        }
        
        let mode = tabOverview.mode.tabMode
        let tabs = tabManager.tabs(for: mode)
        let oldTabs = tabs.filter { tab in
            guard let createdAt = tab.createdAt else {
                return false
            }
            return createdAt < cutoffDate
        }
        guard !oldTabs.isEmpty else {
            return
        }
        
        if oldTabs.count == tabs.count {
            clearTabsForCurrentOverviewMode()
            return
        }
        
        oldTabs.reversed().forEach { tabManager.removeTab($0, behavior: .none) }
    }
    
    func createTabFromOverview(mode: TabMode) {
        tabOverview.flushDeferredClosingItems()
        tabOverview.holdTabChanges()
        let tab = tabManager.createTab(
            selecting: true,
            target: .end,
            mode: mode
        )
        if Prefs.NewTabSettings.newTabDisplayOption == .customURL {
            applyNewTabDisplayOption(to: tab)
        }
        tabOverview.releaseTabChanges()
        
        tabOverview.dismissWithAddTabAnimation()
        homepageOverlayCoordinator.updatePresentation(animated: true)
    }
}

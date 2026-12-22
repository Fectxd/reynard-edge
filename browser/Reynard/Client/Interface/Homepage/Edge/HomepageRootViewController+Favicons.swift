//
//  HomepageRootViewController+Favicons.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Upstream's reworked homepage defines this next to its own favourites
//  section; the Edge start page keeps the older section code, so the launch
//  hook in main.swift gets it from here.
//

import Foundation

extension HomepageRootViewController {
    /// Warms the favicon cache for the favourites at launch.
    static func preloadFavoriteFavicons() {
        let bookmarkStore = BookmarkStore.shared
        let favoriteURLs = bookmarkStore.favoritesFolderContents().items.prefix(60).flatMap { item -> [URL] in
            switch item {
            case let .bookmark(bookmark):
                return [bookmark.url]
            case let .folder(folder):
                let childBookmarkURLs = bookmarkStore.contents(of: folder.guid).items.compactMap { child -> URL? in
                    guard case let .bookmark(bookmark) = child else {
                        return nil
                    }
                    
                    return bookmark.url
                }
                return Array(childBookmarkURLs.prefix(4))
            }
        }
        
        FaviconStore.shared.preloadFavicons(for: favoriteURLs)
    }
}

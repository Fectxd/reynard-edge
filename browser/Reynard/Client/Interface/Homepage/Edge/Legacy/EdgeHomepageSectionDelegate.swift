//
//  EdgeHomepageSectionDelegate.swift
//  Reynard
//
//  The section delegate of Reynard's older homepage. The Edge start page still
//  builds its pages from those section view controllers (the Edge* copies in
//  this folder), because upstream replaced them with collection view cells;
//  upstream's own homepage is untouched.
//

import UIKit

protocol EdgeHomepageSectionDelegate: AnyObject {
    func homepageSection(_ viewController: UIViewController, didRequestOpenURL url: URL, disposition: TabOpenDisposition)
    func homepageSection(
        _ viewController: UIViewController,
        didRequestShareURL url: URL,
        sourceView: UIView
    )
    func homepageSection(_ viewController: UIViewController, didRequestHideFromSuggestions siteID: Int64)
    func homepageSection(_ viewController: UIViewController, didSelectRecentlyClosedTab id: UUID)
    func homepageSectionDidSelectSettings(_ viewController: UIViewController)
    func homepageSection(_ viewController: UIViewController, didSelectFolder folder: BookmarkFolderSnapshot)
    func homepageDidStartScrolling()
}

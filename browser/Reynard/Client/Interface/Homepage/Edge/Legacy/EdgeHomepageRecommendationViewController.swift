//
//  EdgeHomepageRecommendationViewController.swift
//  Reynard
//

import UIKit

protocol EdgeHomepageRecommendationViewController: UIViewController {
    func setContentMode(_ contentMode: HomepageContentMode)
    func setPrivateBrowsing(_ isPrivateBrowsing: Bool)
}

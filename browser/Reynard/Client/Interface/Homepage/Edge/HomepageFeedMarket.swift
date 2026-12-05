//
//  HomepageFeedMarket.swift
//  Reynard
//
//  Created by Edge UI instrumentation.
//
//  Region & language ("market") of the start page news feed. The list is
//  MSN's own (msn.com settings > Language and content). "Automatic" uses the
//  market msn.com picks for the user's location: www.msn.com without a
//  locale redirects to e.g. /ja-jp.
//

import Foundation

extension Notification.Name {
    static let homepageFeedMarketDidChange = Notification.Name("HomepageFeedMarket.DidChange")
}

enum HomepageFeedMarket {
    /// UserDefaults key; empty / missing = automatic. ("EdgeUI." keys are
    /// part of the settings export.)
    static let defaultsKey = "EdgeUI.feedMarket"

    /// MSN's markets: (id, display name in the market's own language).
    static let all: [(id: String, name: String)] = [
        ("ar-ae", "الإمارات العربية المتحدة (العربية)"),
        ("ar-eg", "مصر (العربية)"),
        ("ar-sa", "المملكة العربية السعودية (العربية)"),
        ("bn-in", "India (বাংলা)"),
        ("cs-cz", "Česká republika (čeština)"),
        ("da-dk", "Danmark (Dansk)"),
        ("de-at", "Österreich (Deutsch)"),
        ("de-ch", "Schweiz (Deutsch)"),
        ("de-de", "Deutschland (Deutsch)"),
        ("el-gr", "Ελλάδα (ελληνικά)"),
        ("en-ae", "United Arab Emirates (English)"),
        ("en-au", "Australia (English)"),
        ("en-ca", "Canada (English)"),
        ("en-gb", "United Kingdom (English)"),
        ("en-ie", "Ireland (English)"),
        ("en-in", "India (English)"),
        ("en-my", "Malaysia (English)"),
        ("en-nz", "New Zealand (English)"),
        ("en-ph", "Philippines (English)"),
        ("en-sg", "Singapore (English)"),
        ("en-us", "United States (English)"),
        ("en-xl", "International Edition (English)"),
        ("en-za", "South Africa (English)"),
        ("es-ar", "Argentina (español)"),
        ("es-cl", "Chile (español)"),
        ("es-co", "Colombia (español)"),
        ("es-es", "España (español)"),
        ("es-mx", "México (español)"),
        ("es-pe", "Perú (español)"),
        ("es-us", "United States (español)"),
        ("es-ve", "Venezuela (español)"),
        ("es-xl", "América Latina (español)"),
        ("fi-fi", "Suomi (suomi)"),
        ("fr-be", "Belgique (français)"),
        ("fr-ca", "Canada (français)"),
        ("fr-ch", "Suisse (français)"),
        ("fr-fr", "France (français)"),
        ("fr-xl", "Afrique francophone (français)"),
        ("he-il", "ישראל (עברית)"),
        ("hi-in", "India (हिंदी)"),
        ("hu-hu", "Magyarország (magyar)"),
        ("id-id", "Indonesia (Bahasa Indonesia)"),
        ("it-it", "Italia (italiano)"),
        ("ja-jp", "日本 (日本語)"),
        ("ko-kr", "한국 (한국어)"),
        ("mr-in", "India (मराठी)"),
        ("nb-no", "Norge (norsk, bokmål)"),
        ("nl-be", "België (Nederlands)"),
        ("nl-nl", "Nederland (Nederlands)"),
        ("pl-pl", "Polska (polski)"),
        ("pt-br", "Brasil (português)"),
        ("pt-pt", "Portugal (Português)"),
        ("ru-xl", "Международное издание (Pусский)"),
        ("ru-ru", "Россия (Pусский)"),
        ("sv-se", "Sverige (svenska)"),
        ("te-in", "India (తెలుగు)"),
        ("th-th", "ไทย (ไทย)"),
        ("tr-tr", "Türkiye (Türkçe)"),
        ("vi-vn", "Việt Nam (Tiếng Việt)"),
        ("zh-cn", "中华人民共和国 (简体中文)"),
        ("zh-hk", "香港特别行政區 (繁體中文)"),
        ("zh-tw", "台灣 (繁體中文)"),
    ]

    /// The market chosen in Settings, or nil for automatic.
    static var selected: String? {
        get {
            let value = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
            return all.contains { $0.id == value } ? value : nil
        }
        set {
            UserDefaults.standard.set(newValue ?? "", forKey: defaultsKey)
            NotificationCenter.default.post(name: .homepageFeedMarketDidChange, object: nil)
        }
    }

    static func displayName(for id: String) -> String {
        all.first { $0.id == id }?.name ?? id
    }

    private static var detectedMarket: String?

    /// Calls back on the main queue with the market to load.
    static func resolve(userAgent: String, completion: @escaping (String) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        if let selected {
            completion(selected)
            return
        }
        if let detectedMarket {
            completion(detectedMarket)
            return
        }
        guard let url = URL(string: "https://www.msn.com/") else {
            completion(fallbackMarket())
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        URLSession(configuration: configuration).dataTask(with: request) { _, response, _ in
            let finalPath = response?.url?.pathComponents.dropFirst().first?.lowercased() ?? ""
            DispatchQueue.main.async {
                if all.contains(where: { $0.id == finalPath }) {
                    detectedMarket = finalPath
                    completion(finalPath)
                } else {
                    completion(fallbackMarket())
                }
            }
        }.resume()
    }

    /// Device language + region matched against MSN's markets.
    static func systemMarket() -> String {
        fallbackMarket()
    }

    private static func fallbackMarket() -> String {
        let language = Locale.preferredLanguages.first?.lowercased() ?? "en-us"
        let region = Locale.current.regionCode?.lowercased() ?? ""
        let parts = language.split(separator: "-").map(String.init)
        let code = parts.first ?? "en"
        var candidates: [String] = []
        if code == "zh" {
            candidates = language.contains("hant") ? ["zh-\(region)", "zh-tw"] : ["zh-cn"]
        } else {
            candidates = ["\(code)-\(region)"]
            if let last = parts.last, parts.count > 1 {
                candidates.append("\(code)-\(last)")
            }
            candidates.append("\(code)-xl")
        }
        return candidates.first { candidate in all.contains { $0.id == candidate } }
            ?? all.first { $0.id.hasPrefix("\(code)-") }?.id
            ?? "en-us"
    }

    /// "ja-jp" -> "ja-JP,ja;q=0.9"
    static func acceptLanguage(for market: String) -> String {
        let parts = market.split(separator: "-")
        guard parts.count == 2 else {
            return market
        }
        return "\(parts[0])-\(parts[1].uppercased()),\(parts[0]);q=0.9"
    }
}

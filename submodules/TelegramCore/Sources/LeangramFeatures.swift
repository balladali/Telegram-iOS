import Foundation

/// Read once per process. Changing the visible tabs requires a fresh root controller.
public enum LeangramFeatures {
    public static let isLeangram: Bool = {
        let types = Bundle.main.infoDictionary?["CFBundleURLTypes"] as? [[String: Any]] ?? []
        return types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains("leangram") == true }
    }()

    public enum Key: String, CaseIterable {
        case showStories, showNews, showAdded, showSimilarChannels, showSearchRecommendations
        case showStars, showPremiumOffers, showGifts

        public var preference: String { "Leangram." + self.rawValue }
    }

    static func snapshot(isLeangram: Bool, read: (String) -> Bool) -> Set<Key> {
        return Set(Key.allCases.filter { !isLeangram || read($0.preference) })
    }

    // One snapshot prevents newly opened screens from picking up pending changes.
    private static let visible = snapshot(isLeangram: isLeangram) { UserDefaults.standard.bool(forKey: $0) }
    public static let showStories = visible.contains(.showStories)
    public static let showNews = visible.contains(.showNews)
    public static let showAdded = visible.contains(.showAdded)
    public static let showSimilarChannels = visible.contains(.showSimilarChannels)
    public static let showSearchRecommendations = visible.contains(.showSearchRecommendations)
    public static let showStars = visible.contains(.showStars)
    public static let showPremiumOffers = visible.contains(.showPremiumOffers)
    public static let showGifts = visible.contains(.showGifts)
}

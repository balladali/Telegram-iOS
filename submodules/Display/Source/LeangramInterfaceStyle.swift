import Foundation

public enum LeangramInterfaceStyle: String, CaseIterable {
    case liquidGlass
    case classicBlur
    case flat

    public static let preferenceKey = "Leangram.interfaceStyle"

    static func resolve(isLeangram: Bool, stored: String?) -> Self {
        guard isLeangram else { return .liquidGlass }
        return stored.flatMap(Self.init(rawValue:)) ?? .classicBlur
    }

    public static var selected: Self {
        let types = Bundle.main.infoDictionary?["CFBundleURLTypes"] as? [[String: Any]] ?? []
        let leangram = types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains("leangram") == true }
        return resolve(isLeangram: leangram, stored: UserDefaults.standard.string(forKey: preferenceKey))
    }

    // Glass containers and their children must use the same hierarchy for their entire lifetime.
    public static let active = LeangramInterfaceStyle.selected
}

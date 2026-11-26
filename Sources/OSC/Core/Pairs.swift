/// Bodies made of `key=value` pairs joined by `:`, the format both protocols use.
enum Pairs {
    static let separator = ":"

    static func pair(_ key: String, _ value: String) -> String {
        "\(key)=\(value)"
    }

    static func join(_ pairs: [String]) -> String {
        pairs.joined(separator: separator)
    }
}

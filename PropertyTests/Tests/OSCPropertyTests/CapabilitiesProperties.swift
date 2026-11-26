import HegelTesting
import OSC
import Testing

@Suite("Capabilities properties", .hegel)
struct CapabilitiesProperties {
    static let token: Gen<String> = .string(
        of: .characters("abcdefghijklmnopqrstuvwxyz_-0123456789"),
        count: 1...8
    )
    static let space: Gen<String> = .string(of: .characters(" \t"), count: 0...2)
    /// What may come before a reply: nothing, a device attributes answer, or
    /// printable text.
    static let noise: Gen<String> = .oneOf(
        .just(""),
        .just("\u{1B}[?62;22c"),
        .string(of: TextGen.printable, count: 0...10)
    )

    /// A reply built from any lists parses back to those lists, whatever the
    /// spacing, terminator, key order, and bytes around it; a missing list
    /// means the baseline.
    @Test(.hegel(testCases: 500))
    func parsesWhatItIsGiven() throws {
        try property(reaching: ["both lists", "no lists", "an empty list"]) { tc in
            let states = try tc.draw(
                .optional(.array(of: Self.token, count: 0...6)),
                named: "states"
            )
            let kinds = try tc.draw(.optional(.array(of: Self.token, count: 0...4)), named: "kinds")
            let kindsFirst = try tc.draw(.bool(), named: "kindsFirst")
            let before = try tc.draw(Self.noise, named: "before")
            let after = try tc.draw(Self.noise, named: "after")
            let terminator = try tc.draw(.element(of: ["\u{1B}\\", "\u{07}"]), named: "terminator")
            let spaces = try tc.draw(.array(of: Self.space, count: 32...32), named: "spaces")

            var pad = spaces.makeIterator()
            func padded(_ text: String) -> String { pad.next()! + text + pad.next()! }
            func list(_ key: String, _ values: [String]) -> String {
                padded(key) + "=" + values.map(padded).joined(separator: ",")
            }
            var items = [padded("?")]
            let lists = [states.map { list("states", $0) }, kinds.map { list("kinds", $0) }]
            items += (kindsFirst ? lists.reversed() : lists).compactMap { $0 }
            let reply = before + "\u{1B}]7501;" + items.joined(separator: ":") + terminator + after

            let expected = Capabilities(
                states: states.map(Set.init) ?? Capabilities.baseline.states,
                kinds: kinds.map(Set.init) ?? Capabilities.baseline.kinds
            )
            #expect(Capabilities.parse(reply) == .success(expected))

            if states != nil, kinds != nil { try tc.event("both lists") }
            if states == nil, kinds == nil { try tc.event("no lists") }
            if states == [] || kinds == [] { try tc.event("an empty list") }
        }
    }
}

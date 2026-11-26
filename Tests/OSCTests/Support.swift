/// Wraps a body the way the encoders frame it with the default ST terminator.
/// The number defaults to the Program Status Protocol's.
func osc(_ body: String, number: Int = 7501) -> String {
    "\u{1B}]\(number);\(body)\u{1B}\\"
}

extension Result {
    var isSuccess: Bool {
        if case .success = self { true } else { false }
    }

    var isFailure: Bool { !isSuccess }
}

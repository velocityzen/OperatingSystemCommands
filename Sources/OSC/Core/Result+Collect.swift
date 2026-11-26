extension Sequence {
    /// All successes in order, or the first failure.
    func collect<Success, Failure: Error>() -> Result<[Success], Failure>
    where Element == Result<Success, Failure> {
        var values: [Success] = []
        for result in self {
            switch result {
                case .success(let value): values.append(value)
                case .failure(let error): return .failure(error)
            }
        }
        return .success(values)
    }
}

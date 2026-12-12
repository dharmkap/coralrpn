// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

/// First-class `rows × cols` matrix (also represents row/column vectors when `rows == 1` or `cols == 1`).
public struct MatrixValue: Sendable, Hashable, Codable, CustomStringConvertible {
    public let rows: Int
    public let cols: Int
    public var elements: [[BigDecimal]]

    public init?(elements: [[BigDecimal]]) {
        guard let first = elements.first, !first.isEmpty else { return nil }
        let c = first.count
        guard elements.allSatisfy({ $0.count == c }) else { return nil }
        self.rows = elements.count
        self.cols = c
        self.elements = elements
    }

    public init(rows: Int, cols: Int, repeating value: BigDecimal = .zero) {
        self.rows = max(1, rows)
        self.cols = max(1, cols)
        self.elements = Array(repeating: Array(repeating: value, count: self.cols), count: self.rows)
    }

    public static func identity(_ n: Int) -> MatrixValue {
        var m = MatrixValue(rows: n, cols: n)
        for i in 0..<n { m.elements[i][i] = .one }
        return m
    }

    public static func vector(_ values: [BigDecimal]) -> MatrixValue {
        MatrixValue(elements: values.map { [$0] }) ?? MatrixValue(rows: 1, cols: 1)
    }

    public var isSquare: Bool { rows == cols }
    public var isVector: Bool { rows == 1 || cols == 1 }
    public var flatElements: [BigDecimal] { elements.flatMap { $0 } }

    public subscript(r: Int, c: Int) -> BigDecimal {
        get { elements[r][c] }
        set { elements[r][c] = newValue }
    }

    // MARK: - Basic Matrix Arithmetic

    public static func + (lhs: MatrixValue, rhs: MatrixValue) -> MatrixValue? {
        guard lhs.rows == rhs.rows && lhs.cols == rhs.cols else { return nil }
        var out = lhs.elements
        for r in 0..<lhs.rows {
            for c in 0..<lhs.cols {
                out[r][c] = lhs[r, c] + rhs[r, c]
            }
        }
        return MatrixValue(elements: out)
    }

    public static func - (lhs: MatrixValue, rhs: MatrixValue) -> MatrixValue? {
        guard lhs.rows == rhs.rows && lhs.cols == rhs.cols else { return nil }
        var out = lhs.elements
        for r in 0..<lhs.rows {
            for c in 0..<lhs.cols {
                out[r][c] = lhs[r, c] - rhs[r, c]
            }
        }
        return MatrixValue(elements: out)
    }

    public static func * (lhs: MatrixValue, rhs: MatrixValue) -> MatrixValue? {
        guard lhs.cols == rhs.rows else { return nil }
        var out = Array(repeating: Array(repeating: BigDecimal.zero, count: rhs.cols), count: lhs.rows)
        for r in 0..<lhs.rows {
            for c in 0..<rhs.cols {
                var sum = BigDecimal.zero
                for k in 0..<lhs.cols {
                    sum = sum + (lhs[r, k] * rhs[k, c])
                }
                out[r][c] = sum
            }
        }
        return MatrixValue(elements: out)
    }

    public func scaled(by scalar: BigDecimal) -> MatrixValue {
        var out = elements
        for r in 0..<rows {
            for c in 0..<cols {
                out[r][c] = elements[r][c] * scalar
            }
        }
        return MatrixValue(elements: out)!
    }

    public func transposed() -> MatrixValue {
        var out = Array(repeating: Array(repeating: BigDecimal.zero, count: rows), count: cols)
        for r in 0..<rows {
            for c in 0..<cols {
                out[c][r] = elements[r][c]
            }
        }
        return MatrixValue(elements: out)!
    }

    public func trace() -> BigDecimal? {
        guard isSquare else { return nil }
        var sum = BigDecimal.zero
        for i in 0..<rows { sum = sum + elements[i][i] }
        return sum
    }

    /// Euclidean norm for vectors / Frobenius norm for matrices.
    public func norm() -> BigDecimal {
        var sumSq = BigDecimal.zero
        for row in elements {
            for v in row { sumSq = sumSq + (v * v) }
        }
        return sumSq.squareRoot() ?? .zero
    }

    // MARK: - Vector Ops

    public static func dot(_ a: MatrixValue, _ b: MatrixValue) -> BigDecimal? {
        let fa = a.flatElements
        let fb = b.flatElements
        guard a.isVector, b.isVector, fa.count == fb.count else { return nil }
        var sum = BigDecimal.zero
        for i in 0..<fa.count { sum = sum + fa[i] * fb[i] }
        return sum
    }

    public static func cross(_ a: MatrixValue, _ b: MatrixValue) -> MatrixValue? {
        let fa = a.flatElements
        let fb = b.flatElements
        guard a.isVector, b.isVector, fa.count == 3, fb.count == 3 else { return nil }
        let cx = fa[1] * fb[2] - fa[2] * fb[1]
        let cy = fa[2] * fb[0] - fa[0] * fb[2]
        let cz = fa[0] * fb[1] - fa[1] * fb[0]
        return .vector([cx, cy, cz])
    }

    // MARK: - Determinant, RREF, Inverse, Linear Solve

    private static let eps = BigDecimal("1e-30")!

    public func determinant() -> BigDecimal? {
        guard isSquare else { return nil }
        let n = rows
        var a = elements
        var det = BigDecimal.one
        for col in 0..<n {
            // Partial pivoting
            var pivot = col
            var maxVal = a[col][col].magnitude
            for r in (col + 1)..<n {
                if a[r][col].magnitude > maxVal {
                    maxVal = a[r][col].magnitude
                    pivot = r
                }
            }
            if maxVal < MatrixValue.eps { return .zero }
            if pivot != col {
                a.swapAt(col, pivot)
                det = -det
            }
            let pivVal = a[col][col]
            det = det * pivVal
            for r in (col + 1)..<n {
                let factor = a[r][col] / pivVal
                for c in col..<n {
                    a[r][c] = a[r][c] - factor * a[col][c]
                }
            }
        }
        return det
    }

    public func rref() -> MatrixValue {
        var a = elements
        var lead = 0
        for r in 0..<rows {
            if lead >= cols { break }
            var i = r
            while a[i][lead].magnitude < MatrixValue.eps {
                i += 1
                if i == rows {
                    i = r
                    lead += 1
                    if lead == cols { return MatrixValue(elements: a)! }
                }
            }
            if i != r { a.swapAt(i, r) }
            let lv = a[r][lead]
            for c in 0..<cols { a[r][c] = a[r][c] / lv }
            for other in 0..<rows where other != r {
                let factor = a[other][lead]
                if factor.magnitude >= MatrixValue.eps {
                    for c in 0..<cols {
                        a[other][c] = a[other][c] - factor * a[r][c]
                        if a[other][c].magnitude < MatrixValue.eps { a[other][c] = .zero }
                    }
                }
            }
            lead += 1
        }
        return MatrixValue(elements: a)!
    }

    public func inverse() -> MatrixValue? {
        guard isSquare else { return nil }
        let n = rows
        // Build augmented [A | I]
        var aug = Array(repeating: Array(repeating: BigDecimal.zero, count: 2 * n), count: n)
        for r in 0..<n {
            for c in 0..<n { aug[r][c] = elements[r][c] }
            aug[r][n + r] = .one
        }
        for col in 0..<n {
            var pivot = col
            var maxVal = aug[col][col].magnitude
            for r in (col + 1)..<n {
                if aug[r][col].magnitude > maxVal {
                    maxVal = aug[r][col].magnitude
                    pivot = r
                }
            }
            if maxVal < MatrixValue.eps { return nil } // Singular
            if pivot != col { aug.swapAt(col, pivot) }
            let pivVal = aug[col][col]
            for c in 0..<(2 * n) { aug[col][c] = aug[col][c] / pivVal }
            for r in 0..<n where r != col {
                let factor = aug[r][col]
                if factor.magnitude >= MatrixValue.eps {
                    for c in 0..<(2 * n) {
                        aug[r][c] = aug[r][c] - factor * aug[col][c]
                        if aug[r][c].magnitude < MatrixValue.eps { aug[r][c] = .zero }
                    }
                }
            }
        }
        let inv = aug.map { Array($0[n..<(2 * n)]) }
        return MatrixValue(elements: inv)
    }

    /// Solves `A·x = b` for square invertible `A`.
    public func solve(b: MatrixValue) -> MatrixValue? {
        guard isSquare, b.rows == rows, let inv = inverse() else { return nil }
        return inv * b
    }

    public var description: String {
        let rowStrs = elements.map { row in
            "[" + row.map { $0.rounded(toSignificantDigits: 6).description }.joined(separator: ", ") + "]"
        }
        return "[" + rowStrs.joined(separator: "; ") + "]"
    }
}

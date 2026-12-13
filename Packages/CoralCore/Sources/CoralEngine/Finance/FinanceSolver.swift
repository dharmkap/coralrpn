import CoralMath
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

/// The FIN workspace's time-value-of-money solver. Inputs are the text fields as typed (an
/// unreadable field counts as 0); the answer comes back formatted for its field (%.2f, or %.4f
/// for I/Y) with a status line. Shared by the iOS and Android apps.
public enum TVMSolver {
    public enum Unknown: String, Sendable, CaseIterable, Codable { case n, iy, pv, pmt, fv }

    public struct Answer: Sendable, Equatable {
        /// The solved field's new text; nil when there is no solution (status says why).
        public let text: String?
        public let status: String
    }

    public static func solve(
        _ unknown: Unknown, n nText: String, iy iyText: String, pv pvText: String,
        pmt pmtText: String, fv fvText: String, periodsPerYear: Int, begin: Bool
    ) -> Answer {
        let n = Double(nText) ?? 0
        let pv = Double(pvText) ?? 0
        let pmt = Double(pmtText) ?? 0
        let fv = Double(fvText) ?? 0
        let ppy = Double(max(periodsPerYear, 1))
        let i = (Double(iyText) ?? 0) / 100.0 / ppy
        let k = begin ? (1.0 + i) : 1.0
        let money = { (label: String, v: Double) -> Answer in
            let t = cFormat("%.2f", v)
            return Answer(text: t, status: "\(label) = \(t)")
        }

        switch unknown {
        case .pv:
            if abs(i) < 1e-12 { return money("PV", -(fv + pmt * n)) }
            let factor = pow(1.0 + i, n)
            return money("PV", -(fv + pmt * k * (factor - 1.0) / i) / factor)
        case .fv:
            if abs(i) < 1e-12 { return money("FV", -(pv + pmt * n)) }
            let factor = pow(1.0 + i, n)
            return money("FV", -(pv * factor + pmt * k * (factor - 1.0) / i))
        case .pmt:
            guard n > 0 else { return Answer(text: nil, status: "N must be > 0") }
            if abs(i) < 1e-12 { return money("PMT", -(pv + fv) / n) }
            let factor = pow(1.0 + i, n)
            return money("PMT", -(pv * factor + fv) * i / (k * (factor - 1.0)))
        case .n:
            if abs(i) < 1e-12 {
                guard abs(pmt) > 1e-12 else { return Answer(text: nil, status: "PMT must be non-zero") }
                return money("N", -(pv + fv) / pmt)
            }
            let num = pmt * k - fv * i
            let den = pmt * k + pv * i
            guard num / den > 0 else { return Answer(text: nil, status: "No real solution for N") }
            return money("N", log(num / den) / log(1.0 + i))
        case .iy:
            guard n > 0 else { return Answer(text: nil, status: "N must be > 0") }
            func f(_ r: Double) -> Double {
                if abs(r) < 1e-12 { return pv + pmt * n + fv }
                let k = begin ? (1.0 + r) : 1.0
                let factor = pow(1.0 + r, n)
                return pv * factor + pmt * k * (factor - 1.0) / r + fv
            }
            var r = 0.05 / ppy
            for _ in 0..<80 {
                let y = f(r)
                let h = 1e-7
                let dy = (f(r + h) - f(r - h)) / (2 * h)
                guard abs(dy) > 1e-14 else { break }
                let next = r - y / dy
                if abs(next - r) < 1e-11 { r = next; break }
                r = max(-0.99, min(10.0, next))
            }
            let t = cFormat("%.4f", r * ppy * 100.0)
            return Answer(text: t, status: "I/Y = \(t)%")
        }
    }
}

/// The POLY workspace's quadratic and cubic root solver (real and complex roots).
public enum PolynomialSolver {
    /// Roots of ax² + bx + c (degree 2) or ax³ + bx² + cx + d (degree 3), or an error message.
    public static func roots(degree: Int, a aText: String, b bText: String, c cText: String, d dText: String) -> Result<[CalcValue], PolynomialError> {
        guard let a = Double(aText), let b = Double(bText), let c = Double(cText), abs(a) > 1e-14 else {
            return .failure(PolynomialError("Leading coefficient a must be non-zero."))
        }
        let real = { (x: Double) in CalcValue.real(ExactReal(BigDecimal(x))) }
        let complex = { (re: Double, im: Double) in CalcValue.complex(ComplexNumber(re: BigDecimal(re), im: BigDecimal(im))) }

        if degree == 2 {
            let disc = b * b - 4 * a * c
            if disc >= 0 {
                let s = sqrt(disc)
                return .success([real((-b + s) / (2 * a)), real((-b - s) / (2 * a))])
            }
            let re = -b / (2 * a)
            let im = sqrt(-disc) / (2 * a)
            return .success([complex(re, im), complex(re, -im)])
        }

        guard let d = Double(dText) else { return .failure(PolynomialError("Invalid coefficient d.")) }
        // Depressed cubic t³ + pt + q = 0 where x = t − b/(3a)
        let p = (3 * a * c - b * b) / (3 * a * a)
        let q = (2 * b * b * b - 9 * a * b * c + 27 * a * a * d) / (27 * a * a * a)
        let shift = -b / (3 * a)
        let disc = (q * q) / 4.0 + (p * p * p) / 27.0

        if disc > 1e-12 {
            // One real root and two complex conjugates
            let s = sqrt(disc)
            let u = cbrt(-q / 2.0 + s)
            let v = cbrt(-q / 2.0 - s)
            let rePart = -(u + v) / 2.0 + shift
            let imPart = (u - v) * sqrt(3.0) / 2.0
            return .success([real(u + v + shift), complex(rePart, imPart), complex(rePart, -imPart)])
        } else if abs(disc) <= 1e-12 {
            let u = cbrt(-q / 2.0)
            return .success([real(2 * u + shift), real(-u + shift), real(-u + shift)])
        }
        // Three distinct real roots (casus irreducibilis, trigonometric solution)
        let r = sqrt(-p * p * p / 27.0)
        let phi = acos(max(-1.0, min(1.0, -q / (2.0 * r))))
        let m = 2.0 * sqrt(-p / 3.0)
        return .success([
            real(m * cos(phi / 3.0) + shift),
            real(m * cos((phi + 2.0 * .pi) / 3.0) + shift),
            real(m * cos((phi + 4.0 * .pi) / 3.0) + shift),
        ])
    }
}

extension PolynomialSolver {
    /// The polynomial as a GRAPH expression, e.g. "x^2 - 3*x + 2", or nil if a coefficient is invalid or a is zero.
    public static func graphExpression(degree: Int, a: String, b: String, c: String, d: String) -> String? {
        let texts = degree == 3 ? [a, b, c, d] : [a, b, c]
        let coeffs = texts.compactMap { Double($0.filter { !$0.isWhitespace }) }
        guard coeffs.count == texts.count, coeffs.allSatisfy(\.isFinite), coeffs[0] != 0 else { return nil }
        var out = ""
        for (i, coeff) in coeffs.enumerated() where coeff != 0 {
            let power = coeffs.count - 1 - i
            let mag = abs(coeff)
            let xPart = power == 1 ? "x" : "x^\(power)"
            let body = power == 0 ? plain(mag) : (mag == 1 ? xPart : "\(plain(mag))*\(xPart)")
            out += out.isEmpty ? (coeff < 0 ? "-" : "") + body : (coeff < 0 ? " - " : " + ") + body
        }
        return out
    }

    /// 2.0 → "2", 1e-05 → "1*10^(-5)": short, and no e-notation for GRAPH to mistake for Euler's e.
    private static func plain(_ v: Double) -> String {
        var text = "\(v)"
        if text.hasSuffix(".0") { text.removeLast(2) }
        guard let e = text.firstIndex(where: { $0 == "e" || $0 == "E" }) else { return text }
        var mantissa = String(text[..<e])
        if mantissa.hasSuffix(".0") { mantissa.removeLast(2) }
        let exponent = Int(text[text.index(after: e)...]) ?? 0
        return "\(mantissa)*10^(\(exponent))"
    }
}

public struct PolynomialError: Error, Sendable, Equatable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

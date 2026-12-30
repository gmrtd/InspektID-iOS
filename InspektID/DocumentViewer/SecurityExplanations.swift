//
//  SecurityExplanations.swift
//  InspektID
//

import GmrtdKit
import UIKit

func dataTrustedStatusText(from status: Bool) -> String {
    status ? "✅ Yes" : "❌ No"
}

func chipAuthStatusText(_ status: ChipAuthStatus) -> String {
    switch status {
    case .none: return "⚠️ Clone Protection Not Available"
    case .paceCam: return "✅ PACE-CAM"
    case .chipAuthentication: return "✅ CA"
    case .activeAuthentication: return "✅ AA"
    case .other(let raw): return "❌ Unknown (\(raw))"
    }
}

func overallVerdictTitle(for tone: SecurityTone) -> String {
    switch tone {
    case .success: return "Document Verified"
    case .warning: return "Limited Verification"
    case .failure: return "Verification Failed"
    case .unknown: return "Verification Incomplete"
    }
}

func dataTrustedExplanation(_ trusted: Bool) -> (tone: SecurityTone, title: String, detail: String) {
    if trusted {
        return (
            .success, "Data Verified",
            "The information stored on this chip has not been altered since the document was issued."
        )
    } else {
        return (
            .failure, "Data Unverified",
            "The chip data could not be confirmed as genuine. This usually means the issuing country's signing certificate isn't in the app's trust list, but it can also mean the data was altered after the document was issued."
        )
    }
}

// Passive Authentication, from summary.passiveAuth. `dataTrusted` stays the authority
// for the verdict: a "verified" status is only shown as such when the data is trusted.
func passiveAuthExplanation(_ pa: PassiveAuthSummary, dataTrusted: Bool) -> (tone: SecurityTone, title: String, detail: String) {
    // Checked first: the usual reasons for unverified data (a missing CSCA, altered data)
    // don't apply, and data signed with such a key is never shown as verified.
    if pa.compromisedKeyCheck?.status == .compromised {
        return (.failure, "Signing Key Compromised",
                "The signature on the chip data is valid, but the key that made it is known to be compromised, so someone other than the issuing country could have signed this data. The document may still be genuine: confirm it another way.")
    }
    switch pa.status {
    case .verified where dataTrusted:
        return dataTrustedExplanation(true)
    case .notPerformed:
        return (.unknown, "Data Not Checked",
                "The chip data's signature wasn't checked, so it can't be confirmed as genuine.")
    case .other:
        return (.unknown, "Data Status Unknown",
                "Whether the chip data is genuine could not be determined.")
    case .verified, .failed:
        return dataTrustedExplanation(false)
    }
}

func passiveAuthSections(_ pa: PassiveAuthSummary, dataTrusted: Bool) -> [PassportSection] {
    let (tone, title, detail) = passiveAuthExplanation(pa, dataTrusted: dataTrusted)
    var statusRows: [PassportRow] = [.init(kind: .status(title: title, tone: tone, emphasized: true, detail: nil))]
    if let error = pa.error, !error.isEmpty {
        statusRows.append(.init(kind: .longText(title: "Reason", text: error)))
    }
    var sections = [PassportSection(title: nil, footer: detail, rows: statusRows)]

    if let check = pa.compromisedKeyCheck, let section = compromisedKeySection(check) {
        sections.append(section)
    }
    if let sod = pa.sod {
        sections.append(trustChainSection(sod, title: "Document Data (EF.SOD)"))
    }
    if let cardSecurity = pa.cardSecurity {
        sections.append(trustChainSection(cardSecurity, title: "Chip Security (EF.CardSecurity)"))
    }
    return sections
}

// Only shown when something matched: "not listed" doesn't mean that a certificate is good.
private func compromisedKeySection(_ check: CompromisedKeyCheck) -> PassportSection? {
    let footer: String
    switch check.status {
    case .compromised:
        footer = "Compared with gmrtd's list of compromised signing keys, and checked for weak RSA keys."
    case .possibleMatch:
        footer = "A certificate has the same country and serial number as a compromised one. This can be a coincidence, so it doesn't affect the result."
    case .notListed, .other:
        return nil
    }
    let rows: [PassportRow] = (check.matches ?? []).map { match in
        let title = match.status == .compromised ? "Compromised Key" : "Possible Match"
        return .init(kind: .link(
            title: title,
            subtitle: compromisedKeyReason(match),
            detail: .keyValues(title: title, items: compromisedKeyItems(match, listUpdated: check.listUpdated))
        ))
    }
    guard !rows.isEmpty else { return nil }
    return PassportSection(title: "Compromised Key Check", footer: footer, rows: rows)
}

private func compromisedKeyReason(_ match: CompromisedKeyMatch) -> String? {
    match.matchedBy == .closePrimes
        ? "RSA key made from two primes that are close together, so anyone can calculate its private key"
        : match.entry?.summary
}

private func compromisedKeyItems(_ match: CompromisedKeyMatch, listUpdated: String?) -> [(String, String)] {
    let matchedBy: String
    switch match.matchedBy {
    case .publicKey: matchedBy = "Public key"
    case .issuerAndSerial: matchedBy = "Issuer and serial number"
    case .countryAndSerial: matchedBy = "Country and serial number only"
    case .closePrimes: matchedBy = "Weak key (close primes)"
    case .other(let raw): matchedBy = raw
    }
    var pairs: [(String, String?)] = [
        ("Reason", compromisedKeyReason(match)),
        ("Matched By", matchedBy),
        ("Certificate SHA-256", match.fingerprintSha256),
        ("Listed Issuer", match.entry?.issuer),
        ("Listed Serial Number", match.entry?.serialNumber),
    ]
    for source in match.entry?.sources ?? [] {
        pairs.append(("Source", source.name))
        pairs.append(("Source Link", source.url))
        pairs.append(("Published", source.published))
    }
    for verification in match.entry?.verification ?? [] {
        pairs.append(("Checked by gmrtd", verification.detail))
    }
    if match.entry != nil { pairs.append(("List Updated", listUpdated)) }
    return pairs.compactMap { key, value in
        guard let value, !value.isEmpty else { return nil }
        return (key, value)
    }
}

// An unverified chain only holds the chip-supplied document signer certificate(s): it
// shows who *claims* to have signed the data, so it's never labelled as trusted.
private func trustChainSection(_ trust: SignedObjectTrust, title: String) -> PassportSection {
    let footer = trust.verified
        ? "Signed by a document signer certificate issued by a trusted country signing authority (CSCA)."
        : "Unverified: these certificates come from the chip itself. They show who claims to have signed the data, not that it is genuine."

    let rows: [PassportRow] = (trust.chain ?? []).map { cert in
        let role = certificateRoleTitle(cert.role) + (trust.verified ? "" : " (unverified)")
        var subtitle = [commonName(of: cert.subject), cert.country?.uppercased()]
            .compactMap { $0 }.joined(separator: " · ")
        if cert.expired == true { subtitle += subtitle.isEmpty ? "Expired" : " · Expired" }
        return .init(kind: .link(
            title: role,
            subtitle: subtitle.isEmpty ? nil : subtitle,
            detail: .keyValues(title: role, items: certificateItems(cert))
        ))
    }

    if rows.isEmpty {
        return PassportSection(title: title, footer: footer,
                               rows: [.init(kind: .keyValue(key: "Certificates", value: "None identified"))])
    }
    return PassportSection(title: title, footer: footer, rows: rows)
}

func certificateRoleTitle(_ role: CertificateRole) -> String {
    switch role {
    case .documentSigner: return "Document Signer"
    case .csca: return "Country Signing CA (CSCA)"
    case .cscaLink: return "CSCA Link Certificate"
    case .other(let raw): return raw
    }
}

private func certificateItems(_ cert: TrustChainCertificate) -> [(String, String)] {
    func date(_ d: Date?) -> String? {
        d.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .none) }
    }
    let expired: String? = cert.expired.map {
        // informational: validity is checked as at signing time, so this is normal for older documents
        $0 ? "Yes (normal for older documents)" : "No"
    }
    let pairs: [(String, String?)] = [
        ("Subject", cert.subject),
        ("Issuer", cert.issuer),
        ("Country", cert.country?.uppercased()),
        ("Valid From", date(cert.notBefore)),
        ("Valid Until", date(cert.notAfter)),
        ("Expired", expired),
        ("Key", cert.keyType),
        ("Signature Algorithm", cert.signatureAlgorithm),
        ("Serial Number", cert.serialNumber),
        ("Subject Key ID", cert.subjectKeyId),
        ("Authority Key ID", cert.authorityKeyId),
        ("SHA-256 Fingerprint", cert.fingerprintSha256),
        ("CA", cert.ca.map { $0 ? "Yes" : "No" }),
    ]
    return pairs.compactMap { key, value in
        guard let value, !value.isEmpty else { return nil }
        return (key, value)
    }
}

// Best-effort CN from an RFC 2253-style subject (e.g. "CN=Document Signer 1,O=Gov,C=FR").
func commonName(of subject: String?) -> String? {
    guard let subject else { return nil }
    for part in subject.split(separator: ",") {
        let trimmed = part.trimmingCharacters(in: .whitespaces)
        if trimmed.uppercased().hasPrefix("CN=") { return String(trimmed.dropFirst(3)) }
    }
    return subject
}

// For an imported file (or other untrusted source): the chip was authenticated when it was
// scanned, but a recorded result can be copied from another scan, so it can't be relied on here.
func unconfirmedChipAuthExplanation(_ method: String) -> (tone: SecurityTone, title: String, detail: String) {
    (.warning, "Original Chip Not Confirmed",
     "This document's chip was checked using \(method) when it was scanned, but that check can't be confirmed from an imported file. Scan the document directly to confirm it has the original chip.")
}

// The chip was asked to prove it holds the document's private key and couldn't. A genuine
// chip passes this check, so this is shown as a failure, not as "protection not available".
func failedChipAuthExplanation(_ method: String) -> (tone: SecurityTone, title: String, detail: String) {
    (.failure, "Chip Authentication Failed",
     "This document's chip failed \(method). The data may have been copied to a different chip: it cannot be confirmed that this is the original document.")
}

func chipAuthExplanation(_ status: ChipAuthStatus) -> (tone: SecurityTone, title: String, detail: String) {
    switch status {
    case .paceCam:
        return (.success, "Original Chip",
                "Confirmed using PACE-CAM. This chip is bound to the original document and cannot be duplicated.")
    case .chipAuthentication:
        return (.success, "Original Chip",
                "Confirmed using Chip Authentication (CA). This chip is bound to the original document and cannot be duplicated.")
    case .activeAuthentication:
        return (.success, "Original Chip",
                "Confirmed using Active Authentication (AA). This chip is bound to the original document and cannot be duplicated.")
    case .none:
        return (.warning, "Clone Protection Not Available",
                "This document does not support anti-cloning checks. It cannot be confirmed that the data was read from the original chip and has not been cloned.")
    case .other:
        return (.unknown, "Chip Status Unknown",
                "Chip authenticity could not be determined.")
    }
}

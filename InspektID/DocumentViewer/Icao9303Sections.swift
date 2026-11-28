//
//  Icao9303Sections.swift
//  InspektID
//

import GmrtdKit
import UIKit

enum Icao9303Sections {

    // MARK: - Summary (user-friendly)

    /// The chip authentication method the capturing reader recorded as successful, if any.
    /// Protocol outcome only: whether it counts is decided by `summary.chipAuthenticity`.
    static func performedChipAuthMethod(_ technicalRoot: JSON) -> String? {
        let session = technicalRoot["session"]
        if session["activeAuthResult"]["success"].bool == true { return "Active Authentication (AA)" }
        if session["paceCamResult"]["success"].bool == true { return "PACE-CAM" }
        if session["chipAuthResult"]["success"].bool == true { return "Chip Authentication (CA)" }
        return nil
    }

    /// The chip authentication method that was attempted and failed, when no method
    /// succeeded. A failure is a possible sign of a cloned chip, which is different
    /// from a document that has no anti-cloning protection at all.
    static func failedChipAuthMethod(_ technicalRoot: JSON) -> String? {
        guard performedChipAuthMethod(technicalRoot) == nil else { return nil }
        let session = technicalRoot["session"]
        if session["activeAuthResult"]["success"].bool == false { return "Active Authentication (AA)" }
        if session["paceCamResult"]["success"].bool == false { return "PACE-CAM" }
        if session["chipAuthResult"]["success"].bool == false { return "Chip Authentication (CA)" }
        return nil
    }

    /// - Parameter failedChipAuth: a chip authentication method that was attempted and
    ///   failed (see `failedChipAuthMethod`). Takes precedence over `unconfirmedChipAuth`.
    /// - Parameter unconfirmedChipAuth: for a document re-verified as untrusted, the chip
    ///   authentication method recorded when it was scanned (see `performedChipAuthMethod`).
    static func summaryFromDocumentSummary(_ summary: DocumentSummary, failedChipAuth: String? = nil, unconfirmedChipAuth: String? = nil) -> [PassportSection] {
        var sections: [PassportSection] = []

        // Security — one at-a-glance verdict, then a tappable row per check for detail.
        var checkRows: [PassportRow] = []
        var tones: [SecurityTone] = []
        if let passiveAuth = summary.passiveAuth {
            let (tone, title, _) = passiveAuthExplanation(passiveAuth, dataTrusted: summary.dataTrusted)
            tones.append(tone)
            checkRows.append(.init(kind: .status(
                title: title, tone: tone, emphasized: false,
                detail: .sections(title: "Passive Authentication",
                                  sections: passiveAuthSections(passiveAuth, dataTrusted: summary.dataTrusted))
            )))
        } else {
            let (tone, title, detail) = dataTrustedExplanation(summary.dataTrusted)
            tones.append(tone)
            checkRows.append(.init(kind: .status(
                title: title, tone: tone, emphasized: false,
                detail: .text(title: title, body: detail)
            )))
        }
        do {
            let (tone, title, detail) = if summary.chipAuthenticity == .none, let method = failedChipAuth {
                failedChipAuthExplanation(method)
            } else if summary.chipAuthenticity == .none, let method = unconfirmedChipAuth {
                unconfirmedChipAuthExplanation(method)
            } else {
                chipAuthExplanation(summary.chipAuthenticity)
            }
            tones.append(tone)
            checkRows.append(.init(kind: .status(
                title: title, tone: tone, emphasized: false,
                detail: .text(title: title, body: detail)
            )))
        }
        if !checkRows.isEmpty {
            let overall = tones.max(by: { $0.severityRank < $1.severityRank })!
            let heroRow = PassportRow(kind: .status(
                title: overallVerdictTitle(for: overall), tone: overall, emphasized: true, detail: nil
            ))
            sections.append(PassportSection(title: "Security", footer: nil, rows: [heroRow] + checkRows))
        }

        let attrs = summary.identityAttributes

        // Photo
        // Only the first image is shown; a document can hold more.
        if let imageBytes = attrs?.faceImages?.first?.data {
            sections.append(PassportSection(
                title: "Photo", footer: nil,
                rows: [.init(kind: .image(title: nil, image: UIImage(data: imageBytes) ?? UIImage()))]
            ))
        }

        // Displayed Signature
        // Only the first image is shown; a document can hold more.
        if let imageBytes = attrs?.signatureImages?.first?.data {
            sections.append(PassportSection(
                title: "Displayed Signature", footer: nil,
                rows: [.init(kind: .image(title: nil, image: UIImage(data: imageBytes) ?? UIImage()))]
            ))
        }

        // Document Images (front/rear) — present for ID cards, not passports.
        var documentImageRows: [PassportRow] = []
        if let imageBytes = attrs?.documentImageFront?.data {
            documentImageRows.append(.init(kind: .image(title: "Front", image: UIImage(data: imageBytes) ?? UIImage())))
        }
        if let imageBytes = attrs?.documentImageRear?.data {
            documentImageRows.append(.init(kind: .image(title: "Rear", image: UIImage(data: imageBytes) ?? UIImage())))
        }
        if !documentImageRows.isEmpty {
            sections.append(PassportSection(title: "Document Images", footer: nil, rows: documentImageRows))
        }

        // Identity
        var identityRows: [PassportRow] = []
        let primary = attrs?.name?.primary ?? ""
        let secondary = attrs?.name?.secondary ?? ""
        let name = [secondary, primary].filter { !$0.isEmpty }.joined(separator: " ")
        if !name.isEmpty { identityRows.append(.init(kind: .keyValue(key: "Name", value: name))) }
        if let others = attrs?.otherNames, !others.isEmpty {
            let joined = others.map { entry -> String in
                let p = entry.primary ?? ""
                let s = entry.secondary ?? ""
                return [s, p].filter { !$0.isEmpty }.joined(separator: " ")
            }.filter { !$0.isEmpty }.joined(separator: ", ")
            if !joined.isEmpty { identityRows.append(.init(kind: .keyValue(key: "Other Names", value: joined))) }
        }
        if let v = attrs?.nationality?.name ?? attrs?.nationality?.alpha3 {
            identityRows.append(.init(kind: .keyValue(key: "Nationality", value: v)))
        }
        if let v = attrs?.dateOfBirth { identityRows.append(.init(kind: .keyValue(key: "Date of Birth", value: formatDate(v)))) }
        if let age = attrs?.age {
            identityRows.append(.init(kind: .keyValue(key: "Age", value: "\(age)")))
        } else if let ages = attrs?.possibleAges, !ages.isEmpty {
            identityRows.append(.init(kind: .keyValue(key: "Age", value: ages.map(String.init).joined(separator: " or "))))
        }
        if let v = attrs?.sex { identityRows.append(.init(kind: .keyValue(key: "Sex", value: formatSex(v)))) }
        if let arr = attrs?.placeOfBirth, !arr.isEmpty {
            let joined = arr.joined(separator: ", ")
            if !joined.isEmpty { identityRows.append(.init(kind: .keyValue(key: "Place of Birth", value: joined))) }
        }
        // Singapore passports carry only a 2-digit birth year; gmrtd expands it from the NRIC
        // in the MRZ optional data, so say where the century came from.
        let identityFooter = attrs?.dateOfBirthSource == .dg1MrzSgNric
            ? "Year of birth from the NRIC in the passport's machine-readable zone."
            : nil
        if !identityRows.isEmpty { sections.append(PassportSection(title: "Identity", footer: identityFooter, rows: identityRows)) }

        // Personal Details
        var personalRows: [PassportRow] = []
        if let arr = attrs?.address, !arr.isEmpty {
            let joined = arr.joined(separator: ", ")
            if !joined.isEmpty { personalRows.append(.init(kind: .keyValue(key: "Address", value: joined))) }
        }
        if let v = attrs?.telephone { personalRows.append(.init(kind: .keyValue(key: "Telephone", value: v))) }
        if let v = attrs?.profession { personalRows.append(.init(kind: .keyValue(key: "Profession", value: v))) }
        if let v = attrs?.title { personalRows.append(.init(kind: .keyValue(key: "Title", value: v))) }
        if let v = attrs?.personalNumber { personalRows.append(.init(kind: .keyValue(key: "Personal Number", value: v))) }
        if !personalRows.isEmpty { sections.append(PassportSection(title: "Personal Details", footer: nil, rows: personalRows)) }

        // Document
        var documentRows: [PassportRow] = []
        if let v = attrs?.documentCode { documentRows.append(.init(kind: .keyValue(key: "Type", value: formatDocumentType(v)))) }
        if let v = attrs?.issuingState?.name ?? attrs?.issuingState?.alpha3 {
            documentRows.append(.init(kind: .keyValue(key: "Issuer", value: v)))
        }
        if let v = attrs?.documentNumber { documentRows.append(.init(kind: .keyValue(key: "Number", value: v))) }
        if let v = attrs?.dateOfExpiry { documentRows.append(.init(kind: .keyValue(key: "Expiry", value: formatDate(v)))) }
        // gmrtd evaluates this against today's date each time the summary is regenerated, so
        // history items reflect expiry as of viewing, not scanning. Kept out of the Security
        // verdict: an expired document is still authentic. nil (undeterminable) shows nothing.
        if attrs?.expired == true {
            documentRows.append(.init(kind: .status(title: "Expired", tone: .warning, emphasized: false, detail: nil)))
        }
        if let v = attrs?.issuingAuthority { documentRows.append(.init(kind: .keyValue(key: "Issuing Authority", value: v))) }
        if let v = attrs?.dateOfIssue { documentRows.append(.init(kind: .keyValue(key: "Date of Issue", value: formatDate(v)))) }
        if !documentRows.isEmpty { sections.append(PassportSection(title: "Document", footer: nil, rows: documentRows)) }

        // Other Details — issuer-discretionary MRZ fields gmrtd surfaces unresolved.
        var otherRows: [PassportRow] = []
        if let v = attrs?.mrzOptionalData { otherRows.append(.init(kind: .keyValue(key: "MRZ Optional Data", value: v))) }
        if let v = attrs?.mrzOptionalData2 { otherRows.append(.init(kind: .keyValue(key: "MRZ Optional Data 2", value: v))) }
        if !otherRows.isEmpty { sections.append(PassportSection(title: "Other Details", footer: nil, rows: otherRows)) }

        // Persons to Notify
        if let persons = attrs?.personsToNotify, !persons.isEmpty {
            for (i, person) in persons.enumerated() {
                var rows: [PassportRow] = []
                let primary = person.name?.primary ?? ""
                let secondary = person.name?.secondary ?? ""
                let name = [secondary, primary].filter { !$0.isEmpty }.joined(separator: " ")
                if !name.isEmpty { rows.append(.init(kind: .keyValue(key: "Name", value: name))) }
                if let v = person.telephone { rows.append(.init(kind: .keyValue(key: "Telephone", value: v))) }
                if let arr = person.address, !arr.isEmpty {
                    let joined = arr.joined(separator: ", ")
                    if !joined.isEmpty { rows.append(.init(kind: .keyValue(key: "Address", value: joined))) }
                }
                if let v = person.dateRecorded { rows.append(.init(kind: .keyValue(key: "Date Recorded", value: formatDate(v)))) }
                if !rows.isEmpty {
                    let title = persons.count > 1 ? "Person to Notify \(i + 1)" : "Person to Notify"
                    sections.append(PassportSection(title: title, footer: nil, rows: rows))
                }
            }
        }

        return sections
    }

    // MARK: - Technical (detailed)

    // Every parsed file (COM, SOD, DGn) carries its original on-chip bytes in `rawData`.
    // This builds a "Raw File Data" link row that pushes a hex/ASCII viewer over those bytes.
    private static func rawFileDataRow(_ fileJson: JSON, title: String) -> PassportRow? {
        guard let raw = fileJson["rawData"].data else { return nil }
        return .init(kind: .link(
            title: "Raw File Data",
            subtitle: "\(raw.count) bytes",
            detail: .hexDump(title: title, data: raw)
        ))
    }

    /// - Parameter summary: the document's summary. gmrtd no longer carries it in the
    ///   technical JSON (`session.summary`), so the Session section is built from it.
    static func technicalFromJson(_ root: JSON, summary: DocumentSummary? = nil) -> [PassportSection] {
        var sections: [PassportSection] = []

        let session = root["session"]
        let lds1 = root["document"]["mf"]["lds1"]

        // Session summary
        if let summary {
            // match the Summary tab: chip authentication recorded at scan time but not counted,
            // as the source is untrusted (e.g. imported), isn't the same as no clone protection
            let unconfirmed = summary.chipAuthenticity == .none
                && session["offline"]["trustedSource"].bool == false
                && performedChipAuthMethod(root) != nil
            var rows: [PassportRow] = [
                .init(kind: .keyValue(key: "Data Trusted",      value: dataTrustedStatusText(from: summary.dataTrusted))),
                .init(kind: .keyValue(key: "Chip Authenticity", value: unconfirmed
                    ? "⚠️ Original Chip Not Confirmed"
                    : chipAuthStatusText(summary.chipAuthenticity))),
            ]
            if let v = summary.ldsVersion     { rows.append(.init(kind: .keyValue(key: "LDS Version",     value: v))) }
            if let v = summary.unicodeVersion { rows.append(.init(kind: .keyValue(key: "Unicode Version", value: v))) }
            sections.append(PassportSection(title: "Session", footer: nil, rows: rows))
        }

        // Chip authentication evidence, as re-verified from the saved scan. Protocol outcome
        // only: whether it counts towards Chip Authenticity also depends on the source.
        do {
            var rows: [PassportRow] = []
            for (key, title) in [("activeAuthResult", "Active Authentication (AA)"),
                                 ("chipAuthResult", "Chip Authentication (CA)"),
                                 ("paceCamResult", "PACE-CAM")] {
                if let success = session[key]["success"].bool {
                    rows.append(.init(kind: .keyValue(key: title, value: success ? "✅ Succeeded" : "❌ Failed")))
                }
            }
            let offline = session["offline"]
            if let trusted = offline["trustedSource"].bool {
                rows.append(.init(kind: .keyValue(key: "Evidence Source",
                                                  value: trusted ? "Trusted (scanned by this app)" : "Untrusted (e.g. imported)")))
            }
            if offline["aaChallengeBound"].bool == true {
                rows.append(.init(kind: .keyValue(key: "AA Challenge Bound", value: "✅ Yes")))
            }
            if !rows.isEmpty {
                let footer = offline["trustedSource"].bool == false
                    ? "This document wasn't scanned by this app, so these results can't be confirmed and don't count towards Chip Authenticity."
                    : nil
                sections.append(PassportSection(title: "Chip Authentication", footer: footer, rows: rows))
            }
        }
        
        // EF.CardAccess and EF.CardSecurity aren't shown here yet.

        // COM
        if !lds1["com"].isNull {
            let com = lds1["com"]
            var rows: [PassportRow] = []
            if let v = com["ldsVersion"].string    { rows.append(.init(kind: .keyValue(key: "LDS Version",     value: v))) }
            if let v = com["unicodeVersion"].string { rows.append(.init(kind: .keyValue(key: "Unicode Version", value: v))) }
            if let row = rawFileDataRow(com, title: "COM — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "COM — File Directory", footer: nil, rows: rows)) }
        }

        // SOD
        if !lds1["sod"].isNull {
            let lso = lds1["sod"]["ldsSecurityObject"]
            var rows: [PassportRow] = []
            if let v = lso["version"].int                              { rows.append(.init(kind: .keyValue(key: "Version",        value: "\(v)"))) }
            if let v = lso["hashAlgorithm"]["algorithm"].string        { rows.append(.init(kind: .keyValue(key: "Hash Algorithm", value: formatOid(v) ))) }
            if let v = lso["ldsVersionInfo"]["ldsVersion"].string      { rows.append(.init(kind: .keyValue(key: "LDS Version",    value: v))) }
            if let v = lso["ldsVersionInfo"]["unicodeVersion"].string  { rows.append(.init(kind: .keyValue(key: "Unicode Version", value: v))) }
            if let hashes = lso["dataGroupHashValues"].array, !hashes.isEmpty {
                let hashRows: [PassportRow] = hashes.compactMap { entry in
                    guard let dgNum = entry["dataGroupNumber"].int,
                          let hash  = entry["dataGroupHashValue"].string else { return nil }
                    let hex = Data(base64Encoded: hash).map { $0.map { String(format: "%02X", $0) }.joined(separator: " ") } ?? hash
                    return PassportRow(kind: .monoKeyValue(key: "DG\(dgNum)", value: hex))
                }
                if !hashRows.isEmpty {
                    rows.append(.init(kind: .link(
                        title: "Data Group Hashes",
                        subtitle: "\(hashRows.count) hash\(hashRows.count == 1 ? "" : "es")",
                        detail: .sections(title: "Data Group Hashes", sections: [
                            PassportSection(title: nil, footer: nil, rows: hashRows)
                        ])
                    )))
                }
            }
            if let row = rawFileDataRow(lds1["sod"], title: "SOD — Raw Data") { rows.append(row) }
            sections.append(PassportSection(title: "SOD — Security Object Document", footer: nil, rows: rows))
        }

        // Data Groups present
        let dgCatalog: [(key: String, label: String)] = [
            ("dg1",  "DG1 — Machine Readable Zone (MRZ)"),
            ("dg2",  "DG2 — Facial biometric (photo)"),
            ("dg3",  "DG3 — Fingerprint biometric"),
            ("dg4",  "DG4 — Iris biometric"),
            ("dg5",  "DG5 — Displayed portrait"),
            ("dg7",  "DG7 — Displayed signature"),
            ("dg11", "DG11 — Additional personal details"),
            ("dg12", "DG12 — Additional document details"),
            ("dg13", "DG13 — Optional details"),
            ("dg14", "DG14 — Security options"),
            ("dg15", "DG15 — Active Authentication public key"),
            ("dg16", "DG16 — Persons to notify"),
        ]
        let presentDGs = dgCatalog.filter { !lds1[$0.key].isNull }
        if !presentDGs.isEmpty {
            let rows = presentDGs.map { PassportRow(kind: .keyValue(key: $0.key.uppercased(), value: $0.label.components(separatedBy: " — ").last ?? "")) }
            sections.append(PassportSection(title: "Data Groups", footer: nil, rows: rows))
        }

        // DG1
        if !lds1["dg1"].isNull {
            let mrz = lds1["dg1"]["mrz"]
            var rows: [PassportRow] = []
            if let v = mrz["documentCode"].string            { rows.append(.init(kind: .keyValue(key: "Document Code",   value: v))) }
            if let v = mrz["issuingState"].string            { rows.append(.init(kind: .keyValue(key: "Issuing State",   value: v))) }
            if let v = mrz["nameOfHolder"]["primary"].string { rows.append(.init(kind: .keyValue(key: "Name (Primary)",  value: v))) }
            if let v = mrz["nameOfHolder"]["secondary"].string { rows.append(.init(kind: .keyValue(key: "Name (Secondary)", value: v))) }
            if let v = mrz["documentNumber"].string          { rows.append(.init(kind: .keyValue(key: "Document Number", value: v))) }
            if let v = mrz["nationality"].string             { rows.append(.init(kind: .keyValue(key: "Nationality",     value: v))) }
            if let v = mrz["dateOfBirth"].string             { rows.append(.init(kind: .keyValue(key: "Date of Birth",   value: formatDate(v)))) }
            if let v = mrz["sex"].string                     { rows.append(.init(kind: .keyValue(key: "Sex",             value: formatSex(v)))) }
            if let v = mrz["dateOfExpiry"].string            { rows.append(.init(kind: .keyValue(key: "Date of Expiry",  value: formatDate(v)))) }
            if let v = mrz["optionalData"].string            { rows.append(.init(kind: .keyValue(key: "Optional Data",   value: v))) }
            if let v = mrz["optionalData2"].string           { rows.append(.init(kind: .keyValue(key: "Optional Data 2", value: v))) }
            if let v = lds1["dg1"]["rawMrz"].string          { rows.append(.init(kind: .longText(title: "Raw MRZ",       text: v))) }
            if let row = rawFileDataRow(lds1["dg1"], title: "DG1 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG1 — MRZ", footer: nil, rows: rows)) }
        }

        // DG2
        if !lds1["dg2"].isNull {
            var rows: [PassportRow] = []
            // Only the first image is shown; a document can hold more.
            if let imageBytes = lds1["dg2"]["images"][0]["image"].data {
                rows.append(.init(kind: .image(title: nil, image: UIImage(data: imageBytes) ?? UIImage())))
            }
            if let row = rawFileDataRow(lds1["dg2"], title: "DG2 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG2 — Photo", footer: nil, rows: rows)) }
        }

        // DG7
        if !lds1["dg7"].isNull {
            var rows: [PassportRow] = []
            // Only the first image is shown; a document can hold more.
            if let imageBytes = lds1["dg7"]["images"][0]["image"].data {
                rows.append(.init(kind: .image(title: nil, image: UIImage(data: imageBytes) ?? UIImage())))
            }
            if let row = rawFileDataRow(lds1["dg7"], title: "DG7 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG7 — Displayed Signature", footer: nil, rows: rows)) }
        }

        // DG11
        if !lds1["dg11"].isNull {
            let pd = lds1["dg11"]["personDetails"]
            var rows: [PassportRow] = []
            if let v = pd["nameOfHolder"]["primary"].string   { rows.append(.init(kind: .keyValue(key: "Name (Primary)",    value: v))) }
            if let v = pd["nameOfHolder"]["secondary"].string { rows.append(.init(kind: .keyValue(key: "Name (Secondary)",  value: v))) }
            if let others = pd["otherNames"].array, !others.isEmpty {
                let joined = others.map { entry -> String in
                    let p = entry["primary"].string ?? ""
                    let s = entry["secondary"].string ?? ""
                    return [s, p].filter { !$0.isEmpty }.joined(separator: " ")
                }.filter { !$0.isEmpty }.joined(separator: ", ")
                if !joined.isEmpty { rows.append(.init(kind: .keyValue(key: "Other Names", value: joined))) }
            }
            if let v = pd["personalNumber"].string            { rows.append(.init(kind: .keyValue(key: "Personal Number",   value: v))) }
            if let v = pd["fullDateOfBirth"].string           { rows.append(.init(kind: .keyValue(key: "Date of Birth",     value: formatDate(v)))) }
            if let arr = pd["placeOfBirth"].array             { rows.append(.init(kind: .keyValue(key: "Place of Birth",    value: arr.map { $0.string ?? "" }.joined(separator: ", ")))) }
            if let arr = pd["address"].array                  { rows.append(.init(kind: .keyValue(key: "Address",           value: arr.map { $0.string ?? "" }.joined(separator: ", ")))) }
            if let v = pd["telephone"].string                 { rows.append(.init(kind: .keyValue(key: "Telephone",         value: v))) }
            if let v = pd["profession"].string                { rows.append(.init(kind: .keyValue(key: "Profession",        value: v))) }
            if let v = pd["title"].string                     { rows.append(.init(kind: .keyValue(key: "Title",             value: v))) }
            if let v = pd["personalSummary"].string           { rows.append(.init(kind: .keyValue(key: "Personal Summary",  value: v))) }
            if let v = pd["proofOfCitizenship"].data          { rows.append(.init(kind: .image(title: "Proof of Citizenship", image: UIImage(data: v) ?? UIImage()))) }
            if let arr = pd["otherTravelDocuments"].array     { rows.append(.init(kind: .keyValue(key: "Other Travel Documents", value: arr.map { $0.string ?? "" }.joined(separator: ", ")))) }
            if let v = pd["custodyInformation"].string        { rows.append(.init(kind: .keyValue(key: "Custody Information", value: v))) }
            if let row = rawFileDataRow(lds1["dg11"], title: "DG11 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG11 — Additional Personal Details", footer: nil, rows: rows)) }
        }

        // DG12
        if !lds1["dg12"].isNull {
            let det = lds1["dg12"]["documentDetails"]
            var rows: [PassportRow] = []
            if let v = det["issuingAuthority"].string            { rows.append(.init(kind: .keyValue(key: "Issuing Authority",           value: v))) }
            if let v = det["dateOfIssue"].string                 { rows.append(.init(kind: .keyValue(key: "Date of Issue",              value: formatDate(v)))) }
            if let v = det["endorsementsAndObservations"].string { rows.append(.init(kind: .keyValue(key: "Endorsements & Observations", value: v))) }
            if let v = det["taxExitRequirements"].string         { rows.append(.init(kind: .keyValue(key: "Tax Exit Requirements",       value: v))) }
            if let v = det["persoDateTime"].string               { rows.append(.init(kind: .keyValue(key: "Perso Date/Time",            value: v))) }
            if let v = det["persoSystemSerialNumber"].string     { rows.append(.init(kind: .keyValue(key: "Perso System Serial",        value: v))) }
            if let row = rawFileDataRow(lds1["dg12"], title: "DG12 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG12 — Additional Document Details", footer: nil, rows: rows)) }
        }

        // DG13
        if !lds1["dg13"].isNull {
            var rows: [PassportRow] = []
            if let bytes = lds1["dg13"]["content"].data {
                rows.append(.init(kind: .link(
                    title: "Content",
                    subtitle: "\(bytes.count) bytes",
                    detail: .hexDump(title: "DG13 Content", data: bytes)
                )))
            }
            if let row = rawFileDataRow(lds1["dg13"], title: "DG13 — Raw Data") { rows.append(row) }
            sections.append(PassportSection(title: "DG13 — Optional Details", footer: nil, rows: rows))
        }

        // DG14
        if !lds1["dg14"].isNull {
            let secInfos = lds1["dg14"]["securityInfos"]
            typealias DetailFn = ([JSON]) -> [PassportSection]
            let arrayFields: [(key: String, label: String, detail: DetailFn?)] = [
                ("paceInfos",            "PACE Infos",                 dg14PaceInfoSections),
                ("paceDomainParamInfos", "PACE Domain Param Infos",    nil),
                ("activeAuthInfos",      "Active Auth Infos",          nil),
                ("chipAuthInfos",        "Chip Auth Infos",            dg14ChipAuthInfoSections),
                ("chipAuthPubKeyInfos",  "Chip Auth Public Key Infos", dg14ChipAuthPubKeyInfoSections),
                ("termAuthInfos",        "Terminal Auth Infos",        dg14TermAuthInfoSections),
                ("efDirInfos",           "EF.DIR Infos",               nil),
                ("unhandledInfos",       "⚠️ Unhandled Infos",         dg14UnhandledInfoSections),
            ]
            var rows: [PassportRow] = []
            for field in arrayFields {
                guard let arr = secInfos[field.key].array, !arr.isEmpty else { continue }
                let count = arr.count
                let subtitle = "\(count) item\(count == 1 ? "" : "s")"
                if let detailFn = field.detail {
                    rows.append(.init(kind: .link(
                        title: field.label, subtitle: subtitle,
                        detail: .sections(title: field.label, sections: detailFn(arr))
                    )))
                } else {
                    rows.append(.init(kind: .keyValue(key: field.label, value: subtitle)))
                }
            }
            if let row = rawFileDataRow(lds1["dg14"], title: "DG14 — Raw Data") { rows.append(row) }
            sections.append(PassportSection(title: "DG14 — Security Options", footer: nil, rows: rows))
        }

        // DG15
        if !lds1["dg15"].isNull {
            var rows: [PassportRow] = []
            if let bytes = lds1["dg15"]["subjectPublicKeyInfoBytes"].data {
                rows.append(.init(kind: .link(
                    title: "Subject Public Key Info",
                    subtitle: "\(bytes.count) bytes",
                    detail: .hexDump(title: "Subject Public Key Info", data: bytes)
                )))
            }
            if let row = rawFileDataRow(lds1["dg15"], title: "DG15 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG15 — Active Authentication Public Key", footer: nil, rows: rows)) }
        }

        // DG16
        if !lds1["dg16"].isNull {
            let persons = lds1["dg16"]["personsToNotify"].array ?? []
            var rows: [PassportRow] = []
            for (i, person) in persons.enumerated() {
                var personRows: [PassportRow] = []
                if let v = person["dateRecorded"].string { personRows.append(.init(kind: .keyValue(key: "Date Recorded", value: formatDate(v)))) }
                let primary = person["name"]["primary"].string ?? ""
                let secondary = person["name"]["secondary"].string ?? ""
                let name = [secondary, primary].filter { !$0.isEmpty }.joined(separator: " ")
                if !name.isEmpty { personRows.append(.init(kind: .keyValue(key: "Name", value: name))) }
                if let v = person["telephone"].string { personRows.append(.init(kind: .keyValue(key: "Telephone", value: v))) }
                if let arr = person["address"].array, !arr.isEmpty {
                    let joined = arr.map { $0.string ?? "" }.joined(separator: ", ")
                    if !joined.isEmpty { personRows.append(.init(kind: .keyValue(key: "Address", value: joined))) }
                }
                rows.append(.init(kind: .link(
                    title: name.isEmpty ? "Person \(i + 1)" : name,
                    subtitle: persons.count > 1 ? "Person \(i + 1)" : "View details",
                    detail: .sections(title: "Person to Notify", sections: [
                        PassportSection(title: nil, footer: nil, rows: personRows)
                    ])
                )))
            }
            if let row = rawFileDataRow(lds1["dg16"], title: "DG16 — Raw Data") { rows.append(row) }
            if !rows.isEmpty { sections.append(PassportSection(title: "DG16 — Persons to Notify", footer: nil, rows: rows)) }
        }

        return sections
    }
}

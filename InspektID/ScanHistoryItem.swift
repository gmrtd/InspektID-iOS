//
//  ScanHistoryItem.swift
//  InspektID
//

import Foundation
import GmrtdKit

struct ScanHistoryItem: Codable, Identifiable {
    let id: UUID
    let scannedAt: Date

    // The verifiable document — CBOR is the sole source of truth for the detail view,
    // which regenerates its JSON live from this on every open.
    let cborData: Data?

    // The Active Authentication challenge used for this read, if any — see
    // ChipData.aaChallenge / DocumentJsonRegenerator.regenerate.
    let aaChallenge: Data?

    // Derived display fields — extracted once at save time from the document's summary
    // JSON, for efficient list rendering without needing to touch the CBOR.
    let displayName: String
    let documentNumber: String
    let issuingState: String
    let isSample: Bool
    let isImported: Bool

    init(id: UUID, scannedAt: Date, cborData: Data?, aaChallenge: Data? = nil,
         displayName: String, documentNumber: String, issuingState: String,
         isSample: Bool = false, isImported: Bool = false) {
        self.id = id
        self.scannedAt = scannedAt
        self.cborData = cborData
        self.aaChallenge = aaChallenge
        self.displayName = displayName
        self.documentNumber = documentNumber
        self.issuingState = issuingState
        self.isSample = isSample
        self.isImported = isImported
    }

    // Custom decoding so history saved before `isSample`/`aaChallenge`/`isImported` existed
    // doesn't fail to load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        scannedAt = try c.decode(Date.self, forKey: .scannedAt)
        cborData = try c.decodeIfPresent(Data.self, forKey: .cborData)
        aaChallenge = try c.decodeIfPresent(Data.self, forKey: .aaChallenge)
        displayName = try c.decode(String.self, forKey: .displayName)
        documentNumber = try c.decode(String.self, forKey: .documentNumber)
        issuingState = try c.decode(String.self, forKey: .issuingState)
        isSample = try c.decodeIfPresent(Bool.self, forKey: .isSample) ?? false
        isImported = try c.decodeIfPresent(Bool.self, forKey: .isImported) ?? false
    }
}

extension ScanHistoryItem {
    static func make(from chip: ChipData) -> ScanHistoryItem {
        let attrs = chip.summary?.identityAttributes

        let primary   = attrs?.name?.primary ?? ""
        let secondary = attrs?.name?.secondary ?? ""
        let name: String
        if primary.isEmpty && secondary.isEmpty {
            name = "Unknown"
        } else if secondary.isEmpty {
            name = primary
        } else {
            name = "\(primary) / \(secondary)"
        }

        let issuingState = attrs?.issuingState?.alpha3 ?? attrs?.issuingState?.name ?? ""

        return ScanHistoryItem(
            id: UUID(),
            scannedAt: Date(),
            cborData: chip.cborData,
            aaChallenge: chip.aaChallenge,
            displayName: name,
            documentNumber: attrs?.documentNumber ?? "",
            issuingState: issuingState,
            isSample: chip.isSample,
            isImported: chip.isImported
        )
    }
}

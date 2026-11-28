//
//  ChipData.swift
//  InspektID
//

import Foundation
import GmrtdKit

struct ChipData {
    let cborData: Data?

    // The document's summary, generated once right after the document was read
    // (or the sample document loaded). Used to derive the display fields saved to
    // history — it is never itself persisted, and is nil when a ChipData is
    // reconstructed from history purely for viewing (CBOR is the source of truth then).
    let summary: DocumentSummary?

    // The Active Authentication challenge used for this read, if any — passed back
    // into DocumentJsonRegenerator.regenerate so re-verification binds to the same
    // nonce rather than accepting any AA evidence regardless of session.
    var aaChallenge: Data? = nil

    var isSample: Bool = false

    // Whether this document was brought in via file import rather than a live NFC
    // read — see AppCoordinator.importDocument.
    var isImported: Bool = false
}

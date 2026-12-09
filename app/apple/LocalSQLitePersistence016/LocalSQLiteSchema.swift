import Foundation

// Storage schema only. Canonical game/head decoding and Keychain witnesses belong to S2.
enum LocalSQLiteSchema {
    static let applicationID: Int64 = 0x47414652 // GAFR
    static let version: Int64 = 1
    static let headLimit = 1_048_576
    static let blobLimit = 33_554_432
    static let definitions: [String: String] = [
        "store_meta": """
        CREATE TABLE store_meta (
          singleton INTEGER PRIMARY KEY CHECK(singleton=1),
          account_key TEXT NOT NULL CHECK(length(account_key)=64 AND account_key NOT GLOB '*[^0-9a-f]*'),
          genesis_id TEXT NOT NULL CHECK(length(genesis_id)=36),
          import_revision INTEGER CHECK(import_revision>=1 AND import_revision<=9007199254740991),
          import_hash TEXT CHECK(import_hash IS NULL OR (length(import_hash)=64 AND import_hash NOT GLOB '*[^0-9a-f]*')),
          migration_complete INTEGER NOT NULL CHECK(migration_complete IN (0,1)),
          CHECK((import_revision IS NULL)=(import_hash IS NULL))
        ) STRICT
        """,
        "account_heads": """
        CREATE TABLE account_heads (
          role TEXT PRIMARY KEY CHECK(role IN ('current','predecessor')),
          store_id INTEGER NOT NULL DEFAULT 1 REFERENCES store_meta(singleton),
          revision INTEGER NOT NULL CHECK(revision>=1 AND revision<=9007199254740991),
          hash TEXT NOT NULL CHECK(length(hash)=64 AND hash NOT GLOB '*[^0-9a-f]*'),
          canonical BLOB NOT NULL CHECK(length(canonical)>0 AND length(canonical)<=1048576)
        ) STRICT
        """,
        "career_blobs": """
        CREATE TABLE career_blobs (
          blob_key TEXT PRIMARY KEY CHECK(length(blob_key)>0 AND length(blob_key)<=160 AND blob_key NOT GLOB '*[^a-z0-9-]*'),
          store_id INTEGER NOT NULL DEFAULT 1 REFERENCES store_meta(singleton),
          hash TEXT NOT NULL CHECK(length(hash)=64 AND hash NOT GLOB '*[^0-9a-f]*'),
          canonical BLOB NOT NULL CHECK(length(canonical)>0 AND length(canonical)<=33554432)
        ) STRICT
        """
    ]
}

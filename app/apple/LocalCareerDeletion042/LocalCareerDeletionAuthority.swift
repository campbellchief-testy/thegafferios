import Foundation

/// Fixed state owned privately by the actual game authority; short accesses do not span authorization callbacks.
internal final class LocalCareerDeletionAttemptState {
    var value:SQLitePreparedDeletion?
}

/// Typed deletion algorithm invoked only by the actual game authority under its existing operation lock.
/// It owns no Store, lock or hidden attempt cache of its own.
internal enum LocalCareerDeletionAuthority {
    static func delete(store:LocalSQLiteGameStore,attempt:LocalCareerDeletionAttemptState,careerID:String,expectedAccountRevision:Int64,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        try authorize()
        _=try LocalCareerDeletion.Receipt(careerID:careerID,expectedRevision:expectedAccountRevision,cleanupPending:true)
        if let original=attempt.value {
            guard original.receipt.careerID == careerID,original.receipt.expectedRevision == expectedAccountRevision else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
            return try execute(original,store:store,attempt:attempt,authorize:authorize)
        }
        let capture=try store.captureCurrent()
        if let receipt=capture.retiredCareers[careerID] {
            guard receipt.expectedRevision == expectedAccountRevision else{throw LocalCareerDeletion.Failure.conflict}
            if !receipt.cleanupPending{return try store.readCompletedDeletion(capture:capture,careerID:careerID,expectedRevision:expectedAccountRevision,authorize:authorize)}
            guard capture.pendingCleanup == careerID else{throw LocalCareerDeletion.Failure.invalidEvidence}
            return try execute(store.preflightPendingDeletion(capture:capture),store:store,attempt:attempt,authorize:authorize)
        }
        guard capture.account.revision == expectedAccountRevision else{throw LocalStoreFailure.staleRevision}
        return try execute(store.preflightDeletion(capture:capture,careerID:careerID),store:store,attempt:attempt,authorize:authorize)
    }
    /// No new target, expected revision, source reference or replacement intent is accepted.
    static func finishPending(store:LocalSQLiteGameStore,attempt:LocalCareerDeletionAttemptState,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        try authorize()
        if let original=attempt.value{return try execute(original,store:store,attempt:attempt,authorize:authorize)}
        let capture=try store.captureCurrent()
        return try execute(store.preflightPendingDeletion(capture:capture),store:store,attempt:attempt,authorize:authorize)
    }
    static func pendingCleanup(store:LocalSQLiteGameStore,authorize:()throws->Void)throws->LocalCareerDeletion.Receipt? {
        try authorize()
        let capture=try store.captureCurrent(),receipt=capture.pendingCleanup.flatMap{capture.retiredCareers[$0]}
        try authorize();try store.requireCurrent(capture);return receipt
    }
    private static func execute(_ prepared:SQLitePreparedDeletion,store:LocalSQLiteGameStore,attempt:LocalCareerDeletionAttemptState,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        // The actual game owner's PRIVATE state is retained before any possible mutation and across failures.
        attempt.value=prepared
        try store.beginDeletion(prepared,authorize:authorize)
        let completed=try store.finishDeletion(prepared,authorize:authorize)
        guard !completed.receipt.cleanupPending,completed.receipt.operationID == prepared.receipt.operationID else{throw LocalCareerDeletion.Failure.invalidEvidence}
        attempt.value=nil;return completed
    }
}

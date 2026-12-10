import Foundation

/// Unselected backend-local uncertainty evidence; callers must not clear it on arbitrary successful reads.
enum SQLiteUncertainAttempt {
    case opening(SQLiteOpeningWitness)
    case mutation(source:SQLiteStoreCapture,command:LocalPendingCommand,result:LocalCareerRecord,reference:LocalCareerReference)
    case load(source:SQLiteStoreCapture,target:LocalCareerReference)
    func proves(_ observed:SQLiteStoreCapture) -> Bool {
        switch self {
        case .opening(let witness):return witness.matches(observed)
        case let .load(source,target):
            if observed.sameHead(as:source){return true}
            guard observed.sameNamedState(as:source),observed.sameNamespace(as:source),observed.account.revision==source.account.revision+1,observed.account.pending==nil,observed.account.balance==source.account.balance-1,observed.account.careers==source.account.careers,observed.account.currentCareerID==target.careerID,observed.currentReference==target else{return false}
            let row=LocalJSONValue.object(["id":.string("load-\(observed.account.revision)"),"revision":.integer(observed.account.revision),"kind":.string("load"),"career_id":.string(target.careerID),"delta":.integer(-1),"balance":.integer(source.account.balance-1)])
            return observed.account.ledger==source.account.ledger+[row]
        case let .mutation(source,command,result,reference):
            guard observed.sameNamespace(as:source) else{return false}
            if observed.sameHead(as:source){return observed.account.pending==nil || (observed.account.pending==command && (observed.stagedRecord==nil || observed.stagedRecord==result))}
            guard observed.sameRetirementState(as:source),observed.account.balance==source.account.balance,observed.account.ledger==source.account.ledger else{return false}
            if observed.account.revision==command.reservedRevision{return observed.sameNamedState(as:source) && observed.account.pending==command && observed.account.careers==source.account.careers && observed.account.currentCareerID==source.account.currentCareerID && (observed.stagedRecord==nil || observed.stagedRecord==result)}
            guard observed.account.revision==command.reservedRevision+1,observed.account.pending==nil,observed.currentReference==reference,observed.currentRecord==result,observed.account.currentCareerID==command.careerID else{return false}
            if LocalBackendOperationCodec.isBackend(command.input) {
                guard let descriptor=try? LocalBackendOperationCodec.descriptor(command.input)else{return false}
                if case let .manualSave(name,savedAt)=descriptor.request {
                    guard let expected=try? LocalNamedManualSaves.replacing(source.manualSlots,name:name,savedAt:savedAt,reference:reference),observed.headSchemaVersion == max(source.headSchemaVersion,2),observed.manualSlots == expected else{return false}
                }else if !observed.sameNamedState(as:source){return false}
            }else if !observed.sameNamedState(as:source){return false}
            return observed.account.careers==(source.account.careers.filter{$0.careerID != command.careerID}+[reference]).sorted{$0.careerID<$1.careerID}
        }
    }
}
enum SQLiteStoreFaultPoint:String,CaseIterable {
    case afterClaimAdd,beforeGenesisCommit,genesisWriteArmed,afterGenesisCommit
    case beforeHeadTransaction,headWriteArmed,afterHeadCommit,beforeWitnessUpdate,afterWitnessUpdate
    case beforeCandidateTransaction,candidateWriteArmed,afterCandidateCommit
    case beforeRecoveryMainSync,afterRecoveryMainSync,afterRecoveryDirectorySync
}

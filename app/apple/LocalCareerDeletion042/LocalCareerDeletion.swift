import Foundation

internal enum LocalCareerDeletion {
    enum Failure:Error {case conflict,cleanupPending,unresolvedAttempt,invalidEvidence}
    struct Receipt:Equatable {
        let careerID:String,operationID:String
        let expectedRevision:Int64,removedRevision:Int64,cleanupRevision:Int64
        let cleanupPending:Bool
        init(careerID:String,expectedRevision:Int64,cleanupPending:Bool)throws {
            guard LocalStoreCodec.isID(careerID),expectedRevision>=1,expectedRevision<=LocalStoreCodec.maximumRevision-2 else{throw LocalStoreFailure.invalidInput}
            self.careerID=careerID;self.expectedRevision=expectedRevision;removedRevision=expectedRevision+1;cleanupRevision=expectedRevision+2;self.cleanupPending=cleanupPending
            operationID="delete-career-\(careerID)-\(expectedRevision+1)"
        }
        var json:LocalJSONValue {.object(["career_id":.string(careerID),"operation_id":.string(operationID),"expected_revision":.integer(expectedRevision),"removed_revision":.integer(removedRevision),"cleanup_revision":.integer(cleanupRevision),"cleanup_pending":.bool(cleanupPending)])}
        init(json:LocalJSONValue)throws {
            let d=try LocalStoreCodec.object(json,keys:["career_id","operation_id","expected_revision","removed_revision","cleanup_revision","cleanup_pending"])
            guard case let .bool(pending)?=d["cleanup_pending"]else{throw LocalStoreFailure.corrupt}
            try self.init(careerID:LocalStoreCodec.string(d,"career_id"),expectedRevision:LocalStoreCodec.integer(d,"expected_revision",minimum:1),cleanupPending:pending)
            guard d["operation_id"] == .string(operationID),d["removed_revision"] == .integer(removedRevision),d["cleanup_revision"] == .integer(cleanupRevision)else{throw LocalStoreFailure.corrupt}
        }
        func completed()throws->Receipt{try Receipt(careerID:careerID,expectedRevision:expectedRevision,cleanupPending:false)}
    }
    struct Result {
        let receipt:Receipt
        let observedAccountRevision:Int64
        let alreadyCompleted:Bool
        // A completed reply is emitted only after actual witnessed purge verification, not logical removal alone.
    }
}

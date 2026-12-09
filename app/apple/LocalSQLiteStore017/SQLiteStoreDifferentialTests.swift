import Foundation

/// Separate-file read-only consumer: no private proof initializer/factory access is needed.
func consumeSQLiteProofs(_ capture:SQLiteStoreCapture,_ witness:SQLiteOpeningWitness,_ commit:SQLitePreparedCommit,_ load:SQLitePreparedLoad) throws -> Bool {
    _ = capture.account.balance;_ = capture.currentRecord;_ = capture.draftScope
    _ = commit.command;_ = commit.result;_ = commit.proofSource;_ = try commit.expectedReference();_ = load.requestedCareerID
    return witness.matches(capture) && capture.sameHead(as:capture)
}

enum SQLiteStoreDifferentialTests {
    static func compare(_ legacy:LocalGameStore,_ sql:LocalSQLiteGameStore,fileRoot:URL,claimsA:S2Claims,claimsB:S2Claims,label:String) throws {
        let a=try legacy.captureCurrent(),b=try sql.captureCurrent()
        try S2Tests.check(a.account.revision==b.account.revision && a.account.balance==b.account.balance && a.account.careers==b.account.careers && a.account.currentCareerID==b.account.currentCareerID && a.account.pending==b.account.pending && a.account.ledger==b.account.ledger,label+" logical snapshot")
        try S2Tests.check(a.currentRecord==b.currentRecord && a.stagedRecord==b.stagedRecord && a.currentReference==b.currentReference && a.draftScope==b.draftScope,label+" records/ref/draftScope exact")
        try S2Tests.check(claimsA.load(accountKey:S2Tests.account)==claimsB.load(accountKey:S2Tests.account),label+" claim exact")
        let db=try LocalSQLiteConnection(atTrustedURL:sql.databaseURL,creationPolicy:.readOnlyExisting,protection:.temporaryTestPOSIX);defer{try? db.close()}
        try db.withReadTransaction {
            for (role,name) in [(SQLiteHeadRole.current,"account"),(.predecessor,"predecessor")] {
                let url=fileRoot.appendingPathComponent(S2Tests.account).appendingPathComponent(name+".json")
                let bytes=FileManager.default.fileExists(atPath:url.path) ? try Data(contentsOf:url) : nil
                let row=try db.head(role)
                try S2Tests.check(bytes==row?.canonical,label+" exact canonical "+name)
                if let row {try S2Tests.check(row.hash==GameDataBundle.hash(row.canonical),label+" stored head hash")}
            }
            for ref in b.account.careers {
                let bytes=try Data(contentsOf:fileRoot.appendingPathComponent(S2Tests.account).appendingPathComponent(ref.blobKey+".json"))
                let row=try db.career(ref.blobKey)
                try S2Tests.check(row?.canonical==bytes && row?.hash==ref.blobHash,label+" immutable referenced candidate bytes/hash/key")
            }
            if let command=b.account.pending {
                let url=fileRoot.appendingPathComponent(S2Tests.account).appendingPathComponent(command.candidateKey+".json")
                let bytes=FileManager.default.fileExists(atPath:url.path) ? try Data(contentsOf:url) : nil
                try S2Tests.check(db.career(command.candidateKey)?.canonical==bytes,label+" actual pending candidate presence/bytes")
            }
        }
    }
    static func trace(bundle:GameDataBundle) throws {
        print("STEP exact file/SQLite differential trace with actual generated world");fflush(stdout)
        let root=try S2Tests.directory();defer{try? FileManager.default.removeItem(at:root)}
        let fa=try S2Tests.subdirectory(root,"file"),sb=try S2Tests.subdirectory(root,"sqlite"),ca=try S2Claims(directory:S2Tests.subdirectory(root,"claims-a")),cb=try S2Claims(directory:S2Tests.subdirectory(root,"claims-b"))
        let genesis="10000000-0000-4000-8000-000000000001",initial=try LocalAccountClaim(accountKey:S2Tests.account,genesisID:genesis,phase:.initializing,revision:0,headHash:nil)
        try ca.addInitializing(initial);try cb.addInitializing(initial)
        let file=try LocalGameStore(root:fa,accountKey:S2Tests.account,claims:ca),sql=try LocalSQLiteGameStore(root:sb,accountKey:S2Tests.account,claims:cb,protection:.temporaryTestPOSIX)
        var witness:SQLiteOpeningWitness?;_ = try file.openAccount();_ = try sql.openAccount(recordOpening:{witness=$0})
        func equal(_ label:String) throws {try compare(file,sql,fileRoot:fa,claimsA:ca,claimsB:cb,label:label)}
        try equal("genesis")
        let world=try LocalWorldFactory(bundle:bundle).create(baseSeed:12345,humanClubName:"S2 Differential FC"),first=try LocalCareerRecord(careerID:S2Tests.career,name:"Actual generated S2 career",world:world)
        var latest=first
        func commit(_ action:LocalStoredAction,_ input:LocalJSONValue,_ result:LocalCareerRecord) throws {
            let ac=try file.captureCurrent(),bc=try sql.captureCurrent()
            let ap=try file.preflight(capture:ac,action:action,careerID:result.careerID,input:input,result:result),bp=try sql.preflight(capture:bc,action:action,careerID:result.careerID,input:input,result:result)
            try S2Tests.check(ap.command==bp.command,"original command/digest source identical")
            _ = try file.reservePrepared(ap,authorize:{});_ = try sql.reservePrepared(bp,authorize:{});try equal(action.rawValue+" reserved")
            try file.stagePrepared(ap,authorize:{});try sql.stagePrepared(bp,authorize:{});try equal(action.rawValue+" staged")
            // Identical immutable repeat is allowed; no candidate replacement.
            try file.stagePrepared(ap,authorize:{});try sql.stagePrepared(bp,authorize:{})
            _ = try file.finish(ap.command);_ = try sql.finish(bp.command);try equal(action.rawValue+" finished")
            try S2Tests.reject(.staleRevision,{_ = try sql.finish(bp.command)},"duplicate finish")
            latest=result
        }
        let creation=LocalGameAction.create(name:first.name,club:"S2 Differential FC",country:"England")
        try commit(.createCareer,creation.parameters(seed:12345,offerKeys:[]),first)
        let secondID="20000000-0000-4000-8000-000000000002",second=try LocalCareerRecord(careerID:secondID,name:"Second actual-world career",world:world)
        try commit(.createCareer,LocalGameAction.create(name:second.name,club:"S2 Differential FC",country:"England").parameters(seed:12345,offerKeys:[]),second)
        let ac=try file.captureCurrent(),bc=try sql.captureCurrent(),load=try sql.preflightLoad(capture:bc,careerID:first.careerID)
        _ = try file.loadPrepared(file.preflightLoad(capture:ac,careerID:first.careerID),authorize:{});_ = try sql.loadPrepared(load,authorize:{});latest=first;try equal("paid Load499")
        try S2Tests.reject(.staleRevision,{_ = try sql.loadPrepared(load,authorize:{})},"same Load cannot charge again")
        var selectedWorld=world,selectionValue=try LocalSeasonSelection.selection(world:&selectedWorld,clubKey:Int(world.state["human_club_key"]!.integer!)),fields=selectionValue.object!
        if fields["individual_tactics"] == .array([]){fields["individual_tactics"] = .object([:])};fields["planned_substitutions"] = fields["planned_substitutions"] ?? .array([]);selectionValue = .object(fields)
        let selection=try LocalGameAction.selection(selectionValue)
        let actions:[LocalGameAction]=[.play(selection:selection,mode:.full),.playNext(fixtureIndex:-3,selection:selection,mode:.keyActions),.weekly,.acknowledgeWeekly,.renew(playerKey:0,wage:1,years:1,fee:0),.releasePlayer(0),.signTrialist("controlled-trialist"),.retainTrialist("controlled-trialist"),.releaseTrialist("controlled-trialist"),.reviewOffers,.saveCurrent]
        // These exercise the actual canonical command shapes, NOT application phase/eligibility or fabricated matches.
        for action in actions {try commit(action.stored,action.parameters(seed:nil,offerKeys:["controlled-offer"]),latest)}
        // Labelled derived expiry input; the business rejection itself is computed by the real rule port.
        var state=world.state.object!,calendar=state["calendar"]!.object!
        let human=state["human_club_key"]!.integer!,player=state["players"]!.array!.first{$0["club_key"]?.integer==human && ($0["age"]?.integer ?? 0)>=18}!,key=Int(player["player_key"]!.integer!)
        calendar["contract_tick"]=player["contract"]!["expires_tick"]!;state["calendar"] = .object(calendar)
        let expired=try LocalWorldState(state:.object(state)),source=try LocalCareerRecord(careerID:first.careerID,name:first.name,world:expired)
        try commit(.saveCareer,.object([:]),source)
        let rejected=try LocalContractDecisions.renewExpired(world:expired,playerKey:key,weeklyWage:1,years:1,signingFee:0)
        try S2Tests.check(rejected.state["economy"]?["last_contract_outcome"]?["status"] == .string("rejected"),"actual successful business rejection value")
        let rejectedRecord=try LocalCareerRecord(careerID:first.careerID,name:first.name,world:rejected)
        try commit(.renewPlayer,LocalGameAction.renew(playerKey:key,wage:1,years:1,fee:0).parameters(seed:nil,offerKeys:[]),rejectedRecord)
        let captured=try sql.captureCurrent(),prepared=try sql.preflight(capture:captured,action:.saveCareer,careerID:first.careerID,input:.object([:]),result:rejectedRecord),preparedLoad=try sql.preflightLoad(capture:captured,careerID:first.careerID)
        // Opening witness binds genesis1, so it intentionally does not match this later revision.
        try S2Tests.check(!consumeSQLiteProofs(captured,witness!,prepared,preparedLoad),"readonly proof consumer compiles without construction authority")
        let restarted=try LocalSQLiteGameStore(root:sb,accountKey:S2Tests.account,claims:cb,protection:.temporaryTestPOSIX)
        try S2Tests.check(restarted.resumeCurrent()==rejectedRecord && restarted.library().balance==499,"healthy normal restart/free resume exact")
        print("PASS differential canonical trace; actual generated world +real rejected-renewal result; no selected controller/backend switch")
    }
}

import Foundation

enum CoreFactoryTests {
    typealias V=PrimitiveValue
    static func run(_ t:BackendPrimitiveTestSupport)throws {
        try t.test("RNG explicit 16-bit constructor and first-step unit vectors") {
            var zero=SeededRandom(seed:0),one=SeededRandom(seed:1),negative=SeededRandom(seed:-1)
            try t.check(zero.next()==13849 && one.next()==39022 && negative.next()==54212,"literal LCG first-step examples")
            try t.check(SeededRandom(seed:65536).state==0 && SeededRandom(seed:65535).state==65535,"16-bit wrap")
            try t.check(SeededRandom(seed:Int64.min).state==0,"signed extreme truncation")
        }
        try t.test("RNG equal bounds draw while invalid and overflow intervals do not") {
            var rng=SeededRandom(seed:0)
            try t.check(try rng.between(7,7)==7,"equal bounds value")
            try t.check(rng.state==13849,"equal bounds consumes one draw")
            let state=rng.state
            try t.expect(SeededRandom.RandomFailure.self,"reversed range",matches:{if case .invalidInterval=$0{return true};return false}){_=try rng.between(2,1)}
            try t.check(rng.state==state,"invalid no advance")
            try t.expect(SeededRandom.RandomFailure.self,"overflow range",matches:{if case .intervalOverflow=$0{return true};return false}){_=try rng.between(Int64.min,Int64.max)}
            try t.check(rng.state==state,"overflow no advance")
        }
        try t.test("RNG reproducible Unicode named streams and independent value copies") {
            var a=SeededRandom.named(baseSeed:-17,stream:"α:β:manager"),b=SeededRandom.named(baseSeed:-17,stream:"α:β:manager")
            for _ in 0..<32{try t.check(a.next()==b.next(),"same named inputs reproduce draws")}
            var copy=a;let original=a.state;_=copy.next();try t.check(a.state==original,"copy does not advance original")
            var signed=SeededRandom(seed:65535)
            for _ in 0..<64{let n=try signed.between(-3,-1);try t.check((-3 ... -1).contains(n),"inclusive signed interval")}
        }
        try t.test("numeric half-away ties negative zero and decimal precision") {
            try t.check(try LocalPHPNumber.roundedInteger(1.5)==2,"positive half")
            try t.check(try LocalPHPNumber.roundedInteger(-1.5) == -2,"negative half")
            try t.check(try LocalPHPNumber.roundedInteger(-0.5) == -1,"negative half at zero")
            try t.check(try LocalPHPNumber.rounded(1.005,precision:2)==1.01,"decimal positive tie")
            try t.check(try LocalPHPNumber.rounded(-1.005,precision:2) == -1.01,"decimal negative tie")
            let zero=try LocalPHPNumber.rounded(-0.004,precision:2);try t.check(zero==0 && zero.sign == .minus,"negative rounded zero sign retained")
        }
        try t.test("numeric canonical scalar uses explicit native syntax boundaries") {
            for (n,text) in [(0.0,"0"),(-0.0,"-0"),(1.0,"1"),(0.0001,"0.0001"),(0.00001,"1.0e-5"),(1e17,"1.0e+17")] {try t.check(try LocalPHPNumber.canonicalScalar(n)==text,"concrete scalar \(text)")}
            try t.expect(LocalPHPNumber.Failure.self,"nonfinite",matches:{if case .nonFinite=$0{return true};return false}){_=try LocalPHPNumber.canonicalScalar(.infinity)}
            try t.expect(LocalPHPNumber.Failure.self,"integer overflow",matches:{if case .outsideIntegerDomain=$0{return true};return false}){_=try LocalPHPNumber.roundedInteger(Double(Int.max))}
            try t.expect(LocalPHPNumber.Failure.self,"unsupported precision",matches:{if case .unsupportedDecimalDomain=$0{return true};return false}){_=try LocalPHPNumber.rounded(1,precision:3)}
        }
        try t.test("JSON bool integer decimal and noncanonical map keys remain distinct") {
            let value=try V.decode(Data("{\"truth\":true,\"integer\":1,\"decimal\":1.0,\"keys\":{\"00\":1,\"0\":2}}".utf8))
            try t.check(value["truth"] == .bool(true) && value["integer"] == .integer(1) && value["decimal"] == .number(1),"lexical number types")
            try t.check(value["truth"] != value["integer"] && value["integer"] != value["decimal"],"no Foundation numeric coercion")
            try t.check(value["keys"]?["00"] == .integer(1) && value["keys"]?["0"] == .integer(2),"literal keys preserved")
            let map:V = .object(["2":.integer(2),"10":.integer(10),"0":.integer(0)])
            try t.check(String(data:try map.encoded(),encoding:.utf8)=="{\"0\":0,\"10\":10,\"2\":2}","lexical object key bytes, no list normalization")
        }
        try t.test("JSON duplicate trailing invalid bytes and bounded encoding reject exactly") {
            for text in ["{\"a\":1,\"a\":2}","null trailing","[1,]"] {
                try t.expect(V.Failure.self,"malformed JSON",matches:{if case .malformed=$0{return true};return false}){_=try V.decode(Data(text.utf8))}
            }
            try t.expect(V.Failure.self,"decode cap",matches:{if case .oversized=$0{return true};return false}){_=try V.decode(Data("[]".utf8),maximumBytes:1)}
            try t.expect(V.Failure.self,"encode cap",matches:{if case .oversized=$0{return true};return false}){_=try V.string("hello").encoded(maximumBytes:2)}
            try t.expect(V.Failure.self,"nonfinite JSON",matches:{if case .unsupportedNumber=$0{return true};return false}){_=try V.number(.nan).encoded()}
        }
        try t.test("JSON depth limit Unicode roundtrip and value envelope admission") {
            var deep:V = .null;for _ in 0..<129{deep = .array([deep])}
            try t.expect(V.Failure.self,"depth",matches:{if case .tooDeep=$0{return true};return false}){_=try deep.encoded()}
            let world=try LocalWorldState(state:.object(["text":.string("⚽ α/β"),"number":.number(1.25)]))
            try t.check(try LocalWorldState(data:world.encoded())==world,"lossless value envelope")
            try t.expect(LocalWorldState.Failure.self,"root envelope",matches:{if case .invalidEnvelope=$0{return true};return false}){_=try LocalWorldState(state:.array([]))}
        }
        try t.test("bundle and country byte guards reject corrupt resources without mutation") {
            let original=t.bundleData,countries=t.countryData
            var changed=original;changed[changed.startIndex] ^= 1
            try t.expect(GameDataBundle.Failure.self,"bundle guard",matches:{if case .wrongArtifact=$0{return true};return false}){_=try GameDataBundle(data:changed)}
            try t.expect(LocalCountryCatalogue.Failure.self,"catalogue guard",matches:{if case .wrongArtifact=$0{return true};return false}){_=try LocalCountryCatalogue(data:Data())}
            try t.check(t.bundleData==original && t.countryData==countries,"resource values unchanged")
            try t.check(t.catalogue.countries.count==268 && Set(t.catalogue.countries.map(\.code)).count==268,"ordered unique country input")
            try t.check(t.catalogue.playableNames.contains("England") && t.catalogue.playableNames.contains("Europe"),"actual playable input countries")
        }
        try t.test("factory same inputs reproduce complete native world and source identity") {
            let original=t.bundle.value,again=try LocalWorldFactory(bundle:t.bundle).create(baseSeed:17,humanClubName:"Primitive Unit FC",country:"England")
            try t.check(again==t.base && (try again.encoded())==(try t.base.encoded()),"complete deterministic value and bytes")
            try t.check(again.state["clubs"]?.array?.count==176 && again.state["players"]?.array?.count==3520,"complete source catalogue generated")
            try t.check(again.state["human_club_key"] == .integer(0) && again.state["clubs"]!.array![0]["name"] == .string("Primitive Unit FC"),"custom fallback owns club0")
            try t.check(again.state["clubs"]!.array![0]["source_name"] == .string("Chelsea"),"source identity not custom label")
            try t.check(t.bundle.value==original,"factory bundle input immutable")
        }
        try t.test("factory existing nonzero European and lower-league clubs keep actual identities") {
            let factory=LocalWorldFactory(bundle:t.bundle),europe=try factory.create(baseSeed:-1,humanClubName:"Juventus",country:"Europe"),lower=try factory.create(baseSeed:65536,humanClubName:"Crewe Alexandra",country:"England")
            try t.check(europe.state["human_club_key"] == .integer(64),"European club is not global club0")
            try t.check(europe.state["clubs"]!.array![64]["division"] == .string("Euro Super League"),"existing European division")
            let key=Int(lower.state["human_club_key"]!.integer!)
            try t.check(key>0 && lower.state["clubs"]!.array![key]["division"] == .string("League Two"),"existing lower-division identity")
            try t.check(lower.state["players"]!.array!.filter{$0["club_key"] == .integer(Int64(key))}.count==20,"actual owned source squad")
            try t.check(lower.state["fixtures"]!.array!.filter{$0["competition"] == .string("League Two") && ($0["home_club_key"] == .integer(Int64(key)) || $0["away_club_key"] == .integer(Int64(key)))}.count==30,"home and return schedule")
        }
        try t.test("factory preserves interleaved fixture calendar and rejects nonplayable override inputs") {
            let fixtures=t.base.state["fixtures"]!.array!
            try t.check(fixtures[0]["date"] == .string("2026-08-08"),"fixed Gregorian season anchor")
            try t.check(fixtures[0]["round"] == .integer(1) && fixtures[1]["round"] == .integer(16),"interleaved first and return fixtures")
            let nonleague=t.bundle.value["non_league"]!["England"]!.array!.first!.string!
            try t.expect(LocalWorldFactory.Failure.self,"nonplayable",matches:{if case .nonPlayableManagedClub=$0{return true};return false}){_=try LocalWorldFactory(bundle:t.bundle).create(baseSeed:1,humanClubName:nonleague,country:"England")}
            try t.expect(LocalWorldFactory.Failure.self,"invalid override",matches:{if case .invalidOverride=$0{return true};return false}){_=try LocalWorldFactory(bundle:t.bundle).create(baseSeed:1,clubOverrides:["Chelsea":.object(["invented":.bool(true)])])}
        }
    }
}

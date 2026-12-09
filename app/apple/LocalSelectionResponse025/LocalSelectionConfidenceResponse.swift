import Foundation

/// Only the pre-match reaction to a former starter being moved to the current bench.
public enum LocalSelectionConfidenceResponse {
    public enum Failure:Error,Equatable {case malformedWorld,malformedPlayer,unsupportedShape,arithmeticOverflow}
    private typealias V=LocalJSONValue
    private static func entries(_ value:V?)throws->[V] {
        guard let value=value,value != .null else{return []}
        if let a=value.array{return a};if let o=value.object{return Array(o.values)};throw Failure.unsupportedShape
    }
    private static func rating(_ value:V?,_ key:Int)throws->V? {
        guard let value=value,value != .null else{return nil}
        if let a=value.array{return a.indices.contains(key) ? a[key]:nil}
        if let o=value.object {for k in o.keys {guard let i=Int(k),String(i)==k else{throw Failure.unsupportedShape}};return o[String(key)]}
        throw Failure.unsupportedShape
    }
    private static func integer(_ value:V?)throws->Int {guard let i=value?.integer,let n=Int(exactly:i) else{throw Failure.malformedPlayer};return n}
    private static func add(_ a:Int,_ b:Int)throws->Int {let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    public static func apply(world input:LocalWorldState,clubKey:Int,selection:LocalMatchSelection)throws->LocalWorldState {
        let raw=input.state["last_managed_selection"]
        // Source is_array early boundary; do not validate unused players on genuine no-prior calls.
        guard let previous=raw?.object else {
            if let a=raw?.array {guard a.isEmpty else{throw Failure.unsupportedShape}}
            else{return input}
            return try applyPrevious(input,clubKey,selection,[:])
        }
        return try applyPrevious(input,clubKey,selection,previous)
    }
    private static func applyPrevious(_ input:LocalWorldState,_ club:Int,_ selection:LocalMatchSelection,_ previous:[String:V])throws->LocalWorldState {
        let starters=try entries(previous["starting"])
        guard var rows=input.state["players"]?.array else{throw Failure.malformedWorld}
        for i in rows.indices {
            guard var p=rows[i].object else{throw Failure.malformedPlayer}
            let key=try integer(p["player_key"]),playerClub=try integer(p["club_key"])
            guard playerClub==club,starters.contains(.integer(Int64(key))),selection.bench.contains(key) else{continue}
            let confidence=try integer(p["confidence"]),previousRating=try rating(previous["ratings"],key)
            let next:Int
            if confidence>=230 {next=min(204,confidence-35)}
            else if confidence<115,let prior=previousRating?.integer,prior<60 {next=min(159,try add(confidence,15))}
            else{continue}
            // Reused observedRating has unchecked additions/subtractions; validate only changed rows.
            let ability=try integer(p["ability"]),seed=try integer(p["assessment_seed"]),form=try integer(p["form"])
            for x in [ability,form,next] {guard x<=Int.max/16,x>=Int.min/16 else{throw Failure.arithmeticOverflow}}
            let observed=LocalMatchSkills.observedRating(ability,assessmentSeed:seed,skillIndex:0,form:form,confidence:next)
            p["confidence"] = .integer(Int64(next));p["skill"] = .string(LocalWorldPlayers.skill(observed));rows[i] = .object(p)
        }
        var w=input.state.object!;w["players"] = .array(rows);return try LocalWorldState(state:.object(w))
    }
}

import Foundation

public enum LocalStadiumPresentation {
    public static func forMatch(club: LocalJSONValue, fixture: LocalJSONValue) -> LocalJSONValue {
        let c = club.object!, capacity = max(0,c.matchInt("stadium_capacity")), reputation = c.matchString("reputation",default:"Local")
        let size = capacity >= 45000 || reputation == "World" ? "large" : capacity >= 18000 || ["Continental","National"].contains(reputation) ? "medium" : "small"
        let identity = "\(c["club_key"]?.integer.map(String.init) ?? "")|\(c.matchString("source_name",default:c.matchString("name")))|\(capacity)"
        let date = fixture["date"]?.string ?? "", month = date.count >= 7 ? Int(date.dropFirst(5).prefix(2)) ?? 0 : 0
        return .object(["size":.string(size),"capacity":.integer(Int64(capacity)),"variant":.integer(Int64(LocalWorldClubRules.crc(identity)%3+1)),"night":.bool(month >= 10 || (month > 0 && month <= 2))])
    }
}

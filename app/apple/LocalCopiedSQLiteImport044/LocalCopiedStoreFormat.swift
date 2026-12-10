import Foundation
import Darwin

internal struct LocalCopiedStoreFormat:Equatable {
    let accountKey:String,genesisID:String,sourceHeadHash:String
    let sourceRevision:Int64
    init(claim:LocalAccountClaim)throws {
        guard claim.phase == .ready,let hash=claim.headHash else{throw LocalStoreFailure.claimUnavailable}
        accountKey=claim.accountKey;genesisID=claim.genesisID;sourceRevision=claim.revision;sourceHeadHash=hash
    }
    var json:LocalJSONValue {.object(["schema_version":.integer(1),"format":.string("sqlite-v1"),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"source_revision":.integer(sourceRevision),"source_head_hash":.string(sourceHeadHash)])}
    var bytes:Data {get throws{try LocalStoreCodec.wrap(json,maximumBytes:4096)}}
    init(data:Data)throws {
        let d=try LocalStoreCodec.object(LocalStoreCodec.unwrap(data,maximumBytes:4096),keys:["schema_version","format","account_key","genesis_id","source_revision","source_head_hash"])
        guard d["schema_version"] == .integer(1),d["format"] == .string("sqlite-v1")else{throw LocalStoreFailure.corrupt}
        try self.init(claim:LocalAccountClaim(accountKey:LocalStoreCodec.string(d,"account_key"),genesisID:LocalStoreCodec.string(d,"genesis_id"),phase:.ready,revision:LocalStoreCodec.integer(d,"source_revision",minimum:1),headHash:LocalStoreCodec.string(d,"source_head_hash")))
        guard data == (try bytes)else{throw LocalStoreFailure.corrupt}
    }
    func targetNamespace(root:URL)->URL{root.appendingPathComponent("gaffer-sqlite-"+accountKey,isDirectory:true)}
    func sourceNamespace(root:URL)->URL{root.appendingPathComponent(accountKey,isDirectory:true)}
}

/// Only JSON, lock and DIRECTORY descriptors; SQLite main/journal descriptors are never opened here.
internal final class LocalCopiedDirectory044 {
    let url:URL
    private let directory:Int32
    static func physical(_ path:String)throws->String {
        guard let p=realpath(path,nil)else{throw LocalStoreFailure.inaccessible};defer{free(p)};return String(cString:p)
    }
    static func copyRoot(_ root:URL)throws->URL {
        let tmp=try physical(NSTemporaryDirectory())
        guard root.isFileURL,root.path == (try physical(root.path)),root.path.hasPrefix(tmp+"/"),root.lastPathComponent.hasPrefix("gaffer-sqlite-import044-"),root.lastPathComponent.count>"gaffer-sqlite-import044-".count else{throw LocalStoreFailure.invalidInput}
        let check=try LocalCopiedDirectory044(root);try check.recheck();return root
    }
    init(_ url:URL)throws {
        guard url.isFileURL,url.path == (try Self.physical(url.path))else{throw LocalStoreFailure.invalidInput}
        let fd=Darwin.open(url.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
        guard fd>=0 else{throw LocalStoreFailure.inaccessible};self.url=url;directory=fd
        do{try recheck()}catch{Darwin.close(fd);throw error}
    }
    deinit{Darwin.close(directory)}
    func recheck()throws {
        var a=stat(),b=stat()
        guard fstat(directory,&a)==0,lstat(url.path,&b)==0,a.st_dev==b.st_dev,a.st_ino==b.st_ino,a.st_mode&S_IFMT==S_IFDIR,a.st_uid==getuid(),a.st_mode&0o077==0,url.path == (try Self.physical(url.path))else{throw LocalStoreFailure.inaccessible}
    }
    private func fileInfo(_ fd:Int32,_ name:String,maximum:Int,empty:Bool)throws->stat {
        var a=stat(),b=stat()
        guard fstat(fd,&a)==0,fstatat(directory,name,&b,AT_SYMLINK_NOFOLLOW)==0,a.st_dev==b.st_dev,a.st_ino==b.st_ino,a.st_mode&S_IFMT==S_IFREG,a.st_uid==getuid(),a.st_mode&0o077==0,a.st_nlink==1,a.st_size>=(empty ? 0:1),a.st_size<=maximum else{throw LocalStoreFailure.corrupt};return a
    }
    private func same(_ a:stat,_ b:stat)->Bool {
        a.st_dev==b.st_dev && a.st_ino==b.st_ino && a.st_size==b.st_size && a.st_nlink==b.st_nlink && a.st_mode==b.st_mode && a.st_uid==b.st_uid && a.st_mtimespec.tv_sec==b.st_mtimespec.tv_sec && a.st_mtimespec.tv_nsec==b.st_mtimespec.tv_nsec && a.st_ctimespec.tv_sec==b.st_ctimespec.tv_sec && a.st_ctimespec.tv_nsec==b.st_ctimespec.tv_nsec
    }
    func read(_ name:String,maximum:Int,allowEmpty:Bool=false)throws->Data? {
        guard !name.isEmpty,!name.contains("/"),name != ".",name != "..",maximum>0 else{throw LocalStoreFailure.invalidInput}
        try recheck();let fd=openat(directory,name,O_RDONLY|O_NOFOLLOW)
        if fd<0{if errno==ENOENT{return nil};throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        let before=try fileInfo(fd,name,maximum:maximum,empty:allowEmpty)
        var data=Data(count:Int(before.st_size)),offset=0
        try data.withUnsafeMutableBytes{bytes in
            while offset<bytes.count{let n=Darwin.read(fd,bytes.baseAddress!.advanced(by:offset),bytes.count-offset);if n<0 && errno==EINTR{continue};guard n>0 else{throw LocalStoreFailure.corrupt};offset+=n}
        }
        var extra:UInt8=0;guard Darwin.read(fd,&extra,1)==0,same(before,try fileInfo(fd,name,maximum:maximum,empty:allowEmpty))else{throw LocalStoreFailure.corrupt}
        try recheck();return data
    }
    func names()throws->[String] {
        try recheck();let copy=dup(directory);guard copy>=0 else{throw LocalStoreFailure.inaccessible}
        guard let stream=fdopendir(copy)else{Darwin.close(copy);throw LocalStoreFailure.inaccessible};defer{closedir(stream)}
        rewinddir(stream) // dup shares the directory offset; every observation must enumerate from the start.
        var names:[String]=[];errno=0
        while let entry=readdir(stream){
            let name=withUnsafePointer(to:&entry.pointee.d_name){ptr in ptr.withMemoryRebound(to:CChar.self,capacity:256){String(validatingUTF8:$0)}}
            guard let name else{throw LocalStoreFailure.corrupt};if name == "." || name == ".."{continue};names.append(name)
            guard names.count<=100_000 else{throw LocalStoreFailure.unsupportedSize};errno=0
        }
        guard errno==0 else{throw LocalStoreFailure.inaccessible};try recheck();return names.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)}
    }
    func withAccountLock<T>(create:Bool,_ body:()throws->T)throws->T {
        try recheck();let fd=openat(directory,"account.lock",O_RDWR|O_NOFOLLOW|(create ? O_CREAT:0),S_IRUSR|S_IWUSR)
        guard fd>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        let original=try fileInfo(fd,"account.lock",maximum:4096,empty:true)
        guard flock(fd,LOCK_EX|LOCK_NB)==0 else{throw LocalStoreFailure.busy};defer{flock(fd,LOCK_UN)}
        guard same(original,try fileInfo(fd,"account.lock",maximum:4096,empty:true))else{throw LocalStoreFailure.corrupt}
        let result=try body()
        guard same(original,try fileInfo(fd,"account.lock",maximum:4096,empty:true))else{throw LocalStoreFailure.corrupt}
        try recheck();return result
    }
    func makeChild(_ name:String)throws->LocalCopiedDirectory044 {
        guard !name.isEmpty,!name.contains("/"),name != ".",name != ".."else{throw LocalStoreFailure.invalidInput}
        try recheck();if mkdirat(directory,name,0o700) != 0{guard errno==EEXIST else{throw LocalStoreFailure.persistenceFailed}}
        let child=try LocalCopiedDirectory044(url.appendingPathComponent(name,isDirectory:true));guard fsync(directory)==0 else{throw LocalStoreFailure.persistenceFailed};return child
    }
    func publishFormat(_ data:Data)throws {
        guard data.count<=4096 else{throw LocalStoreFailure.unsupportedSize}
        let name="store-format.json"
        if let old=try read(name,maximum:4096){guard old==data else{throw LocalStoreFailure.corrupt};try synchronize(name);return}
        let temp=".import044-"+UUID().uuidString.lowercased()+".tmp",path=url.appendingPathComponent(temp).path
        let fd:Int32
        #if os(iOS)
        let protection=fcntl(directory,F_GETPROTECTIONCLASS)
        if protection>=0{fd=gaffer_open_protected(path,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,protection,S_IRUSR|S_IWUSR)}
        else{
            #if DEBUG && targetEnvironment(simulator)
            fd=openat(directory,temp,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,S_IRUSR|S_IWUSR)
            #else
            throw LocalStoreFailure.inaccessible
            #endif
        }
        #else
        fd=openat(directory,temp,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,S_IRUSR|S_IWUSR)
        #endif
        guard fd>=0 else{throw LocalStoreFailure.persistenceFailed};defer{Darwin.close(fd);unlinkat(directory,temp,0)}
        #if os(iOS)
        if protection>=0{guard fcntl(fd,F_GETPROTECTIONCLASS)==protection else{throw LocalStoreFailure.inaccessible}}
        #endif
        try data.withUnsafeBytes{bytes in var offset=0;while offset<bytes.count{let n=Darwin.write(fd,bytes.baseAddress!.advanced(by:offset),bytes.count-offset);if n<0 && errno==EINTR{continue};guard n>0 else{throw LocalStoreFailure.persistenceFailed};offset+=n}}
        guard fsync(fd)==0 else{throw LocalStoreFailure.persistenceFailed};try recheck()
        guard renameatx_np(directory,temp,directory,name,UInt32(RENAME_EXCL))==0 else{throw LocalStoreFailure.persistenceFailed}
        guard fsync(directory)==0,try read(name,maximum:4096)==data else{throw LocalStoreFailure.persistenceFailed}
    }
    private func synchronize(_ name:String)throws {
        let fd=openat(directory,name,O_RDONLY|O_NOFOLLOW);guard fd>=0 else{throw LocalStoreFailure.persistenceFailed};defer{Darwin.close(fd)}
        _=try fileInfo(fd,name,maximum:4096,empty:false)
        guard fsync(fd)==0,fsync(directory)==0 else{throw LocalStoreFailure.persistenceFailed}
    }
}

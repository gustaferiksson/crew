struct Server: Identifiable {
    let key: String?
    let connection: Connection
    let bots: BotStore
    let chats: ChatSessions
    let groups: GroupStore

    var id: ObjectIdentifier { ObjectIdentifier(connection) }
    var name: String { connection.session?.server.host() ?? "" }

    init(key: String? = nil) {
        self.key = key
        connection = Connection(account: key.map { "session.\($0)" } ?? "session")
        bots = BotStore(files: ServerFiles(server: key))
        chats = ChatSessions()
        groups = GroupStore()
    }

    init(fixture connection: Connection, key: String? = nil, bots: BotStore, chats: ChatSessions = ChatSessions(), groups: GroupStore = GroupStore()) {
        self.key = key
        self.connection = connection
        self.bots = bots
        self.chats = chats
        self.groups = groups
    }
}

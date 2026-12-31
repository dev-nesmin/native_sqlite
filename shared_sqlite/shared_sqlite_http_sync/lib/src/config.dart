/// Which way the rows of a table travel.
enum SyncDirection {
  /// Local changes are sent and server changes are fetched.
  both,

  /// Only local changes are sent.
  push,

  /// Only server changes are fetched.
  pull;

  /// Whether local changes are sent.
  bool get sends => this != pull;

  /// Whether server changes are fetched.
  bool get fetches => this != push;
}

/// Who creates the ids of a table.
enum SyncIds {
  /// The app and the server use the same id, such as a UUID made by the app.
  shared,

  /// The server assigns its own id when a row is created.
  ///
  /// The local `INTEGER PRIMARY KEY` stays as it is; the plugin remembers which
  /// server id belongs to it and translates foreign keys to this table.
  server,
}

/// What happens when a row changed on both sides.
enum SyncConflict {
  /// The unsent local change is kept and sent.
  keepLocal,

  /// The server's version replaces the unsent local change.
  keepServer,
}

/// How a column's value is written in JSON.
enum SyncType {
  /// Chosen from the generated model with [SyncTable.of], and otherwise from
  /// the declared column type: `BLOB` is base64, `BOOLEAN` is true/false, and
  /// everything else is sent as stored.
  auto,

  /// Sent as it is in the database, whatever the model or column type says.
  /// `BLOB` is still base64.
  stored,

  /// An integer column holding 0 or 1, sent as true/false.
  boolean,

  /// An integer column holding milliseconds since epoch, sent as ISO 8601.
  dateTime,

  /// A text column holding JSON, sent as the object or list itself.
  json,
}

/// How one column appears in the API.
final class SyncColumn {
  /// Renames the column to [field] in JSON, converts it as [type], or both.
  const SyncColumn({this.field, this.type = SyncType.auto}) : isLocal = false;

  /// Keeps the column on the device: never sent and never overwritten.
  const SyncColumn.local() : field = null, type = SyncType.auto, isLocal = true;

  /// The JSON field, or null for the column's own name.
  final String? field;

  /// How the value is converted.
  final SyncType type;

  /// Whether the column stays on the device.
  final bool isLocal;
}

/// How a list endpoint is split into pages.
final class SyncPaging {
  /// Numbered pages: `?page=1&per_page=100`.
  const SyncPaging.page({
    this.param = 'page',
    this.sizeParam = 'per_page',
    this.size = 100,
    this.first = 1,
  }) : kind = 'page',
       nextField = null;

  /// Offsets: `?offset=0&limit=100`.
  const SyncPaging.offset({
    this.param = 'offset',
    this.sizeParam = 'limit',
    this.size = 100,
  }) : kind = 'offset',
       first = 0,
       nextField = null;

  /// The response names the next page in [nextField], as a value for [param] or
  /// as a complete URL on the same server.
  const SyncPaging.cursor({
    required String this.nextField,
    this.param = 'cursor',
    this.sizeParam = 'limit',
    this.size = 100,
  }) : kind = 'cursor',
       first = 0;

  /// `page`, `offset` or `cursor`.
  final String kind;

  /// The query parameter that selects the page.
  final String param;

  /// The query parameter for [size].
  final String sizeParam;

  /// Rows per page.
  final int size;

  /// The value of [param] for the first page.
  final int first;

  /// The response field that names the next page.
  final String? nextField;
}

/// Fetches only what changed since the last time.
final class SyncSince {
  /// Sends the highest [field] value seen so far as [param].
  const SyncSince({this.param = 'updated_since', this.field = 'updated_at'});

  /// The query parameter of the list endpoint.
  final String param;

  /// The JSON field holding when a row last changed. Its values must sort by
  /// time, like numbers or ISO 8601 in UTC.
  final String field;
}

/// The `sync` constant of a generated schema class: the table's name and the
/// [SyncType] names of its columns.
typedef SyncSchema = ({String table, Map<String, String> types});

/// One table and the REST resource it belongs to.
final class SyncTable {
  /// Syncs the table [name], such as `VisitSchema.tableName` or a plain string.
  const SyncTable(
    String name, {
    this.path,
    this.direction = SyncDirection.both,
    this.ids = SyncIds.shared,
    this.idField = 'id',
    this.columns = const {},
    this.createMethod = 'POST',
    this.updateMethod = 'PUT',
    this.rootProperty,
    this.batchSize = 1,
    this.deleteAfterUpload = false,
    this.uploadExisting = true,
    this.itemsField,
    this.query = const {},
    this.paging,
    this.since,
    this.deletedField,
    this.deleteMissing = false,
  }) : _name = name,
       _schema = null;

  /// Syncs the table of a generated model: `SyncTable.of(VisitSchema.sync)`.
  ///
  /// `bool`, `DateTime` and `@JsonField` columns are converted automatically.
  /// List only what differs in [columns].
  const SyncTable.of(
    SyncSchema schema, {
    this.path,
    this.direction = SyncDirection.both,
    this.ids = SyncIds.shared,
    this.idField = 'id',
    this.columns = const {},
    this.createMethod = 'POST',
    this.updateMethod = 'PUT',
    this.rootProperty,
    this.batchSize = 1,
    this.deleteAfterUpload = false,
    this.uploadExisting = true,
    this.itemsField,
    this.query = const {},
    this.paging,
    this.since,
    this.deletedField,
    this.deleteMissing = false,
  }) : _name = null,
       _schema = schema;

  final String? _name;
  final SyncSchema? _schema;

  /// The table's name in the database.
  String get name => _schema?.table ?? _name!;

  /// The [SyncType] names of the generated model's columns.
  Map<String, String> get types => _schema?.types ?? const {};

  /// The resource's path below [HttpSyncConfig.baseUrl]; [name] by default.
  final String? path;

  /// Which way rows travel.
  final SyncDirection direction;

  /// Who creates the ids.
  final SyncIds ids;

  /// The JSON field holding the server's id.
  final String idField;

  /// Columns whose JSON name or type differs. Others are sent under their own
  /// name.
  final Map<String, SyncColumn> columns;

  /// How new rows are sent: `POST`, `PUT` or `PATCH`.
  ///
  /// With `PUT` or `PATCH` and [SyncIds.shared], a single row goes to its own
  /// address, such as `/visits/{id}`. Everything else goes to [path].
  final String createMethod;

  /// How changed rows are sent: `PUT`, `PATCH` or `POST`. All synced columns are sent either way.
  final String updateMethod;

  /// Puts sent rows inside this field: `{"visit": {...}}`, or
  /// `{"visit": [...]}` for a batch. Answers may be wrapped the same way.
  final String? rootProperty;

  /// Sends up to this many new rows as one JSON array. The endpoint must then
  /// accept an array and, with [SyncIds.server], answer with one in the same
  /// order.
  final int batchSize;

  /// Deletes the local row once the server has it, for logs and events.
  /// Requires [SyncDirection.push].
  final bool deleteAfterUpload;

  /// Whether rows that existed before the first [SyncTable] setup are sent.
  final bool uploadExisting;

  /// The field of the list response holding the rows, such as `data`. Leave it
  /// out if the response itself is the list.
  final String? itemsField;

  /// Extra query parameters of the list request.
  final Map<String, String> query;

  /// How the list is split into pages; one response has it all by default.
  final SyncPaging? paging;

  /// Fetches only changes; every row is fetched each time by default.
  final SyncSince? since;

  /// The JSON field that marks a row as deleted on the server. A row counts as
  /// deleted unless the value is null, false or 0.
  final String? deletedField;

  /// Deletes local rows that the server no longer lists. Only for endpoints
  /// that always return every row, so not with [since].
  final bool deleteMissing;
}

/// Access tokens and how to renew them.
final class SyncAuth {
  /// Sends `Authorization: Bearer <accessToken>`.
  ///
  /// With [refreshUrl] and [refreshToken], a 401 answer posts
  /// `{refreshField: refreshToken}` plus [refreshBody] as JSON to [refreshUrl]
  /// and retries with the new token.
  const SyncAuth.bearer(
    this.accessToken, {
    this.refreshToken,
    this.refreshUrl,
    this.refreshBody = const {},
    this.refreshField = 'refresh_token',
    this.accessTokenField = 'access_token',
    this.refreshTokenField = 'refresh_token',
  });

  /// Sent with every request.
  final String accessToken;

  /// Used to get a new [accessToken].
  final String? refreshToken;

  /// The address that renews tokens.
  final String? refreshUrl;

  /// Extra fields of the refresh request, such as a client id.
  final Map<String, Object?> refreshBody;

  /// The request field that carries the refresh token.
  final String refreshField;

  /// The response field with the new access token.
  final String accessTokenField;

  /// The response field with the new refresh token, if the server sends one.
  final String refreshTokenField;
}

/// The API and the tables to keep in sync with it.
final class HttpSyncConfig {
  /// Describes the API at [baseUrl].
  const HttpSyncConfig({
    required this.baseUrl,
    required this.tables,
    this.headers = const {},
    this.params = const {},
    this.auth,
    this.conflict = SyncConflict.keepLocal,
    this.autoSync = true,
    this.minPending = 1,
    this.interval,
    this.wifiOnly = false,
    this.timeout = const Duration(seconds: 60),
    this.allowInsecureHttp = false,
  });

  /// The address all table paths are added to, such as
  /// `https://api.example.com/v1`.
  final String baseUrl;

  /// The tables, parents before the tables that refer to them.
  final List<SyncTable> tables;

  /// Sent with every request except token refreshes.
  final Map<String, String> headers;

  /// Added to the JSON body of every row sent, or next to
  /// [SyncTable.rootProperty] if that is set. A column of the same name wins.
  final Map<String, Object?> params;

  /// Tokens to sign requests with.
  final SyncAuth? auth;

  /// Which version wins if a row changed on both sides.
  final SyncConflict conflict;

  /// Sends changes shortly after they are written. Otherwise only
  /// `HttpSync.sync` and [interval] do.
  final bool autoSync;

  /// How many changes must be waiting before an automatic upload.
  final int minPending;

  /// How often to sync in both directions without being asked. Android and iOS
  /// run it in the background too, at most every 15 minutes and when the
  /// system allows.
  final Duration? interval;

  /// Limits automatic syncs to unmetered networks on Android and iOS.
  final bool wifiOnly;

  /// How long a request may take.
  final Duration timeout;

  /// Allows `http://` addresses other than this device. For development only.
  final bool allowInsecureHttp;
}

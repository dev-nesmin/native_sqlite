import 'dart:async';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

/// Reports storage failures of an `IndexedDbFileSystem` and stops after one.
///
/// SQLite writes synchronously, while the wrapped file system collects writes
/// and stores them in [flush]. It also continues after a failure, so later
/// writes would be stored without the failed ones.
///
/// A failure is permanent for this instance: the in-memory files are then ahead
/// of the stored ones, and storing only later writes could corrupt a database.
final class PersistentFileSystem extends VirtualFileSystem {
  /// Wraps [_inner], whose collected writes are stored by [_flushInner].
  ///
  /// [_inner] must not store writes on its own (`writeAutomatically: false`).
  PersistentFileSystem(this._inner, this._flushInner) : super(_inner.name) {
    // Failures of a batch that the wrapped file system starts by itself, after
    // an earlier one completes, reach nobody but the zone.
    _zone = Zone.current.fork(
      specification: ZoneSpecification(
        handleUncaughtError: (_, _, _, error, stackTrace) {
          _failure ??= (error, stackTrace);
        },
      ),
    );
  }

  final VirtualFileSystem _inner;
  final Future<void> Function() _flushInner;
  late final Zone _zone;
  (Object, StackTrace)? _failure;

  /// Completes once all earlier writes are stored, or throws if any failed.
  Future<void> flush() async {
    await _zone.run(_store);
    if (_failure case (final error, final stackTrace)) {
      Error.throwWithStackTrace(
        StateError(
          'Saving to browser storage failed: $error. Reload the page to '
          'continue from the last saved data.',
        ),
        stackTrace,
      );
    }
  }

  /// Stores all writes collected so far, recording a failure in [_failure].
  ///
  /// While a batch is being stored, the wrapped flush only waits for that one
  /// and then starts the next, so a second flush covers the remaining writes.
  /// Errors are caught here because they can't leave the error zone.
  Future<void> _store() async {
    try {
      await _flushInner();
      await _flushInner();
    } catch (error, stackTrace) {
      _failure ??= (error, stackTrace);
    }
  }

  /// Runs a storage change, refusing it after an earlier one failed.
  T _change<T>(T Function() change) {
    if (_failure != null) {
      throw const VfsException(SqlExtendedError.SQLITE_IOERR_WRITE);
    }
    return _zone.run(change);
  }

  @override
  XOpenResult xOpen(Sqlite3Filename path, int flags) {
    final opened = _change(() => _inner.xOpen(path, flags));
    return (
      outFlags: opened.outFlags,
      file: _PersistentFile(this, opened.file),
    );
  }

  @override
  void xDelete(String path, int syncDir) =>
      _change(() => _inner.xDelete(path, syncDir));

  @override
  int xAccess(String path, int flags) => _inner.xAccess(path, flags);

  @override
  String xFullPathName(String path) => _inner.xFullPathName(path);

  @override
  void xRandomness(Uint8List target) => _inner.xRandomness(target);

  @override
  void xSleep(Duration duration) => _inner.xSleep(duration);

  @override
  DateTime xCurrentTime() => _inner.xCurrentTime();
}

final class _PersistentFile implements VirtualFileSystemFileV1 {
  _PersistentFile(this._fileSystem, this._inner);

  final PersistentFileSystem _fileSystem;
  final VirtualFileSystemFile _inner;

  @override
  void xWrite(Uint8List buffer, int fileOffset) =>
      _fileSystem._change(() => _inner.xWrite(buffer, fileOffset));

  @override
  void xTruncate(int size) => _fileSystem._change(() => _inner.xTruncate(size));

  @override
  void xClose() => _fileSystem._zone.run(_inner.xClose);

  @override
  void xSync(int flags) => _inner.xSync(flags);

  @override
  void xRead(Uint8List target, int fileOffset) =>
      _inner.xRead(target, fileOffset);

  @override
  int xFileSize() => _inner.xFileSize();

  @override
  void xLock(int mode) => _inner.xLock(mode);

  @override
  void xUnlock(int mode) => _inner.xUnlock(mode);

  @override
  int xCheckReservedLock() => _inner.xCheckReservedLock();

  @override
  int get xDeviceCharacteristics => _inner.xDeviceCharacteristics;

  @override
  int get xSectorSize => switch (_inner) {
    final VirtualFileSystemFileV1 file => file.xSectorSize,
    _ => 4096,
  };

  @override
  int xFileControl(SqliteFileControl op, int ptr) => switch (_inner) {
    final VirtualFileSystemFileV1 file => file.xFileControl(op, ptr),
    _ => SqlError.SQLITE_NOTFOUND,
  };
}

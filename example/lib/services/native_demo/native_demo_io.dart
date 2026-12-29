import 'dart:async';
import 'dart:ffi' show Void;

import 'package:flutter/foundation.dart';
import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';
import 'package:objective_c/objective_c.dart';

import 'native_demo_android.g.dart' as android;
import 'native_demo_api.dart';
import 'native_demo_ios.g.dart' as ios;

NativeDemoCalls createNativeDemoCalls() => switch (defaultTargetPlatform) {
  TargetPlatform.android => _KotlinCalls(),
  TargetPlatform.iOS => _SwiftCalls(),
  _ => throw UnsupportedError('The native demo needs Android or iOS.'),
};

void _complete(Completer<String?> completer, String? json, String? error) =>
    error == null
    ? completer.complete(json)
    : completer.completeError(NativeDemoException(error));

class _KotlinCalls implements NativeDemoCalls {
  final _demo = androidApplicationContext.use(
    (context) => android.NativeDemo(context.as(android.Context.type)),
  );

  Future<String?> _run(
    void Function(Arena arena, android.NativeDemoCallback callback) call,
  ) {
    final completer = Completer<String?>();
    using((arena) {
      final callback = android.NativeDemoCallback.implement(
        android.$NativeDemoCallback(
          onComplete: (json, error) => _complete(
            completer,
            json?.toDartString(releaseOriginal: true),
            error?.toDartString(releaseOriginal: true),
          ),
          onComplete$async: true,
        ),
      )..releasedBy(arena);
      call(arena, callback);
    });
    return completer.future;
  }

  @override
  Future<String?> openDatabase() =>
      _run((_, callback) => _demo.openDatabase(callback));

  @override
  Future<String?> closeDatabase() =>
      _run((_, callback) => _demo.closeDatabase(callback));

  @override
  Future<String?> testNativeAccess() =>
      _run((_, callback) => _demo.testNativeAccess(callback));

  @override
  Future<String?> roundTripModelGallery() =>
      _run((_, callback) => _demo.roundTripModelGallery(callback));

  @override
  Future<String?> scheduleBackgroundSync() =>
      _run((_, callback) => _demo.scheduleBackgroundSync(callback));

  @override
  Future<String?> enqueueBackgroundSyncNow() =>
      _run((_, callback) => _demo.enqueueBackgroundSyncNow(callback));

  @override
  Future<String?> runBackgroundSyncNow() =>
      _run((_, callback) => _demo.runBackgroundSyncNow(callback));

  @override
  Future<String?> createUser(String name, String email) => _run(
    (arena, callback) => _demo.createUser(
      name.toJString()..releasedBy(arena),
      email.toJString()..releasedBy(arena),
      callback,
    ),
  );

  @override
  Future<String?> getUsers() => _run((_, callback) => _demo.getUsers(callback));

  @override
  Future<String?> createNote(String body) => _run(
    (arena, callback) =>
        _demo.createNote(body.toJString()..releasedBy(arena), callback),
  );

  @override
  Future<String?> stressNativeWrites() =>
      _run((_, callback) => _demo.stressNativeWrites(callback));
}

class _SwiftCalls implements NativeDemoCalls {
  final _demo = ios.NativeDemo();

  Future<String?> _run(
    void Function(ObjCBlock<Void Function(NSString?, NSString?)> completion)
    call,
  ) {
    final completer = Completer<String?>();
    call(
      ios.ObjCBlock_ffiVoid_NSString_NSString.listener(
        (json, error) =>
            _complete(completer, json?.toDartString(), error?.toDartString()),
      ),
    );
    return completer.future;
  }

  @override
  Future<String?> openDatabase() =>
      _run((completion) => _demo.openDatabaseWithCompletion(completion));

  @override
  Future<String?> closeDatabase() =>
      _run((completion) => _demo.closeDatabaseWithCompletion(completion));

  @override
  Future<String?> testNativeAccess() =>
      _run((completion) => _demo.testNativeAccessWithCompletion(completion));

  @override
  Future<String?> roundTripModelGallery() => _run(
    (completion) => _demo.roundTripModelGalleryWithCompletion(completion),
  );

  @override
  Future<String?> scheduleBackgroundSync() => _run(
    (completion) => _demo.scheduleBackgroundSyncWithCompletion(completion),
  );

  @override
  Future<String?> enqueueBackgroundSyncNow() => _run(
    (completion) => _demo.enqueueBackgroundSyncNowWithCompletion(completion),
  );

  @override
  Future<String?> runBackgroundSyncNow() => _run(
    (completion) => _demo.runBackgroundSyncNowWithCompletion(completion),
  );

  @override
  Future<String?> getUsers() =>
      _run((completion) => _demo.getUsersWithCompletion(completion));

  @override
  Future<String?> stressNativeWrites() =>
      _run((completion) => _demo.stressNativeWritesWithCompletion(completion));

  @override
  Future<String?> createUser(String name, String email) => _run(
    (completion) => _demo.createUserWithName(
      name.toNSString(),
      email: email.toNSString(),
      completion: completion,
    ),
  );

  @override
  Future<String?> createNote(String body) => _run(
    (completion) =>
        _demo.createNoteWithBody(body.toNSString(), completion: completion),
  );
}

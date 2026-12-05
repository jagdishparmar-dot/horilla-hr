import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/more/document_picker.dart';
import 'package:horilla_employee/features/more/documents_models.dart';
import 'package:horilla_employee/features/more/documents_repository.dart';
import 'package:horilla_employee/features/more/documents_screen.dart';

// ---------------------------------------------------------------------------
// Validation and wording (pure functions)
// ---------------------------------------------------------------------------

void main() {
  group('validation', () {
    test('accepts ordinary files of a normal size', () {
      expect(
        validateNewDocument(fileName: 'passport.pdf', sizeBytes: 2048),
        isNull,
      );
      expect(
        validateNewDocument(fileName: 'scan.JPG', sizeBytes: 5 * 1024 * 1024),
        isNull,
      );
      expect(validateNewDocument(fileName: 'notes', sizeBytes: 10), isNull);
    });

    test('rejects the extensions the server blocks, whatever the case', () {
      for (final name in [
        'a.html',
        'a.HTM',
        'a.js',
        'a.svg',
        'a.xml',
        'a.php',
        'a.py',
        'a.sh',
        'a.exe',
      ]) {
        expect(
          validateNewDocument(fileName: name, sizeBytes: 100),
          contains("can't be uploaded"),
          reason: name,
        );
      }
      // Only the final extension counts, so a harmless name with a dot is fine.
      expect(
        validateNewDocument(fileName: 'report.html.pdf', sizeBytes: 100),
        isNull,
      );
      expect(
        validateNewDocument(fileName: 'pdf.exe', sizeBytes: 100),
        isNotNull,
      );
    });

    test('rejects empty and oversized files', () {
      expect(
        validateNewDocument(fileName: 'a.pdf', sizeBytes: 0),
        contains('empty'),
      );
      expect(
        validateNewDocument(
          fileName: 'a.pdf',
          sizeBytes: kMaxDocumentBytes + 1,
        ),
        contains('limit is 50 MB'),
      );
      expect(
        validateNewDocument(fileName: 'a.pdf', sizeBytes: kMaxDocumentBytes),
        isNull,
      );
    });

    test('title follows the model rules', () {
      expect(validateDocumentTitle('ab'), isNotNull);
      expect(validateDocumentTitle('   a  '), isNotNull);
      expect(validateDocumentTitle('abc'), isNull);
      expect(validateDocumentTitle('x' * 250), isNull);
      expect(validateDocumentTitle('x' * 251), isNotNull);
    });
  });

  group('wording', () {
    test('file type and summary', () {
      expect(fileTypeLabel('a.pdf'), 'PDF');
      expect(fileTypeLabel('a.tar.GZ'), 'GZ');
      expect(fileTypeLabel('README'), 'File');
      expect(fileTypeLabel('trailing.'), 'File');
      expect(fileSummary('id.pdf', 1536 * 1024), 'PDF · 1.5 MB');
    });

    test('suggested titles', () {
      expect(defaultDocumentTitle('Passport_scan.pdf'), 'Passport scan');
      expect(defaultDocumentTitle('.hidden'), '.hidden');
      expect(
        defaultDocumentTitle(
          'image_picker_9.jpg',
          isPhoto: true,
          now: DateTime(2026, 11, 23),
        ),
        'Photo 23 Nov 2026',
      );
    });

    test('status text for each phase', () {
      expect(uploadStatusText(UploadPhase.idle), '');
      expect(uploadStatusText(UploadPhase.preparing), 'Preparing your file…');
      expect(
        uploadStatusText(UploadPhase.uploading, fraction: 0.426),
        'Uploading… 43%',
      );
      expect(
        uploadStatusText(UploadPhase.uploading, fraction: 5),
        'Uploading… 100%',
      );
      expect(
        uploadStatusText(UploadPhase.processing),
        'Processing… almost done',
      );
      expect(uploadStatusText(UploadPhase.done), 'Uploaded');
      expect(uploadStatusText(UploadPhase.failed), 'Upload failed');
    });
  });

  // -------------------------------------------------------------------------
  // Repository
  // -------------------------------------------------------------------------

  group('DocumentsRepository.create', () {
    late File file;
    setUp(() async {
      final dir = await Directory.systemTemp.createTemp('doc_upload_test');
      file = File('${dir.path}${Platform.pathSeparator}id.pdf')
        ..writeAsBytesSync([1, 2, 3]);
      addTearDown(() async {
        // Windows keeps the file locked while the fake adapter holds the
        // unread multipart stream; a leftover temp file is harmless.
        try {
          await dir.delete(recursive: true);
        } on FileSystemException {
          // Ignored on purpose.
        }
      });
    });

    NewDocumentDraft draft() => NewDocumentDraft(
      title: 'ID proof',
      fileName: 'id.pdf',
      filePath: file.path,
    );

    DocumentsRepository repo(
      Future<ResponseBody> Function(RequestOptions o) handler, {
      List<RequestOptions>? seen,
    }) {
      final dio = Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = _Adapter((o) {
          seen?.add(o);
          return handler(o);
        });
      return DocumentsRepository(dio);
    }

    test(
      'posts title, file and the caller as owner - and nothing else',
      () async {
        final seen = <RequestOptions>[];
        final created = await repo(
          (_) async => _json(201, {
            'id': 9,
            'title': 'ID proof',
            'status': 'approved',
            'document': '/media/x/id.pdf',
          }),
          seen: seen,
        ).create(employeeId: 4, draft: draft());

        expect(created.id, 9);
        expect(created.state, DocumentState.approved);
        final request = seen.single;
        expect(request.method, 'POST');
        expect(request.path, '/employee/documents/');
        final form = request.data as FormData;
        expect(
          {for (final f in form.fields) f.key: f.value},
          {'title': 'ID proof', 'employee_id': '4'},
        );
        expect(form.files.single.key, 'document');
        expect(form.files.single.value.filename, 'id.pdf');
      },
    );

    test('offline becomes a retryable offline failure', () async {
      final r = repo(
        (o) async => throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        ),
      );
      await expectLater(
        r.create(employeeId: 4, draft: draft()),
        throwsA(
          isA<DocumentUploadException>().having(
            (e) => e.offline,
            'offline',
            isTrue,
          ),
        ),
      );
    });

    test('a timeout is treated as a weak connection', () async {
      final r = repo(
        (o) async => throw DioException(
          requestOptions: o,
          type: DioExceptionType.sendTimeout,
        ),
      );
      await expectLater(
        r.create(employeeId: 4, draft: draft()),
        throwsA(
          isA<DocumentUploadException>().having(
            (e) => e.offline,
            'offline',
            isTrue,
          ),
        ),
      );
    });

    test('413 says the file is too large', () async {
      final r = repo((_) async => _json(413, {'detail': ''}));
      await expectLater(
        r.create(employeeId: 4, draft: draft()),
        throwsA(
          isA<DocumentUploadException>().having(
            (e) => e.message,
            'message',
            contains('too large'),
          ),
        ),
      );
    });

    test('server validation text is passed through', () async {
      final r = repo(
        (_) async => _json(400, {
          'title': ['This field may not be blank.'],
        }),
      );
      await expectLater(
        r.create(employeeId: 4, draft: draft()),
        throwsA(
          isA<DocumentUploadException>()
              .having((e) => e.message, 'message', contains('may not be blank'))
              .having((e) => e.offline, 'offline', isFalse),
        ),
      );
    });

    test('a cancelled token raises UploadCancelled, not an error', () async {
      final token = CancelToken()..cancel();
      final r = repo((_) async => _json(201, {'id': 1}));
      await expectLater(
        r.create(employeeId: 4, draft: draft(), cancelToken: token),
        throwsA(isA<UploadCancelled>()),
      );
    });

    test('cancelling mid-upload raises UploadCancelled, not a failure', () async {
      final token = CancelToken();
      final r = repo((o) async {
        // Simulate the user tapping Cancel after the request started.
        token.cancel('user stopped');
        throw DioException(
          requestOptions: o,
          type: DioExceptionType.cancel,
          error: 'cancelled',
        );
      });
      await expectLater(
        r.create(employeeId: 4, draft: draft(), cancelToken: token),
        throwsA(isA<UploadCancelled>()),
      );
    });

    test('a file that vanished asks the user to pick again', () async {
      file.deleteSync();
      final r = repo((_) async => _json(201, {'id': 1}));
      await expectLater(
        r.create(employeeId: 4, draft: draft()),
        throwsA(
          isA<DocumentUploadException>().having(
            (e) => e.message,
            'message',
            contains('pick it again'),
          ),
        ),
      );
    });
  });

  // -------------------------------------------------------------------------
  // Screens
  // -------------------------------------------------------------------------

  group('upload flow', () {
    late List<DocumentEntry> stored;
    late _FakePicker picker;
    late List<NewDocumentDraft> sent;
    late Future<DocumentItem> Function(
      NewDocumentDraft,
      void Function(int, int)?,
      CancelToken?,
    )
    behaviour;

    setUp(() {
      stored = [];
      sent = [];
      picker = _FakePicker();
      behaviour = (draft, onProgress, token) async => _store(stored, draft);
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            documentsProvider.overrideWith((ref) async => List.of(stored)),
            documentPickerProvider.overrideWithValue(picker),
            documentCreatorProvider.overrideWith((ref) {
              return (draft, {onProgress, cancelToken}) async {
                sent.add(draft);
                final item = await behaviour(draft, onProgress, cancelToken);
                ref.invalidate(documentsProvider);
                return item;
              };
            }),
          ],
          child: const MaterialApp(home: DocumentsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> chooseFileAndOpenForm(
      WidgetTester tester, {
      PickedDocument? file,
    }) async {
      picker.next = file ?? _passport;
      await tester.tap(find.byKey(const Key('documents-empty-upload')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a file'));
      await tester.pumpAndSettle();
    }

    Finder submit() => find.byKey(const Key('document-upload-submit'));
    bool submitEnabled(WidgetTester tester) =>
        tester.widget<FilledButton>(submit()).onPressed != null;

    testWidgets('empty state offers a prominent Upload document button', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('No documents yet'), findsOneWidget);
      expect(
        find.textContaining("haven't uploaded any documents"),
        findsOneWidget,
      );
      final button = find.byKey(const Key('documents-empty-upload'));
      expect(button, findsOneWidget);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      // The floating button is for lists that have content.
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a list with documents shows the floating action', (
      tester,
    ) async {
      stored.add(_entry(1, 'Passport'));
      await open(tester);
      final fab = find.widgetWithText(FloatingActionButton, 'Upload document');
      expect(fab, findsOneWidget);
      expect(tester.getSize(fab).height, greaterThanOrEqualTo(44));
    });

    testWidgets(
      'the sheet lists camera, photos and file; camera is hidden when unsupported',
      (tester) async {
        await open(tester);
        await tester.tap(find.byKey(const Key('documents-empty-upload')));
        await tester.pumpAndSettle();
        expect(find.text('Take a photo'), findsOneWidget);
        expect(find.text('Choose from photos'), findsOneWidget);
        expect(find.text('Choose a file'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a file'), findsNothing);

        picker
          ..canTakePhoto = false
          ..canChoosePhoto = false;
        await tester.tap(find.byKey(const Key('documents-empty-upload')));
        await tester.pumpAndSettle();
        expect(find.text('Take a photo'), findsNothing);
        expect(find.text('Choose from photos'), findsNothing);
        expect(find.text('Choose a file'), findsOneWidget);
      },
    );

    testWidgets('backing out of the picker changes nothing', (tester) async {
      await open(tester);
      picker.next = null;
      await tester.tap(find.byKey(const Key('documents-empty-upload')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a file'));
      await tester.pumpAndSettle();
      expect(picker.calls, [DocumentSource.file]);
      expect(find.text('No documents yet'), findsOneWidget);
      expect(find.byKey(const Key('document-title')), findsNothing);
    });

    testWidgets('shows the selected file with name, type and size', (
      tester,
    ) async {
      await open(tester);
      await chooseFileAndOpenForm(tester);
      expect(find.text('Passport_scan.pdf'), findsOneWidget);
      expect(find.text('PDF · 1.5 MB'), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('document-title')))
            .controller!
            .text,
        'Passport scan',
      );
      expect(submitEnabled(tester), isTrue);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Replace')).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('Remove clears the file and Replace swaps it', (tester) async {
      await open(tester);
      await chooseFileAndOpenForm(tester);

      picker.next = const PickedDocument(
        name: 'visa.png',
        path: '/tmp/visa.png',
        sizeBytes: 2048,
      );
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a file').last);
      await tester.pumpAndSettle();
      expect(find.text('visa.png'), findsOneWidget);
      expect(find.text('PNG · 2 KB'), findsOneWidget);
      // The title follows the new file because the user had not edited it.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('document-title')))
            .controller!
            .text,
        'visa',
      );

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('No file selected yet'), findsOneWidget);
      expect(submitEnabled(tester), isFalse);
    });

    testWidgets('a blocked or oversized file explains why and cannot be sent', (
      tester,
    ) async {
      await open(tester);
      await chooseFileAndOpenForm(
        tester,
        file: const PickedDocument(
          name: 'run.exe',
          path: '/tmp/run.exe',
          sizeBytes: 10,
        ),
      );
      expect(
        find.textContaining("EXE files can't be uploaded"),
        findsOneWidget,
      );
      expect(submitEnabled(tester), isFalse);

      picker.next = PickedDocument(
        name: 'big.pdf',
        path: '/tmp/big.pdf',
        sizeBytes: kMaxDocumentBytes + 1,
      );
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a file').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('The limit is 50 MB'), findsOneWidget);
      expect(submitEnabled(tester), isFalse);
    });

    testWidgets('the name must be filled in', (tester) async {
      await open(tester);
      await chooseFileAndOpenForm(tester);
      await tester.enterText(find.byKey(const Key('document-title')), 'ab');
      await tester.pump();
      expect(find.textContaining('at least 3 characters'), findsOneWidget);
      expect(submitEnabled(tester), isFalse);
      await tester.enterText(
        find.byKey(const Key('document-title')),
        'Passport',
      );
      await tester.pump();
      expect(submitEnabled(tester), isTrue);
    });

    testWidgets(
      'uploads once, shows each phase, then the list gains the document',
      (tester) async {
        final release = Completer<void>();
        void Function(int, int)? progress;
        behaviour = (draft, onProgress, token) async {
          progress = onProgress;
          await release.future;
          return _store(stored, draft);
        };
        await open(tester);
        await chooseFileAndOpenForm(tester);
        await tester.enterText(
          find.byKey(const Key('document-title')),
          'My passport',
        );
        await tester.pump();

        await tester.tap(submit());
        await tester.pump();
        expect(find.text('Preparing your file…'), findsOneWidget);
        // Blocked while in flight: a second tap cannot send twice.
        expect(submitEnabled(tester), isFalse);
        await tester.tap(submit(), warnIfMissed: false);
        await tester.pump();

        progress!(300, 1000);
        await tester.pump();
        expect(find.text('Uploading… 30%'), findsOneWidget);
        expect(find.text('Cancel upload'), findsOneWidget);
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('document-title')))
              .enabled,
          isFalse,
        );
        expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, 'Replace'))
              .onPressed,
          isNull,
        );

        progress!(1000, 1000);
        await tester.pump();
        expect(find.text('Processing… almost done'), findsOneWidget);

        release.complete();
        await tester.pump();
        expect(find.text('Uploaded'), findsWidgets);

        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();

        expect(sent, hasLength(1));
        expect(sent.single.title, 'My passport');
        expect(sent.single.fileName, 'Passport_scan.pdf');
        // Back on the list, with the new document and a confirmation.
        expect(find.text('Document uploaded'), findsOneWidget);
        expect(find.text('My passport'), findsOneWidget);
        expect(find.text('1 document'), findsOneWidget);
        expect(
          find.widgetWithText(FloatingActionButton, 'Upload document'),
          findsOneWidget,
        );
      },
    );

    testWidgets('a failure keeps the file and Retry sends it again', (
      tester,
    ) async {
      var attempts = 0;
      behaviour = (draft, onProgress, token) async {
        attempts++;
        if (attempts == 1) {
          throw DocumentUploadException('The server had a problem.');
        }
        return _store(stored, draft);
      };
      await open(tester);
      await chooseFileAndOpenForm(tester);
      await tester.enterText(
        find.byKey(const Key('document-title')),
        'Passport',
      );
      await tester.tap(submit());
      await tester.pumpAndSettle();

      expect(find.text('Upload failed'), findsOneWidget);
      expect(find.text('The server had a problem.'), findsOneWidget);
      expect(find.text('Passport_scan.pdf'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('document-title')))
            .controller!
            .text,
        'Passport',
      );
      expect(find.text('Retry upload'), findsOneWidget);
      expect(submitEnabled(tester), isTrue);

      await tester.tap(submit());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Document uploaded'), findsOneWidget);
      expect(find.text('Passport'), findsOneWidget);
    });

    testWidgets('offline is explained and can be retried', (tester) async {
      behaviour = (draft, onProgress, token) async =>
          throw DocumentUploadException(
            "You're offline or the connection is too weak.",
            offline: true,
          );
      await open(tester);
      await chooseFileAndOpenForm(tester);
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(find.textContaining("You're offline"), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.text('Retry upload'), findsOneWidget);
    });

    testWidgets('Cancel upload stops it and keeps the selection', (
      tester,
    ) async {
      behaviour = (draft, onProgress, token) {
        final done = Completer<DocumentItem>();
        token!.whenCancel.then(
          (_) => done.completeError(const UploadCancelled()),
        );
        return done.future;
      };
      await open(tester);
      await chooseFileAndOpenForm(tester);
      await tester.tap(submit());
      await tester.pump();
      await tester.tap(find.text('Cancel upload'));
      await tester.pumpAndSettle();

      expect(find.text('Upload failed'), findsNothing);
      expect(find.text('Passport_scan.pdf'), findsOneWidget);
      expect(submitEnabled(tester), isTrue);
      expect(find.text('Cancel upload'), findsNothing);
    });

    testWidgets('leaving mid-upload is blocked with a hint', (tester) async {
      final release = Completer<void>();
      behaviour = (draft, onProgress, token) async {
        await release.future;
        return _store(stored, draft);
      };
      await open(tester);
      await chooseFileAndOpenForm(tester);
      await tester.tap(submit());
      await tester.pump();

      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pump();
      // Still on the upload screen, with a hint about how to stop.
      expect(find.textContaining('Upload in progress'), findsOneWidget);
      expect(find.byKey(const Key('document-title')), findsOneWidget);
      expect(find.text('Passport_scan.pdf'), findsOneWidget);

      release.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
    });

    testWidgets('denied camera access is explained, not a dead end', (
      tester,
    ) async {
      await open(tester);
      picker.error = const PickerPermissionDenied(DocumentSource.camera);
      await tester.tap(find.byKey(const Key('documents-empty-upload')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();

      expect(find.text('Camera access is off'), findsOneWidget);
      expect(find.textContaining('choose a file instead'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Camera access is off'), findsNothing);
      expect(find.text('No documents yet'), findsOneWidget);
    });

    testWidgets('a photo gets a dated suggested name', (tester) async {
      await open(tester);
      picker.next = const PickedDocument(
        name: 'image_picker_123.jpg',
        path: '/tmp/image_picker_123.jpg',
        sizeBytes: 800 * 1024,
        source: DocumentSource.camera,
      );
      await tester.tap(find.byKey(const Key('documents-empty-upload')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();
      final title = tester
          .widget<TextField>(find.byKey(const Key('document-title')))
          .controller!
          .text;
      expect(title, startsWith('Photo '));
      expect(find.text('JPG · 800 KB'), findsOneWidget);
    });
  });
}

// ---------------------------------------------------------------------------
// Fakes and helpers
// ---------------------------------------------------------------------------

const _passport = PickedDocument(
  name: 'Passport_scan.pdf',
  path: '/tmp/Passport_scan.pdf',
  sizeBytes: 1536 * 1024,
);

class _FakePicker implements DocumentPicker {
  @override
  bool canTakePhoto = true;
  @override
  bool canChoosePhoto = true;

  PickedDocument? next;
  Object? error;
  final calls = <DocumentSource>[];

  @override
  Future<PickedDocument?> pick(DocumentSource source) async {
    calls.add(source);
    final e = error;
    if (e != null) {
      error = null;
      throw e;
    }
    return next;
  }
}

DocumentEntry _entry(int id, String title) => DocumentEntry(
  document: DocumentItem.fromJson({
    'id': id,
    'title': title,
    'status': 'approved',
    'document': '/media/horilla_documents/$id.pdf',
  }),
);

DocumentItem _store(List<DocumentEntry> stored, NewDocumentDraft draft) {
  final id = stored.length + 100;
  final item = DocumentItem.fromJson({
    'id': id,
    'title': draft.title,
    'status': 'approved',
    'document': '/media/horilla_documents/${draft.fileName}',
  });
  stored.add(DocumentEntry(document: item));
  return item;
}

ResponseBody _json(int status, Object body) {
  final text = body is Map ? _encode(body) : body.toString();
  return ResponseBody.fromString(
    text,
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

String _encode(Map body) {
  String value(Object? v) {
    if (v is Map) return _encode(v);
    if (v is List) return '[${v.map(value).join(',')}]';
    if (v is String) return '"${v.replaceAll('"', r'\"')}"';
    return '$v';
  }

  return '{${body.entries.map((e) => '"${e.key}":${value(e.value)}').join(',')}}';
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options);
}

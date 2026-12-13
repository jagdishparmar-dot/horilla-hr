import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/core/api/api_error_parser.dart';
import 'package:horilla_employee/core/api/api_exception.dart';

DioException _dio({
  required int? statusCode,
  Object? data,
  DioExceptionType type = DioExceptionType.badResponse,
  String path = '/mobile/leave-request/',
}) {
  final request = RequestOptions(path: path);
  return DioException(
    requestOptions: request,
    type: type,
    response: statusCode == null
        ? null
        : Response(
            requestOptions: request,
            statusCode: statusCode,
            data: data,
          ),
  );
}

void main() {
  group('parseApiErrorBody', () {
    test('non_field_errors shows message without technical key', () {
      expect(
        parseApiErrorBody({
          'non_field_errors': ["Employee doesn't have enough leave days"],
        }),
        "Employee doesn't have enough leave days",
      );
    });

    test('detail string is returned as-is', () {
      expect(
        parseApiErrorBody({'detail': 'Not found.'}),
        'Not found.',
      );
    });

    test('error and message keys are preferred', () {
      expect(parseApiErrorBody({'error': 'Upload failed'}), 'Upload failed');
      expect(parseApiErrorBody({'message': 'Saved'}), 'Saved');
    });

    test('detail list joins non-empty strings', () {
      expect(
        parseApiErrorBody({
          'detail': ['First problem', 'Second problem'],
        }),
        'First problem\nSecond problem',
      );
    });

    test('field errors use humanized labels', () {
      expect(
        parseApiErrorBody({
          'start_date': ['This field is required.'],
        }),
        'Start date: This field is required.',
      );
    });

    test('multiple field errors are joined with newlines', () {
      expect(
        parseApiErrorBody({
          'start_date': ['This field is required.'],
          'end_date': ['Enter a valid date.'],
        }),
        'Start date: This field is required.\nEnd date: Enter a valid date.',
      );
    });

    test('nested field errors are flattened', () {
      expect(
        parseApiErrorBody({
          'employee': {
            'badge_id': ['Already taken.'],
          },
        }),
        'Badge id: Already taken.',
      );
    });

    test('string body values under non_field_errors work', () {
      expect(
        parseApiErrorBody({'non_field_errors': 'Request overlaps another leave'}),
        'Request overlaps another leave',
      );
    });

    test('returns null for empty maps and accepts plain strings', () {
      expect(parseApiErrorBody(null), isNull);
      expect(parseApiErrorBody(<String, dynamic>{}), isNull);
      expect(parseApiErrorBody(42), isNull);
      expect(parseApiErrorBody('plain text'), 'plain text');
    });
  });

  group('messageFromDio', () {
    test('400 with non_field_errors is human-readable', () {
      final e = _dio(
        statusCode: 400,
        data: {
          'non_field_errors': ["Employee doesn't have enough leave days"],
        },
      );
      final msg = messageFromDio(e);
      expect(msg, "Employee doesn't have enough leave days");
      expect(msg.contains('non_field_errors'), isFalse);
      expect(msg.contains('400'), isFalse);
    });

    test('401 on login uses credentials fallback when body empty', () {
      expect(
        messageFromDio(
          _dio(statusCode: 401, data: {}, path: '/auth/login/'),
        ),
        'Those credentials were not accepted.',
      );
    });

    test('401 elsewhere uses session expired fallback when body empty', () {
      expect(
        messageFromDio(_dio(statusCode: 401, data: {})),
        'Your session expired. Please sign in again.',
      );
    });

    test('403 fallback', () {
      expect(
        messageFromDio(_dio(statusCode: 403, data: {})),
        "You don't have permission to do that.",
      );
    });

    test('404 fallback', () {
      expect(
        messageFromDio(_dio(statusCode: 404, data: {})),
        "We couldn't find what you requested.",
      );
    });

    test('500 fallback', () {
      expect(
        messageFromDio(_dio(statusCode: 500, data: {})),
        'Something went wrong. Please try again.',
      );
    });

    test('offline / timeout fallback', () {
      expect(
        messageFromDio(
          _dio(
            statusCode: null,
            type: DioExceptionType.connectionTimeout,
          ),
        ),
        'Cannot reach the server. Check your connection and try again.',
      );
    });

    test('prefers plain server detail over status fallback', () {
      expect(
        messageFromDio(
          _dio(
            statusCode: 403,
            data: {'detail': 'Account locked. Try again in 10 minutes.'},
          ),
        ),
        'Account locked. Try again in 10 minutes.',
      );
    });

    test('never returns raw JSON or status codes', () {
      final msg = messageFromDio(
        _dio(
          statusCode: 400,
          data: {
            'start_date': ['Required'],
            'end_date': ['Required'],
          },
        ),
      );
      expect(msg.contains('{'), isFalse);
      expect(msg.contains('400'), isFalse);
      expect(msg.contains('start_date'), isFalse);
      expect(msg, contains('Start date:'));
      expect(msg, contains('End date:'));
    });
  });

  group('userFacingError', () {
    test('ApiException message passes through', () {
      expect(
        userFacingError(ApiException('Already submitted')),
        'Already submitted',
      );
    });

    test('strips Exception prefix', () {
      expect(
        userFacingError(Exception('Turn on GPS to punch at this site.')),
        'Turn on GPS to punch at this site.',
      );
    });

    test('hides Dio dumps and stacks', () {
      expect(
        userFacingError(
          Exception('DioException [connection error]: API_BASE_URL'),
        ),
        'Cannot reach the server. Check your connection and try again.',
      );
      expect(
        userFacingError(
          Exception('boom\n#0      Foo.bar (package:app/x.dart:1:2)'),
        ),
        'Something went wrong. Please try again.',
      );
    });
  });

  group('throwApi', () {
    test('throws ApiException with parsed message and status', () {
      try {
        throwApi(
          _dio(
            statusCode: 400,
            data: {
              'non_field_errors': ["Employee doesn't have enough leave days"],
            },
          ),
        );
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.message, "Employee doesn't have enough leave days");
        expect(e.statusCode, 400);
      }
    });
  });
}

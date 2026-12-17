/// Project-scoped Norbix API (https://api.norbix.ai).
///
/// Resources are exposed directly on [NorbixApi]:
///
/// ```dart
/// final api = NorbixApi();
/// await api.users.getUsers();
/// await api.auth.authenticate();
/// ```
library;

// Re-export shared core types so callers don't need a separate import.
export 'src/core/config.dart';
export 'src/core/errors.dart';
export 'src/core/expanded_reference.dart';
export 'src/core/http_driver.dart';
export 'src/core/pkce.dart';
export 'src/core/realtime.dart';
export 'src/core/resource.dart';
export 'src/core/social.dart';
export 'src/core/transport.dart';

export 'src/api/client.dart' show NorbixApi, kNorbixApiDefaultBaseUrl;
export 'src/api/resources/ai_chat.dart';
export 'src/api/resources/api_keys.dart';
export 'src/api/resources/auth.dart';
export 'src/api/resources/code.dart';
export 'src/api/resources/database.dart';
export 'src/api/resources/files.dart';
export 'src/api/resources/logs.dart';
export 'src/api/resources/payments.dart';
export 'src/api/resources/public_projects.dart';
export 'src/api/resources/user_auth.dart';
export 'src/api/resources/users.dart';

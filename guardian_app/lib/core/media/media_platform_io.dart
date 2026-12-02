import 'package:http/http.dart' as http;

/// Nativ (Android/Windows): kein Browser-Cookie → jeder Appwrite-Request
/// trägt ein JWT.
const mediaSendJwtFirst = true;

http.Client createAuthedMediaClient() => http.Client();

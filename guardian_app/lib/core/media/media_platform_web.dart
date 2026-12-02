import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Web: Die Session ist ein first-party Cookie von appwrite.guardian-com.de
/// (gleiche Hauptdomain wie die App). Mit `withCredentials` geht es mit, wie
/// bei allen SDK-Calls; JWT nur als Fallback bei 401.
const mediaSendJwtFirst = false;

http.Client createAuthedMediaClient() => BrowserClient()..withCredentials = true;

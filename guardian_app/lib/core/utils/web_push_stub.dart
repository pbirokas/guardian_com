import 'web_push_state.dart';

Future<WebPushState> readWebPushState() async => WebPushState.unsupported;

bool get isWebPushPermissionGranted => false;

Future<bool> requestWebPushPermission() async => false;

Future<Map<String, dynamic>?> currentWebPushSubscription() async => null;

Future<Map<String, dynamic>> subscribeWebPush() =>
    throw UnsupportedError('Web Push gibt es nur im Browser');

Future<String?> unsubscribeWebPush() async => null;

Future<void> closeWebNotifications() async {}

String? takeWebOpenPath() => null;

Stream<void> get webOpenRequests => const Stream.empty();

void setWebCurrentPath(String path) {}

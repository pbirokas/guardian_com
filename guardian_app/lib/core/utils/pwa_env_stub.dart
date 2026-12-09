bool get isAppleMobileBrowser => false;

bool get isRunningAsInstalledPwa => false;

bool get canPromptInstall => false;

Stream<void> get installAvailabilityChanges => const Stream.empty();

Future<bool> promptInstall() async => false;

bool get supportsAppBadge => false;

void setAppBadge(int count) {}

/// What the backup with Thread closed tells you, if anything: a short line
/// for a notification, or null when there's nothing to say.
///
/// [waitingFor] is what the backup ended waiting for; [newFailures] how many
/// files failed this run; [lastDone] the last time anything was backed up,
/// and [waiting] how many files are still to go.
String? problemNote({required String? waitingFor, required int newFailures, required DateTime? lastDone, required int waiting, required DateTime now}) {
  if (waitingFor == 'sign in') return 'thread was signed out · open it to sign in again';
  if (waitingFor == 'photo access') return "thread can't see your photos any more · open it to allow them";
  if (newFailures > 0) return newFailures == 1 ? "1 file couldn't be backed up" : "$newFailures files couldn't be backed up";
  // The server not answering for a day while files wait.
  if (waitingFor == 'the server' && waiting > 0 && (lastDone == null || now.difference(lastDone) > const Duration(days: 1))) {
    return "your server hasn't answered for a day · $waiting waiting";
  }
  return null;
}

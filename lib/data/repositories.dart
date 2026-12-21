import 'dart:io';
import 'dart:typed_data';

import 'models.dart';

/// Where photos come from: [LiveLibrary] (the server's library copied to
/// the phone database, plus phone photos not backed up yet).
abstract interface class PhotoLibrary {
  Future<List<Photo>> loadAll();
}

/// Where the backup status comes from: [SampleBackup] in tests and
/// previews (the real backup is LiveBackupNotifier).
abstract interface class BackupSource {
  BackupStatus current();
}

/// Albums and the Library's lists: Immich's albums, trash and archive,
/// plus the phone database ([LiveCollections]; [SampleCollections] in tests).
abstract interface class CollectionsSource {
  /// [waiting]: photos not backed up yet (only the sample needs it).
  Future<Collections> load(List<Photo> photos, {int waiting = 0});

  /// Photo ids marked favorite when the app starts.
  Set<String> initialFavorites();

  /// Marks photos favorite, or not.
  Future<void> setFavorite(Set<String> ids, bool on);

  /// Takes photos out of the trash, back into the library.
  Future<void> restore(Set<String> ids);

  /// Moves photos to the trash (server photos only).
  Future<void> trash(Set<String> ids);
  Future<void> addToAlbum(String albumId, Set<String> ids);

  /// Returns the new album's id.
  Future<String> createAlbum(String name, Set<String> ids);

  /// The photo's original file on the phone (downloaded for a server
  /// photo), for sharing or saving. Null when it can't be had.
  Future<File?> originalFile(Photo photo);

  /// The phone's own copy of the photo (its media id), when it has one.
  Future<String?> phoneCopy(Photo photo);

  /// Which of these photos (by id) also have a copy on the phone.
  Future<Set<String>> withPhoneCopy(List<Photo> photos);

  /// Saves a server photo's original into the phone's gallery.
  Future<void> saveToPhone(Photo photo);

  /// Deletes a phone-only photo from the phone (Android asks first).
  /// True when it was deleted.
  Future<bool> deleteFromPhone(Photo photo);

  /// Moves the phone's own copies of these photos to its recycle bin.
  /// Returns how many went.
  Future<int> trashPhoneCopies(List<Photo> photos);

  /// Deletes photos in the trash for good, from the server too.
  Future<void> deleteForGood(Set<String> ids);
}

/// Smart search: photos that match a description, closest first.
/// Immich's smart search ([LiveSearch]; [SampleSearch] in tests).
abstract interface class SearchSource {
  Future<List<Photo>> search(String query, SearchFilters filters, List<Photo> photos);
}

/// Talks to the Immich server about the connection itself: [ImmichServer]
/// ([SampleServer] in tests and previews).
abstract interface class ServerSource {
  /// Tries an address: is Immich there, which version, how fast.
  Future<ServerCheck> check(String address);

  /// Signs in at [address] and keeps the login session on the phone (never
  /// the password). Returns an error to show, or null when it worked.
  Future<String?> signIn(String address, String email, String password);

  /// Whether the kept session still works: true yes, false it ended (it is
  /// then forgotten), null couldn't tell (no answer).
  Future<bool?> stillSignedIn(String address);

  /// Forgets the session, and ends it on the server when [address] answers.
  Future<void> signOut(String? address);

  /// Which account is signed in (server and user id), or null.
  Future<String?> get account;

  /// The email of the account signed in, if any.
  Future<String?> get signedInAs;
}

/// The phone itself: permissions and the folders photos live in:
/// [DevicePhoneMedia] ([SampleMedia] in tests and previews).
abstract interface class PhoneMedia {
  Future<MediaAccess> photoAccess();

  /// Shows Android's own question. Asking again after "don't allow" twice
  /// shows nothing: then only [openAppSettings] helps.
  Future<MediaAccess> askPhotos();

  Future<bool> notificationsAllowed();
  Future<bool> askNotifications();

  /// Whether Phlox may trash photos without Android asking each time
  /// ("media management"); null when the phone doesn't have it (before
  /// Android 12). [openTrashWithoutAsking] shows Android's page to allow it.
  Future<bool?> trashWithoutAsking();
  Future<void> openTrashWithoutAsking();

  /// Whether Android's battery saving leaves Phlox alone, so a long
  /// backup isn't stopped halfway.
  Future<bool> backgroundAllowed();
  Future<bool> askBackground();

  /// Phlox's page in Android's settings.
  Future<void> openAppSettings();

  /// Folders with photos or videos in them, the camera's first.
  /// The phone's folders; with [places], where each one is (a little slower:
  /// only the folder list on screen needs it).
  Future<List<BackupFolder>> folders({bool places = false});

  /// Every photo and video in a folder.
  Future<List<PhoneFile>> files(String folderId);

  /// Only the folder's files made at or after [since]: a quick look for
  /// new photos without reading the whole folder.
  Future<List<PhoneFile>> filesSince(String folderId, DateTime since);

  /// Where the original file is, to read it for upload.
  Future<String?> pathOf(String id);

  /// A small preview, for the backup screen.
  /// A small square picture of it; [size] is the longest side in pixels.
  Future<Uint8List?> thumbnail(String id, {int size = 132});

  /// A screen-sized picture of it, kept to its shape.
  Future<Uint8List?> preview(String id);

  /// Puts a file into the phone's gallery (Pictures/Phlox).
  Future<void> saveToGallery(File file, String name, {required bool isVideo});

  /// Deletes photos from the phone; Android asks the person first.
  /// Returns the ids deleted.
  Future<List<String>> delete(List<String> ids);

  /// Into the phone's own recycle bin (deleted outright on Android 10 and
  /// older). Android asks first. Returns the ids moved.
  Future<List<String>> trash(List<String> ids);
}

/// A phone file to upload.
class UploadItem {
  const UploadItem({required this.id, required this.path, required this.name, required this.createdAt, required this.modifiedAt, required this.checksum, this.isVideo = false, this.durationMs = 0});

  final String id;
  final String path;
  final String name;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final String checksum;
  final bool isVideo;
  final int durationMs;
}

/// What the server says about a fingerprint before uploading.
enum Verdict {
  /// Not there yet: send it.
  send,

  /// Already there.
  have,

  /// The server can't take this kind of file.
  cannot,
}

sealed class UploadResult {
  const UploadResult();
}

/// On the server now (or it already was).
final class Sent extends UploadResult {
  const Sent(this.remoteId, {this.duplicate = false});
  final String remoteId;
  final bool duplicate;
}

/// Didn't work. [giveUp]: trying again won't help.
final class NotSent extends UploadResult {
  const NotSent(this.reason, {this.giveUp = false});
  final String reason;
  final bool giveUp;
}

/// The login session ended: sign in again first.
final class SignedOut extends UploadResult {
  const SignedOut();
}

/// Sending photos to the server: [ImmichServer].
abstract interface class UploadServer {
  /// What the server says for each id's fingerprint. Throws when it can't
  /// be asked (no answer); a null result means the session ended.
  Future<Map<String, (Verdict, String?)>?> whichToSend(String address, Map<String, String> checksums);

  /// Sends one file. [progress] goes from 0 to 1.
  Future<UploadResult> upload(String address, UploadItem item, void Function(double progress) progress);
}

/// One line of Immich's sync stream: what changed, and the ack that tells
/// the server it's been stored.
typedef SyncLine = ({String type, Map<String, Object?> data, String ack});

/// The session ended on the server: sign in again.
/// The address isn't allowed for plain http right now (see net_rules.dart).
class NotAllowed implements Exception {
  const NotAllowed(this.reason);
  final String reason;
  @override
  String toString() => 'NotAllowed($reason)';
}

class SignedOutException implements Exception {
  const SignedOutException();
}

enum ImageSize { thumbnail, preview }

/// The server's library: copying it to the phone, its pictures, and
/// changes made from Phlox. Each call throws [SignedOutException] when
/// the session ended.
abstract interface class LibraryServer {
  /// Reads the changes since the last acks, in batches of lines.
  Future<void> syncStream(String address, List<String> types, Future<void> Function(List<SyncLine> lines) onBatch, {bool reset = false});

  Future<void> syncAck(String address, List<String> acks);

  /// Forgets every ack, so the next stream sends everything.
  Future<void> syncForget(String address);

  /// A picture's bytes, or null when the server has none.
  Future<List<int>?> image(String address, String id, ImageSize size);

  /// Where a video streams from, and the headers it needs.
  Future<(Uri, Map<String, String>)> video(String address, String id);

  Future<void> setFavorite(String address, Set<String> ids, bool on);
  Future<void> restore(String address, Set<String> ids);
  Future<void> deleteForGood(String address, Set<String> ids);

  /// Moves photos to Immich's trash.
  Future<void> trash(String address, Set<String> ids);
  Future<void> addToAlbum(String address, String albumId, Set<String> ids);

  /// Makes an album, with photos in it or empty. Returns its id.
  Future<String> createAlbum(String address, String name, Set<String> ids);

  /// Downloads the original file into [to].
  Future<void> original(String address, String id, File to);


  /// Immich's smart search: ids, best first.
  Future<List<String>> smartSearch(String address, String query, {bool videos = false});
}

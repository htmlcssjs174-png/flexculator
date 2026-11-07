# Private vault: research and design notes

How "calculator vault" apps work, and the choices made for Flexculator.

## How popular calculator vault apps work

Apps such as *Calculator Vault*, *Calculator# – Hide Photos* and *HideX* share
the same pattern:

1. **Disguise.** The launcher icon and first screen are a normal, working
   calculator.
2. **Secret entry.** On first use the user creates a numeric PIN. Typing that
   PIN and pressing `=` opens the hidden vault. Any other input just
   calculates.
3. **Private storage.** Imported photos, videos and files are moved into
   storage that the Gallery and other apps cannot see.
4. **Extras.** Some apps also have screenshot blocking, auto-lock, a recovery
   question, intruder selfies, decoy (fake) vaults and cloud backup.

## How files are hidden from the Gallery on Android

| Approach | Hidden from Gallery? | Notes |
|---|---|---|
| Put a `.nomedia` file in a shared folder | Mostly | Some gallery apps ignore it. File managers still show the files. Weak. |
| Rename files or extensions in shared storage | Partly | Easy to find. Breaks on Android 11+ scoped storage. |
| **App-private internal storage** (`/data/data/<pkg>/files`) | **Yes** | Sandboxed per app. MediaStore never scans it. Other apps and file managers can't read it without root. Covered by the device's file-based encryption. **Chosen.** |
| App-private storage + app-level AES encryption | Yes | Also protects rooted devices and raw backups. Costs: decrypting into memory or temp files to view, slow for large videos, and losing the key loses everything. Possible later upgrade. |

Flexculator stores the vault in `getApplicationSupportDirectory()/vault`.
That is app-private internal storage on Android, and *Application Support* on
iOS, which the Files app doesn't show. A `.nomedia` marker is added anyway as
defence in depth.

## Removing the original from the Gallery

Copying a photo into private storage isn't enough, because the original is
still in the Gallery. Vault apps that make photos disappear do this:

1. Request **photo/video access** (`READ_MEDIA_IMAGES` + `READ_MEDIA_VIDEO` on
   Android 13+, `READ_EXTERNAL_STORAGE` on older versions). Android 14+ also
   lets the user grant access to selected photos only.
2. Show **their own in-app gallery** so the user can multi-select items.
3. **Copy** each item into private storage, and **check** the copy is complete.
4. **Delete the original** through MediaStore. On Android 11+, Android always
   shows a system dialog ("Allow Flexculator to delete these N items?"). That
   is an OS rule and every vault app shows it. The optional `MANAGE_MEDIA`
   special access (Android 12+, enabled by the user in Settings → Special app
   access → Media management) removes the dialog. Flexculator doesn't use it
   yet.

Flexculator does exactly this using the
[`photo_manager`](https://pub.dev/packages/photo_manager) package
(`lib/vault/gallery_picker_page.dart` and `_addMedia` in
`lib/vault/vault_home_page.dart`):

- Only items whose vault copy was verified are deleted. If copying fails, the
  original is left untouched.
- If the user cancels the delete dialog, the copies stay in the vault and the
  app tells the user the originals are still visible.
- On iOS, deleted photos go to **Recently Deleted** for 30 days (an iOS rule).
  The app tells the user to empty that album.
- **Unhide** does the reverse: it saves the item back to the Gallery and then
  removes it from the vault.
- **Fallback:** if the user refuses photo access, they can use the system
  Photo Picker instead. It needs no permission but can only copy, so the
  originals stay.

**Google Play:** `READ_MEDIA_IMAGES` / `READ_MEDIA_VIDEO` are restricted by
the *Photo and Video Permissions* policy. When you upload the app you must
fill in the declaration in Play Console (App content → Photo and video
permissions). Explain that the app's core feature is moving user-selected
photos and videos into a private vault and removing them from the shared
gallery. Many vault apps are approved this way, but approval is Google's
decision. If it's rejected, the fallback is to remove those permissions and
ship copy-only mode.

## Security choices

- **PIN storage:** a salted PBKDF2-HMAC-SHA256 hash (20,000 iterations) in
  app-private shared preferences. The PIN itself is never stored. The hashing
  runs in a background isolate so the UI doesn't freeze.
- **Brute force:** 5 wrong PINs on the lock screen cause a 30-second lockout.
  The calculator's `=` check never counts as a failed attempt; otherwise
  ordinary calculations could lock the vault. It still respects an active
  lockout.
- **Recovery:** a security question chosen during setup. The answer is stored
  as a hash and is not case sensitive. Without it, a forgotten PIN can't be
  recovered, because no copy of the vault exists anywhere else.
- **Screenshots and Recents:** `FLAG_SECURE` is set while any vault screen is
  open, through a small `MethodChannel` in `MainActivity.kt`.
- **Auto-lock:** leaving the app closes the vault. The lock is paused while
  the app's own Photo Picker or share sheet is open.
- **Backups:** `allowBackup="false"` and `data_extraction_rules.xml` keep vault
  data out of Google Drive backups and device-to-device transfers.
- **No INTERNET permission:** the release app can't send data anywhere, which
  the privacy policy can state honestly.
- **Hidden menu entry (optional):** vault settings can hide "Private Vault"
  from the drawer, so the only way in is the secret code.

## Limitations (tell users)

- Uninstalling the app or clearing its data **permanently deletes** the vault.
- On a rooted device, app-private files are readable. App-level encryption
  would be needed to protect against that.
- "Share / Export" puts a copy outside the vault, and "Unhide" moves the
  item back to the Gallery.

## Play Store notes

- The *Deceptive Behavior* policy allows vault apps that disguise themselves,
  but the store listing must clearly describe the hidden vault.
- Fill in the **Data safety** form: no data collected or shared, and data is
  stored on the device only.
- A **privacy policy URL** is required. Host `PRIVACY_POLICY.md`, for example
  with GitHub Pages, after replacing the contact placeholders.

## Possible future features

App-level AES-GCM encryption, biometric unlock (`local_auth`), a decoy PIN
that opens an empty vault, intruder selfie on wrong PINs, albums and folders,
video thumbnails (`video_thumbnail`), and encrypted backup and export.

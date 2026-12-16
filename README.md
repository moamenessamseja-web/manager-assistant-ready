# Manager Assistant

**Easier Management. Clearer Follow-up. Less Administrative Clutter.**

An Arabic-first app for independent cafés and small businesses. It replaces the paper notebook and the scattered
WhatsApp notes with one place where the owner records what happens during the day and sees what needs attention.

العربية: [README_AR.md](README_AR.md)

## What it helps you manage

| Area | What you can do |
|---|---|
| **Employees** | Attendance and check-out, advances, deductions, bonuses, tips (kept separate from wages), pay by month / day / shift / hour, shift length and pattern (8 h, 12 h, fixed, rotating) |
| **Suppliers** | Deliveries (expected and received), purchases, payments, outstanding balance per supplier |
| **Customer receivables** | Customers, credit sales and extra charges, partial or full payments, opening balances, balance and history per customer |
| **Commitments & reminders** | Local reminders; a customer's *promise to pay* is tracked as a reminder and never changes the balance until a payment is recorded |
| **Daily follow-up** | A Today screen and a weekly Brief that separate *what is owed right now* from *what moved this week* |

### Typing or speaking an entry

The chat accepts short Egyptian Arabic sentences and turns them into the same records the manual screens create:

```
ضيف على حموده ١٠٠ جنيه طلبات بتاريخ ٢٠ نوفمبر     → credit sale
جمال دفع ٢٠٠ جنيه                                  → customer payment
فكرني صبحي هيدفع ٤٠٠ بكرة الساعة ٥ مساءً            → reminder (balance unchanged)
حساب جمال كام؟   /   مين عليه فلوس؟                 → balance / who owes
```

How it works: a **local, rule-based Arabic command engine** (normalisation of Arabic text and digits, intent rules,
field extraction, name matching). It runs on the phone. It does not use any AI service, needs no account and no
API key, and makes no network calls to understand a sentence.

Safety rules the engine follows: it never guesses a missing name, amount, date or direction; it asks a short
question (with tap buttons) instead; a quantity is never read as money; every saved operation is idempotent so a
retry or a double tap cannot record it twice. Success is reported only after the record is actually saved.

## Backup, restore and sharing

All data lives on the phone, so the app gives the owner explicit tools to keep it safe and to hand information to other people.

### Backup and restore (Settings → Backup)

| | |
|---|---|
| **Export** | One JSON file, created on demand, shared through the phone's own share sheet (WhatsApp to yourself, e-mail, Drive, a file manager). The screen shows the date of the last backup and warns when it is more than a week old. |
| **What is saved** | Employees (attendance, advances, deductions), suppliers, customers and their accounts, commitments and reminders, rules, shifts, daily closings, shortages, the correction (audit) log, the café name and logo, employee photos, and the app settings. |
| **What is not saved** | The "talk to the assistant" chat history, pending half-finished operations, duplicate-protection keys and the diagnostics log. |
| **Restore** | Pick a backup file. It is checked completely **before** anything is touched; the screen then summarises what is inside (counts, receivables, supplier balances, date) and asks for confirmation. |
| **Safety guarantees** | The file carries a format id and a SHA-256 checksum, and every record is validated. A damaged file, a foreign file, or a backup made by a **newer** app version is refused with a clear Arabic message. Restore is a **full replacement, never a merge**, so there are no duplicates and ids and relations are unchanged. **No partial restore:** an automatic *safety backup* of the current data is written first and listed on the same screen (one tap to go back), and if any write fails midway the previous data is put back automatically. |

Backups are **manual**: nothing is uploaded anywhere and there is no cloud sync. The owner is responsible for exporting a file and keeping it somewhere safe.

### Sharing what the app produces

Everything below goes through the phone's share sheet. The app sends nothing by itself and has no server.

- **Account statements** (customer or supplier, for a date range): shared as text, or copied to paste into WhatsApp.
- **Daily closing receipt:** shared as text, as an **image (PNG)**, or copied.
- **Supplier orders:** the order text is shared to the supplier.
- **Backup file:** see above.

## Limitations (please read before selling or deploying)

- **Data lives on the device only.** There is no cloud sync and no multi-device or multi-user business account.
  Uninstalling the app deletes its data, so export a backup first.
- **Backups are manual and local to what the owner exports.** There is no automatic or cloud backup. If the phone is lost or reset and no exported file exists, the data is gone. Export a backup regularly (Settings → Backup).
- **Changing the app identity creates a separate installation.** Version `com.moamen.manager_assistant` installs
  *next to* older test builds (`com.example…`) and does not carry their data over.
- **One-time reinstall for early builds.** Builds before `build-170` were signed with a different, throw-away key, so Android will not install a newer build over them. Export a backup, uninstall, install a current build, then restore. From `build-170` on every build is signed with the same permanent key.
- **Voice input depends on the phone's own speech service** (and on Arabic being available on it). Recognised text
  is placed in the text box for review and is **never sent automatically**. Typing always works, and the keyboard's
  dictation button is a valid alternative.
- The command engine understands common phrasings, **not every sentence**. When it does not understand, it says so.
- Not a POS, not an inventory system, and **not a legally certified accounting or payroll system**. Figures are
  operational records to help the owner follow up.
- Android is the verified platform. iOS configuration exists but has only been compile-checked, never run on a device.

## For developers

- Flutter 3.47.7 (pinned in CI), Dart 3.13. Local storage via `shared_preferences`, notifications via
  `flutter_local_notifications`, voice via `speech_to_text`.
- `lib/services/local_command_parser.dart` — deterministic parser; `assistant_controller.dart` — validation and
  execution; `storage_service.dart` — serialised, verified writes.
- Offline test suite: `flutter test --exclude-tags live`. The parser and pure models can also be tested with plain
  Dart.
- The Android project is generated in CI (`flutter create --org com.moamen --project-name manager_assistant`);
  application id **`com.moamen.manager_assistant`**.
- Builds: Actions → "Build APK" runs analyze + tests, builds a release APK and publishes it as a GitHub Release for manual download.
- **Signing (stable):** release APKs are signed with one permanent key held in GitHub Actions secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`); the key file is never committed. The build **fails** if a secret is missing or the key is not the expected one (there is no fallback to a random key), then verifies the finished APK with `apksigner`. The public certificate fingerprint (SHA-256 `810e1576…81b5`, kept in `signing/EXPECTED_CERT_SHA256.txt`) is printed in every release's notes; compare it to confirm an APK is genuine. **Keep an offline copy of the keystore:** if it is lost, future builds cannot update installed apps.
- Project memory and verification evidence live in `.agent/`.

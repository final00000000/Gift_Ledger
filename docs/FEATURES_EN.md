# ✨ Features

For workflows and limits, see the [Modern Ledger Guide](./LEDGER_UPGRADE_GUIDE.md) (Chinese).

## 📑 Table of Contents

- [Data Statistics](#-data-statistics)
- [Record Management](#-record-management)
- [Event Books & Batch Entry](#-event-books--batch-entry)
- [Contact Management](#-contact-management)
- [Receipt Attachments](#-receipt-attachments)
- [Security & Privacy](#-security--privacy)
- [Reminders & Templates](#-reminders--templates)
- [Data & Backups](#-data--backups)
- [UI & Experience](#-ui--experience)
- [Cross-platform](#-cross-platform)

---

## 📊 Data Statistics

- **Balance Overview**: Clear income/expense comparison cards
- **Real-time Balance**: Dynamic balance calculation
- **Visual Charts**: Intuitive trend charts

## 📝 Record Management

- **Quick Bookkeeping**: Simple input with custom amounts
- **Smart Suggestions**: Contact suggestions from history
- **Flexible Categories**: Wedding, baby shower, housewarming, birthday, funeral, New Year
- **Relationship Tags**: Friends, colleagues, relatives, classmates
- **Lunar Date**: Lunar calendar selection for traditional dates
- **Payment Methods**: Unclassified, cash, WeChat, Alipay, bank transfer and other; existing records default to unclassified

## 📚 Event Books & Batch Entry

- **Event Books**: Organize records by event
- **Batch Entry**: Add multiple records quickly
- **Event Stats**: Totals and counts per event
- **Paste a List**: Paste names and amounts, review each line, correct or exclude entries, then submit the selected batch
- **Explicit Identity Selection**: Resolve contacts per row instead of assigning every matching name to one person
- **Reconciliation**: Check received and sent amounts separately by payment method; all used methods must match actual amounts, with no unclassified records, before closing
- **Closed Books**: Related transactions, contact ownership and receipts are protected; explicitly reopen the event before editing

## 👥 Contact Management

- **Contact Profiles**: View received/sent totals, history, contact information and notes; add another record for that identity
- **Aliases & Search**: Search names and aliases while keeping people with the same name as distinct identities
- **Manual Merge**: Preview profiles and record counts, resolve conflicting fields, then merge; linked closed events must be reopened first
- **Return Status**: Pending/returned labels
- **Progress Visualization**: Visual progress bars

## 🧾 Receipt Attachments

- **Images**: Select static JPEG, PNG or WebP files using the system picker; preview or remove selections before saving
- **Viewing**: Load thumbnails first and open larger images on demand; receipts linked to closed events are read-only
- **Limits**: Up to 6 images per record, 10 MiB and 40 megapixels per image
- **Privacy & Portability**: Hidden mode does not display images; full JSON backups contain image data rather than device-specific paths
- **Current Scope**: No OCR; removing a reference retains the underlying image and existing backups

## 🔐 Security & Privacy

- **Security Lock**: PIN-protected access
- **Privacy Display**: One toggle hides both names and amounts, including sensitive values in statistics insights
- **Notes & Tooltips**: Hidden mode protects notes, custom event names and categories; tooltips do not reveal the original text
- **Search & Editing**: Relocking hides search text, forms and name suggestions; unlocking restores unsaved content while the page remains alive
- **New Workflows**: Aliases, merge previews, reconciliation, pasted lists, restore previews and receipt images follow the privacy state
- **Protection Scope**: On-screen privacy masking, not database encryption
- **Unlock Flow**: No PIN prompt in no-lock mode

## 🔔 Reminders & Templates

- **Monthly Reminders**: Notifications only indicate pending items; open the app to view details
- **Message Templates**: Custom reminder templates
- **Fuzzy Amounts**: Optional fuzzy wording for messages

## 📦 Data & Backups

- **Full JSON Backups**: Include contacts, events, transactions, return links and receipts; up to 32 MiB per file and 20 MiB of receipt data
- **Restore Preview**: Read legacy format 2.0 and format 3; review the backup format, legacy identity backfill notice, additions, duplicates, matching names and errors before appending data
- **Identity & Links**: Recognize previously restored objects by stable identity and remap links; names alone never trigger an automatic merge
- **Pre-restore Snapshot**: Save a snapshot before writing and export it from the export menu; no one-click overwrite rollback is provided
- **Receipt Repair**: Valid backups can restore missing or damaged images without duplicating existing transactions; unrecoverable images are reported
- **Excel**: Filter exports by year and event book, including their intersection; ambiguous import names require review. Full JSON backups carry receipts and relationship data

## 🎨 UI & Experience

- **Modern Ledger Style**: Warm white surfaces, vermilion actions, fine dividers and closed-book markers
- **Clear Feedback**: Separate previews from writes, retain input after failures and hide sensitive content immediately
- **Responsive Layouts**: New workflows account for narrow screens, larger text and desktop widths; lists and images load on demand
- **Theme Modes**: Light, dark and system-following modes keep pages, overlays, gallery previews and platform shells aligned
- **Dual-track Refresh**: Main data pages share the pull threshold, flow feedback, success finish, failure retention and retry behavior
- **Statistics Reads**: Filters prefer aggregated queries and hidden tabs suspend redundant refreshes for large ledgers

## 🧩 Cross-platform

- The project includes Android, Windows, Web and iOS targets; consult delivery reports for actual platform validation
- Web JSON backup/restore uses bytes; the existing file-path-based Excel import is not supported on Web
- Web writes require a secure context and Web Locks support; unsupported environments reject writes. Browser storage is not cloud synchronization
- Android, iOS, Windows and Web theme shells follow the selected app mode; real-device upgrade coverage remains part of release validation

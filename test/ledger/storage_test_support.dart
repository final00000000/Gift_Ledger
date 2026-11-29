import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gift_ledger/services/ledger/native_ledger.dart';

Future<Database> createLegacyDatabase({bool migrate = true}) async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfiNoIsolate.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false));
  await db.execute(
      'CREATE TABLE guests (id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,relationship TEXT NOT NULL,phone TEXT,note TEXT)');
  await db.execute(
      'CREATE TABLE event_books (id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,type TEXT NOT NULL,date TEXT NOT NULL,lunarDate TEXT,note TEXT,createdAt TEXT NOT NULL)');
  await db.execute(
      'CREATE TABLE gifts (id INTEGER PRIMARY KEY AUTOINCREMENT,guestId INTEGER NOT NULL,amount REAL NOT NULL,isReceived INTEGER NOT NULL,eventType TEXT NOT NULL,eventBookId INTEGER,date TEXT NOT NULL,note TEXT,relatedRecordId INTEGER,isReturned INTEGER NOT NULL DEFAULT 0,returnDueDate TEXT,remindedCount INTEGER NOT NULL DEFAULT 0)');
  if (migrate) await upgradeLedgerV5(db);
  return db;
}

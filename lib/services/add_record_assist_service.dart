import '../models/gift.dart';
import '../models/guest.dart';

class AddRecordMatchResult {
  const AddRecordMatchResult({
    required this.guestId,
    required this.matchedGift,
  });

  final int guestId;
  final Gift matchedGift;
}

class AddRecordAssistService {
  const AddRecordAssistService();

  List<Guest> filterGuests(
    List<Guest> guests,
    String query, {
    int limit = 5,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return const [];
    }

    return guests
        .where((guest) =>
            guest.name.toLowerCase().contains(normalizedQuery) ||
            guest.aliases
                .any((alias) => alias.toLowerCase().contains(normalizedQuery)))
        .take(limit)
        .toList(growable: false);
  }

  AddRecordMatchResult? findMatchingGift({
    required String guestName,
    int? guestId,
    required String eventType,
    required List<Gift> pendingGifts,
    required List<Guest> guests,
  }) {
    final matchedGuest = guests
        .where((guest) =>
            guestId != null ? guest.id == guestId : guest.name == guestName)
        .toList();
    if (matchedGuest.length != 1) {
      return null;
    }

    final matchedGuestId = matchedGuest.first.id;
    if (matchedGuestId == null) {
      return null;
    }

    final matchedGifts = pendingGifts.where((gift) {
      return gift.guestId == matchedGuestId &&
          gift.eventType == eventType &&
          gift.relatedRecordId == null;
    }).toList(growable: false);

    if (matchedGifts.isEmpty) {
      return null;
    }

    return AddRecordMatchResult(
      guestId: matchedGuestId,
      matchedGift: matchedGifts.first,
    );
  }
}

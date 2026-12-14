import '../../auth/data/models/user_profile.dart';

class CommonAvailabilityCalculator {
  const CommonAvailabilityCalculator();

  List<AvailabilitySlot> calculate(
    List<List<AvailabilitySlot>> memberAvailabilities,
  ) {
    if (memberAvailabilities.isEmpty) return const [];

    final commonSlots = memberAvailabilities.first.toSet();
    for (final availabilities in memberAvailabilities.skip(1)) {
      commonSlots.retainAll(availabilities.toSet());
      if (commonSlots.isEmpty) return const [];
    }

    final result = commonSlots.toList()..sort(_compareSlots);
    return result;
  }

  Map<int, List<String>> groupByDay(List<AvailabilitySlot> availabilities) {
    final sortedSlots = availabilities.toSet().toList()..sort(_compareSlots);
    final grouped = <int, List<String>>{};
    for (final slot in sortedSlots) {
      grouped.putIfAbsent(slot.dayOfWeek, () => []).add(slot.slot);
    }
    return grouped;
  }

  List<AvailabilitySlot> calculateForProfiles(List<UserProfile> profiles) {
    return calculate(
      profiles.map((profile) => profile.availabilities).toList(),
    );
  }

  int _compareSlots(AvailabilitySlot a, AvailabilitySlot b) {
    final dayComparison = a.dayOfWeek.compareTo(b.dayOfWeek);
    if (dayComparison != 0) return dayComparison;
    return a.slot.compareTo(b.slot);
  }
}

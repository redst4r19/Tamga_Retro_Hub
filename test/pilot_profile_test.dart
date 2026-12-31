import 'package:canyon_strike/core/models/pilot_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PilotRank progression', () {
    test('rankForSector maps all 10 rank tiers accurately', () {
      expect(rankForSector(1).titleTr, equals('Aday Pilot'));
      expect(rankForSector(3).titleTr, equals('Keşif Pilotu'));
      expect(rankForSector(6).titleTr, equals('Teğmen'));
      expect(rankForSector(10).titleTr, equals('Yüzbaşı'));
      expect(rankForSector(18).titleTr, equals('Binbaşı'));
      expect(rankForSector(30).titleTr, equals('Yarbay'));
      expect(rankForSector(50).titleTr, equals('Albay'));
      expect(rankForSector(75).titleTr, equals('Tuğgeneral'));
      expect(rankForSector(100).titleTr, equals('Kanyon Mareşali'));
      expect(rankForSector(150).titleTr, equals('Efsanevi As'));
      expect(rankForSector(240).titleTr, equals('Efsanevi As'));
    });

    test('nextRankForSector and progress return expected milestones', () {
      expect(nextRankForSector(1)?.minSector, equals(3));
      expect(nextRankForSector(150), isNull);
      expect(rankProgressForSector(1), equals(0.0));
      expect(rankProgressForSector(2), closeTo(0.5, 0.01));
      expect(rankProgressForSector(150), equals(1.0));
    });
  });

  group('PilotAvatarSpec unlocks', () {
    test('4 starter avatars are unlocked at sector 1 and prestige avatars unlock at S10/S25/S50/S100', () {
      final starters = kPilotAvatars.where((a) => isAvatarUnlocked(a, 1)).toList();
      expect(starters.length, equals(4));

      final captain = avatarById('captain');
      final phantom = avatarById('phantom');
      final commander = avatarById('commander');
      final marshal = avatarById('marshal');

      expect(isAvatarUnlocked(captain, 9), isFalse);
      expect(isAvatarUnlocked(captain, 10), isTrue);

      expect(isAvatarUnlocked(phantom, 24), isFalse);
      expect(isAvatarUnlocked(phantom, 25), isTrue);

      expect(isAvatarUnlocked(commander, 49), isFalse);
      expect(isAvatarUnlocked(commander, 50), isTrue);

      expect(isAvatarUnlocked(marshal, 99), isFalse);
      expect(isAvatarUnlocked(marshal, 100), isTrue);
    });

    test('avatarById falls back to default avatar on unknown ID', () {
      expect(avatarById('unknown_id').id, equals(kDefaultAvatarId));
      expect(avatarById(null).id, equals(kDefaultAvatarId));
    });
  });
}

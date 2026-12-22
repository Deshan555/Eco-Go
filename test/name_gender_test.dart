import 'package:dumpster/lib_util/name_gender.dart';
import 'package:dumpster/widgets/avatar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void all(NameGender expected, String names) {
    for (final n in names.trim().split(RegExp(r'\s*,\s*'))) {
      expect(guessGender(n), expected, reason: n);
    }
  }

  test('Sinhala names in English letters', () {
    all(
      NameGender.male,
      'Nimal, Kasun, Lahiru, Nuwan, Chaminda, Sanjeewa, Sanjeeva, Ranasinghe Sunil, Gunapala, '
      'Wijesiri, Dayasena, Somadasa, Indika, Amila, Kapila, Nishantha, Dileep, Mahendra, Hashan, Tharindu, SAMPATH',
    );
    all(
      NameGender.female,
      'Kamala, Dilani, Sanduni, Nimali, Chathurika, Jayanthi, Vasanthi, Anoma, Hiruni, Thilini, '
      'Somawathi, Dinithi, Nadeesha, Kusumawathi, Ishanka Kumari, Malani',
    );
  });

  test('Tamil names in English letters', () {
    all(
      NameGender.male,
      'Suresh, Murugan, Ravi, Sivakumar, Yogarajah, Ramanathan, Mahalingam, Krishnamoorthy, '
      'Sathiyaseelan, Kumaravel, Karthik, Muralitharan',
    );
    all(
      NameGender.female,
      'Priya, Lakshmi, Mahalakshmi, Kavitha, Tharshini, Tamilselvi, Meenakshi, Kayalvizhi, '
      'Sivaranjani, Poongodi, Malar, Bhavani',
    );
  });

  test('Muslim names in English letters, in their many spellings', () {
    all(
      NameGender.male,
      'Mohamed, Mohammed, Muhammadh, Mohamed Imran, Abdul Kareem, Abdullah, Ahamed, Ali, Rizvi, Hussain, '
      'Yoosuf, Farook',
    );
    all(NameGender.female, 'Fathima, Fatima, Faathima, Fathima Rizan, Ayesha, Zainab, Nasreen, Yasmin, Sithy, Mariam');
  });

  test('English names', () {
    all(NameGender.male, 'John, David, Stephen, Anthony, Dominic, Trevor, Mr Silva');
    all(NameGender.female, 'Mary, Susan, Elizabeth, Ann, Anne, Jennifer, Karen, Catherine, Mrs Perera');
  });

  test('names in Sinhala and Tamil letters', () {
    all(NameGender.male, 'නිමල්, කසුන්, ලහිරු, නිශාන්ත, විජේසිරි, රවි, முருகன், குமார், சுரேஷ், ரவி, மணி');
    all(NameGender.female, 'කමලා, සඳුනි, චන්ද්‍රිකා, දිලානි, அனிதா, கமலா, சுமதி, லட்சுமி, மலர்');
  });

  test('initials are skipped; names used for both, and unknown ones, are not guessed', () {
    all(NameGender.male, 'K. M. Nimal, S.Ravi');
    all(NameGender.female, 'A.B. Dilani');
    all(NameGender.unknown, 'Samantha, Chandima, Ishara, Dinuka, Alex, Xqz, K. M., 123');
    expect(guessGender(''), NameGender.unknown);
  });

  test('the avatar suits the name, is the same every time, and varies between people', () {
    String of(String first, [String last = 'Perera']) => avatarForName(firstName: first, lastName: last);
    expect(maleAvatars.map(avatarId), contains(of('Nimal')));
    expect(femaleAvatars.map(avatarId), contains(of('Dilani')));
    expect(neutralAvatars.map(avatarId), contains(of('Samantha')));
    expect(of('Nimal'), of('Nimal'));
    expect(
      {
        for (final l in ['Perera', 'Silva', 'Fernando', 'Dias', 'Bandara']) of('Nimal', l),
      }.length,
      greaterThan(2),
    );
    final used = [...maleAvatars, ...femaleAvatars, ...neutralAvatars];
    expect(used.toSet().length, used.length);
    expect(used.every((i) => i >= 0 && i < avatarCount), isTrue);
  });
}

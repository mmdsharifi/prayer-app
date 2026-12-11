import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/hadith/hadith.dart';

void main() {
  group('HDT-03 one merged source line', () {
    test('HDT-03 repeated «به روایت» becomes one phrase', () {
      expect(
        mergeTakhrij('به روایت ابن ماجه - به روایت ترمذی - به روایت احمد'),
        'به روایت ابن ماجه، ترمذی و احمد',
      );
      expect(
        mergeTakhrij('به روایت حاکم - به روایت طبرانی'),
        'به روایت حاکم و طبرانی',
      );
    });

    test('HDT-03 متفق علیه absorbs Bukhari and Muslim', () {
      expect(mergeTakhrij('به روایت مسلم - متفق علیه'), 'متفق علیه');
      expect(
        mergeTakhrij('به روایت ترمذی - متفق علیه'),
        'متفق علیه؛ و به روایت ترمذی',
      );
    });

    test('HDT-03 notes and single sources stay as written', () {
      const note =
          'به روایت ابن ماجه - بخاری آن را به صورت معلق با صیغهٔ جزم روایت کرده است - به روایت احمد';
      expect(mergeTakhrij(note), note);
      expect(mergeTakhrij('صحیح مسلم، حدیث ۲۶۹۹'), 'صحیح مسلم، حدیث ۲۶۹۹');
      expect(mergeTakhrij('به روایت مسلم'), 'به روایت مسلم');
    });
  });
}

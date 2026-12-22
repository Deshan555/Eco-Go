/// Whether a first name is usually a man's or a woman's in Sri Lanka. [unknown] when it is used for
/// both, or not recognised.
enum NameGender { male, female, unknown }

/// Guesses from a Sri Lankan [name]: Sinhala, Tamil, Muslim, Burgher and English names, in Latin,
/// Sinhala or Tamil letters. It looks for a known name first, then at how the name ends. Runs on the
/// phone; nothing is sent anywhere. **Only a guess**: use it for things the citizen can change, such as
/// the first avatar, and never show it to them or store it.
///
/// Of several words the first that says anything decides ("Fathima Rizan" is Fathima); initials are
/// skipped ("K. M. Nimal").
NameGender guessGender(String name) {
  for (final word in name.split(RegExp(r'[\s.,\-]+'))) {
    if (word.isEmpty) continue;
    final code = word.runes.first;
    final guess = code >= 0x0D80 && code <= 0x0DFF
        ? _sinhala(word)
        : code >= 0x0B80 && code <= 0x0BFF
        ? _tamil(word)
        : _latin(word);
    if (guess != null) return guess;
  }
  return NameGender.unknown;
}

/// A spelling with its common variants made one: Fathima / Fatima / Faathima, Mohamed / Mohammed,
/// Sanjeewa / Sanjeeva, Niroshan / Nirooshan.
String _key(String word) => word
    .toLowerCase()
    .replaceAll(RegExp('[^a-z]'), '')
    .replaceAll('ee', 'i')
    .replaceAll('oo', 'u')
    .replaceAll('w', 'v')
    .replaceAll('th', 't')
    .replaceAll('dh', 'd')
    .replaceAll('ph', 'f')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

Set<String> _keys(String names) => {for (final n in names.trim().split(RegExp(r'\s+'))) _key(n)};

/// Null when the word says nothing, so the next one is looked at.
NameGender? _latin(String word) {
  final k = _key(word);
  if (k.length < 2) return null;
  if (_either.contains(k)) return NameGender.unknown;
  if (_female.contains(k)) return NameGender.female;
  if (_male.contains(k) || k.startsWith('abdul') || k.startsWith('abdur')) return NameGender.male;
  bool ends(String s) => k.length > s.length + 1 && k.endsWith(s);
  if (_femaleEndings.any(ends)) return NameGender.female;
  if (_maleEndings.any(ends)) return NameGender.male;
  return ends('i') ? NameGender.female : null; // Sanduni, Dinithi, Nimali
}

/// In Sinhala letters the last vowel tells: long ā and i / ī are women's names (කමලා, සඳුනි); a bare
/// or stopped consonant and u are men's (නිශාන්ත, කසුන්, ලහිරු).
NameGender? _sinhala(String word) {
  final w = word.replaceAll(RegExp('[\u200B-\u200D]'), '');
  if (w.length < 2) return null;
  if (_sinhalaMale.any(w.endsWith)) return NameGender.male;
  return switch (w.substring(w.length - 1)) {
    'ා' || 'ි' || 'ී' => NameGender.female,
    '්' || 'ු' || 'ූ' => NameGender.male,
    final c when c.codeUnitAt(0) >= 0x0D9A && c.codeUnitAt(0) <= 0x0DC6 => NameGender.male,
    _ => null,
  };
}

/// In Tamil letters: most men's names end in a stopped consonant (முருகன், குமார்), women's in ā, i
/// or ai (கமலா, சுமதி, கோதை).
NameGender? _tamil(String word) {
  final w = word.replaceAll(RegExp('[\u200B-\u200D]'), '');
  if (w.length < 2) return null;
  if (_tamilFemale.any(w.endsWith)) return NameGender.female;
  if (_tamilMale.contains(w)) return NameGender.male;
  return switch (w.substring(w.length - 1)) {
    'ா' || 'ி' || 'ீ' || 'ை' => NameGender.female,
    '்' || 'ு' => NameGender.male,
    _ => null,
  };
}

// Men's names that end like women's.
const _sinhalaMale = ['සිරි', 'රවි', 'හරි', 'අලි', 'අලී', 'රාජා', 'මුරලි'];
const _tamilMale = {
  'ரவி',
  'மணி',
  'முரளி',
  'ஹரி',
  'அலி',
  'ராஜா',
  'சிவா',
  'சூர்யா',
  'மூர்த்தி',
  'காந்தி',
  'பாலா',
  'முஸ்தபா',
  'சுப்பையா',
};
// Women's names that end like men's.
const _tamilFemale = ['மலர்', 'கயல்', 'அம்மாள்', 'அம்பாள்', 'பேகம்', 'யாஸ்மின்', 'நஸ்ரின்', 'நாச்சியார்'];

// Endings, longest first where it matters, spelled as [_key] leaves them.
const _femaleEndings = [
  'kumari', 'devi', 'rani', 'vati', 'lakshmi', 'laxmi', 'selvi', 'malar', 'nayaki', 'ambal', 'amal', //
  'ani', 'ini', 'ika', 'mali', 'anti', 'isha', 'ina',
];
const _maleEndings = [
  'siri', 'sena', 'pala', 'dasa', 'kumara', 'kumar', 'raja', 'rajah', 'raj', 'samy', 'sami', 'lingam', 'murti', //
  'murty', 'vel', 'endra', 'inda', 'anta', 'iva', 'dip', 'nat', 'it', 'at', 'esh', 'ish', 'an', 'un', 'al', 'il', 'ar',
];

/// Used for both in Sri Lanka, or one way here and the other elsewhere (Samantha).
final _either = _keys('''
  samantha chandima dinuka tharaka ishara dilhara anjana sandeepa indra chandra sathya kiran sashi shashi
  shantha manoja chamika sithara jeeva madhu alex kim robin sam chris pat jean terry nicky charlie taylor jordan
''');

final _female = _keys('''
  mrs miss ms
  kamala nimala anoma dilani kumari chandrika malika sandya sandhya nayana deepa deepika renuka menaka vineetha
  sunitha lalitha kavitha ramya soma somawathi seetha sita gayathri dilrukshi rukshi nilmini sakunthala
  shyama swarna padma pushpa kusum kusuma mallika manel nirmala wasana hansika amaya nethmi senuli sanduni
  thilini hiruni sachini ishani tharushi imesha nimesha hiranya oshadi oshadhi piyumi yashoda upeksha umesha dulmi
  navodya nadeeka nadeesha pavithra harshani madhavi dinushi rashmi rasika ranmali anula biso subhadra vishaka
  sujatha chitra sudharma leela leelawathi iranganie irangani malkanthi inoka achala nayomi niluka
  priya priyanka lakshmi laxmi saraswathi parvathi meena meenakshi devi vasuki valli selvi malar kayal kayalvizhi
  thenmozhi yalini tharani abirami sivagami kalpana sudha usha radha geetha latha vanitha suganya nithya vidya
  divya janaki mythili kokila thamilselvi bhavani kala mala shobana sobana banu revathi yamuna ganga anusha
  darshika abinaya kirthana sanjana ranjani komathi puvaneswari rajeswari yogeswari maheswari
  fathima fatima faathima ayesha aisha amina aminah aameena zainab zaynab khadija kadeeja maryam mariam mariyam
  hafsa safiya safiyya nazeera nazira nasreen nazreen yasmin yasmeen jasmine shirin shireen farzana rizana rihana
  rukaiya ruqaiya sumaiya zulaiha zuleikha noor nura shahana sithy siti umma begum hajara halima haleema salma
  samiya sameera shifa sharmila shameela nabeela aneesa raheema kareema zahra zara hana hiba inaya ilma ifra afra
  mary maria marie anne ann anna annie jane janet joan julia julie susan suzanne sarah sara rachel rebecca ruth
  elizabeth emma emily grace helen catherine katherine kathryn margaret christine christina michelle nicole natalie
  natasha jennifer jessica karen linda lisa laura olivia sophia sophie charlotte chloe ella eva eve rose rosemary
  sharon shirley sheila stephanie teresa theresa tina vanessa veronica victoria angela angelina amanda
  andrea alice barbara bridget carol caroline cheryl deborah diana dorothy esther fiona gillian heather irene
  isabel isabelle jacqueline judith kate marian marilyn megan melissa miriam monica nadia nancy patricia paula
  penelope philomena priscilla ramona roshini sandra shannon sonia sylvia tanya tiffany ursula yvonne zoe
''');

final _male = _keys('''
  mr
  nimal sunil kamal amal ajith ranjith saman sarath gamini mahinda nihal upul lalith rohan roshan ruwan nuwan
  kasun lahiru chamara chamira chathura charith dinesh dilshan dushan eranga gayan harsha hasitha isuru janaka
  jagath janith dileep sandeep kapila kavinda kosala lakmal lasith malinga malith manjula milinda nalaka namal nalin nishantha
  nipuna nuwantha pasindu pathum prabath pradeep prasad prasanna priyantha pubudu rajitha ravindu sachith sadeepa
  sajith sampath sandaruwan sanath sanjaya sanjeewa shehan supun suranga thilina thisara tharindu thushara udara
  udaya upali vimukthi wasantha yohan yasas amila asanka asela aruna ananda anura athula bandula buddhika chaminda
  chandana channa chinthaka damith dhammika dhananjaya dimuthu duminda gihan gayashan indika isanka jayantha
  jayasuriya kumara lakshitha madhawa mahela maduranga nadun niroshan oshan piyal ranjana ranil rukshan ruwantha
  saranga shanaka sidath sudath sumith tharanga tissa vajira viraj wijaya wimal yasitha sandun janidu
  murugan kannan saravanan ravi mani hari murali siva shiva kumar suresh ramesh ganesh mahesh rajesh dinesh
  prakash raja raj rajan mohan krishna krishnan bala balan selvam sundaram sivakumar thiru karthik karthick
  arun ashok vijay ajay sanjay sasi vimal sivan nathan ganeshan yogan theepan kajan kugan mathan nishan pirasanth
  sakthi moorthy subramaniam kandiah surya aravinth senthil vignesh dharshan prasath thusharan segar shankar sekar
  mohamed mohammed muhammad mohamad mohammad muhammed mohideen ahamed ahmed ahmad ali imran rizan rizwan rishad
  riyas riyaz nazeer nazir farook faruk hussain hussein hassan hasan ibrahim ismail ismath iqbal irfan ifham
  yusuf yoosuf younus yunus omar umar usman osman bilal hamza hameed haneef jabir jamaldeen kareem latheef mubarak
  musthafa mustafa munas nawaz nizam rafi rafeek raheem rasheed razik rauf rizvi hilmi rushdi fahmi fowzi fawzi
  sabri azmi ramzi zaki hadi shafi siddeek sulaiman thahir thaha zahir zakir ameen ameer amir anwar arshad ashraf
  aslam azeez fazil fayaz faizal ihsan ikram inthikab jaleel mubeen shiraz sameer shakir sharaf zubair abdullah
  john david michael james robert william richard thomas charles joseph george peter paul mark matthew andrew
  anthony antony daniel christopher stephen steven kevin brian edward ronald timothy jason jeffrey ryan jacob gary
  nicholas eric jonathan justin scott brandon benjamin samuel gregory frank alexander patrick jack dennis tyler
  aaron adam henry douglas nathaniel zachary simon philip phillip martin alan allan allen albert alfred arthur
  bernard cedric clarence claude clive colin cyril derek derrick desmond dominic donald duncan ernest felix
  francis frederick fred gerald gerard gordon graham harold harry herbert hugh ian ivan jerome joel joshua julian
  keith kenneth lawrence leonard leslie lionel louis lucas luke malcolm marcus maurice neil neville nigel noel
  oliver oscar owen percy ralph raymond reginald rex roger roland roy russell sebastian shane sidney stanley
  stuart terence theodore trevor victor vincent walter wayne wilfred
''');

enum UrduLiteratureGenre { fiction, poetry, philosophy, memoirs }

class UrduLiteratureQuote {
  const UrduLiteratureQuote({
    required this.id,
    required this.author,
    required this.authorUrdu,
    required this.urduText,
    required this.englishMeaning,
    required this.genre,
    this.sourceWork,
  });

  final String id;
  final String author;
  final String authorUrdu;
  final String urduText;
  final String englishMeaning;
  final UrduLiteratureGenre genre;
  final String? sourceWork;
}

const List<UrduLiteratureQuote> urduLiteratureBank = [
  // ── Saadat Hasan Manto (سعادت حسن منٹو) ──
  UrduLiteratureQuote(
    id: 'lit_manto_1',
    author: 'Saadat Hasan Manto',
    authorUrdu: 'سعادت حسن منٹو',
    urduText: 'اگر آپ ان افسانوں کو برداشت نہیں کر سکتے تو اس کا مطلب ہے کہ زمانہ ناقابلِ برداشت ہے۔',
    englishMeaning: 'If you cannot bear these stories, it means this era is unbearable.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Dastavez',
  ),
  UrduLiteratureQuote(
    id: 'lit_manto_2',
    author: 'Saadat Hasan Manto',
    authorUrdu: 'سعادت حسن منٹو',
    urduText: 'میں اس معاشرے کے چہرے سے نقاب الٹتا ہوں جو خود فریبی میں مبتلا ہے۔',
    englishMeaning: 'I merely lift the veil from the face of a society intoxicated by self-delusion.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Essays',
  ),
  UrduLiteratureQuote(
    id: 'lit_manto_3',
    author: 'Saadat Hasan Manto',
    authorUrdu: 'سعادت حسن منٹو',
    urduText: 'انسان سب کچھ بن سکتا ہے سوائے اس کے جو وہ خود ہے۔',
    englishMeaning: 'A person can become anything except who they truly are.',
    genre: UrduLiteratureGenre.philosophy,
    sourceWork: 'Siyah Hashye',
  ),

  // ── Krishan Chander (کرشن چندر) ──
  UrduLiteratureQuote(
    id: 'lit_krishan_1',
    author: 'Krishan Chander',
    authorUrdu: 'کرشن چندر',
    urduText: 'جب تک دنیا میں ایک بھی انسان بھوکا ہے، کسی فلسفے کی کوئی قیمت نہیں۔',
    englishMeaning: 'As long as even one human goes hungry in this world, no philosophy has any true worth.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Ann Data',
  ),
  UrduLiteratureQuote(
    id: 'lit_krishan_2',
    author: 'Krishan Chander',
    authorUrdu: 'کرشن چندر',
    urduText: 'محبت دل کے اندر خاموش چشمہ ہے، جس کا پانی کبھی میلا نہیں ہوتا۔',
    englishMeaning: 'Love is a quiet spring inside the heart whose waters never turn murky.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Shikast',
  ),

  // ── Munshi Premchand (منشی پریم چند) ──
  UrduLiteratureQuote(
    id: 'lit_premchand_1',
    author: 'Munshi Premchand',
    authorUrdu: 'منشی پریم چند',
    urduText: 'انسان کا سب سے بڑا دشمن اس کا اپنا خوف اور لالچ ہے۔',
    englishMeaning: 'The greatest enemy of humanity is its own fear and greed.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Godan',
  ),
  UrduLiteratureQuote(
    id: 'lit_premchand_2',
    author: 'Munshi Premchand',
    authorUrdu: 'منشی پریم چند',
    urduText: 'سچی خوشی دوسروں کے آنسو پونچھنے میں ہے، دولت جمع کرنے میں نہیں۔',
    englishMeaning: 'True happiness lies in wiping another\'s tears, not in amassing wealth.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Bazaar-e-Husn',
  ),

  // ── Qudrat Ullah Shahab / Shahabuddin (قدرت اللہ شہاب) ──
  UrduLiteratureQuote(
    id: 'lit_shahab_1',
    author: 'Qudrat Ullah Shahab',
    authorUrdu: 'قدرت اللہ شہاب',
    urduText: 'اللہ سے مانگنے میں جو وقار اور سکون ہے، وہ بندوں کے سامنے جھکنے میں کبھی نہیں مل سکتا۔',
    englishMeaning: 'The dignity and serenity found in asking from God can never be found bowing before men.',
    genre: UrduLiteratureGenre.memoirs,
    sourceWork: 'Shahab Nama',
  ),
  UrduLiteratureQuote(
    id: 'lit_shahab_2',
    author: 'Qudrat Ullah Shahab',
    authorUrdu: 'قدرت اللہ شہاب',
    urduText: 'خلوص دل سے اٹھایا گیا ایک چھوٹا سا قدم زندگی کی سمت بدل دیتا ہے۔',
    englishMeaning: 'A single modest step taken with genuine sincerity can alter the entire course of a life.',
    genre: UrduLiteratureGenre.memoirs,
    sourceWork: 'Shahab Nama',
  ),

  // ── Allama Muhammad Iqbal (علامہ اقبال) ──
  UrduLiteratureQuote(
    id: 'lit_iqbal_1',
    author: 'Allama Muhammad Iqbal',
    authorUrdu: 'علامہ محمد اقبال',
    urduText: 'خودی کو کر بلند اتنا کہ ہر تقدیر سے پہلے\nخدا بندے سے خود پوچھے بتا تیری رضا کیا ہے',
    englishMeaning: 'Elevate your Self to such heights that before writing each destiny, God Himself asks: "Tell Me, what is your desire?"',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Bal-e-Jibril',
  ),
  UrduLiteratureQuote(
    id: 'lit_iqbal_2',
    author: 'Allama Muhammad Iqbal',
    authorUrdu: 'علامہ محمد اقبال',
    urduText: 'ستاروں سے آگے جہاں اور بھی ہیں\nابھی عشق کے امتحاں اور بھی ہیں',
    englishMeaning: 'Beyond the stars lie yet further worlds; the trials of passionate love are yet to come.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Bal-e-Jibril',
  ),
  UrduLiteratureQuote(
    id: 'lit_iqbal_3',
    author: 'Allama Muhammad Iqbal',
    authorUrdu: 'علامہ محمد اقبال',
    urduText: 'نہیں ہے ناامید اقبال اپنی کشتِ ویراں سے\nذرا نم ہو تو یہ مٹی بڑی زرخیز ہے ساقی',
    englishMeaning: 'Iqbal is never hopeless regarding his barren soil; with just a touch of moisture, this earth is abundantly fertile.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Bang-e-Dra',
  ),

  // ── Mirza Asadullah Khan Ghalib (مرزا غالب) ──
  UrduLiteratureQuote(
    id: 'lit_ghalib_1',
    author: 'Mirza Ghalib',
    authorUrdu: 'مرزا اسد اللہ خان غالب',
    urduText: 'ہزاروں خواہشیں ایسی کہ ہر خواہش پہ دم نکلے\nبہت نکلے مرے ارمان لیکن پھر بھی کم نکلے',
    englishMeaning: 'Thousands of yearnings, each worthy of expiring for; many desires came to pass, yet so few they still seem.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Diwan-e-Ghalib',
  ),
  UrduLiteratureQuote(
    id: 'lit_ghalib_2',
    author: 'Mirza Ghalib',
    authorUrdu: 'مرزا اسد اللہ خان غالب',
    urduText: 'رنج سے خوگر ہوا انساں تو مٹ جاتا ہے رنج\nمشکلیں مجھ پر پڑیں اتنی کہ آساں ہو گئیں',
    englishMeaning: 'When a soul grows accustomed to sorrow, sorrow vanishes; so many trials fell upon me that they turned gentle.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Diwan-e-Ghalib',
  ),

  // ── Faiz Ahmad Faiz (فیض احمد فیض) ──
  UrduLiteratureQuote(
    id: 'lit_faiz_1',
    author: 'Faiz Ahmad Faiz',
    authorUrdu: 'فیض احمد فیض',
    urduText: 'بول کہ لب آزاد ہیں تیرے\nبول زباں اب تک تیری ہے',
    englishMeaning: 'Speak, for your lips are yet free; speak, while your tongue is still your own.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Naqsh-e-Faryadi',
  ),
  UrduLiteratureQuote(
    id: 'lit_faiz_2',
    author: 'Faiz Ahmad Faiz',
    authorUrdu: 'فیض احمد فیض',
    urduText: 'اور بھی دکھ ہیں زمانے میں محبت کے سوا\nراحتیں اور بھی ہیں وصل کی راحت کے سوا',
    englishMeaning: 'There are other sorrows in this world beyond love; there are other consolations beyond the embrace of union.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Naqsh-e-Faryadi',
  ),

  // ── Ashfaq Ahmed (اشفاق احمد) ──
  UrduLiteratureQuote(
    id: 'lit_ashfaq_1',
    author: 'Ashfaq Ahmed',
    authorUrdu: 'اشفاق احمد',
    urduText: 'خوشی بانٹنے سے بڑھتی ہے اور غم بانٹنے سے آدھا رہ جاتا ہے۔ انسان بنو، آسانیاں تقسیم کرو۔',
    englishMeaning: 'Joy multiplies when shared, and grief halves when confided. Be human: distribute ease.',
    genre: UrduLiteratureGenre.philosophy,
    sourceWork: 'Zawia',
  ),
  UrduLiteratureQuote(
    id: 'lit_ashfaq_2',
    author: 'Ashfaq Ahmed',
    authorUrdu: 'اشفاق احمد',
    urduText: 'زندگی کا اصل حسن تسلیم و رضا میں ہے، شکایتوں کی پوٹلی اٹھائے پھرنے میں نہیں۔',
    englishMeaning: 'The true grace of life lies in acceptance and contentment, not in wandering with a bundle of grievances.',
    genre: UrduLiteratureGenre.philosophy,
    sourceWork: 'Zawia',
  ),

  // ── Bano Qudsia (بانو قدسیہ) ──
  UrduLiteratureQuote(
    id: 'lit_bano_1',
    author: 'Bano Qudsia',
    authorUrdu: 'بانو قدسیہ',
    urduText: 'محبت خاموشی سے جنم لیتی ہے اور برداشت کے آنچل میں پروان چڑھتی ہے۔',
    englishMeaning: 'Love is born in quietude and nurtured beneath the mantle of patient endurance.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Raja Gidh',
  ),
  UrduLiteratureQuote(
    id: 'lit_bano_2',
    author: 'Bano Qudsia',
    authorUrdu: 'بانو قدسیہ',
    urduText: 'رزق حلال انسان کی سوچ کو شفاف اور روح کو پاکیزہ کر دیتا ہے۔',
    englishMeaning: 'Honest sustenance clarifies human perception and purifies the living spirit.',
    genre: UrduLiteratureGenre.fiction,
    sourceWork: 'Raja Gidh',
  ),

  // ── Jaun Elia (جون ایلیا) ──
  UrduLiteratureQuote(
    id: 'lit_jaun_1',
    author: 'Jaun Elia',
    authorUrdu: 'جون ایلیا',
    urduText: 'کتنی دلکش ہو تم کتنا دل جو ہوں میں\nکیا ستم ہے کہ ہم لوگ مر جائیں گے',
    englishMeaning: 'How captivating you are, how yearning my heart; what cruelty that we mortals must pass away.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Shayad',
  ),

  // ── Mir Taqi Mir (میر تقی میر) ──
  UrduLiteratureQuote(
    id: 'lit_mir_1',
    author: 'Mir Taqi Mir',
    authorUrdu: 'میر تقی میر',
    urduText: 'ابتداۓ عشق ہے روتا ہے کیا\nآگے آگے دیکھیے ہوتا ہے کیا',
    englishMeaning: 'This is but the genesis of love, why weep so soon? Watch on and behold what wonders yet unfold.',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Kulliyat-e-Mir',
  ),

  // ── Parveen Shakir (پروین شاکر) ──
  UrduLiteratureQuote(
    id: 'lit_parveen_1',
    author: 'Parveen Shakir',
    authorUrdu: 'پروین شاکر',
    urduText: 'وہ تو خوشبو ہے ہواؤں میں بکھر جائے گا\nمسئلہ پھول کا ہے پھول کدھر جائے گا',
    englishMeaning: 'Fragrance will simply scatter on the passing winds; the dilemma is for the bloom — where shall the flower turn?',
    genre: UrduLiteratureGenre.poetry,
    sourceWork: 'Khushbu',
  ),
];

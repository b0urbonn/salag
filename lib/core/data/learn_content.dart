import '../models/scam_models.dart';

/// Curated offline PH scam examples and official verification channels.
class LearnContent {
  LearnContent._();

  static const List<SampleScamItem> sampleScams = [
    SampleScamItem(
      id: 'sample_fake_gcash',
      chipLabel: 'Fake GCash',
      title: 'Pekeng GCash Account Suspended',
      category: 'E-Wallet Phishing',
      message:
          'GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz',
      lessonTaglish:
          'Hindi nagpapadala ng clickable link ang GCash o bangko para mag-verify ng account. Laging i-check ang domain — ang opisyal ay gcash.com lamang.',
      iconName: 'wallet',
      isQuickChip: true,
    ),
    SampleScamItem(
      id: 'sample_parcel_fee',
      chipLabel: 'Parcel',
      title: 'Pekeng Parcel / Delivery Fee',
      category: 'Courier Phishing',
      message:
          'PHLPost/J&T: Your parcel cannot be delivered due to incomplete address. Pay P49 redelivery fee within 24 hours: https://phlpost-track.top/pay',
      lessonTaglish:
          'Kung wala kang inaasahang padala, huwag magbayad sa link. I-track ang parcel sa mismong app ng Shopee, Lazada, J&T, o LBC.',
      iconName: 'package',
      isQuickChip: true,
    ),
    SampleScamItem(
      id: 'sample_prize_bait',
      chipLabel: 'Prize',
      title: 'Nanalo sa Raffle / Ayuda Bait',
      category: 'Prize & Ayuda Scam',
      message:
          'CONGRATULATIONS! Napili ang number mo na nanalo ng P50,000 cash ayuda! I-claim now sa bit.ly/claim-ayuda-ph at isend ang OTP mo.',
      lessonTaglish:
          'Walang lehitimong raffle o ayuda na hihingi ng OTP, bayad, o pag-click sa shortened link para makuha ang premyo.',
      iconName: 'gift',
      isQuickChip: true,
    ),
    SampleScamItem(
      id: 'sample_new_number',
      chipLabel: 'Bagong Number',
      title: '"Bagong Number Ko \'To" + Hingi ng Pera',
      category: 'Family Impersonation',
      message:
          'Ma, bagong number ko to nasira phone ko. Pwede pahiram muna 3,500 sa GCash emergency lang nasa ospital ako bayaran ko bukas.',
      lessonTaglish:
          'Huwag magpadala agad kahit nakaka-kaba. Tawagan muna ang kamag-anak sa lumang number niya o i-confirm sa ibang kapamilya.',
      iconName: 'user-x',
    ),
    SampleScamItem(
      id: 'sample_task_job',
      chipLabel: 'Like & Earn',
      title: 'Like-and-Earn / Telegram Task Scam',
      category: 'Job & Task Scam',
      message:
          'Hiring part-time WFH! Kumita ng P1,500-P3,500 araw-araw sa pag-like ng videos. Easy task lang! Message our HR manager on Telegram: t.me/ph_task_hr',
      lessonTaglish:
          'Sa una magbibigay sila ng maliit na bayad para makuha ang tiwala mo, tapos hihingan ka na ng malaking "recharge" o deposit.',
      iconName: 'briefcase',
    ),
    SampleScamItem(
      id: 'sample_investment',
      chipLabel: 'Doble Pera',
      title: 'Guaranteed Profit / Doble Puhunan',
      category: 'Investment Scam',
      message:
          'Guaranteed profit! Doble ang pera mo sa loob ng 48 hours. Invest P5,000 balik P10,000 siguradong kita walang talo. Limited slots, GCash payout agad!',
      lessonTaglish:
          'Walang legal na investment na nakakagarantiya ng dobleng kita sa loob ng ilang oras o araw. I-verify muna sa SEC bago maglabas ng pera.',
      iconName: 'trending-up',
    ),
  ];

  static List<SampleScamItem> get quickChips =>
      sampleScams.where((s) => s.isQuickChip).toList(growable: false);

  static const List<OfficialHotline> officialHotlines = [
    OfficialHotline(
      id: 'cicc',
      agency: 'CICC Inter-Agency Response Center',
      role: '24/7 report hotline para sa cybercrime at online scams sa Pilipinas',
      contactDisplay: 'Hotline 1326',
      dialNumber: '1326',
      officialWebsite: 'https://cicc.gov.ph',
    ),
    OfficialHotline(
      id: 'pnp_acg',
      agency: 'PNP Anti-Cybercrime Group (ACG)',
      role: 'Pulisya para sa text scam, phishing, at online estafa',
      contactDisplay: '(02) 8414-1560',
      dialNumber: '0284141560',
      officialWebsite: 'https://acg.pnp.gov.ph',
    ),
    OfficialHotline(
      id: 'nbi_ccd',
      agency: 'NBI Cybercrime Division',
      role: 'Imbestigasyon ng online fraud at identity theft',
      contactDisplay: '(02) 8523-8231',
      dialNumber: '0285238231',
      officialWebsite: 'https://nbi.gov.ph',
    ),
    OfficialHotline(
      id: 'ntc',
      agency: 'NTC Scam Text Reporting',
      role: 'I-report ang scam SMS at spoofed numbers',
      contactDisplay: '1682 / kontrascam@ntc.gov.ph',
      dialNumber: '1682',
      officialWebsite: 'https://ntc.gov.ph',
    ),
    OfficialHotline(
      id: 'gcash',
      agency: 'GCash Official Help',
      role: 'Buksan mismo ang GCash app o tumawag sa official hotline',
      contactDisplay: '2882 (Globe/TM) · gcash.com',
      dialNumber: '2882',
      officialWebsite: 'https://help.gcash.com',
    ),
    OfficialHotline(
      id: 'maya',
      agency: 'Maya Official Support',
      role: 'Buksan mismo ang Maya app o official support hotline',
      contactDisplay: '(02) 8845-7788 · maya.ph',
      dialNumber: '0288457788',
      officialWebsite: 'https://www.maya.ph',
    ),
  ];

  static const List<String> goldenRules = [
    'Huwag kailanman ibigay ang 6-digit OTP, MPIN, o password — kahit "staff" daw ng bangko o GCash ang kausap.',
    'Huwag mag-click ng link galing sa SMS. Buksan mismo ang opisyal na app sa phone mo.',
    'Kapag "bagong number" ng kamag-anak at humihingi ng pera, tawagan muna sila sa lumang number nila.',
    'Walang premyo, ayuda, o trabaho na hihingi muna ng bayad o deposit bago mo makuha.',
  ];
}

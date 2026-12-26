// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/app_changelog.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Offline editorial guides and legal documentation bundled with Guardia.
enum InfoDocType {
  howItWorks,
  privacyPolicy,
  termsAndConditions,
}

/// Clean, calm, offline editorial reader for Guardia's user guide, Privacy
/// Policy, and Terms & Conditions. Opens with a cohesive full-bleed
/// [GuardiaHeroCanopy] header, bilingual EN/Taglish copy, and 200%-scale safety.
class InfoDocumentScreen extends StatelessWidget {
  const InfoDocumentScreen({
    super.key,
    required this.type,
    required this.settings,
    this.androidBridge,
  });

  final InfoDocType type;
  final AppSettings settings;
  final AndroidBridge? androidBridge;

  bool get _isTaglish => settings.language == AppLanguage.taglish;

  String get _title => switch (type) {
        InfoDocType.howItWorks =>
          _isTaglish ? 'Paano Gumagana ang Guardia' : 'How Guardia Works',
        InfoDocType.privacyPolicy =>
          _isTaglish ? 'Patakaran sa Privacy' : 'Privacy Policy',
        InfoDocType.termsAndConditions =>
          _isTaglish ? 'Mga Tuntunin at Kondisyon' : 'Terms & Conditions',
      };

  String get _heroHeadline => switch (type) {
        InfoDocType.howItWorks => _isTaglish
            ? 'Offline-first na proteksyon at AI guard'
            : 'Offline-first scam & AI protection',
        InfoDocType.privacyPolicy => _isTaglish
            ? 'Nananatili sa phone mo ang iyong data'
            : 'Your data stays on your phone',
        InfoDocType.termsAndConditions => _isTaglish
            ? 'Malinaw at patas na mga tuntunin'
            : 'Clear, fair open-source terms',
      };

  String get _heroMeta => switch (type) {
        InfoDocType.howItWorks => _isTaglish
            ? 'Lahat ng core scam check, SMS Guard, CallBlock, Web Guard, Phone Adware Cleaner, Link X-Ray, at deepfake scan ay tumatakbo offline sa phone mo — na may natural na Local o Cloud AI chat.'
            : 'Core scam checks, SMS Guard, CallBlock, Web Guard, Phone Adware Cleaner, Link X-Ray, and video deepfake scans run directly on your phone — with natural Local or Cloud AI chat.',
        InfoDocType.privacyPolicy => _isTaglish
            ? 'Petsa ng Bisa: ${AppReleaseInfo.effectiveDateTaglish} · Bersyon ${AppReleaseInfo.appVersion}'
            : 'Effective Date: ${AppReleaseInfo.effectiveDateEn} · Version ${AppReleaseInfo.appVersion}',
        InfoDocType.termsAndConditions => _isTaglish
            ? 'Petsa ng Bisa: ${AppReleaseInfo.effectiveDateTaglish} · Bersyon ${AppReleaseInfo.appVersion} · MIT License'
            : 'Effective Date: ${AppReleaseInfo.effectiveDateEn} · Version ${AppReleaseInfo.appVersion} · MIT License',
      };

  Future<void> _openOrCopy(
    BuildContext context, {
    required String url,
    required String copyText,
    required String copiedToast,
  }) async {
    if (settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await androidBridge?.openExternalUrl(url) ?? false;
    if (!context.mounted || opened) return;
    await Clipboard.setData(ClipboardData(text: copyText));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copiedToast)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final backLabel = _isTaglish ? 'Bumalik' : 'Back';

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full-Bleed GuardiaHeroCanopy Editorial Header
            GuardiaHeroCanopy(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
              bottomRadius: 26,
              radarCenter: const Alignment(0.86, -0.2),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Tooltip(
                            message: backLabel,
                            child: SpringButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              haptic: settings.hapticsEnabled,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: backLabel,
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: GuardiaHeroCanopy.glassFill,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: GuardiaHeroCanopy.glassBorder,
                                    width: 0.75,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const PixelIcon(
                                  'arrow-right',
                                  size: 18,
                                  color: GuardiaHeroCanopy.ink,
                                  flipX: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.h2.copyWith(
                                fontSize: 20,
                                color: GuardiaHeroCanopy.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: GuardiaHeroCanopy.glassFill,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(11),
                              ),
                              border: Border.all(
                                color: GuardiaHeroCanopy.glassBorder,
                                width: 0.75,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const GuardiaLogo(
                              size: 22,
                              color: GuardiaHeroCanopy.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _heroHeadline,
                        style: AppTypography.title.copyWith(
                          fontSize: 17.5,
                          color: GuardiaHeroCanopy.ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _heroMeta,
                        style: AppTypography.meta.copyWith(
                          fontSize: 13.2,
                          height: 1.45,
                          color: GuardiaHeroCanopy.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: switch (type) {
                    InfoDocType.howItWorks => _buildHowItWorks(context),
                    InfoDocType.privacyPolicy => _buildPrivacyPolicy(context),
                    InfoDocType.termsAndConditions =>
                      _buildTermsAndConditions(context),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHowItWorks(BuildContext context) {
    final palette = context.palette;
    final isTl = _isTaglish;

    final steps = <({
      String number,
      String iconName,
      String title,
      String body,
    })>[
      (
        number: '01',
        iconName: 'shield-check',
        title: isTl
            ? 'Pinagsamang Scam Check at Guardia AI'
            : 'Unified Scam Check & Guardia AI',
        body: isTl
            ? 'Buksan ang Home o Scam Check tab para mag-chat nang natural sa Taglish o English, mag-paste ng text/link, o mag-attach ng screenshot. Agad sinusuri ng Rules v2.1.0 at Link X-Ray ang OTP traps, gambling spam, at pekeng domain — na may opsyonal na On-Device LiteRT-LM o live-streaming BYOK Cloud Gemini.'
            : 'Use Home or Scam Check to chat naturally in English or Taglish, paste any suspicious text/link, or attach a screenshot. Offline Rules v2.1.0 and Link X-Ray catch OTP traps, gambling spam, and fake domains immediately — paired with On-Device LiteRT-LM brains or live-streaming BYOK Cloud Gemini.',
      ),
      (
        number: '02',
        iconName: 'video',
        title: isTl ? 'Bantay sa Video Call Deepfake' : 'Video Call Deepfake Guard',
        body: isTl
            ? 'Pumunta sa Deepfake tab sa 5-tab bar (Home, Scam Check, Deepfake, SMS, Tawag), o i-enable ang opsyonal na Floating Deepfake Bubble para mag-start/stop ng detection, mag-quick "Scan check" ng nai-paste na text, o tingnan ang alert result nang hindi umaalis sa tawag. Puwede ka ring mag-scan ng screenshot o larawan na may face bounding-box markers.'
            : 'Open the Deepfake tab in the 5-tab bar (Home, Scam Check, Deepfake, SMS, Calls), or opt into the draggable Floating Deepfake Bubble to start/stop detection, run a quick local "Scan check" on pasted text, or open alert results without leaving your call. You can also scan screenshots or photos with face bounding-box markers.',
      ),
      (
        number: '03',
        iconName: 'message-square',
        title: isTl ? 'Protektadong SMS Inbox' : 'Protected SMS Inbox',
        body: isTl
            ? 'Sa SMS tab, puwedeng opsyonal na gawing Default SMS App (ROLE_SMS) ang Guardia para makatanggap ng live offline scam warnings pagpasok ng kahina-hinalang text. Nananatiling hiwalay ang iyong Messages inbox sa iyong scan history.'
            : 'In the SMS tab, optionally set Guardia as your Default SMS App (ROLE_SMS) for live offline scam warnings the moment risky texts arrive. Your Messages inbox stays strictly separate from your scan history.',
      ),
      (
        number: '04',
        iconName: 'phone-off',
        title: isTl ? 'Offline CallBlock' : 'Offline CallBlock',
        body: isTl
            ? 'Sa Calls / CallBlock tab, i-enable nang opsyonal ang Android Call Screening (ROLE_CALL_SCREENING) para tahimikin nang 100% offline ang Blocklist, wildcard prefixes (0917555*), High-Risk Scam Country Codes (+855/+95/+856/+234), nakatagong caller ID, o international spam — walang READ_CALL_LOG permission.'
            : 'In the Calls / CallBlock tab, optionally enable Android Call Screening (ROLE_CALL_SCREENING) to silence your local Blocklist, wildcard prefixes (0917555*), High-Risk Scam Country Codes (+855/+95/+856/+234), hidden caller IDs, or international spam 100% offline — with zero READ_CALL_LOG permission.',
      ),
      (
        number: '05',
        iconName: 'globe',
        title: isTl
            ? 'Web Guard (On-Device DNS Shield)'
            : 'Web Guard (On-Device DNS Shield)',
        body: isTl
            ? 'Buksan ang Web Guard mula sa Home o Settings para harangin nang lokal ang OEM auto-installers (141 roots), pop-up adware & malvertising (219 roots), PH illegal gambling/scatter, gibberish scam domains, at custom/focus sites gamit ang mabilis na O(labels) local DNS sinkhole (0.0.0.0/:: fail-fast). May Quick Pause (5m/15m), Live DNS & Private DNS Self-Test, 1-tap Allow sa Blocked Log, Focus Lock (30s wait), at awtomatikong protektado ang 110 opisyal na PH domains — walang remote VPN server.'
            : 'Open Web Guard from Home or Settings to locally block OEM auto-installers (141 roots), pop-up adware & malvertising (219 roots), PH illegal gambling/scatter, gibberish scam domains, and custom/focus sites via an O(labels) on-device DNS sinkhole (0.0.0.0/:: fail-fast). Includes Quick Pause (5m/15m), Live DNS & Private DNS Self-Test, 1-tap Allow in Blocked Log, Focus Lock (30s cooldown), and automatic protection for 110 official PH domains — zero remote VPN server.',
      ),
      (
        number: '06',
        iconName: 'shield-search',
        title: isTl
            ? 'Phone Adware at Auto-Install Cleaner'
            : 'Phone Adware & Auto-Install Cleaner',
        body: isTl
            ? 'Sinusuri nang lokal ang mga nakakabit na OEM auto-installers at system ad daemons (Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo) na may 1-tap App Info shortcuts, 3-step audit para sa Display Over Other Apps, Install Unknown Apps, at Browser Notification Spam, at brand-tailored Ad-Kill playbooks.'
            : 'Locally inspects known OEM auto-installers and system ad daemons (Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo) with 1-tap App Info shortcuts, a 3-step Display Over Other Apps / Install Unknown Apps / Browser Notification Spam audit, and brand-tailored Ad-Kill playbooks.',
      ),
      (
        number: '07',
        iconName: 'clock',
        title: isTl ? 'Pinagsamang History' : 'Unified History',
        body: isTl
            ? 'Lahat ng text check, live video call session, at photo deepfake check ay naka-save nang pribado sa device mo sa isang ma-filter at madaling hanaping timeline.'
            : 'All text checks, video call sessions, and photo scans are saved privately on your device in one searchable, filterable timeline you can clear anytime.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTl ? 'MGA LAYER NG PROTEKSYON' : 'PROTECTION LAYERS',
          countLabel: '0${steps.length}',
          leadingIcon: 'layers',
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
        ),
        for (var i = 0; i < steps.length; i++) ...[
          StaggeredBlurReveal(
            index: i,
            child: _GuideFeatureCard(
              stepNumber: steps[i].number,
              iconName: steps[i].iconName,
              title: steps[i].title,
              body: steps[i].body,
            ),
          ),
          const SizedBox(height: 12),
        ],
        StaggeredBlurReveal(
          index: steps.length,
          child: SurfaceCard(
            color: palette.riskMediumTint,
            borderColor: palette.riskMediumBorder,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TintedIconBadge(
                  iconName: 'alert-triangle',
                  size: 36,
                  radius: 10,
                  tone: GuardiaTone.warning,
                  backgroundColor: palette.surface,
                  borderColor: palette.riskMediumBorder,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTl ? 'Tapat na Limitasyon' : 'Honest Limits',
                        style: AppTypography.title.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isTl
                            ? 'Second opinion lang ang Guardia, hindi 100% na garantiya. Laging i-verify ang paghingi ng OTP, bayad, o emergency direkta sa opisyal na app o sa pamamagitan ng pagtawag pabalik.'
                            : 'Guardia is a second opinion, not a 100% guarantee. Always verify OTP requests, payments, or emergencies directly through official apps or a callback.',
                        style: AppTypography.body.copyWith(
                          fontSize: 14.5,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isTl
                            ? 'Patuloy na nagbabago ang script ng mga scammer at ang mga AI video tool. Kung may duda, huminto muna bago mag-click o magpadala ng pera.'
                            : 'Scam scripts and AI video tools evolve rapidly. Whenever something feels rushed or unusual, pause before tapping or sending money.',
                        style: AppTypography.meta.copyWith(
                          color: palette.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrivacyPolicy(BuildContext context) {
    final palette = context.palette;
    final isTl = _isTaglish;

    final permissions = <({String name, String explanation})>[
      (
        name: 'READ_SMS · RECEIVE_SMS · SEND_SMS · RECEIVE_MMS',
        explanation: isTl
            ? 'Ginagamit lamang habang aktibong naka-set ang Guardia bilang iyong Default SMS App (ROLE_SMS) upang maipakita ang mga thread, makapagpadala ng reply, at magbigay ng offline scam alerts. Agad itong humihinto kapag lumipat ka sa ibang SMS app.'
            : 'Used strictly while Guardia is your active Default SMS App (ROLE_SMS) to display conversations, send replies, and warn you about incoming scam texts offline. Immediately ceases if you switch to another SMS app.',
      ),
      (
        name: isTl
            ? 'ROLE_CALL_SCREENING (CallBlock · Opsyonal · Walang READ_CALL_LOG)'
            : 'ROLE_CALL_SCREENING (CallBlock · Optional · Zero READ_CALL_LOG)',
        explanation: isTl
            ? 'Opsyonal na Android Call Screening role upang masuri nang 100% offline ang papasok na tawag laban sa iyong Blocklist, Approved List, at Smart Block rules. Hindi humihingi ng READ_CALL_LOG permission at walang call history na ina-upload.'
            : 'Optional Android Call Screening role used 100% offline to screen incoming calls against your local Blocklist, Approved List, and Smart Block rules. Requests zero READ_CALL_LOG permission and never uploads call history.',
      ),
      (
        name: isTl
            ? 'VpnService · FOREGROUND_SERVICE_SPECIAL_USE (Web Guard · Opsyonal)'
            : 'VpnService · FOREGROUND_SERVICE_SPECIAL_USE (Web Guard · Optional)',
        explanation: isTl
            ? 'Opsyonal na lokal na on-device Android VpnService DNS sinkhole (10.111.222.2/32) upang i-filter lamang ang DNS lookups para sa mga domain na pinili mong i-block sa Web Guard (custom sites, OEM auto-installer shield, pop-up malvertising shield, gambling/scam shields, at focus blockers). Walang traffic na dumadaan sa kahit anong remote VPN server, walang browsing history na lumalabas sa phone mo, at puwede mo itong i-pause o ihinto anumang oras.'
            : 'Optional local on-device Android VpnService DNS sinkhole (10.111.222.2/32) used strictly to filter DNS lookups for domains you choose to block in Web Guard (custom sites, OEM auto-installer shield, pop-up malvertising shield, gambling/scam shields, and focus blockers). Zero internet traffic is routed to any remote VPN server, zero browsing history leaves your phone, and you can pause or stop it anytime.',
      ),
      (
        name: isTl
            ? 'Explicit <queries> Package Checks (Phone Adware Cleaner · Lokal)'
            : 'Explicit <queries> Package Checks (Phone Adware Cleaner · Local)',
        explanation: isTl
            ? 'Gumagamit ang Google Play edition ng tahasang <queries> package visibility para lamang makita ang kilalang OEM auto-installers at browsers sa device — walang QUERY_ALL_PACKAGES at walang listahan ng apps na ina-upload.'
            : 'The Google Play edition uses explicit <queries> package entries strictly to detect known OEM auto-installers and browsers locally — with zero QUERY_ALL_PACKAGES permission and zero app lists ever uploaded.',
      ),
      (
        name: isTl
            ? 'INTERNET · BILLING (Opsyonal · AI at Google Play Billing)'
            : 'INTERNET · BILLING (Optional · AI & Google Play Billing)',
        explanation: isTl
            ? 'Ginagamit LAMANG kapag pinili mo: (1) Google Play Billing (com.android.vending.BILLING) para sa opsyonal na isang beses na Guardia Lifetime unlock o pag-restore ng purchase (direktang pinoproseso ng Google Play; walang card o payment details na nakikita o sine-save ng Guardia), (2) Hugging Face (huggingface.co) para sa pag-download ng .litertlm on-device AI brain, at (3) Google Gemini API (generativelanguage.googleapis.com) kung pinili mo ang opt-in BYOK Cloud AI gamit ang sarili mong API key. Sa Direct APK edition lang, ginagamit din ang HTTPS para sa user-enabled Web Guard filterlists.'
            : 'Used ONLY when you choose to: (1) verify or complete the optional one-time Guardia Lifetime unlock via Google Play Billing (com.android.vending.BILLING — payment details are processed exclusively by Google Play; Guardia only caches your local unlock status), (2) download an on-device .litertlm brain from Hugging Face (huggingface.co), or (3) opt into BYOK Cloud AI via Google Gemini API (generativelanguage.googleapis.com) with your own API key. On Direct APK builds only, HTTPS is also used for optional Web Guard filterlist refreshes.',
      ),
      (
        name: isTl
            ? 'READ_CONTACTS (Opsyonal)'
            : 'READ_CONTACTS (Optional)',
        explanation: isTl
            ? 'Ginagamit lamang para ipakita ang pangalan ng naka-save na contact sa SMS inbox at compose picker. Hindi kailanman inilalabas sa device.'
            : 'Used only to display saved contact names inside your SMS inbox and compose picker. Never uploaded or shared.',
      ),
      (
        name: 'FOREGROUND_SERVICE_MEDIA_PROJECTION',
        explanation: isTl
            ? 'Aktibo lamang habang nakabukas ang Video Call Guard matapos mong aprubahan ang native Android screen-capture prompt (mula sa Deepfake tab o sa "Start detection" ng Floating Bubble) upang masuri ang video frames sa device. Humihinto agad kapag pinindot mo ang Stop.'
            : 'Active only while Video Call Guard is running after you approve Android’s native screen-capture prompt (from the Deepfake tab or the Floating Bubble’s "Start detection") so frames can be checked on-device. Stops immediately when you tap Stop.',
      ),
      (
        name: isTl
            ? 'SYSTEM_ALERT_WINDOW · FOREGROUND_SERVICE_SPECIAL_USE (Floating Bubble · Opsyonal)'
            : 'SYSTEM_ALERT_WINDOW · FOREGROUND_SERVICE_SPECIAL_USE (Floating Bubble · Optional)',
        explanation: isTl
            ? 'OFF by default at hihingi muna ng malinaw na disclosure. Pinapayagan ang opsyonal at draggable na Floating Deepfake Bubble sa ibabaw ng ibang apps para mag-start/stop ng Deepfake Call Guard, mag-quick "Scan check" ng text na ikaw mismo ang nag-paste (100% offline), o magbukas ng alert result nang hindi umaalis sa tawag — may persistent notification na may Hide/Show at Stop. Walang binabasa sa ibang apps, walang ads, at puwedeng i-off anumang oras.'
            : 'OFF by default and gated behind a prominent disclosure. Enables the optional draggable Floating Deepfake Bubble over other apps so you can start/stop Deepfake Call Guard, run an offline "Scan check" on text you explicitly paste, or view alert results without leaving your call — with a persistent Hide/Show & Stop notification. Reads zero content from other apps, shows no ads, and can be disabled anytime (plus compact status pill fallback when the bubble is off).',
      ),
      (
        name: 'POST_NOTIFICATIONS',
        explanation: isTl
            ? 'Ginagamit para sa agarang offline scam SMS alerts at sa kinakailangang notification habang aktibo ang Video Call Guard, Floating Bubble (may Hide/Show at Stop), o Web Guard (may 1-tap Pause/Stop).'
            : 'Used for instant offline scam SMS alerts and the required foreground indicator while Video Call Guard, the Floating Bubble (with Hide/Show & Stop), or Web Guard (with 1-tap Pause/Stop) is active.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StaggeredBlurReveal(
          index: 0,
          child: _EditorialSectionCard(
            iconName: 'wifi-off',
            title: isTl
                ? 'Offline-First · Walang Guardia Server'
                : 'Offline-First · Zero Guardia Servers',
            paragraphs: isTl
                ? const [
                    'Offline-first gumagana ang Guardia. Lahat ng core scam check, Link X-Ray, SMS Guard, CallBlock, Web Guard DNS filtering, at Video Call Deepfake scan ay tumatakbo nang 100% lokal sa phone mo.',
                    'Ginagamit lang ang internet kung ikaw mismo ang magda-download ng on-device AI brain (.litertlm), pipili ng Cloud AI (Gemini) gamit ang sarili mong API key, o mag-a-unlock/magre-restore ng Guardia Lifetime via Google Play Billing. Walang Guardia server, walang remote VPN server, walang account, walang ads, at walang telemetry.',
                  ]
                : const [
                    'Guardia is strictly offline-first. Core text scam checks, Link X-Ray, SMS Guard, CallBlock, Web Guard on-device DNS filtering, and Video Call Deepfake scans run 100% locally on your device.',
                    'Internet access is used ONLY when you voluntarily download an on-device LiteRT-LM brain, explicitly opt into Cloud AI (Gemini) with your own API key, or purchase/restore the optional Guardia Lifetime unlock through Google Play Billing. There are zero Guardia servers, zero remote VPN servers, no Guardia accounts, no ads, and no analytics.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 1,
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionCardHeader(
                  iconName: 'shield-check',
                  title: isTl
                      ? 'Paliwanag sa mga Permission'
                      : 'Permissions Explained',
                ),
                const SizedBox(height: 10),
                Text(
                  isTl
                      ? 'Hinihingi lang ng Guardia ang mga permission para sa feature na pinili mong gamitin:'
                      : 'Guardia only requests permissions needed for features you choose to enable:',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < permissions.length; i++) ...[
                  if (i > 0) ...[
                    Divider(height: 18, thickness: 1, color: palette.line),
                  ],
                  Text(
                    permissions[i].name,
                    style: AppTypography.monoSmall.copyWith(
                      color:
                          palette.isDark ? palette.brandLight : palette.brandDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    permissions[i].explanation,
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 14,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 2,
          child: _EditorialSectionCard(
            iconName: 'trash',
            title: isTl
                ? 'On-Device Storage at Pagbura'
                : 'On-Device Storage & Deletion',
            paragraphs: isTl
                ? const [
                    'Ang scan history, AI chat history, mga na-download na .litertlm AI brain, lokal na naka-save na API key/token, mga listahan ng CallBlock at Web Guard (at local blocked log), mga setting ng app, at mga pinaliit na local face-scan preview ay nananatili lamang sa app-private storage ng Android.',
                    'Puwede mong burahin ang bawat isa anumang oras: gamitin ang Clear Chat sa Scam Check, Clear Log sa Web Guard, Delete Model o Clear Key sa Guardia AI Engine settings, Clear Scan History sa Settings, o Android Clear Storage / Uninstall upang tuluyang mabura ang lahat ng naka-save na data.',
                    'Kapag gumawa ka ng Warning Card para i-share sa pamilya, awtomatikong tinatanggal ng Guardia ang personal na numero ng telepono at orihinal na text ng mensahe.',
                  ]
                : const [
                    'Scan history, AI chat history, downloaded .litertlm brains, locally saved API keys/tokens, CallBlock & Web Guard lists (and local blocked logs), app settings, and downscaled local face-scan previews stay strictly inside Android app-private storage.',
                    'You can clear each anytime: use Clear Chat in Scam Check, Clear Log in Web Guard, Delete Model or Clear Key in Guardia AI Engine settings, Clear Scan History in Settings, or Android Clear Storage / Uninstall to permanently remove all app data.',
                    'Shareable Warning Cards strip personal phone numbers and raw message text so you can warn family without exposing private details.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 3,
          child: _EditorialSectionCard(
            iconName: 'external-link',
            title: isTl ? 'Mga Panlabas na Link' : 'External Links',
            paragraphs: isTl
                ? const [
                    'Ang pag-tap sa Google Play Store updates, VirusTotal, website ng mga opisyal na ahensya, GitHub, email, o mga hotline ay magbubukas lamang ng iyong external app, browser, email app, o phone dialer kapag ikaw mismo ang nag-tap.',
                  ]
                : const [
                    'Tapping Google Play Store update checks, VirusTotal lookups, agency websites, GitHub, email, or official hotlines opens your phone’s external Play Store app, browser, email app, or dialer only when you tap them.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 4,
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionCardHeader(
                  iconName: 'info',
                  title: isTl ? 'Makipag-ugnayan' : 'Contact',
                ),
                const SizedBox(height: 8),
                Text(
                  isTl
                      ? 'Para sa mga tanong tungkol sa privacy o seguridad ng Guardia, makipag-ugnayan kay Raphael Dale Ogbac:'
                      : 'For privacy or security questions about Guardia, contact Raphael Dale Ogbac:',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 10),
                _InlineLinkTile(
                  iconName: 'globe',
                  label: 'salag.vercel.app/privacy',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'https://salag.vercel.app/privacy',
                    copyText: 'https://salag.vercel.app/privacy',
                    copiedToast: isTl
                        ? 'Nakopya ang link: salag.vercel.app/privacy'
                        : 'Copied link: salag.vercel.app/privacy',
                  ),
                ),
                const SizedBox(height: 8),
                _InlineLinkTile(
                  iconName: 'message-square',
                  label: 'infotech.dale03@gmail.com',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'mailto:infotech.dale03@gmail.com',
                    copyText: 'infotech.dale03@gmail.com',
                    copiedToast: isTl
                        ? 'Nakopya ang email: infotech.dale03@gmail.com'
                        : 'Copied email: infotech.dale03@gmail.com',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTermsAndConditions(BuildContext context) {
    final palette = context.palette;
    final isTl = _isTaglish;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StaggeredBlurReveal(
          index: 0,
          child: _EditorialSectionCard(
            iconName: 'book-open',
            title: isTl
                ? 'Libre at Open-Source na Software'
                : 'Free & Open-Source Software',
            paragraphs: isTl
                ? const [
                    'Ang Guardia ay open-source na software sa ilalim ng MIT License. Libre nang walang ads o subscription ang lahat ng core scam shields (SMS Guard, Scam Check offline rules, Link X-Ray, CallBlock, Web Guard DNS, Emergency Rescue, at 10 libreng Deepfake scan bawat araw).',
                    'Sa Google Play edition, may opsyonal na isang beses na in-app purchase na Guardia Lifetime (walang subscription) para ma-unlock ang unlimited Deepfake Call Guard, On-Device AI brain downloads, Phone Adware Cleaner, at extended history (1,000 scans at 500 call records). Direktang pinoproseso ng Google Play ang bayad, restore (Settings → Guardia Lifetime → Restore purchase), at refund alinsunod sa Google Play Refund Policy.',
                  ]
                : const [
                    'Guardia is open-source software released under the MIT License. All core scam shields (SMS Guard, offline Scam Check rules, Link X-Ray, CallBlock, Web Guard DNS, Emergency Rescue, and 10 free Deepfake scans/day) remain free with zero ads and zero subscriptions.',
                    'On Google Play, an optional one-time in-app purchase — Guardia Lifetime — unlocks unlimited Deepfake Call Guard, On-Device AI brain downloads, Phone Adware Cleaner, and extended history (1,000 scans & 500 call records). Billing, purchase restoration (Settings → Guardia Lifetime → Restore purchase), and refunds are handled exclusively by Google Play under Google Play’s Refund Policy.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 1,
          child: _EditorialSectionCard(
            iconName: 'alert-circle',
            title: isTl
                ? 'Gabay at Second Opinion Lamang'
                : 'Informational Second Opinion Only',
            paragraphs: isTl
                ? const [
                    'Ang offline scam rules, Link X-Ray, AI chat, at on-device deepfake models ay mga awtomatikong gabay na maaaring magkaroon ng false positive (pag-flag sa lehitimong text o totoong mukha) o false negative (hindi pagkahuli sa bagong modus o deepfake).',
                    'Huwag kailanman gawing nag-iisang batayan ang Guardia para sa mga desisyong pinansyal, paglipat ng pera, o emergency.',
                  ]
                : const [
                    'Guardia’s scam rules, Link X-Ray heuristics, AI chat, and on-device deepfake models can produce false positives or false negatives.',
                    'Never rely on Guardia as the sole basis for financial transactions, security decisions, or emergencies.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 2,
          child: _EditorialSectionCard(
            iconName: 'cpu-ai',
            title: isTl
                ? 'Mga Third-Party AI Model at Carrier SMS Charges'
                : 'Third-Party AI Models & Carrier SMS Charges',
            paragraphs: isTl
                ? const [
                    'Ang mga opsyonal na on-device AI model (tulad ng Gemma at Apache-2.0 Qwen) at ang opt-in BYOK Cloud Gemini mode ay saklaw ng kani-kanilang model license at ng Google Gemini API Terms.',
                    'Kapag ginamit ang opsyonal na Default SMS App para magpadala ng outgoing SMS, maaaring magpataw ng karaniwang singil sa SMS ang iyong mobile carrier.',
                  ]
                : const [
                    'Optional downloadable on-device AI models (such as Gemma and Apache-2.0 Qwen) and opt-in BYOK Cloud Gemini usage are subject to their respective model licenses and Google’s Gemini API Terms.',
                    'Standard mobile carrier SMS charges may apply when sending outgoing SMS messages through the optional Default SMS feature.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 2,
          child: _EditorialSectionCard(
            iconName: 'shield-check',
            title: isTl ? 'Iyong Pananagutan' : 'Your Responsibility',
            paragraphs: isTl
                ? const [
                    'Mananatiling pananagutan mo ang pag-verify ng mga transaksyon, OTP, at emergency gamit ang mga opisyal na app ng bangko, e-wallet, at beripikadong hotline.',
                    'Kapag ginagamit ang Video Call Guard, siguraduhing ginagamit ang screen capture nang legal at responsable sa mga tawag lamang na kabilang ka.',
                  ]
                : const [
                    'You remain responsible for verifying transactions, OTPs, and emergencies through official banks, e-wallets, and verified hotlines.',
                    'Use Video Call Guard screen capture lawfully and responsibly only on calls you personally participate in.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 3,
          child: _EditorialSectionCard(
            iconName: 'alert-triangle',
            title: isTl
                ? 'Walang Garantiya at Limitasyon ng Pananagutan'
                : 'No Warranty & Limitation of Liability',
            paragraphs: isTl
                ? const [
                    'Alinsunod sa MIT License, ibinibigay ang Guardia nang "AS IS", nang walang anumang garantiya, hayagan man o ipinahiwatig.',
                    'Hanggang sa pinapayagan ng batas, hindi mananagot ang gumawa o mga contributor sa anumang pagkawala ng pera, hindi nahuling scam, o pinsalang dulot ng paggamit ng app.',
                  ]
                : const [
                    'Guardia is provided "AS IS" under the MIT License, without warranty of any kind, express or implied.',
                    'To the maximum extent permitted by law, the creator and contributors are not liable for any financial loss, missed scam, false alert, or damages arising from using the app.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 4,
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionCardHeader(
                  iconName: 'globe',
                  title: isTl
                      ? 'Mga Update at Makipag-ugnayan'
                      : 'Updates & Contact',
                ),
                const SizedBox(height: 8),
                Text(
                  isTl
                      ? 'Maaaring ma-update ang rules, models, at mga tuntuning ito sa mga susunod na bersyon ng Guardia. Para sa tanong, bug report, o source code:'
                      : 'Rules, models, and these terms may be updated in future Guardia releases. For support, scam reports, or source code:',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 10),
                _InlineLinkTile(
                  iconName: 'globe',
                  label: 'salag.vercel.app/privacy',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'https://salag.vercel.app/privacy',
                    copyText: 'https://salag.vercel.app/privacy',
                    copiedToast: isTl
                        ? 'Nakopya ang link: salag.vercel.app/privacy'
                        : 'Copied link: salag.vercel.app/privacy',
                  ),
                ),
                const SizedBox(height: 8),
                _InlineLinkTile(
                  iconName: 'message-square',
                  label: 'infotech.dale03@gmail.com',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'mailto:infotech.dale03@gmail.com',
                    copyText: 'infotech.dale03@gmail.com',
                    copiedToast: isTl
                        ? 'Nakopya ang email: infotech.dale03@gmail.com'
                        : 'Copied email: infotech.dale03@gmail.com',
                  ),
                ),
                const SizedBox(height: 8),
                _InlineLinkTile(
                  iconName: 'globe',
                  label: 'salag.vercel.app/terms',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'https://salag.vercel.app/terms',
                    copyText: 'https://salag.vercel.app/terms',
                    copiedToast: isTl
                        ? 'Nakopya ang link: salag.vercel.app/terms'
                        : 'Copied link: salag.vercel.app/terms',
                  ),
                ),
                const SizedBox(height: 8),
                _InlineLinkTile(
                  iconName: 'link',
                  label: 'github.com/b0urbonn/salag',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'https://github.com/b0urbonn/salag',
                    copyText: 'https://github.com/b0urbonn/salag',
                    copiedToast: isTl
                        ? 'Nakopya ang link: github.com/b0urbonn/salag'
                        : 'Copied link: github.com/b0urbonn/salag',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GuideFeatureCard extends StatelessWidget {
  const _GuideFeatureCard({
    required this.stepNumber,
    required this.iconName,
    required this.title,
    required this.body,
  });

  final String stepNumber;
  final String iconName;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintedIconBadge(
            iconName: iconName,
            size: 36,
            radius: 10,
            tone: GuardiaTone.brand,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepNumber,
                  style: AppTypography.monoSmall.copyWith(
                    color:
                        palette.isDark ? palette.brandLight : palette.brandDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: AppTypography.title.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorialSectionCard extends StatelessWidget {
  const _EditorialSectionCard({
    required this.iconName,
    required this.title,
    required this.paragraphs,
  });

  final String iconName;
  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionCardHeader(iconName: iconName, title: title),
          for (final paragraph in paragraphs) ...[
            const SizedBox(height: 8),
            Text(
              paragraph,
              style: AppTypography.bodySoft.copyWith(
                fontSize: 14.5,
                color: palette.inkSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCardHeader extends StatelessWidget {
  const _SectionCardHeader({
    required this.iconName,
    required this.title,
  });

  final String iconName;
  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TintedIconBadge(
          iconName: iconName,
          size: 32,
          radius: 9,
          tone: GuardiaTone.brand,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              title,
              style: AppTypography.title.copyWith(color: palette.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineLinkTile extends StatelessWidget {
  const _InlineLinkTile({
    required this.iconName,
    required this.label,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: palette.surfaceMuted,
        borderRadius: AppRadius.borderSm,
        child: InkWell(
          borderRadius: AppRadius.borderSm,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                PixelIcon(iconName, size: 16, color: palette.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.mono.copyWith(
                      fontSize: 13,
                      color: palette.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PixelIcon('external-link', size: 14, color: palette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

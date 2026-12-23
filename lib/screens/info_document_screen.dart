// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Offline editorial guides and legal documentation bundled with Salag.
enum InfoDocType {
  howItWorks,
  privacyPolicy,
  termsAndConditions,
}

/// Clean, calm, offline editorial reader for Salag's user guide, Privacy
/// Policy, and Terms & Conditions. Bilingual (English + Taglish) and safe up
/// to 200% font scaling.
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
          _isTaglish ? 'Paano Gumagana ang Salag' : 'How Salag Works',
        InfoDocType.privacyPolicy =>
          _isTaglish ? 'Patakaran sa Privacy' : 'Privacy Policy',
        InfoDocType.termsAndConditions =>
          _isTaglish ? 'Mga Tuntunin at Kondisyon' : 'Terms & Conditions',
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
      body: SafeArea(
        child: Column(
          children: [
            _InfoTopBar(
              title: _title,
              backLabel: backLabel,
              hapticsEnabled: settings.hapticsEnabled,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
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
        title: isTl ? 'Pagsusuri ng Text at Link' : 'Text & Link Checking',
        body: isTl
            ? 'I-paste o i-share ang kahina-hinalang SMS, Messenger, Viber, o WhatsApp message sa Salag. Binabantayan ng offline Philippine scam rules ang paghingi ng OTP, pekeng babala ng bangko, at parcel fee — habang hinihimay ng Link X-Ray ang URL para mabisto ang pekeng subdomain nang hindi binubuksan ang link.'
            : 'Paste or share any SMS or chat message into Salag. Offline Philippine scam rules flag OTP harvesting, fake bank alerts, and parcel-fee traps — while Link X-Ray inspects URLs to expose fake subdomains without ever opening the link.',
      ),
      (
        number: '02',
        iconName: 'message-square',
        title: isTl ? 'Protektadong SMS Inbox' : 'Protected SMS Inbox',
        body: isTl
            ? 'Gamitin ang Salag bilang Default SMS App o SMS listener para makatanggap ng live offline scam warnings pagpasok ng kahina-hinalang text. Nananatiling hiwalay ang iyong Messages inbox sa iyong scan history.'
            : 'Use Salag as your Default SMS App or SMS listener for live offline scam warnings the moment risky texts arrive. Your Messages inbox stays strictly separate from your scan history.',
      ),
      (
        number: '03',
        iconName: 'video',
        title: isTl ? 'Bantay sa Video Call Deepfake' : 'Video Call Deepfake Guard',
        body: isTl
            ? 'Pindutin ang Call button sa gitna, pumili ng isang call app o buong screen, at sundan ang draggable live status pill habang nasa tawag. Puwede ka ring mag-scan ng screenshot o larawan na may face bounding-box region markers para makita kung saang bahagi sinuri ang mukha.'
            : 'Tap the center Call button, choose a single call app or full screen, and watch the draggable live status pill while you talk. You can also scan screenshots or photos with face bounding-box region markers showing exactly where the face was checked.',
      ),
      (
        number: '04',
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
        StaggeredBlurReveal(
          index: 0,
          child: SurfaceCard(
            color: palette.brandTint,
            borderColor: palette.brandBorder,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(
                      color: palette.brandBorder,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: SalagLogo(size: 24, color: palette.brand),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTl
                            ? 'Ligtas na second opinion, 100% offline'
                            : 'Calm, offline scam protection',
                        style: AppTypography.title.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isTl
                            ? 'Lahat ng pagsusuri ng text, SMS, at video call ay nangyayari mismo sa phone mo — walang server at walang internet permission.'
                            : 'Every text scan, SMS check, and video call analysis runs directly on your phone with zero servers and zero internet permission.',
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
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < steps.length; i++) ...[
          StaggeredBlurReveal(
            index: i + 1,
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
          index: steps.length + 1,
          child: SurfaceCard(
            color: palette.riskMediumTint,
            borderColor: palette.riskMediumBorder,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(
                      color: palette.riskMediumBorder,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'alert-triangle',
                    size: 18,
                    color: palette.riskMedium,
                  ),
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
                            ? 'Second opinion lang ang Salag, hindi 100% na garantiya. Laging i-verify ang paghingi ng OTP, bayad, o emergency direkta sa opisyal na app o sa pamamagitan ng pagtawag pabalik.'
                            : 'Salag is a second opinion, not a 100% guarantee. Always verify OTP requests, payments, or emergencies directly through official apps or a callback.',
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
            ? 'Ginagamit lamang kapag pinayagan mo ang SMS inbox, live SMS listener, o Default SMS App upang maipakita ang mga thread, makapagpadala ng reply, at magbigay ng offline scam alerts.'
            : 'Used only when you enable the SMS inbox, live SMS listener, or Default SMS App so Salag can display conversations, send replies, and warn you about incoming scam texts offline.',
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
            ? 'Aktibo lamang habang nakabukas ang Video Call Guard matapos mong aprubahan ang Android screen-capture prompt upang masuri ang video frames sa device. Humihinto agad kapag pinindot mo ang Stop.'
            : 'Active only while Video Call Guard is running after you approve Android’s screen-capture prompt so frames can be checked on-device. Stops immediately when you tap Stop.',
      ),
      (
        name: isTl
            ? 'SYSTEM_ALERT_WINDOW (Opsyonal)'
            : 'SYSTEM_ALERT_WINDOW (Optional)',
        explanation: isTl
            ? 'Pinapayagan ang Salag na magpakita ng maliit at draggable na floating status pill sa ibabaw ng aktibong video call app.'
            : 'Allows Salag to show the compact draggable floating status pill over your active video call app.',
      ),
      (
        name: 'POST_NOTIFICATIONS',
        explanation: isTl
            ? 'Ginagamit para sa agarang offline scam SMS alerts at sa kinakailangang notification habang tumatakbo ang Video Call Guard.'
            : 'Used for instant offline scam SMS alerts and the required foreground indicator while Video Call Guard is active.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StaggeredBlurReveal(
          index: 0,
          child: _DocMetaHeader(
            iconName: 'lock',
            headline: isTl
                ? 'Nananatili sa phone mo ang iyong data'
                : 'Your data stays on your phone',
            meta: isTl
                ? 'Petsa ng Bisa: Disyembre 2026 · Bersyon 1.0.0'
                : 'Effective Date: December 2026 · Version 1.0.0',
          ),
        ),
        const SizedBox(height: 16),
        StaggeredBlurReveal(
          index: 1,
          child: _EditorialSectionCard(
            iconName: 'wifi-off',
            title: isTl
                ? 'Walang Kinokolektang Data · Walang Internet Permission'
                : 'Zero Data Collected · Zero Internet Permission',
            paragraphs: isTl
                ? const [
                    '100% offline gumagana ang Salag. Hayagang tinanggal ang android.permission.INTERNET sa mga release build, kaya teknikal na hindi kayang magpadala ng app ng iyong mga mensahe, video frame, o larawan sa internet.',
                    'Walang Salag backend server, walang user account, walang ads, walang third-party tracker, at walang analytics telemetry.',
                  ]
                : const [
                    'Salag runs 100% offline. android.permission.INTERNET is explicitly removed from release builds, so the app cannot transmit your messages, call frames, or photos anywhere.',
                    'There are no Salag servers, no accounts, no ads, no third-party trackers, and no analytics.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 2,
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
                      ? 'Hinihingi lang ng Salag ang mga permission para sa feature na pinili mong gamitin:'
                      : 'Salag only requests permissions needed for features you choose to enable:',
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
                      color: palette.brandDark,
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
          index: 3,
          child: _EditorialSectionCard(
            iconName: 'trash',
            title: isTl
                ? 'On-Device Storage at Pagbura'
                : 'On-Device Storage & Deletion',
            paragraphs: isTl
                ? const [
                    'Ang scan history, mga setting ng app, at mga pinaliit na local face-scan preview ay nananatili lamang sa app-private storage ng Android.',
                    'Puwede mong burahin lahat anumang oras gamit ang Clear Scan History sa Settings o sa pag-uninstall ng Salag, na tuluyang magbubura ng lahat ng naka-save na data.',
                    'Kapag gumawa ka ng Warning Card para i-share sa pamilya, awtomatikong tinatanggal ng Salag ang personal na numero ng telepono at orihinal na text ng mensahe.',
                  ]
                : const [
                    'Scan history, app settings, and downscaled local face-scan previews stay strictly inside Android app-private storage.',
                    'Using Clear Scan History in Settings immediately deletes saved scans and local preview files. Uninstalling Salag permanently removes all remaining app data.',
                    'Shareable Warning Cards strip personal phone numbers and raw message text so you can warn family without exposing private details.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 4,
          child: _EditorialSectionCard(
            iconName: 'external-link',
            title: isTl ? 'Mga Panlabas na Link' : 'External Links',
            paragraphs: isTl
                ? const [
                    'Ang pag-tap sa VirusTotal, website ng mga opisyal na ahensya, GitHub, email, o mga hotline ay magbubukas lamang ng iyong external browser, email app, o phone dialer kapag ikaw mismo ang nag-tap.',
                  ]
                : const [
                    'Tapping VirusTotal lookups, agency websites, GitHub, email, or official hotlines opens your phone’s external browser, email app, or dialer only when you tap them.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 5,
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
                      ? 'Para sa mga tanong tungkol sa privacy o seguridad ng Salag, makipag-ugnayan kay Raphael Dale Ogbac:'
                      : 'For privacy or security questions about Salag, contact Raphael Dale Ogbac:',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 10),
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
          child: _DocMetaHeader(
            iconName: 'info',
            headline: isTl
                ? 'Malinaw at patas na mga tuntunin'
                : 'Clear, fair open-source terms',
            meta: isTl
                ? 'Petsa ng Bisa: Disyembre 2026 · Bersyon 1.0.0 · MIT License'
                : 'Effective Date: December 2026 · Version 1.0.0 · MIT License',
          ),
        ),
        const SizedBox(height: 16),
        StaggeredBlurReveal(
          index: 1,
          child: _EditorialSectionCard(
            iconName: 'book-open',
            title: isTl
                ? 'Libre at Open-Source na Software'
                : 'Free & Open-Source Software',
            paragraphs: isTl
                ? const [
                    'Ang Salag ay libre at open-source na software sa ilalim ng MIT License. Ibinibigay ito nang libre nang walang ads, subscription, o nakatagong bayarin.',
                  ]
                : const [
                    'Salag is free and open-source software released under the MIT License. It is provided free of charge with no ads, subscriptions, or paywalls.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 2,
          child: _EditorialSectionCard(
            iconName: 'alert-circle',
            title: isTl
                ? 'Gabay at Second Opinion Lamang'
                : 'Informational Second Opinion Only',
            paragraphs: isTl
                ? const [
                    'Ang offline scam rules, Link X-Ray, at on-device deepfake models ay mga awtomatikong gabay na maaaring magkaroon ng false positive (pag-flag sa lehitimong text o totoong mukha) o false negative (hindi pagkahuli sa bagong modus o deepfake).',
                    'Huwag kailanman gawing nag-iisang batayan ang Salag para sa mga desisyong pinansyal, paglipat ng pera, o emergency.',
                  ]
                : const [
                    'Salag’s scam rules, Link X-Ray heuristics, and on-device deepfake models can produce false positives or false negatives.',
                    'Never rely on Salag as the sole basis for financial transactions, security decisions, or emergencies.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 3,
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
          index: 4,
          child: _EditorialSectionCard(
            iconName: 'alert-triangle',
            title: isTl
                ? 'Walang Garantiya at Limitasyon ng Pananagutan'
                : 'No Warranty & Limitation of Liability',
            paragraphs: isTl
                ? const [
                    'Alinsunod sa MIT License, ibinibigay ang Salag nang "AS IS", nang walang anumang garantiya, hayagan man o ipinahiwatig.',
                    'Hanggang sa pinapayagan ng batas, hindi mananagot ang gumawa o mga contributor sa anumang pagkawala ng pera, hindi nahuling scam, o pinsalang dulot ng paggamit ng app.',
                  ]
                : const [
                    'Salag is provided "AS IS" under the MIT License, without warranty of any kind, express or implied.',
                    'To the maximum extent permitted by law, the creator and contributors are not liable for any financial loss, missed scam, false alert, or damages arising from using the app.',
                  ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredBlurReveal(
          index: 5,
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
                      ? 'Maaaring ma-update ang rules, models, at mga tuntuning ito sa mga susunod na bersyon ng Salag. Para sa tanong, bug report, o source code:'
                      : 'Rules, models, and these terms may be updated in future Salag releases. For support, scam reports, or source code:',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 10),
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
                  iconName: 'link',
                  label: 'github.com/b0urbonn/hinto-muna',
                  onTap: () => _openOrCopy(
                    context,
                    url: 'https://github.com/b0urbonn/hinto-muna',
                    copyText: 'https://github.com/b0urbonn/hinto-muna',
                    copiedToast: isTl
                        ? 'Nakopya ang link: github.com/b0urbonn/hinto-muna'
                        : 'Copied link: github.com/b0urbonn/hinto-muna',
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

class _InfoTopBar extends StatelessWidget {
  const _InfoTopBar({
    required this.title,
    required this.backLabel,
    required this.hapticsEnabled,
  });

  final String title;
  final String backLabel;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            children: [
              Tooltip(
                message: backLabel,
                child: SpringButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  haptic: hapticsEnabled,
                  borderRadius: AppRadius.borderPill,
                  semanticLabel: backLabel,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      'arrow-right',
                      size: 18,
                      color: palette.ink,
                      flipX: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.h2.copyWith(
                    fontSize: 20,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocMetaHeader extends StatelessWidget {
  const _DocMetaHeader({
    required this.iconName,
    required this.headline,
    required this.meta,
  });

  final String iconName;
  final String headline;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      color: palette.brandTint,
      borderColor: palette.brandBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: AppRadius.borderSm,
              border: Border.all(
                color: palette.brandBorder,
                width: palette.cardBorderWidth,
              ),
            ),
            alignment: Alignment.center,
            child: PixelIcon(iconName, size: 18, color: palette.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: AppTypography.title.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  meta,
                  style: AppTypography.meta.copyWith(color: palette.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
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
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.brandTint,
              borderRadius: AppRadius.borderSm,
            ),
            alignment: Alignment.center,
            child: PixelIcon(iconName, size: 18, color: palette.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepNumber,
                  style: AppTypography.monoSmall.copyWith(
                    color: palette.brandDark,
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
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: palette.brandTint,
            borderRadius: const BorderRadius.all(Radius.circular(8.5)),
          ),
          alignment: Alignment.center,
          child: PixelIcon(iconName, size: 15, color: palette.brand),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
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
        color: palette.tint,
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

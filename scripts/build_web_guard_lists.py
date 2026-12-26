#!/usr/bin/env python3
"""
Guardia Web Guard — Reproducible Offline Blocklist Pack Compiler (MIT-Clean).

Builds three compact, subdomain-pruned, PH-safe DNS blocklist packs:
  1. android/app/src/main/assets/web_guard/autoinstall.txt
     (Play + Direct: OEM silent auto-installers & system ad-push endpoints)
  2. android/app/src/main/assets/web_guard/malvertising.txt
     (Play + Direct: Pop-under networks, push-spam adware, scam redirectors & cryptojackers;
      strictly excludes Google AdMob/Play monetization domains for Play Store compliance)
  3. android/app/src/direct/assets/web_guard/ads_full.txt
     (Direct APK ONLY: Balanced system-wide website & in-app ad + tracker blocklist
      compiled from MIT-licensed StevenBlack/hosts & AnudeepND/blacklist + mobile ad SDKs)

All packs automatically subtract:
  - Guardia's 110 verified official Philippine domains (from assets/rules/scam_rules_ph.json)
  - Essential Android OS, Play Store, FCM push, SSO/Auth, Captcha, and PH Payment Gateway domains

Usage:
  python3 scripts/build_web_guard_lists.py           # Fetch MIT sources & compile all packs
  python3 scripts/build_web_guard_lists.py --verify  # Verify existing packs without network
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Iterable, Set

REPO_ROOT = Path(__file__).resolve().parent.parent
SCAM_RULES_JSON = REPO_ROOT / "assets" / "rules" / "scam_rules_ph.json"
MAIN_ASSETS_DIR = REPO_ROOT / "android" / "app" / "src" / "main" / "assets" / "web_guard"
DIRECT_ASSETS_DIR = REPO_ROOT / "android" / "app" / "src" / "direct" / "assets" / "web_guard"

# 100% MIT-licensed upstream ad/tracker/malvertising host sources
MIT_SOURCES = {
    "stevenblack_hosts": {
        "url": "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts",
        "license": "MIT",
        "attribution": "StevenBlack/hosts (MIT License)",
    },
    "anudeepnd_adservers": {
        "url": "https://raw.githubusercontent.com/anudeepND/blacklist/master/adservers.txt",
        "license": "MIT",
        "attribution": "anudeepND/blacklist (MIT License)",
    },
}

DOMAIN_LABEL_RE = re.compile(r"^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$")
ALPHA_TLD_RE = re.compile(r"^[a-z]{2,63}$")
PUNYCODE_TLD_RE = re.compile(r"^xn--[a-z0-9-]{2,59}$")
IPV4_RE = re.compile(r"^\d{1,3}(?:\.\d{1,3}){3}$")

# Essential Android OS, Push Notification, Captcha, SSO, Banking & PH Payment domains
# that MUST NEVER appear in any blocklist pack (anti-breakage invariant).
ESSENTIAL_SAFE_DOMAINS: Set[str] = {
    # Core Google / Android OS / Play Store / Push (FCM)
    "google.com",
    "googleapis.com",
    "gstatic.com",
    "googleusercontent.com",
    "googlevideo.com",
    "gvt1.com",
    "gvt2.com",
    "ggpht.com",
    "android.com",
    "1e100.net",
    "dns.google",
    "youtube.com",
    "youtu.be",
    "ytimg.com",
    "accounts.google.com",
    "play.google.com",
    "play.googleapis.com",
    "fcm.googleapis.com",
    "mtalk.google.com",
    "firebaseinstallations.googleapis.com",
    "connectivitycheck.gstatic.com",
    "clients3.google.com",
    "clients4.google.com",
    # Apple / Microsoft / Cloudflare / CDNs / Cert Authorities
    "apple.com",
    "icloud.com",
    "mzstatic.com",
    "cdn-apple.com",
    "aaplimg.com",
    "microsoft.com",
    "live.com",
    "office.com",
    "office365.com",
    "windows.net",
    "windowsupdate.com",
    "msftncsi.com",
    "msftconnecttest.com",
    "azure.com",
    "azureedge.net",
    "cloudflare.com",
    "cloudflare.net",
    "cloudflare-dns.com",
    "cloudflaressl.com",
    "challenges.cloudflare.com",
    "github.com",
    "githubusercontent.com",
    "githubassets.com",
    "cloudfront.net",
    "amazonaws.com",
    "akamai.net",
    "akamaiedge.net",
    "akamaihd.net",
    "akamaized.net",
    "fastly.net",
    "jsdelivr.net",
    "unpkg.com",
    "letsencrypt.org",
    "digicert.com",
    "sectigo.com",
    "globalsign.com",
    # Captchas & Auth
    "hcaptcha.com",
    "recaptcha.net",
    "auth0.com",
    "okta.com",
    # Messaging & Core Social (blocked only if user enables Focus Pack)
    "facebook.com",
    "fb.com",
    "fbcdn.net",
    "fbsbx.com",
    "instagram.com",
    "cdninstagram.com",
    "meta.com",
    "whatsapp.com",
    "whatsapp.net",
    "messenger.com",
    "m.me",
    "viber.com",
    "telegram.org",
    "t.me",
    "tiktok.com",
    "tiktokv.com",
    "tiktokcdn.com",
    "x.com",
    "twitter.com",
    "twimg.com",
    "reddit.com",
    "redd.it",
    "linkedin.com",
    "zoom.us",
    "spotify.com",
    "scdn.co",
    "netflix.com",
    "nflxvideo.net",
    "wikipedia.org",
    "wikimedia.org",
    "huggingface.co",
    "vercel.app",
    # Security / Antivirus / Tech support research sites (never false-positive on "spyware"/"adware")
    "malwarebytes.com",
    "kaspersky.com",
    "bitdefender.com",
    "eset.com",
    "virustotal.com",
    "bleepingcomputer.com",
    "avast.com",
    "norton.com",
    # Essential OEM OS Update / Account / Security (NEVER break OS updates!)
    "update.miui.com",
    "account.xiaomi.com",
    "i.mi.com",
    "samsungcloud.com",
    "ospserver.net",
    "fota-cloud-dn.ospserver.net",
    "coloros.com",
    "heytap.com",
    "vivo.com",
    # PH Payment Gateways, Banks, E-Wallets, Logistics & Commerce
    "gcash.com",
    "maya.ph",
    "paymaya.com",
    "paymongo.com",
    "dragonpay.ph",
    "xendit.co",
    "pesopay.com",
    "paynamics.net",
    "instapay.org.ph",
    "bdo.com.ph",
    "bpi.com.ph",
    "metrobank.com.ph",
    "landbank.com",
    "unionbankph.com",
    "rcbc.com",
    "securitybank.com",
    "pnb.com.ph",
    "chinabank.ph",
    "eastwestbanker.com",
    "psbank.com.ph",
    "seabank.ph",
    "gotyme.com.ph",
    "cimbbank.com.ph",
    "tonikbank.com",
    "aub.com.ph",
    "bankcom.com.ph",
    "coins.ph",
    "shopee.ph",
    "lazada.com.ph",
    "acs-m.lazada.com.ph",
    "graph.instagram.com",
    "grab.com",
    "foodpanda.ph",
    "angkas.com",
    "lbcexpress.com",
    "jtexpress.ph",
    "flashexpress.ph",
    "ninjavan.co",
    "globe.com.ph",
    "smart.com.ph",
    "dito.ph",
    "pldthome.com",
    "convergeict.com",
    "meralco.com.ph",
    "gov.ph",
    # Essential shorteners used in legitimate links
    "bit.ly",
    "t.co",
    "tinyurl.com",
    "goo.gl",
    "g.co",
    "wa.me",
    "youtu.be",
}

# Google / standard Play monetization domains strictly excluded from Play-flavor packs
# so the Play Store flavor NEVER manipulates standard Play app monetization ads.
PLAY_MONETIZATION_EXCLUSIONS: Set[str] = {
    "doubleclick.net",
    "googlesyndication.com",
    "googleadservices.com",
    "admob.com",
    "adservice.google.com",
    "pagead2.googlesyndication.com",
    "googleads.g.doubleclick.net",
    "ads.google.com",
    "app-measurement.com",
    "applovin.com",
    "applvn.com",
    "unityads.unity3d.com",
    "unity3d.com",
    "vungle.com",
    "liftoff.io",
    "chartboost.com",
    "mintegral.com",
    "rayjump.com",
    "pangle-global.com",
    "pangleglobal.com",
    "bytedance.com",
    "facebook.com",
    "audience-network.facebook.com",
    "adcolony.com",
    "fyber.com",
    "smaato.net",
    "pubmatic.com",
    "criteo.com",
    "criteo.net",
    "rubiconproject.com",
    "openx.net",
    "indexww.com",
    "taboola.com",
    "outbrain.com",
}

# Pack 1: OEM Silent Auto-Installers & System Ad-Push Endpoints (Play + Direct)
CURATED_AUTOINSTALL_DOMAINS: Set[str] = {
    # Digital Turbine / DT Ignite / Carrier Auto-Installers
    "digitalturbine.com",
    "dtignite.com",
    "dti-cdn.com",
    "logiagroup.com",
    "appnext.com",
    "appnext-a.akamaihd.net",
    "admin.appnext.com",
    "global.appnext.com",
    "cdn.appnext.com",
    "mobileapptracking.com",
    # ironSource AppCloud / Aura OOBE Silent Installer
    "aura.ironsrc.com",
    "appcloud.ironsrc.com",
    "oobe.ironsrc.com",
    "config.ironsrc.com",
    "outcome-ssp.supersonicads.com",
    "init.supersonicads.com",
    "logs.supersonicads.com",
    "d-events.ironsrc.mobi",
    "o-ext.ironsrc.mobi",
    "s.ssacdn.com",
    "static.ssacdn.com",
    "r.ssacdn.com",
    "platform.ironsrc.com",
    "o-sdk.mediation.unity3d.com",
    # Transsion Holdings (Tecno, Infinix, itel — Palm Store, Aha Games, HiOS/XOS Ad Push)
    "ad.transsion.com",
    "ads.transsion.com",
    "ad-sdk.transsion.net",
    "push.transsion.com",
    "log.transsion.com",
    "telemetry.transsion.com",
    "sdk.transsion.com",
    "hios-ad.transsion.com",
    "xos-ad.transsion.com",
    "palmstore.com",
    "api.palmstore.com",
    "cdn.palmstore.com",
    "ahagames.com",
    "api.ahagames.com",
    "cdn.ahagames.com",
    "shalltry.com",
    "ad.shalltry.com",
    "tr-ad.shalltry.com",
    "track.shalltry.com",
    "push.phoenixbrowser.com",
    "ad.phoenixbrowser.com",
    "tr-ads.transsion-os.com",
    "push.transsion-os.com",
    "log.transsion-os.com",
    "d-ad.transsion.com",
    "e-ad.transsion.com",
    "palmplaystore.com",
    "api.palmplaystore.com",
    # Xiaomi / Redmi / POCO (MSA, MIUI System Ad Solution, Analytics, GetApps Ad Push)
    "ad.xiaomi.com",
    "ad1.xiaomi.com",
    "api.ad.xiaomi.com",
    "api.ad.intl.xiaomi.com",
    "globalapi.ad.xiaomi.com",
    "new.api.ad.xiaomi.com",
    "ssp.ad.xiaomi.com",
    "e.ad.xiaomi.com",
    "zeus.ad.xiaomi.com",
    "test.ad.xiaomi.com",
    "sdkconfig.ad.xiaomi.com",
    "sdkconfig.ad.intl.xiaomi.com",
    "adv.sec.miui.com",
    "adv.sec.intl.miui.com",
    "tracking.miui.com",
    "tracking.intl.miui.com",
    "tracking.india.miui.com",
    "tracking.rus.miui.com",
    "data.mistat.xiaomi.com",
    "data.mistat.intl.xiaomi.com",
    "data.mistat.india.miui.com",
    "data.mistat.india.xiaomi.com",
    "data.mistat.rus.xiaomi.com",
    "abtest.mistat.xiaomi.com",
    "abtest.mistat.intl.xiaomi.com",
    "sa.api.intl.miui.com",
    "o2o.api.xiaomi.com",
    "logupdate.avlyun.sec.miui.com",
    "mazu.sec.miui.com",
    "t1.a.market.xiaomi.com",
    "t2.a.market.xiaomi.com",
    "t3.a.market.xiaomi.com",
    "t4.a.market.xiaomi.com",
    "t5.a.market.xiaomi.com",
    "f1.market.xiaomi.com",
    "f2.market.xiaomi.com",
    "f3.market.xiaomi.com",
    "ad.mi.com",
    "adinfo.ra1.xlmc.sec.miui.com",
    "api.hybrid.xiaomi.com",
    "calopenupdate.comm.miui.com",
    "ccc.sys.miui.com",
    "diagnosis.ad.xiaomi.com",
    "metok.sys.miui.com",
    "miui-fxcse.avlyun.com",
    # Oppo / Realme / OnePlus (HeyTap / ColorOS / RealmeUI Ad Push & Hot Apps)
    "adx.ads.oppomobile.com",
    "adsfs.oppomobile.com",
    "bdapi.ads.oppomobile.com",
    "ck.ads.oppomobile.com",
    "data.ads.oppomobile.com",
    "g1.ads.oppomobile.com",
    "i.ads.oppomobile.com",
    "uapi.ads.oppomobile.com",
    "ads.heytapmobi.com",
    "adx.ads.heytapmobi.com",
    "adx-sg.ads.heytapmobi.com",
    "bdapi-in.ads.heytapmobi.com",
    "bdapi-sg.ads.heytapmobi.com",
    "ck-sg.ads.heytapmobi.com",
    "data-sg.ads.heytapmobi.com",
    "uapi.ads.heytapmobi.com",
    "i.ads.heytapmobi.com",
    "adsfs.heytapimage.com",
    "adsfs-sg.heytapimage.com",
    "log.heytapmobile.com",
    "log-sg.heytapmobile.com",
    "httpdns.push.oppomobile.com",
    "iot-logser.coloros.com",
    # Vivo / iQOO (V-Appstore & FuntouchOS System Ad Push)
    "adreq.vivo.com.cn",
    "adlog.vivo.com.cn",
    "adsdk.vivo.com.cn",
    "adxlog.vivo.com.cn",
    "stsdk.vivo.com.cn",
    "stsdk.vivoglobal.com",
    "adlog.vivoglobal.com",
    "adreq.vivoglobal.com",
    "adsdk.vivoglobal.com",
    "vcardsdk.vivo.com.cn",
    "monitor-stsdk.vivo.com.cn",
    "onrt-stsdk.vivo.com.cn",
    "ort-stsdk.vivo.com.cn",
    "br.vivo.com.cn",
    "ad-static.vivo.com.cn",
    "ad-cdn.vivoglobal.com",
    # Samsung System Ads & Glance Lockscreen Push
    "samsungads.com",
    "config.samsungads.com",
    "events.samsungads.com",
    "ad.samsungadhub.com",
    "smetrics.samsung.com",
    "nmetrics.samsung.com",
    "log-config.samsungacr.com",
    "gpm.samsungqbe.com",
    "analytics-api.samsunghealthcn.com",
    "glance.inmobi.com",
    "api.glance.inmobi.com",
    "cdn.glance.inmobi.com",
    "sdk.glance.inmobi.com",
    "lockscreen.glance.com",
    "api.glance.com",
    # Aggressive Android Push-Ad / Out-of-App Pop-Up Adware SDKs
    "airpush.com",
    "api.airpush.com",
    "apptracker.org",
    "batmobi.net",
    "api.batmobi.net",
    "leadbolt.net",
    "ad.leadbolt.net",
    "leadboltads.net",
    "leadboltapps.net",
    "revmob.com",
    "mobfox.com",
    "startappservice.com",
    "startappexchange.com",
    "startappnetwork.com",
    "req.startappservice.com",
    "infoevent.startappservice.com",
    "apollocdn.net",
    "mobvista.com",
    "duapps.com",
    "ksmobile.com",
    "cmcm.com",
    "cleanmaster.com",
    "apusapps.com",
    "apuslauncher.com",
    "cheetahmobile.com",
    "adtrack.ucweb.com",
    "puds.ucweb.com",
    "applog.uc.cn",
    "ad.ushareit.com",
    "cdn.ushareit.com",
    "track.ushareit.com",
}

# Pack 2: Malvertising, Pop-Unders, Push-Spam Scareware & Cryptojackers (Play + Direct)
CURATED_MALVERTISING_DOMAINS: Set[str] = {
    # Aggressive Pop-Under & Malvertising Redirector Networks
    "propellerads.com",
    "propellerclick.com",
    "propu.sh",
    "monetag.com",
    "alwingulla.com",
    "upskittyan.com",
    "outoctillery.com",
    "dolohen.com",
    "popads.net",
    "c1.popads.net",
    "c2.popads.net",
    "popcash.net",
    "cdn.popcash.net",
    "dcba.popcash.net",
    "adsterra.com",
    "adsterratools.com",
    "highperformanceformat.com",
    "effectivegatecpm.com",
    "profitablegatecpm.com",
    "topcreativeformat.com",
    "pl19228451.highrevenuegate.com",
    "highrevenuegate.com",
    "clickadu.com",
    "clickadudns.com",
    "hilltopads.net",
    "hilltopads.com",
    "exoclick.com",
    "exosrv.com",
    "realsrv.com",
    "magsrv.com",
    "a.magsrv.com",
    "syndication.exdynsrv.com",
    "exdynsrv.com",
    "trafficjunky.net",
    "trafficjunky.com",
    "juicyads.com",
    "adserver.juicyads.com",
    "popmyads.com",
    "admaven.com",
    "d3al52d8cojds7.cloudfront.net",
    "pushame.com",
    "richpush.co",
    "richads.com",
    "pushground.com",
    "evadav.com",
    "rollerads.com",
    "galaksion.com",
    "zeropark.com",
    "zeroredirect1.com",
    "zeroredirect2.com",
    "adcash.com",
    "acscdn.com",
    "acint.net",
    "bidvertiser.com",
    "bdv.bidvertiser.com",
    "revenuehits.com",
    "clkrev.com",
    "clickaine.com",
    "trafficstars.com",
    "tsyndicate.com",
    "tsdtocl.com",
    "adtng.com",
    "adxadserv.com",
    "onclickads.net",
    "onclasrv.com",
    "onclkds.com",
    "oclasrv.com",
    "deloplen.com",
    "pushwhy.com",
    "pushno.com",
    "pushengage-scam.com",
    "notix.io",
    "izooto.com",
    "gravitec.net",
    "sendpulse-push.com",
    "mybetterdl.com",
    "betterdisplayads.com",
    "offerimage.com",
    "trk-clicks.com",
    "clicktrackings.com",
    "redirectvoluum.com",
    "voluumtrk.com",
    "voluumtrk2.com",
    "bemobtrk.com",
    "binomtrk.com",
    "redtrack.io",
    "keitaro.io",
    "adf.ly",
    "adfly.com",
    "ouo.io",
    "ouo.press",
    "linkvertise.com",
    "shrinkme.io",
    "exe.io",
    "bc.vc",
    "sh.st",
    "gestyy.com",
    "festyy.com",
    "ceesty.com",
    "shorte.st",
    # Browser Scareware, Fake Virus / Fake Download / Tech-Support Scam Ads
    "mybrowserbar.com",
    "installcore.com",
    "opencandy.com",
    "somoto.com",
    "conduit.com",
    "babylon.com",
    "sweetim.com",
    "delta-search.com",
    "mystartsearch.com",
    "istartsurf.com",
    "trovi.com",
    "searchprotect.com",
    "superfish.com",
    "crossrider.com",
    "v9.com",
    "hao123.com",
    "2345.com",
    "macads.net",
    "mackeeperapp.mackeeper.com",
    "downloadmanager.co",
    "freeapkdownload.xyz",
    "android-security-alert.com",
    "virus-alert-android.com",
    "system-cleaner-alert.com",
    # Browser Cryptojacking / Silent Coin Miners
    "coinhive.com",
    "coin-hive.com",
    "authedmine.com",
    "cryptoloot.pro",
    "crypto-loot.com",
    "webminepool.com",
    "minero.cc",
    "jsecoin.com",
    "load.jsecoin.com",
    "ppoi.org",
    "projectpoi.com",
    "deepminer.net",
    "browsermine.com",
    "coinimp.com",
    "monerominer.rocks",
    "webminerpool.com",
    "mineralt.io",
    "cloudcoins.co",
    "moneroocean.stream",
}

# Patterns used to mine additional verified pop-under / malvertising / adware / scam-ad
# domains from MIT-licensed StevenBlack/hosts for the Play-safe malvertising pack.
MALVERTISING_TOKEN_RE = re.compile(
    r"(?:popunder|pop-under|popads|popcash|popupad|clickunder|scareware|malvert|"
    r"adware|spyware|hijack|cryptominer|coinhive|coin-hive|cryptoloot|pushad|"
    r"push-ad|pushads|redirectad|fakealert|installcore|adcash|propeller|exoclick|"
    r"adsterra|hilltopads|clickadu|juicyads|trafficjunky|voluum|adf\.ly|admaven|"
    r"revcontent|mgid|outclick|clkads|clksite|clicktrack|adclick|popclick|"
    r"pornad|ero-advertising|adxpansion|ero-ads|trafficfactory|traffichunt|"
    r"trafficforce|plugrush|exdynsrv|magsrv|realsrv|onclkds|onclickads)",
    re.IGNORECASE,
)

# Extra curated mobile in-app & web ad/tracker roots for the Direct-flavor Full Ad Blocker
CURATED_DIRECT_ADS_DOMAINS: Set[str] = {
    "doubleclick.net",
    "googlesyndication.com",
    "googleadservices.com",
    "adservice.google.com",
    "admob.com",
    "applovin.com",
    "applvn.com",
    "unityads.unity3d.com",
    "vungle.com",
    "liftoff.io",
    "chartboost.com",
    "mintegral.com",
    "rayjump.com",
    "pangle-global.com",
    "pangleglobal.com",
    "adcolony.com",
    "fyber.com",
    "smaato.net",
    "pubmatic.com",
    "criteo.com",
    "criteo.net",
    "rubiconproject.com",
    "openx.net",
    "indexww.com",
    "taboola.com",
    "outbrain.com",
    "an.facebook.com",
    "ads.tiktok.com",
    "analytics.tiktok.com",
    "ads-api.tiktok.com",
    "business-api.tiktok.com",
    "ads-sg.tiktok.com",
    "ad.doubleclick.net",
    "pagead2.googlesyndication.com",
    "tpc.googlesyndication.com",
    "ade.googlesyndication.com",
    "google-analytics.com",
    "app-measurement.com",
    "adjust.com",
    "appsflyer.com",
    "appsflyersdk.com",
    "branch.io",
    "singular.net",
    "kochava.com",
    "mixpanel.com",
    "amplitude.com",
    "flurry.com",
    "mopub.com",
    "tapjoy.com",
    "tapjoyads.com",
    "fyber.com",
    "inner-active.mobi",
    "amazon-adsystem.com",
    "aax-us-east.amazon-adsystem.com",
    "ads.yahoo.com",
    "advertising.com",
    "adnxs.com",
    "casalemedia.com",
    "contextweb.com",
    "smartadserver.com",
    "yieldmo.com",
    "sharethrough.com",
    "triplelift.com",
    "33across.com",
    "lijit.com",
    "sovrn.com",
    "spotxchange.com",
    "teads.tv",
    "mediavine.com",
    "adthrive.com",
    "raptive.com",
    "ezoic.net",
    "ezojs.com",
    "scorecardresearch.com",
    "quantserve.com",
    "chartbeat.com",
    "chartbeat.net",
    "hotjar.com",
    "fullstory.com",
    "mouseflow.com",
    "crazyegg.com",
    "optimizely.com",
    "newrelic.com",
    "bugsnag.com",
    "sentry.io",
    "onesignal.com",
    "clevertap-prod.com",
    "moengage.com",
    "braze.com",
    "appboycdn.com",
}


def normalize_domain(raw: str) -> str | None:
    s = raw.strip().lower().rstrip(".")
    if not s or "." not in s or len(s) < 4 or len(s) > 253:
        return None
    if s in ("localhost", "localhost.localdomain", "local", "broadcasthost"):
        return None
    if s.endswith((".local", ".localhost", ".arpa", ".lan", ".internal")):
        return None
    if IPV4_RE.match(s) or ":" in s:
        return None
    labels = s.split(".")
    if len(labels) < 2:
        return None
    for label in labels:
        if not label or len(label) > 63 or not DOMAIN_LABEL_RE.match(label):
            return None
    tld = labels[-1]
    if not ALPHA_TLD_RE.match(tld) and not PUNYCODE_TLD_RE.match(tld):
        return None
    return s


def load_official_ph_domains() -> Set[str]:
    if not SCAM_RULES_JSON.is_file():
        return set()
    data = json.loads(SCAM_RULES_JSON.read_text(encoding="utf-8"))
    out: Set[str] = set()
    for d in data.get("official_domains", []):
        norm = normalize_domain(str(d))
        if norm:
            out.add(norm)
    return out


def is_covered_by_set(domain: str, rule_set: Set[str]) -> bool:
    if domain in rule_set:
        return True
    idx = domain.find(".")
    while idx >= 0 and idx + 1 < len(domain):
        if domain[idx + 1 :] in rule_set:
            return True
        idx = domain.find(".", idx + 1)
    return False


def matches_safe_or_ancestor(domain: str, safe_set: Set[str]) -> bool:
    """Reject a block candidate if it equals a safe domain, is a subdomain of a safe
    domain (e.g. login.gcash.com), OR is an ancestor that would accidentally block a safe
    domain (e.g. googleapis.com blocking fcm.googleapis.com)."""
    if is_covered_by_set(domain, safe_set):
        return True
    suffix = "." + domain
    for safe in safe_set:
        if safe.endswith(suffix):
            return True
    return False


def prune_subdomains(domains: Iterable[str]) -> list[str]:
    """If parent `example.com` is present, remove `a.example.com` since Guardia's
    O(labels) suffix-walk blocks all subdomains automatically."""
    cleaned = {d for raw in domains if (d := normalize_domain(raw))}
    # Sort shortest-label-count first so parents are kept before children
    ordered = sorted(cleaned, key=lambda d: (d.count("."), len(d), d))
    kept: Set[str] = set()
    for d in ordered:
        if not is_covered_by_set(d, kept):
            kept.add(d)
    return sorted(kept)


def parse_hosts_text(text: str) -> Set[str]:
    out: Set[str] = set()
    for line in text.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[0] in ("0.0.0.0", "127.0.0.1", "::", "::1"):
            candidate = parts[1]
        elif len(parts) == 1:
            candidate = parts[0]
        else:
            continue
        norm = normalize_domain(candidate)
        if norm:
            out.add(norm)
    return out


def fetch_url(url: str, timeout: int = 25) -> str:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "GuardiaWebGuardListBuilder/1.4 (+https://github.com/b0urbonn/salag)"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read().decode("utf-8", errors="ignore")


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_pack(path: Path, header_lines: list[str], domains: list[str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    content = "\n".join(header_lines + domains) + "\n"
    path.write_text(content, encoding="utf-8")


def build_packs(max_direct_domains: int = 32000) -> int:
    official_ph = load_official_ph_domains()
    safe_all = ESSENTIAL_SAFE_DOMAINS | official_ph
    print(f"Loaded {len(official_ph)} official PH domains + {len(ESSENTIAL_SAFE_DOMAINS)} essential safe domains -> {len(safe_all)} protected roots.")

    fetched: dict[str, Set[str]] = {}
    for name, meta in MIT_SOURCES.items():
        print(f"Fetching {name} ({meta['license']})...")
        raw_text = fetch_url(meta["url"])
        parsed = parse_hosts_text(raw_text)
        fetched[name] = parsed
        print(f"  -> parsed {len(parsed):,} valid domains")

    sb_domains = fetched["stevenblack_hosts"]
    anudeep_domains = fetched["anudeepnd_adservers"]

    # 1. OEM Auto-Installer & Bloatware Pack (Play + Direct)
    autoinstall_raw = {
        d for d in CURATED_AUTOINSTALL_DOMAINS
        if not matches_safe_or_ancestor(d, safe_all)
        and not is_covered_by_set(d, PLAY_MONETIZATION_EXCLUSIONS)
    }
    autoinstall_list = prune_subdomains(autoinstall_raw)
    autoinstall_set = set(autoinstall_list)

    # 2. Malvertising, Pop-Up Adware & Scam-Redirector Pack (Play + Direct)
    # Strictly excludes Google AdMob / standard Play monetization domains!
    malvertising_mined = {
        d for d in (sb_domains | anudeep_domains)
        if MALVERTISING_TOKEN_RE.search(d)
        and not matches_safe_or_ancestor(d, safe_all)
        and not is_covered_by_set(d, PLAY_MONETIZATION_EXCLUSIONS)
        and not is_covered_by_set(d, autoinstall_set)
    }
    malvertising_curated = {
        d for d in CURATED_MALVERTISING_DOMAINS
        if not matches_safe_or_ancestor(d, safe_all)
        and not is_covered_by_set(d, PLAY_MONETIZATION_EXCLUSIONS)
        and not is_covered_by_set(d, autoinstall_set)
    }
    malvertising_list = prune_subdomains(malvertising_curated | malvertising_mined)
    malvertising_set = set(malvertising_list)

    # 3. Direct-Only Full System-Wide Website & In-App Ad + Tracker Pack
    # Only exclude exact apex/core hosts or critical bank/gov roots (never drop
    # dedicated ad subdomains like adservice.google.com, an.facebook.com, ads.tiktok.com).
    # Remove alphabetical cutoff bias by including full pruned StevenBlack + AnudeepND.
    covered_by_play_packs = autoinstall_set | malvertising_set
    direct_priority = prune_subdomains(
        d for d in (CURATED_DIRECT_ADS_DOMAINS | anudeep_domains)
        if d not in safe_all
        and not is_covered_by_set(d, covered_by_play_packs)
    )
    direct_sb_all = prune_subdomains(
        d for d in sb_domains
        if d not in safe_all
        and not is_covered_by_set(d, covered_by_play_packs)
    )
    direct_merged_set: Set[str] = set(direct_priority) | set(direct_sb_all)
    if max_direct_domains > 0 and len(direct_merged_set) > max_direct_domains:
        # Preserve priority set fully and sample remaining evenly across alphabet
        remainder = sorted(direct_merged_set - set(direct_priority))
        budget = max(0, max_direct_domains - len(direct_priority))
        if budget > 0 and len(remainder) > budget:
            step = len(remainder) / budget
            remainder = [remainder[int(i * step)] for i in range(budget)]
        direct_merged_set = set(direct_priority) | set(remainder)
    direct_ads_list = prune_subdomains(direct_merged_set)

    built_on = datetime.date.today().isoformat()

    write_pack(
        MAIN_ASSETS_DIR / "autoinstall.txt",
        [
            f"# Guardia Web Guard — OEM Auto-Installer & Bloatware Shield ({built_on})",
            "# License: MIT | Strictly excludes OS updates, Play Store & 110 official PH domains",
        ],
        autoinstall_list,
    )
    write_pack(
        MAIN_ASSETS_DIR / "malvertising.txt",
        [
            f"# Guardia Web Guard — Malvertising, Pop-Up Adware & Redirect Shield ({built_on})",
            "# Sources: Curated + MIT StevenBlack/hosts & AnudeepND/blacklist (Play-compliant subset)",
        ],
        malvertising_list,
    )
    write_pack(
        DIRECT_ASSETS_DIR / "ads_full.txt",
        [
            f"# Guardia Direct — Balanced System-Wide Website & In-App Ad + Tracker Pack ({built_on})",
            "# Sources: StevenBlack/hosts (MIT) + anudeepND/blacklist (MIT) + curated mobile ad SDKs",
        ],
        direct_ads_list,
    )

    main_manifest = {
        "schemaVersion": 1,
        "builtOn": built_on,
        "license": "MIT",
        "packs": {
            "autoinstall": {
                "file": "autoinstall.txt",
                "count": len(autoinstall_list),
                "sha256": sha256_file(MAIN_ASSETS_DIR / "autoinstall.txt"),
            },
            "malvertising": {
                "file": "malvertising.txt",
                "count": len(malvertising_list),
                "sha256": sha256_file(MAIN_ASSETS_DIR / "malvertising.txt"),
            },
        },
        "sources": [
            {"name": k, "license": v["license"], "attribution": v["attribution"]}
            for k, v in MIT_SOURCES.items()
        ],
    }
    (MAIN_ASSETS_DIR / "manifest.json").write_text(
        json.dumps(main_manifest, indent=2) + "\n", encoding="utf-8"
    )

    direct_manifest = {
        "schemaVersion": 1,
        "builtOn": built_on,
        "license": "MIT",
        "pack": "ads_full",
        "file": "ads_full.txt",
        "count": len(direct_ads_list),
        "sha256": sha256_file(DIRECT_ASSETS_DIR / "ads_full.txt"),
    }
    (DIRECT_ASSETS_DIR / "ads_full_manifest.json").write_text(
        json.dumps(direct_manifest, indent=2) + "\n", encoding="utf-8"
    )

    print(f"\nBuilt packs cleanly:")
    print(f"  - main/autoinstall.txt : {len(autoinstall_list):>6,} domains ({(MAIN_ASSETS_DIR / 'autoinstall.txt').stat().st_size / 1024:.1f} KB)")
    print(f"  - main/malvertising.txt: {len(malvertising_list):>6,} domains ({(MAIN_ASSETS_DIR / 'malvertising.txt').stat().st_size / 1024:.1f} KB)")
    print(f"  - direct/ads_full.txt  : {len(direct_ads_list):>6,} domains ({(DIRECT_ASSETS_DIR / 'ads_full.txt').stat().st_size / 1024:.1f} KB)")
    return verify_packs()


# Critical PH banks, e-wallets, government & payment roots whose subdomains must NEVER
# appear even in Direct-only ads_full.txt (matches GuardiaWebGuardVpnService anti-breakage).
CRITICAL_PH_SUFFIX_SAFE_DOMAINS: Set[str] = {
    "gcash.com", "maya.ph", "paymaya.com", "paymongo.com", "dragonpay.ph",
    "xendit.co", "pesopay.com", "paynamics.net", "instapay.org.ph",
    "bdo.com.ph", "bpi.com.ph", "metrobank.com.ph", "landbank.com",
    "unionbankph.com", "rcbc.com", "securitybank.com", "pnb.com.ph",
    "chinabank.ph", "eastwestbanker.com", "psbank.com.ph", "seabank.ph",
    "gotyme.com.ph", "cimbbank.com.ph", "tonikbank.com", "aub.com.ph",
    "bankcom.com.ph", "coins.ph", "gov.ph", "edu.ph",
    "fcm.googleapis.com", "mtalk.google.com", "play.googleapis.com",
    "accounts.google.com", "android.clients.google.com",
}


def verify_packs() -> int:
    official_ph = load_official_ph_domains()
    safe_all = ESSENTIAL_SAFE_DOMAINS | official_ph
    failures: list[str] = []

    pack_specs = [
        ("autoinstall", MAIN_ASSETS_DIR / "autoinstall.txt", True),
        ("malvertising", MAIN_ASSETS_DIR / "malvertising.txt", True),
        ("ads_full", DIRECT_ASSETS_DIR / "ads_full.txt", False),
    ]

    for name, path, must_exclude_play_monetization in pack_specs:
        if not path.is_file():
            failures.append(f"Missing pack file: {path}")
            continue
        lines = [
            ln.strip()
            for ln in path.read_text(encoding="utf-8").splitlines()
            if ln.strip() and not ln.strip().startswith("#")
        ]
        if not lines:
            failures.append(f"Pack {name} is empty")
            continue
        seen: Set[str] = set()
        pack_failed = False
        for ln in lines:
            norm = normalize_domain(ln)
            if norm != ln:
                failures.append(f"Pack {name} contains unnormalized/invalid entry: {ln!r}")
                pack_failed = True
                break
            if norm in seen:
                failures.append(f"Pack {name} contains duplicate entry: {norm}")
                pack_failed = True
                break
            seen.add(norm)
            if must_exclude_play_monetization:
                if matches_safe_or_ancestor(norm, safe_all):
                    failures.append(f"Pack {name} overlaps protected PH/OS safe domain: {norm}")
                    pack_failed = True
                    break
                if is_covered_by_set(norm, PLAY_MONETIZATION_EXCLUSIONS):
                    failures.append(f"Play-safe pack {name} contains Play monetization domain: {norm}")
                    pack_failed = True
                    break
            else:
                if norm in safe_all or matches_safe_or_ancestor(norm, CRITICAL_PH_SUFFIX_SAFE_DOMAINS):
                    failures.append(f"Pack {name} overlaps protected PH/OS safe domain: {norm}")
                    pack_failed = True
                    break
        if not pack_failed:
            print(f"VERIFY PASS: {name} ({len(seen):,} domains, 0 safe-list conflicts)")

    if failures:
        for err in failures:
            print(f"VERIFY FAIL: {err}", file=sys.stderr)
        return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Compile & verify Guardia Web Guard packs.")
    parser.add_argument("--verify", action="store_true", help="Verify existing generated packs offline.")
    parser.add_argument("--max-direct", type=int, default=32000, help="Max domains for direct ads_full.txt.")
    args = parser.parse_args()
    if args.verify:
        return verify_packs()
    return build_packs(max_direct_domains=args.max_direct)


if __name__ == "__main__":
    raise SystemExit(main())

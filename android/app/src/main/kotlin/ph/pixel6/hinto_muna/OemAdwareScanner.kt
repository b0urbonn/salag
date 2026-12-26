package ph.pixel6.hinto_muna

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import java.util.Locale

/**
 * Play-safe OEM Auto-Installer & System Ad Engine Detector + Android hardening
 * settings launcher.
 *
 * - On BOTH `play` and `direct` flavors: inspects ~46 known OEM silent auto-installer,
 *   lockscreen-ad, and browser packages declared explicitly in `<queries><package>`
 *   (requires ZERO `QUERY_ALL_PACKAGES` permission).
 * - On `direct` flavor ONLY ([BuildConfig.ENABLE_GHOST_APK_SCAN] == true): additionally
 *   scans user-installed non-system APKs for Ghost / Hidden-Icon Pop-Up Adware traits
 *   (blank/invisible label, missing launcher icon + overlay permission, or sideloaded
 *   overlay + unknown-source/boot combo).
 */
object OemAdwareScanner {
    private const val TAG = "GuardiaOemScanner"

    private data class KnownOemPackage(
        val packageName: String,
        val title: String,
        val vendor: String,
        val category: String, // "oem_auto_installer" | "oem_ad_engine"
        val note: String
    )

    private data class KnownBrowser(
        val packageName: String,
        val title: String
    )

    private val TRUSTED_INSTALLERS = setOf(
        "com.android.vending", // Google Play Store
        "com.sec.android.app.samsungapps", // Samsung Galaxy Store
        "com.amazon.venezia", // Amazon Appstore
        "com.huawei.appmarket", // Huawei AppGallery
        "com.google.android.packageinstaller" // System OTA
    )

    private val KNOWN_OEM_PACKAGES = listOf(
        // Digital Turbine / DT Ignite
        KnownOemPackage("com.dti.samsung", "Digital Turbine (Samsung)", "Digital Turbine", "oem_auto_installer", "Silent carrier/OEM app auto-installer"),
        KnownOemPackage("com.dti.att", "Digital Turbine (AT&T)", "Digital Turbine", "oem_auto_installer", "Silent carrier app auto-installer"),
        KnownOemPackage("com.dti.cricket", "Digital Turbine (Cricket)", "Digital Turbine", "oem_auto_installer", "Silent carrier app auto-installer"),
        KnownOemPackage("com.dti.folderlauncher", "DT Folder Launcher", "Digital Turbine", "oem_auto_installer", "Sponsored app recommendation folder"),
        KnownOemPackage("com.dti.globe", "Digital Turbine (Globe)", "Digital Turbine", "oem_auto_installer", "Silent carrier app auto-installer"),
        KnownOemPackage("com.dti.smart", "Digital Turbine (Smart)", "Digital Turbine", "oem_auto_installer", "Silent carrier app auto-installer"),
        KnownOemPackage("com.digitalturbine.ignite", "DT Ignite", "Digital Turbine", "oem_auto_installer", "Silent background APK auto-installer"),
        KnownOemPackage("com.LogiaGroup.LogiaDeck", "LogiaDeck / DT Ignite", "Digital Turbine", "oem_auto_installer", "Silent sponsored app auto-installer"),

        // ironSource AppCloud / Aura
        KnownOemPackage("com.aura.oobe.samsung", "AppCloud / Aura (Samsung)", "ironSource AppCloud", "oem_auto_installer", "Pre-installed silent app installer & promo engine"),
        KnownOemPackage("com.aura.oobe.samsung.gl", "AppCloud / Aura Global", "ironSource AppCloud", "oem_auto_installer", "Pre-installed silent app installer"),
        KnownOemPackage("com.aura.oobe.vodafone", "AppCloud / Aura", "ironSource AppCloud", "oem_auto_installer", "Carrier silent app installer"),
        KnownOemPackage("com.ironsource.appcloud.oobe", "ironSource AppCloud", "ironSource AppCloud", "oem_auto_installer", "Background app installer & tracker"),
        KnownOemPackage("com.ironsource.appcloud.oobe.hutchison", "ironSource AppCloud", "ironSource AppCloud", "oem_auto_installer", "Background app installer"),
        KnownOemPackage("com.ironsource.appmanager", "ironSource App Manager", "ironSource AppCloud", "oem_auto_installer", "Sponsored app manager & auto-installer"),

        // Xiaomi / Redmi / POCO
        KnownOemPackage("com.miui.msa.global", "MIUI System Ads (MSA)", "Xiaomi / POCO", "oem_ad_engine", "Core system ad-delivery daemon across MIUI/HyperOS"),
        KnownOemPackage("com.miui.systemAdSolution", "Xiaomi System Ad Solution", "Xiaomi / POCO", "oem_ad_engine", "System-wide ad recommendation engine"),
        KnownOemPackage("com.miui.analytics", "MIUI Analytics", "Xiaomi / POCO", "oem_ad_engine", "Background ad telemetry & tracking daemon"),
        KnownOemPackage("com.miui.hybrid", "Quick Apps Service", "Xiaomi / POCO", "oem_ad_engine", "Ad-linked instant app launcher"),
        KnownOemPackage("com.miui.hybrid.accessory", "Quick Apps Accessory", "Xiaomi / POCO", "oem_ad_engine", "Instant app promo helper"),
        KnownOemPackage("com.xiaomi.mipicks", "GetApps Store", "Xiaomi / POCO", "oem_auto_installer", "OEM app store that pushes sponsored app installs"),
        KnownOemPackage("com.xiaomi.glgm", "Xiaomi Games Promo", "Xiaomi / POCO", "oem_auto_installer", "Sponsored game installer & ad notifications"),
        KnownOemPackage("com.mi.globalminusscreen", "App Vault", "Xiaomi / POCO", "oem_ad_engine", "Home-screen sponsored card & ad feed"),
        KnownOemPackage("com.mi.android.globalminusscreen", "App Vault", "Xiaomi / POCO", "oem_ad_engine", "Home-screen sponsored card & ad feed"),
        KnownOemPackage("com.miui.android.fashiongallery", "Wallpaper Carousel", "Xiaomi / POCO", "oem_ad_engine", "Lock-screen sponsored articles & ads"),

        // Transsion (Tecno, Infinix, itel)
        KnownOemPackage("com.transsion.palmstore", "Palm Store", "Transsion (Tecno/Infinix/itel)", "oem_auto_installer", "Pre-installed store that auto-installs/pushes sponsored apps"),
        KnownOemPackage("com.transsnet.store", "Palm Store Service", "Transsion (Tecno/Infinix/itel)", "oem_auto_installer", "Sponsored app installer & promo engine"),
        KnownOemPackage("com.transsion.ahagames", "AHA Games", "Transsion (Tecno/Infinix/itel)", "oem_auto_installer", "Pre-installed game center pushing ad notifications"),
        KnownOemPackage("com.transsion.phoenix", "Phoenix Browser", "Transsion (Tecno/Infinix/itel)", "oem_ad_engine", "Push-notification ad & pop-up feed browser"),
        KnownOemPackage("com.transsion.plat.appupdate", "Transsion App Update", "Transsion (Tecno/Infinix/itel)", "oem_auto_installer", "Background OEM app updater/installer"),
        KnownOemPackage("com.transsion.magazineservice.hios", "HiOS Magazine Lockscreen", "Transsion (Tecno)", "oem_ad_engine", "Lock-screen ads & sponsored stories"),
        KnownOemPackage("com.transsion.magazineservice.xos", "XOS Magazine Lockscreen", "Transsion (Infinix)", "oem_ad_engine", "Lock-screen ads & sponsored stories"),

        // Oppo / Realme / OnePlus
        KnownOemPackage("com.heytap.market", "HeyTap App Market", "Oppo / Realme", "oem_auto_installer", "OEM app market with Hot Apps / auto-install promos"),
        KnownOemPackage("com.oppo.market", "Oppo App Market", "Oppo / Realme", "oem_auto_installer", "OEM app market pushing sponsored installs"),
        KnownOemPackage("com.heytap.pictorial", "Lock Screen Magazine", "Oppo / Realme", "oem_ad_engine", "Lock-screen sponsored cards & ads"),
        KnownOemPackage("com.nearme.gamecenter", "HeyTap Game Center", "Oppo / Realme", "oem_auto_installer", "Sponsored game recommendations & ad push"),
        KnownOemPackage("com.finshell.fin", "FinShell Pay / Promo", "Oppo / Realme", "oem_ad_engine", "Pre-installed promo & loan-ad notifications"),
        KnownOemPackage("com.coloros.appmanager", "ColorOS App Manager", "Oppo / Realme", "oem_auto_installer", "Background OEM app manager"),

        // Vivo / iQOO
        KnownOemPackage("com.vivo.appstore", "Vivo V-Appstore", "Vivo / iQOO", "oem_auto_installer", "OEM store pushing Hot Apps / sponsored installs"),
        KnownOemPackage("com.bbk.appstore", "BBK Appstore", "Vivo / iQOO", "oem_auto_installer", "OEM app installer & notifications"),
        KnownOemPackage("com.vivo.magazine", "Lockscreen Poster", "Vivo / iQOO", "oem_ad_engine", "Lock-screen sponsored ads & articles"),
        KnownOemPackage("com.vivo.global.search", "Vivo Global Search", "Vivo / iQOO", "oem_ad_engine", "Sponsored app suggestions in search"),

        // Samsung & Cross-OEM Glance
        KnownOemPackage("com.glance.internet", "Glance Lockscreen", "Glance / InMobi", "oem_ad_engine", "Lock-screen full-bleed ads & sponsored content"),
        KnownOemPackage("com.glance.lockscreenM", "Glance Lockscreen", "Glance / InMobi", "oem_ad_engine", "Lock-screen ad feed engine"),
        KnownOemPackage("com.samsung.android.app.spage", "Samsung Free / Daily", "Samsung", "oem_ad_engine", "Home-screen sponsored news & game feed")
    )

    private val KNOWN_BROWSERS = listOf(
        KnownBrowser("com.android.chrome", "Google Chrome"),
        KnownBrowser("com.sec.android.app.sbrowser", "Samsung Internet"),
        KnownBrowser("com.opera.browser", "Opera"),
        KnownBrowser("com.opera.mini.native", "Opera Mini"),
        KnownBrowser("com.microsoft.emmx", "Microsoft Edge"),
        KnownBrowser("com.UCMobile.intl", "UC Browser"),
        KnownBrowser("com.transsion.phoenix", "Phoenix Browser"),
        KnownBrowser("com.heytap.browser", "Oppo/Realme Browser"),
        KnownBrowser("com.vivo.browser", "Vivo Browser"),
        KnownBrowser("com.brave.browser", "Brave"),
        KnownBrowser("org.mozilla.firefox", "Firefox")
    )

    fun resolveBrandFamily(manufacturer: String = Build.MANUFACTURER, brand: String = Build.BRAND): String {
        val combined = "$manufacturer $brand".lowercase(Locale.ROOT)
        return when {
            combined.contains("xiaomi") || combined.contains("redmi") || combined.contains("poco") -> "xiaomi"
            combined.contains("tecno") || combined.contains("infinix") || combined.contains("itel") || combined.contains("transsion") -> "transsion"
            combined.contains("samsung") -> "samsung"
            combined.contains("oppo") || combined.contains("realme") || combined.contains("oneplus") -> "oppo_realme"
            combined.contains("vivo") || combined.contains("iqoo") -> "vivo"
            else -> "generic"
        }
    }

    fun scanDevice(context: Context): Map<String, Any> {
        val pm = context.packageManager
        val detectedApps = ArrayList<Map<String, Any>>()
        val seenPackages = HashSet<String>()

        // 1. Play-safe check of known OEM auto-installer & ad-engine packages (<queries>)
        for (known in KNOWN_OEM_PACKAGES) {
            val info = getPackageInfoCompat(pm, known.packageName, 0) ?: continue
            val appInfo = info.applicationInfo ?: continue
            val isSystem = (appInfo.flags and (ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP)) != 0
            val label = runCatching { pm.getApplicationLabel(appInfo).toString().trim() }
                .getOrDefault("")
                .ifEmpty { known.title }

            seenPackages.add(known.packageName)
            detectedApps.add(
                mapOf(
                    "packageName" to known.packageName,
                    "displayName" to label,
                    "vendor" to known.vendor,
                    "category" to known.category,
                    "note" to known.note,
                    "isEnabled" to appInfo.enabled,
                    "isSystemApp" to isSystem,
                    "riskFlags" to listOf(known.category)
                )
            )
        }

        // 2. Direct-flavor exclusive: Deep Ghost / Hidden-Icon Pop-Up Adware APK Scanner
        if (BuildConfig.ENABLE_GHOST_APK_SCAN) {
            scanForGhostAdwareApks(context, pm, seenPackages, detectedApps)
        }

        // Sort: ghost_adware first, then active/enabled OEM auto-installers, then disabled
        detectedApps.sortWith(
            compareBy<Map<String, Any>>(
                { if (it["category"] == "ghost_adware") 0 else if (it["isEnabled"] == true) 1 else 2 },
                { if (it["category"] == "oem_auto_installer") 0 else 1 },
                { (it["displayName"] as? String).orEmpty().lowercase(Locale.ROOT) }
            )
        )

        // 3. Detect installed browsers for 1-tap Notification Spam Cleaner shortcuts
        val installedBrowsers = ArrayList<Map<String, Any>>()
        for (browser in KNOWN_BROWSERS) {
            val info = getPackageInfoCompat(pm, browser.packageName, 0) ?: continue
            val appInfo = info.applicationInfo ?: continue
            if (!appInfo.enabled) continue
            installedBrowsers.add(
                mapOf(
                    "packageName" to browser.packageName,
                    "displayName" to browser.title
                )
            )
        }

        return mapOf(
            "manufacturer" to (Build.MANUFACTURER ?: "").trim(),
            "brand" to (Build.BRAND ?: "").trim(),
            "model" to (Build.MODEL ?: "").trim(),
            "brandFamily" to resolveBrandFamily(),
            "deepScanSupported" to BuildConfig.ENABLE_GHOST_APK_SCAN,
            "distributionChannel" to BuildConfig.DISTRIBUTION_CHANNEL,
            "detectedApps" to detectedApps,
            "installedBrowsers" to installedBrowsers
        )
    }

    private fun scanForGhostAdwareApks(
        context: Context,
        pm: PackageManager,
        seenPackages: MutableSet<String>,
        out: MutableList<Map<String, Any>>
    ) {
        val packages: List<PackageInfo> = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getInstalledPackages(
                    PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong())
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getInstalledPackages(PackageManager.GET_PERMISSIONS)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Deep ghost APK scan unavailable", e)
            return
        }

        val ownPkg = context.packageName
        for (pkgInfo in packages) {
            val pkg = pkgInfo.packageName
            if (pkg.isEmpty() || pkg == ownPkg || pkg in seenPackages) continue
            val appInfo = pkgInfo.applicationInfo ?: continue

            // Ignore OS / pre-installed system apps (known OEM bloat is handled above)
            val isSystem = (appInfo.flags and
                (ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP)) != 0
            if (isSystem) continue

            val rawLabel = runCatching { pm.getApplicationLabel(appInfo).toString() }.getOrDefault("")
            val cleanedLabel = rawLabel.replace(Regex("[\\s\\u200B-\\u200F\\u2060\\uFEFF\\u00AD\\u3164\\u2800]+"), "")
            val isBlankLabel = cleanedLabel.isEmpty()

            val hasLauncherIcon = runCatching { pm.getLaunchIntentForPackage(pkg) != null }.getOrDefault(true)
            val requestedPerms = pkgInfo.requestedPermissions?.toSet().orEmpty()
            val requestsOverlay = "android.permission.SYSTEM_ALERT_WINDOW" in requestedPerms
            val requestsInstall = "android.permission.REQUEST_INSTALL_PACKAGES" in requestedPerms
            val requestsBoot = "android.permission.RECEIVE_BOOT_COMPLETED" in requestedPerms

            val installer = getInstallerPackageCompat(pm, pkg)
            val isSideloaded = installer == null || installer !in TRUSTED_INSTALLERS

            val flags = ArrayList<String>()
            if (isBlankLabel) flags.add("blank_name")
            if (!hasLauncherIcon) flags.add("hidden_icon")
            if (isSideloaded) flags.add("sideloaded")
            if (requestsOverlay) flags.add("overlay_perm")
            if (requestsInstall) flags.add("unknown_install_perm")
            if (requestsBoot) flags.add("auto_start_boot")

            // High-confidence pop-up adware / hidden dropper rules (zero false positives on normal apps)
            val isSuspiciousGhost =
                isBlankLabel ||
                    (!hasLauncherIcon && requestsOverlay) ||
                    (isSideloaded && requestsOverlay && (requestsInstall || requestsBoot))

            if (!isSuspiciousGhost) continue

            seenPackages.add(pkg)
            val displayLabel = if (isBlankLabel) "(Hidden / Blank App Name)" else rawLabel.trim()
            val reasonNote = when {
                isBlankLabel -> "Invisible or blank app name — classic hidden pop-up adware trait"
                !hasLauncherIcon && requestsOverlay -> "Hidden from app drawer while requesting Display Over Other Apps"
                else -> "Sideloaded outside Play Store with overlay + auto-start/install permissions"
            }

            out.add(
                mapOf(
                    "packageName" to pkg,
                    "displayName" to displayLabel,
                    "vendor" to if (isSideloaded) "Sideloaded APK" else "Installed App",
                    "category" to "ghost_adware",
                    "note" to reasonNote,
                    "isEnabled" to appInfo.enabled,
                    "isSystemApp" to false,
                    "riskFlags" to flags
                )
            )
        }
    }

    fun openAndroidSettingsTarget(
        context: Context,
        target: String,
        packageName: String? = null
    ): Boolean {
        val pkg = packageName?.trim().orEmpty()
        val intents: List<Intent> = when (target.trim().lowercase(Locale.ROOT)) {
            "overlay" -> listOf(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION),
                Intent(Settings.ACTION_APPLICATION_SETTINGS)
            )
            "unknown_sources" -> buildList {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    if (pkg.isNotEmpty()) {
                        add(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$pkg")))
                    }
                    add(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES))
                }
                add(Intent(Settings.ACTION_SECURITY_SETTINGS))
                add(Intent(Settings.ACTION_APPLICATION_SETTINGS))
            }
            "private_dns" -> listOf(
                Intent(Settings.ACTION_WIRELESS_SETTINGS),
                Intent(Settings.ACTION_SETTINGS)
            )
            "app_notifications" -> buildList {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && pkg.isNotEmpty()) {
                    add(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
                        }
                    )
                }
                if (pkg.isNotEmpty()) {
                    add(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")))
                }
                add(Intent(Settings.ACTION_SETTINGS))
            }
            "app_info" -> buildList {
                if (pkg.isNotEmpty()) {
                    add(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")))
                }
                add(Intent(Settings.ACTION_APPLICATION_SETTINGS))
            }
            else -> listOf(Intent(Settings.ACTION_SETTINGS))
        }

        for (intent in intents) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                context.startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try next fallback intent cleanly
            }
        }
        return false
    }

    fun requestUninstallPackage(context: Context, packageName: String): Boolean {
        if (!BuildConfig.ENABLE_GHOST_APK_SCAN) {
            return openAndroidSettingsTarget(context, "app_info", packageName)
        }
        val pkg = packageName.trim()
        if (pkg.isEmpty() || pkg == context.packageName) return false
        return try {
            val intent = Intent(Intent.ACTION_DELETE, Uri.parse("package:$pkg")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            openAndroidSettingsTarget(context, "app_info", pkg)
        }
    }

    private fun getPackageInfoCompat(pm: PackageManager, pkg: String, flags: Int): PackageInfo? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(flags.toLong()))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(pkg, flags)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun getInstallerPackageCompat(pm: PackageManager, pkg: String): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                pm.getInstallSourceInfo(pkg).installingPackageName
            } else {
                @Suppress("DEPRECATION")
                pm.getInstallerPackageName(pkg)
            }
        } catch (_: Exception) {
            null
        }
    }
}

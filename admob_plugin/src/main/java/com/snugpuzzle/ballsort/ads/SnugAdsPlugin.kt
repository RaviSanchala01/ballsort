package com.snugpuzzle.ballsort.ads

import android.app.Activity
import android.util.DisplayMetrics
import android.util.Log
import android.view.Gravity
import android.widget.FrameLayout
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdListener
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.appopen.AppOpenAd
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Godot v2 Android plugin that shows real AdMob ads for Ball Sort.
 *
 * The game keeps all the rules (when an ad may show, the gaps, the daily cap). This class
 * only loads and shows what it is asked to, and reports back with signals. Every call is
 * safe to make when no ad is ready: the game is told at once so play is never blocked.
 */
class SnugAdsPlugin(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "SnugAds"
        private const val SIGNAL_READY = "ads_ready"
        private const val SIGNAL_INTERSTITIAL_CLOSED = "interstitial_closed"
        private const val SIGNAL_INTERSTITIAL_FAILED = "interstitial_failed"
        private const val SIGNAL_REWARD_CLOSED = "reward_closed"
        private const val SIGNAL_REWARD_FAILED = "reward_failed"
        private const val SIGNAL_APP_OPEN_CLOSED = "app_open_closed"
    }

    private val background: ExecutorService = Executors.newSingleThreadExecutor()
    private var bannerHolder: FrameLayout? = null
    private var banner: AdView? = null
    private var appOpen: AppOpenAd? = null
    private var appOpenLoadedAt = 0L
    private var interstitial: InterstitialAd? = null
    private var rewarded: RewardedAd? = null
    private var rewardEarned = false

    override fun getPluginName(): String = "SnugAds"

    /**
     * A transparent overlay above the game view that the banner sits in. Added straight to
     * the activity rather than through an engine hook, so it does not depend on which
     * version of the Godot library the plugin was built against.
     */
    private fun ensureHolder(host: Activity): FrameLayout {
        var holder = bannerHolder
        if (holder == null) {
            holder = FrameLayout(host)
            host.addContentView(holder, FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT))
            bannerHolder = holder
        }
        return holder
    }

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo(SIGNAL_READY),
        SignalInfo(SIGNAL_INTERSTITIAL_CLOSED),
        SignalInfo(SIGNAL_INTERSTITIAL_FAILED, String::class.java),
        SignalInfo(SIGNAL_REWARD_CLOSED, Boolean::class.javaObjectType),
        SignalInfo(SIGNAL_REWARD_FAILED, String::class.java),
        SignalInfo(SIGNAL_APP_OPEN_CLOSED),
    )

    /**
     * Starts the ads SDK and emits [SIGNAL_READY] when it is up.
     *
     * This runs on a background thread on purpose: the first initialise does disk and
     * network work, and on the main thread it can freeze the game at startup.
     */
    @UsedByGodot
    fun initializeAds() {
        val host = activity ?: return
        background.execute {
            try {
                MobileAds.initialize(host) {
                    Log.i(TAG, "Mobile Ads SDK ready")
                    emitSignal(SIGNAL_READY)
                }
            } catch (error: Throwable) {
                // An ad problem must never stop the game: report it and carry on.
                Log.e(TAG, "Mobile Ads SDK failed to start", error)
            }
        }
    }

    /** Fetches a full-screen ad in the background so the next show is instant. */
    @UsedByGodot
    fun loadInterstitial(unitId: String) {
        val host = activity ?: return
        host.runOnUiThread {
            InterstitialAd.load(host, unitId, AdRequest.Builder().build(),
                object : InterstitialAdLoadCallback() {
                    override fun onAdLoaded(ad: InterstitialAd) {
                        interstitial = ad
                        Log.i(TAG, "interstitial loaded")
                    }

                    override fun onAdFailedToLoad(error: LoadAdError) {
                        interstitial = null
                        Log.w(TAG, "interstitial failed to load: ${error.message}")
                    }
                })
        }
    }

    @UsedByGodot
    fun isInterstitialReady(): Boolean = interstitial != null

    /**
     * Shows the loaded full-screen ad. Returns false when none is ready, in which case the
     * game carries on immediately. On success [SIGNAL_INTERSTITIAL_CLOSED] follows.
     */
    @UsedByGodot
    fun showInterstitial(): Boolean {
        val host = activity ?: return false
        val ad = interstitial ?: return false
        host.runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    interstitial = null
                    emitSignal(SIGNAL_INTERSTITIAL_CLOSED)
                }

                override fun onAdFailedToShowFullScreenContent(error: AdError) {
                    interstitial = null
                    emitSignal(SIGNAL_INTERSTITIAL_FAILED, error.message)
                }
            }
            ad.show(host)
        }
        return true
    }

    /** Fetches a reward video in the background. */
    @UsedByGodot
    fun loadRewarded(unitId: String) {
        val host = activity ?: return
        host.runOnUiThread {
            RewardedAd.load(host, unitId, AdRequest.Builder().build(),
                object : RewardedAdLoadCallback() {
                    override fun onAdLoaded(ad: RewardedAd) {
                        Log.i(TAG, "reward video loaded")
                        rewarded = ad
                    }

                    override fun onAdFailedToLoad(error: LoadAdError) {
                        rewarded = null
                        Log.w(TAG, "reward video failed to load: ${error.message}")
                    }
                })
        }
    }

    @UsedByGodot
    fun isRewardedReady(): Boolean = rewarded != null

    // --- Banner ---------------------------------------------------------------

    /** Shows a bottom banner, replacing any banner already up. Safe to call repeatedly. */
    @UsedByGodot
    fun showBanner(unitId: String) {
        val host = activity ?: return
        host.runOnUiThread {
            try {
                val holder = ensureHolder(host)
                if (banner?.adUnitId == unitId && banner?.parent != null) {
                    return@runOnUiThread                      // already showing this one
                }
                hideBannerNow()
                val metrics = DisplayMetrics()
                @Suppress("DEPRECATION")
                host.windowManager.defaultDisplay.getMetrics(metrics)
                val widthDp = (metrics.widthPixels / metrics.density).toInt()
                val view = AdView(host)
                view.adUnitId = unitId
                view.setAdSize(AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(host, widthDp))
                val params = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL)
                view.adListener = object : AdListener() {
                    override fun onAdLoaded() { Log.i(TAG, "banner loaded") }
                    override fun onAdFailedToLoad(error: LoadAdError) {
                        Log.w(TAG, "banner failed to load: ${error.message}")
                    }
                }
                holder.addView(view, params)
                view.loadAd(AdRequest.Builder().build())
                banner = view
            } catch (error: Throwable) {
                Log.e(TAG, "banner failed", error)
            }
        }
    }

    @UsedByGodot
    fun hideBanner() {
        activity?.runOnUiThread { hideBannerNow() }
    }

    private fun hideBannerNow() {
        banner?.let {
            bannerHolder?.removeView(it)
            it.destroy()
        }
        banner = null
    }

    /** Banner height in pixels, so the game can keep its buttons clear of it. */
    @UsedByGodot
    fun bannerHeight(): Int = banner?.height ?: 0

    // --- App open -------------------------------------------------------------

    /** Fetches an app-open ad in the background. */
    @UsedByGodot
    fun loadAppOpen(unitId: String) {
        val host = activity ?: return
        host.runOnUiThread {
            AppOpenAd.load(host, unitId, AdRequest.Builder().build(),
                object : AppOpenAd.AppOpenAdLoadCallback() {
                    override fun onAdLoaded(ad: AppOpenAd) {
                        Log.i(TAG, "app open loaded")
                        appOpen = ad
                        appOpenLoadedAt = System.currentTimeMillis()
                    }

                    override fun onAdFailedToLoad(error: LoadAdError) {
                        appOpen = null
                        Log.w(TAG, "app open failed to load: ${error.message}")
                    }
                })
        }
    }

    /** True when an app-open ad is loaded and still fresh (they expire after four hours). */
    @UsedByGodot
    fun isAppOpenReady(): Boolean =
        appOpen != null && System.currentTimeMillis() - appOpenLoadedAt < 4 * 60 * 60 * 1000L

    @UsedByGodot
    fun showAppOpen(): Boolean {
        val host = activity ?: return false
        if (!isAppOpenReady()) return false
        val ad = appOpen ?: return false
        host.runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    appOpen = null
                    emitSignal(SIGNAL_APP_OPEN_CLOSED)
                }

                override fun onAdFailedToShowFullScreenContent(error: AdError) {
                    appOpen = null
                    emitSignal(SIGNAL_APP_OPEN_CLOSED)
                }
            }
            ad.show(host)
        }
        return true
    }

    /**
     * Shows the loaded reward video. Returns false when none is ready. On success
     * [SIGNAL_REWARD_CLOSED] follows, carrying true only when the player earned the reward.
     */
    @UsedByGodot
    fun showRewarded(): Boolean {
        val host = activity ?: return false
        val ad = rewarded ?: return false
        rewardEarned = false
        host.runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    rewarded = null
                    emitSignal(SIGNAL_REWARD_CLOSED, rewardEarned)
                }

                override fun onAdFailedToShowFullScreenContent(error: AdError) {
                    rewarded = null
                    emitSignal(SIGNAL_REWARD_FAILED, error.message)
                }
            }
            ad.show(host) { rewardEarned = true }
        }
        return true
    }
}

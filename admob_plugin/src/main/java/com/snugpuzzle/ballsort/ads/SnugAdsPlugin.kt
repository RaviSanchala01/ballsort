package com.snugpuzzle.ballsort.ads

import android.util.Log
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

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
    }

    private var interstitial: InterstitialAd? = null
    private var rewarded: RewardedAd? = null
    private var rewardEarned = false

    override fun getPluginName(): String = "SnugAds"

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo(SIGNAL_READY),
        SignalInfo(SIGNAL_INTERSTITIAL_CLOSED),
        SignalInfo(SIGNAL_INTERSTITIAL_FAILED, String::class.java),
        SignalInfo(SIGNAL_REWARD_CLOSED, Boolean::class.javaObjectType),
        SignalInfo(SIGNAL_REWARD_FAILED, String::class.java),
    )

    /** Starts the ads SDK. Emits [SIGNAL_READY] when it is up. */
    @UsedByGodot
    fun initializeAds() {
        val host = activity ?: return
        host.runOnUiThread {
            MobileAds.initialize(host) {
                Log.i(TAG, "Mobile Ads SDK ready")
                emitSignal(SIGNAL_READY)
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

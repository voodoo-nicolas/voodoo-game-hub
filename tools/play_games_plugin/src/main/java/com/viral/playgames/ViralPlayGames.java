package com.viral.playgames;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.view.View;

import com.google.android.gms.games.PlayGames;
import com.google.android.gms.games.PlayGamesSdk;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Collections;
import java.util.Set;

/**
 * Google Play Games achievements for the standalone apps, and nothing else: no saved games, no
 * leaderboards, no player name or id read. Play Games signs the player in by itself at the start.
 * GDScript side: scripts/common/play_games.gd.
 */
public class ViralPlayGames extends GodotPlugin {
    private static final String TAG = "ViralPlayGames";
    private static final int RC_ACHIEVEMENTS = 9003;

    public ViralPlayGames(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "ViralPlayGames";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo("signed_in", Boolean.class));
    }

    @Override
    public View onMainCreate(Activity activity) {
        PlayGamesSdk.initialize(activity);
        return null;
    }

    /** Answers through signed_in(bool): did the automatic sign-in work? */
    @UsedByGodot
    public void check() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> PlayGames.getGamesSignInClient(a).isAuthenticated().addOnCompleteListener(
                t -> emitSignal("signed_in", t.isSuccessful() && t.getResult().isAuthenticated())));
    }

    /** The player asked for it (Options). Answers through signed_in(bool). */
    @UsedByGodot
    public void signIn() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> PlayGames.getGamesSignInClient(a).signIn().addOnCompleteListener(
                t -> emitSignal("signed_in", t.isSuccessful() && t.getResult().isAuthenticated())));
    }

    /** Unlocking one that is already unlocked does nothing. */
    @UsedByGodot
    public void unlock(String id) {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> PlayGames.getAchievementsClient(a).unlock(id));
    }

    @UsedByGodot
    public void showAchievements() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> PlayGames.getAchievementsClient(a).getAchievementsIntent()
                .addOnSuccessListener(i -> a.startActivityForResult(i, RC_ACHIEVEMENTS))
                .addOnFailureListener(e -> Log.w(TAG, "achievements screen: " + e.getMessage())));
    }
}

package com.roxslob.game;

import android.content.SharedPreferences;
import android.os.Bundle;
import android.webkit.WebView;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import com.getcapacitor.BridgeActivity;
import com.getcapacitor.BridgeWebViewClient;

public class MainActivity extends BridgeActivity {
  @Override
  public void onCreate(Bundle savedInstanceState) {
    guard();
    super.onCreate(savedInstanceState);
    // a start counts as good once the page finished loading
    getBridge().setWebViewClient(new BridgeWebViewClient(getBridge()) {
      @Override public void onPageFinished(WebView view, String url) {
        super.onPageFinished(view, url);
        getSharedPreferences("rox_ota", MODE_PRIVATE).edit().putInt("boot_try", 0).apply();
      }
    });
    OtaUpdater.start(this);   // background: fetch tiny manifest, download only changed files
    ApkUpdater.check(this);   // new APK? ask, download inside the app, install
  }

  // If an updated game folder fails to finish loading twice in a row, drop it and use the copy inside the APK.
  private void guard() {
    SharedPreferences ota = getSharedPreferences("rox_ota", MODE_PRIVATE);
    SharedPreferences cap = getSharedPreferences("CapWebViewSettings", MODE_PRIVATE);
    String path = cap.getString("serverBasePath", "");
    if (path == null || path.isEmpty()) { ota.edit().putInt("boot_try", 0).apply(); return; }
    int n = ota.getInt("boot_try", 0);
    if (n >= 2) {
      cap.edit().putString("serverBasePath", "").commit();
      ota.edit().clear().commit();
      return;
    }
    ota.edit().putInt("boot_try", n + 1).commit();
  }

  // Immersive fullscreen: hides status + navigation bars (swipe from the edge shows them briefly).
  @Override
  public void onWindowFocusChanged(boolean hasFocus) {
    super.onWindowFocusChanged(hasFocus);
    if (!hasFocus) return;
    WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
    WindowInsetsControllerCompat c = WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
    c.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
    c.hide(WindowInsetsCompat.Type.systemBars());
  }
}

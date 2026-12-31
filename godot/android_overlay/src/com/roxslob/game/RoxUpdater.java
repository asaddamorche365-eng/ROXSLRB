package com.roxslob.game;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import androidx.core.content.FileProvider;
import java.io.File;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Tiny in-app plugin: version code, "may install apps" check/settings, and fire the system installer for a downloaded APK. */
public class RoxUpdater extends GodotPlugin {
  public RoxUpdater(Godot godot) { super(godot); }

  @Override public String getPluginName() { return "RoxUpdater"; }

  @UsedByGodot
  public int getVersionCode() {
    try {
      Activity a = getActivity();
      PackageInfo p = a.getPackageManager().getPackageInfo(a.getPackageName(), 0);
      return Build.VERSION.SDK_INT >= 28 ? (int) p.getLongVersionCode() : p.versionCode;
    } catch (Throwable e) { return 0; }
  }

  @UsedByGodot
  public boolean canInstall() {
    try {
      return Build.VERSION.SDK_INT < 26 || getActivity().getPackageManager().canRequestPackageInstalls();
    } catch (Throwable e) { return false; }
  }

  @UsedByGodot
  public void openInstallSettings() {
    try {
      Activity a = getActivity();
      if (Build.VERSION.SDK_INT >= 26)
        a.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + a.getPackageName())));
    } catch (Throwable e) { android.util.Log.e("RoxUpdater", "settings failed", e); }
  }

  @UsedByGodot
  public String installApk(String path) {
    try {
      Activity a = getActivity();
      File f = new File(path);
      Uri uri;
      try {
        uri = FileProvider.getUriForFile(a, a.getPackageName() + ".rox.fileprovider", f);
      } catch (IllegalArgumentException e) {   // file is outside every provider root: copy it into the cache
        File c = new File(a.getCacheDir(), "rox_update.apk");
        try (java.io.InputStream in = new java.io.FileInputStream(f); java.io.OutputStream out = new java.io.FileOutputStream(c)) {
          byte[] buf = new byte[1 << 16];
          int n;
          while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
        }
        uri = FileProvider.getUriForFile(a, a.getPackageName() + ".rox.fileprovider", c);
      }
      Intent i = new Intent(Intent.ACTION_VIEW);
      i.setDataAndType(uri, "application/vnd.android.package-archive");
      i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
      a.startActivity(i);
      return "";
    } catch (Throwable e) {
      android.util.Log.e("RoxUpdater", "installApk failed", e);
      return String.valueOf(e);
    }
  }
}

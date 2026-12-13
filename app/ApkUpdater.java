package com.roxslob.game;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.ProgressDialog;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;
import androidx.core.content.FileProvider;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import org.json.JSONObject;

/**
 * In-app APK update. On start: fetch version.json (release asset), compare versionCode,
 * ask the user, download the new APK inside the app and open the system installer.
 * Works because every build is signed with the same persistent key.
 */
final class ApkUpdater {
  static final String TAG = "RoxApk";
  static final String VERSION_URL = "__VERSION_URL__";
  private static boolean checked = false;

  static synchronized void check(final Activity act) {
    if (checked) return;
    checked = true;
    Thread t = new Thread(new Runnable() {
      @Override public void run() {
        try {
          String s = OtaUpdater.httpString(VERSION_URL + "?t=" + System.currentTimeMillis());
          JSONObject j = new JSONObject(s);
          final int remote = j.getInt("versionCode");
          final String url = j.getString("url");
          final String name = j.optString("versionName", "v" + remote);
          final String notes = j.optString("notes", "");
          if (remote <= current(act)) return;
          act.runOnUiThread(new Runnable() { @Override public void run() { ask(act, remote, name, url, notes); } });
        } catch (Throwable e) { Log.w(TAG, "check skipped: " + e); }
      }
    }, "rox-apk-check");
    t.setPriority(Thread.MIN_PRIORITY);
    t.start();
  }

  static int current(Context c) throws Exception {
    PackageInfo p = c.getPackageManager().getPackageInfo(c.getPackageName(), 0);
    return Build.VERSION.SDK_INT >= 28 ? (int) p.getLongVersionCode() : p.versionCode;
  }

  static void ask(final Activity act, int code, String name, final String url, String notes) {
    if (act.isFinishing()) return;
    new AlertDialog.Builder(act)
      .setTitle("New version available (" + name + ")")
      .setMessage("Update now? The app downloads the new version and installs it over this one. Your account and data stay." + (notes.isEmpty() ? "" : "\n\n" + notes))
      .setCancelable(true)
      .setNegativeButton("Later", null)
      .setPositiveButton("Update", new android.content.DialogInterface.OnClickListener() {
        @Override public void onClick(android.content.DialogInterface d, int w) { begin(act, url); }
      }).show();
  }

  static void begin(final Activity act, final String url) {
    // Android 8+: the app must be allowed to install apps (one-time switch)
    if (Build.VERSION.SDK_INT >= 26 && !act.getPackageManager().canRequestPackageInstalls()) {
      new AlertDialog.Builder(act)
        .setTitle("Allow installs")
        .setMessage("Turn on \"Allow from this source\" for this app, then come back and press Update again.")
        .setPositiveButton("Open settings", new android.content.DialogInterface.OnClickListener() {
          @Override public void onClick(android.content.DialogInterface d, int w) {
            act.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + act.getPackageName())));
            checked = false;   // ask again next start
          }
        }).show();
      return;
    }
    final ProgressDialog pd = new ProgressDialog(act);
    pd.setTitle("Downloading update");
    pd.setProgressStyle(ProgressDialog.STYLE_HORIZONTAL);
    pd.setCancelable(false);
    pd.setMax(100);
    pd.show();
    new Thread(new Runnable() {
      @Override public void run() {
        try {
          final File apk = download(act, url, pd);
          act.runOnUiThread(new Runnable() { @Override public void run() { pd.dismiss(); install(act, apk); } });
        } catch (final Throwable e) {
          act.runOnUiThread(new Runnable() { @Override public void run() {
            pd.dismiss();
            new AlertDialog.Builder(act).setTitle("Update failed").setMessage(String.valueOf(e.getMessage())).setPositiveButton("OK", null).show();
            checked = false;
          } });
        }
      }
    }, "rox-apk-dl").start();
  }

  static File download(Context ctx, String url, final ProgressDialog pd) throws Exception {
    File dir = new File(ctx.getCacheDir(), "apk");
    dir.mkdirs();
    File out = new File(dir, "update.apk");
    File tmp = new File(dir, "update.apk.part");
    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
    c.setInstanceFollowRedirects(true);
    c.setConnectTimeout(15000);
    c.setReadTimeout(30000);
    try {
      if (c.getResponseCode() != 200) throw new java.io.IOException("HTTP " + c.getResponseCode());
      final long total = c.getContentLengthLong();
      try (InputStream in = c.getInputStream(); OutputStream os = new FileOutputStream(tmp)) {
        byte[] buf = new byte[65536];
        long got = 0; int r, last = -1;
        while ((r = in.read(buf)) > 0) {
          os.write(buf, 0, r);
          got += r;
          if (total > 0) {
            final int pct = (int) (got * 100 / total);
            if (pct != last) { last = pct; pd.setProgress(pct); }
          }
        }
      }
      if (out.exists()) out.delete();
      if (!tmp.renameTo(out)) throw new java.io.IOException("save failed");
      return out;
    } finally { c.disconnect(); if (tmp.exists()) tmp.delete(); }
  }

  static void install(Activity act, File apk) {
    Uri uri = FileProvider.getUriForFile(act, act.getPackageName() + ".apkprovider", apk);
    Intent i = new Intent(Intent.ACTION_VIEW);
    i.setDataAndType(uri, "application/vnd.android.package-archive");
    i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
    act.startActivity(i);
  }
}

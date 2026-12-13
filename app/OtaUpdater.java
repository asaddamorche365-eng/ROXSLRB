package com.roxslob.game;

import android.content.Context;
import android.content.SharedPreferences;
import android.net.ConnectivityManager;
import android.util.Log;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.security.MessageDigest;
import java.util.Iterator;
import org.json.JSONObject;

/**
 * Keeps the game files inside the app in sync with the server, file by file.
 * - The APK ships a full copy of the game (assets/public) + its manifest.json (name -> sha256).
 * - On every start (background thread) the server's /manifest.json is fetched (a few KB).
 * - Only files whose sha256 changed are downloaded; unchanged files are copied locally. Everything is verified.
 * - The finished folder is activated through Capacitor's persisted serverBasePath, so the NEXT start uses it.
 * A bad folder can never brick the app: if two starts in a row do not finish loading, the app falls back to the APK copy.
 */
final class OtaUpdater {
  static final String SERVER = "__SERVER__";
  static final String TAG = "RoxOta";
  static final long METERED_LIMIT = 20L * 1024 * 1024;   // on mobile data only auto-download up to 20 MB
  private static boolean started = false;

  static synchronized void start(final Context ctx) {
    if (started) return;
    started = true;
    Thread t = new Thread(new Runnable() {
      @Override public void run() {
        try { update(ctx.getApplicationContext()); } catch (Throwable e) { Log.w(TAG, "update skipped: " + e); }
      }
    }, "rox-ota");
    t.setPriority(Thread.MIN_PRIORITY);
    t.start();
  }

  static File installedDir(Context ctx) {
    SharedPreferences cap = ctx.getSharedPreferences("CapWebViewSettings", Context.MODE_PRIVATE);
    SharedPreferences ota = ctx.getSharedPreferences("rox_ota", Context.MODE_PRIVATE);
    String dir = ota.getString("dir", null), live = cap.getString("serverBasePath", "");
    if (dir == null || live == null || !dir.equals(live)) return null;
    File f = new File(dir);
    return f.isDirectory() ? f : null;
  }

  static void update(Context ctx) throws Exception {
    SharedPreferences cap = ctx.getSharedPreferences("CapWebViewSettings", Context.MODE_PRIVATE);
    SharedPreferences ota = ctx.getSharedPreferences("rox_ota", Context.MODE_PRIVATE);
    File root = new File(ctx.getFilesDir(), "ota");
    File cur = installedDir(ctx);
    prune(root, cur);                                     // old folders from earlier updates

    JSONObject local = new JSONObject(cur != null ? readFile(new File(cur, "manifest.json")) : readAsset(ctx, "public/manifest.json"));
    JSONObject remote = new JSONObject(httpString(SERVER + "/manifest.json?t=" + System.currentTimeMillis()));
    String rv = remote.getString("version");
    if (rv.equals(local.optString("version"))) return;   // already up to date

    JSONObject rf = remote.getJSONObject("files"), lf = local.getJSONObject("files");
    long need = 0;
    for (Iterator<String> it = rf.keys(); it.hasNext(); ) {
      String n = it.next();
      JSONObject lo = lf.optJSONObject(n);
      if (lo == null || !lo.optString("sha").equals(rf.getJSONObject(n).getString("sha"))) need += rf.getJSONObject(n).optLong("size");
    }
    if (need > METERED_LIMIT && isMetered(ctx)) { Log.i(TAG, "big update (" + need + " B) waits for Wi-Fi"); return; }

    File dest = new File(root, rv);
    deleteRec(dest);
    dest.mkdirs();
    for (Iterator<String> it = rf.keys(); it.hasNext(); ) {
      String n = it.next();
      String sha = rf.getJSONObject(n).getString("sha");
      File out = new File(dest, n);
      File par = out.getParentFile();
      if (par != null) par.mkdirs();
      JSONObject lo = lf.optJSONObject(n);
      if (lo != null && sha.equals(lo.optString("sha")) && copyLocal(ctx, cur, n, out)) continue;
      download(SERVER + "/" + encodePath(n), out, sha);
    }
    if (!new File(dest, "index.html").isFile()) throw new IOException("index.html missing");
    writeFile(new File(dest, "manifest.json"), remote.toString());
    ota.edit().putString("dir", dest.getAbsolutePath()).commit();
    cap.edit().putString("serverBasePath", dest.getAbsolutePath()).commit();   // used from the next start
    Log.i(TAG, "update " + rv + " ready (" + need + " B downloaded)");
  }

  // ---------------------------------------------------------------- helpers
  static boolean isMetered(Context ctx) {
    try { return ((ConnectivityManager) ctx.getSystemService(Context.CONNECTIVITY_SERVICE)).isActiveNetworkMetered(); }
    catch (Throwable e) { return true; }
  }

  static boolean copyLocal(Context ctx, File cur, String name, File out) {
    try (InputStream in = cur != null ? new FileInputStream(new File(cur, name)) : ctx.getAssets().open("public/" + name)) {
      pipe(in, out);
      return true;
    } catch (Throwable e) { return false; }
  }

  static void download(String url, File out, String sha) throws Exception {
    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
    c.setConnectTimeout(15000);
    c.setReadTimeout(30000);
    c.setRequestProperty("Cache-Control", "no-cache");
    File tmp = new File(out.getPath() + ".part");
    try {
      if (c.getResponseCode() != 200) throw new IOException("HTTP " + c.getResponseCode() + " " + url);
      MessageDigest md = MessageDigest.getInstance("SHA-256");
      try (InputStream in = c.getInputStream(); OutputStream os = new FileOutputStream(tmp)) {
        byte[] buf = new byte[65536];
        int r;
        while ((r = in.read(buf)) > 0) { os.write(buf, 0, r); md.update(buf, 0, r); }
      }
      StringBuilder hex = new StringBuilder();
      for (byte b : md.digest()) hex.append(String.format("%02x", b));
      if (!hex.toString().equalsIgnoreCase(sha)) throw new IOException("hash mismatch " + url);   // e.g. server returned the SPA page for a missing file
      if (!tmp.renameTo(out)) throw new IOException("rename failed " + out);
    } finally {
      c.disconnect();
      if (tmp.exists()) tmp.delete();
    }
  }

  static String httpString(String url) throws Exception {
    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
    c.setConnectTimeout(10000);
    c.setReadTimeout(15000);
    c.setRequestProperty("Cache-Control", "no-cache");
    try {
      if (c.getResponseCode() != 200) throw new IOException("HTTP " + c.getResponseCode());
      try (InputStream in = c.getInputStream()) { return new String(readAll(in), "UTF-8"); }
    } finally { c.disconnect(); }
  }

  static String encodePath(String p) throws Exception {
    StringBuilder sb = new StringBuilder();
    for (String seg : p.split("/")) {
      if (sb.length() > 0) sb.append('/');
      sb.append(URLEncoder.encode(seg, "UTF-8").replace("+", "%20"));
    }
    return sb.toString();
  }

  static String readAsset(Context ctx, String name) throws IOException { try (InputStream in = ctx.getAssets().open(name)) { return new String(readAll(in), "UTF-8"); } }
  static String readFile(File f) throws IOException { try (InputStream in = new FileInputStream(f)) { return new String(readAll(in), "UTF-8"); } }
  static byte[] readAll(InputStream in) throws IOException {
    ByteArrayOutputStream bo = new ByteArrayOutputStream();
    byte[] buf = new byte[16384];
    int r;
    while ((r = in.read(buf)) > 0) bo.write(buf, 0, r);
    return bo.toByteArray();
  }
  static void writeFile(File f, String s) throws IOException { try (OutputStream os = new FileOutputStream(f)) { os.write(s.getBytes("UTF-8")); } }
  static void pipe(InputStream in, File out) throws IOException {
    try (OutputStream os = new FileOutputStream(out)) {
      byte[] buf = new byte[65536];
      int r;
      while ((r = in.read(buf)) > 0) os.write(buf, 0, r);
    }
  }
  static void prune(File root, File keep) {
    File[] kids = root.listFiles();
    if (kids == null) return;
    for (File k : kids) if (keep == null || !k.getAbsolutePath().equals(keep.getAbsolutePath())) deleteRec(k);
  }
  static void deleteRec(File f) {
    if (f == null || !f.exists()) return;
    File[] kids = f.listFiles();
    if (kids != null) for (File k : kids) deleteRec(k);
    f.delete();
  }
}

package com.eyetest.magic;

import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.provider.MediaStore;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

/**
 * Android 跨 App 跳轉與 eyetest:// 深度連結接收外掛
 * 支援：
 * 1. photos-redirect:// 自動開啟系統相簿（依序嘗試 Google 相簿、三星相簿、通用相簿與 MediaStore）
 * 2. pkg:<套件名稱> 直接啟動任何已安裝 App（如 pkg:com.google.android.calculator）
 * 3. 一般 URL Scheme（如 line://、instagram://、eyetest://）
 */
@CapacitorPlugin(name = "AppSwitcher")
public class AppSwitcherPlugin extends Plugin {

    private static String pendingDeepLinkUrl = "";

    @Override
    public void load() {
        super.load();
        if (getActivity() != null && getActivity().getIntent() != null) {
            Uri data = getActivity().getIntent().getData();
            if (data != null) {
                pendingDeepLinkUrl = data.toString();
            }
        }
    }

    @Override
    protected void handleOnNewIntent(Intent intent) {
        super.handleOnNewIntent(intent);
        if (intent != null && intent.getData() != null) {
            String url = intent.getData().toString();
            pendingDeepLinkUrl = url;
            JSObject data = new JSObject();
            data.put("url", url);
            data.put("timestamp", System.currentTimeMillis());
            notifyListeners("deepLink", data);
        }
    }

    private boolean tryLaunchPackage(String packageName) {
        try {
            PackageManager pm = getContext().getPackageManager();
            Intent launch = pm.getLaunchIntentForPackage(packageName);
            if (launch != null) {
                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                getContext().startActivity(launch);
                return true;
            }
        } catch (Exception ignored) {}
        return false;
    }

    @PluginMethod
    public void openApp(PluginCall call) {
        String raw = call.getString("url", "").trim();
        JSObject ret = new JSObject();
        if (raw.isEmpty()) {
            ret.put("opened", false);
            ret.put("error", "無效的跳轉網址");
            call.resolve(ret);
            return;
        }

        try {
            if (raw.startsWith("pkg:")) {
                String pkg = raw.substring(4).trim();
                boolean ok = tryLaunchPackage(pkg);
                ret.put("opened", ok);
                ret.put("url", raw);
                call.resolve(ret);
                return;
            }

            if (raw.startsWith("photos-redirect://")) {
                // 多機型相簿備援：Google 相簿 -> 三星相簿 -> 通用 Gallery -> MediaStore
                if (tryLaunchPackage("com.google.android.apps.photos") ||
                    tryLaunchPackage("com.sec.android.gallery3d")) {
                    ret.put("opened", true);
                    ret.put("url", raw);
                    call.resolve(ret);
                    return;
                }
                try {
                    Intent gallery = new Intent(Intent.ACTION_MAIN);
                    gallery.addCategory(Intent.CATEGORY_APP_GALLERY);
                    gallery.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    getContext().startActivity(gallery);
                    ret.put("opened", true);
                    ret.put("url", raw);
                    call.resolve(ret);
                    return;
                } catch (Exception ignored) {
                    Intent media = new Intent(Intent.ACTION_VIEW, MediaStore.Images.Media.EXTERNAL_CONTENT_URI);
                    media.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    getContext().startActivity(media);
                    ret.put("opened", true);
                    ret.put("url", raw);
                    call.resolve(ret);
                    return;
                }
            }

            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(raw));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            getContext().startActivity(intent);
            ret.put("opened", true);
            ret.put("url", raw);
        } catch (Exception e) {
            ret.put("opened", false);
            ret.put("error", e.getMessage());
        }
        call.resolve(ret);
    }

    @PluginMethod
    public void canOpen(PluginCall call) {
        JSObject ret = new JSObject();
        ret.put("canOpen", true);
        call.resolve(ret);
    }

    @PluginMethod
    public void getLastDeepLink(PluginCall call) {
        JSObject ret = new JSObject();
        String url = pendingDeepLinkUrl != null ? pendingDeepLinkUrl : "";
        pendingDeepLinkUrl = "";
        ret.put("url", url);
        call.resolve(ret);
    }
}

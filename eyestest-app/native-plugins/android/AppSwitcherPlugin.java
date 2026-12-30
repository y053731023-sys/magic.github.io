package com.eyetest.magic;

import android.content.Intent;
import android.net.Uri;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

/**
 * Android 跨 App 跳轉與 eyetest:// 深度連結接收外掛
 */
@CapacitorPlugin(name = "AppSwitcher")
public class AppSwitcherPlugin extends Plugin {

    private static String pendingDeepLinkUrl = "";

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
            Intent intent;
            // 若填 photos-redirect:// 在 Android 上改開系統相簿
            if (raw.startsWith("photos-redirect://")) {
                intent = new Intent(Intent.ACTION_MAIN);
                intent.addCategory(Intent.CATEGORY_APP_GALLERY);
            } else {
                intent = new Intent(Intent.ACTION_VIEW, Uri.parse(raw));
            }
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

package com.eyetest.magic;

import android.view.KeyEvent;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

/**
 * Android 藍牙自拍器／翻頁戒指／簡報筆原生硬體按鍵攔截外掛
 * 攔截音量鍵、媒體鍵與方向鍵並吃掉系統事件（不跳出音量條），即時轉發給前端。
 */
@CapacitorPlugin(name = "BluetoothRemote")
public class BluetoothRemotePlugin extends Plugin {

    private static volatile BluetoothRemotePlugin activeInstance = null;
    private static volatile boolean intercepting = false;

    @Override
    public void load() {
        super.load();
        activeInstance = this;
    }

    public static boolean isIntercepting() {
        return intercepting && activeInstance != null;
    }

    public static boolean handleHardwareKeyEvent(KeyEvent event) {
        if (!isIntercepting() || event == null) return false;
        int code = event.getKeyCode();
        String keyName = mapKeyCode(code);
        if (keyName == null) return false;

        // 吃掉 ACTION_UP 避免系統補跳音量條
        if (event.getAction() == KeyEvent.ACTION_UP) {
            return true;
        }
        if (event.getAction() == KeyEvent.ACTION_DOWN) {
            if (event.getRepeatCount() == 0 && activeInstance != null) {
                activeInstance.emitRemoteKey(keyName);
            }
            return true;
        }
        return false;
    }

    private static String mapKeyCode(int code) {
        switch (code) {
            case KeyEvent.KEYCODE_VOLUME_UP: return "VolumeUp";
            case KeyEvent.KEYCODE_VOLUME_DOWN: return "VolumeDown";
            case KeyEvent.KEYCODE_MEDIA_NEXT: return "MediaTrackNext";
            case KeyEvent.KEYCODE_MEDIA_PREVIOUS: return "MediaTrackPrevious";
            case KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE:
            case KeyEvent.KEYCODE_HEADSETHOOK: return "MediaPlayPause";
            case KeyEvent.KEYCODE_CAMERA: return "Camera";
            case KeyEvent.KEYCODE_PAGE_DOWN: return "PageDown";
            case KeyEvent.KEYCODE_PAGE_UP: return "PageUp";
            case KeyEvent.KEYCODE_DPAD_RIGHT: return "ArrowRight";
            case KeyEvent.KEYCODE_DPAD_LEFT: return "ArrowLeft";
            case KeyEvent.KEYCODE_DPAD_DOWN: return "ArrowDown";
            case KeyEvent.KEYCODE_DPAD_UP: return "ArrowUp";
            case KeyEvent.KEYCODE_ENTER: return "Enter";
            case KeyEvent.KEYCODE_SPACE: return " ";
            default: return null;
        }
    }

    private void emitRemoteKey(String keyName) {
        JSObject data = new JSObject();
        data.put("key", keyName);
        data.put("source", "android-key");
        data.put("timestamp", System.currentTimeMillis());
        notifyListeners("remoteKey", data);
    }

    @PluginMethod
    public void isAvailable(PluginCall call) {
        JSObject ret = new JSObject();
        ret.put("available", true);
        ret.put("supportsVolumeKeys", true);
        ret.put("platform", "android");
        call.resolve(ret);
    }

    @PluginMethod
    public void start(PluginCall call) {
        intercepting = true;
        JSObject ret = new JSObject();
        ret.put("started", true);
        call.resolve(ret);
    }

    @PluginMethod
    public void stop(PluginCall call) {
        intercepting = false;
        JSObject ret = new JSObject();
        ret.put("stopped", true);
        call.resolve(ret);
    }

    @Override
    protected void handleOnDestroy() {
        intercepting = false;
        if (activeInstance == this) {
            activeInstance = null;
        }
        super.handleOnDestroy();
    }
}

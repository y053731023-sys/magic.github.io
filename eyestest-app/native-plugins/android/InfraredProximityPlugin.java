package com.eyetest.magic;

import android.content.Context;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

/**
 * Android 實體紅外線近接感應器 Capacitor 外掛（純 Java 實作，免額外 Kotlin Gradle 設定）
 * 使用 Sensor.TYPE_PROXIMITY，完全不開鏡頭、零綠點、不黑屏，暗室也能精準感應。
 */
@CapacitorPlugin(name = "InfraredProximity")
public class InfraredProximityPlugin extends Plugin implements SensorEventListener {

    private SensorManager sensorManager;
    private Sensor proximitySensor;
    private boolean isMonitoring = false;

    @Override
    public void load() {
        sensorManager = (SensorManager) getContext().getSystemService(Context.SENSOR_SERVICE);
        if (sensorManager != null) {
            proximitySensor = sensorManager.getDefaultSensor(Sensor.TYPE_PROXIMITY);
        }
    }

    @PluginMethod
    public void isAvailable(PluginCall call) {
        JSObject ret = new JSObject();
        ret.put("available", proximitySensor != null);
        ret.put("platform", "android");
        ret.put("maxRange", proximitySensor != null ? (double) proximitySensor.getMaximumRange() : 0.0);
        call.resolve(ret);
    }

    @PluginMethod
    public void start(PluginCall call) {
        JSObject ret = new JSObject();
        if (sensorManager == null || proximitySensor == null) {
            ret.put("started", false);
            ret.put("available", false);
            call.resolve(ret);
            return;
        }

        if (!isMonitoring) {
            sensorManager.registerListener(this, proximitySensor, SensorManager.SENSOR_DELAY_UI);
            isMonitoring = true;
        }

        ret.put("started", true);
        ret.put("available", true);
        call.resolve(ret);
    }

    @PluginMethod
    public void stop(PluginCall call) {
        stopInternal();
        JSObject ret = new JSObject();
        ret.put("stopped", true);
        call.resolve(ret);
    }

    private void stopInternal() {
        if (isMonitoring && sensorManager != null) {
            sensorManager.unregisterListener(this);
            isMonitoring = false;
        }
    }

    @Override
    public void onSensorChanged(SensorEvent event) {
        if (!isMonitoring || event == null || proximitySensor == null || event.values == null || event.values.length == 0) {
            return;
        }
        float distance = event.values[0];
        float maxRange = proximitySensor.getMaximumRange();
        boolean isNear = distance < maxRange && distance < 5.0f;

        JSObject data = new JSObject();
        data.put("near", isNear);
        data.put("distance", (double) distance);
        data.put("timestamp", System.currentTimeMillis());
        notifyListeners("proximityChange", data);
    }

    @Override
    public void onAccuracyChanged(Sensor sensor, int accuracy) {
        // 不需處理
    }

    @Override
    protected void handleOnDestroy() {
        stopInternal();
        super.handleOnDestroy();
    }
}

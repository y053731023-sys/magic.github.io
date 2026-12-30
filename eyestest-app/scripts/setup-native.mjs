import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const appRoot = path.resolve(__dirname, '..');
const repoRoot = path.resolve(appRoot, '..');
const platform = process.argv[2];

if (!['ios', 'android'].includes(platform)) {
    console.error('用法：node scripts/setup-native.mjs <ios|android>');
    process.exit(1);
}

if (platform === 'android') {
    setupAndroid();
} else {
    setupIOS();
}

function setupAndroid() {
    const pkgDir = path.join(appRoot, 'android', 'app', 'src', 'main', 'java', 'com', 'eyetest', 'magic');
    if (!fs.existsSync(pkgDir)) {
        throw new Error(`找不到 Android 目錄：${pkgDir}（請先執行 npx cap add android）`);
    }

    // 1. 複製純 Java 實體紅外線、跨 App 跳轉與藍牙遙控攔截外掛
    for (const file of ['InfraredProximityPlugin.java', 'AppSwitcherPlugin.java', 'BluetoothRemotePlugin.java']) {
        const src = path.join(appRoot, 'native-plugins', 'android', file);
        fs.copyFileSync(src, path.join(pkgDir, file));
    }

    // 2. 更新 MainActivity.java 自動註冊三個外掛並攔截硬體藍牙／音量按鍵
    const mainActivityPath = path.join(pkgDir, 'MainActivity.java');
    const mainActivityCode = `package com.eyetest.magic;

import android.os.Bundle;
import android.view.KeyEvent;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(InfraredProximityPlugin.class);
        registerPlugin(AppSwitcherPlugin.class);
        registerPlugin(BluetoothRemotePlugin.class);
        super.onCreate(savedInstanceState);
    }

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        if (BluetoothRemotePlugin.handleHardwareKeyEvent(event)) {
            return true;
        }
        return super.dispatchKeyEvent(event);
    }
}
`;
    fs.writeFileSync(mainActivityPath, mainActivityCode, 'utf8');

    // 3. 設定 AndroidManifest.xml（直式鎖定、eyetest:// Deep Link、權限）
    const manifestPath = path.join(appRoot, 'android', 'app', 'src', 'main', 'AndroidManifest.xml');
    if (fs.existsSync(manifestPath)) {
        let manifest = fs.readFileSync(manifestPath, 'utf8');
        if (!manifest.includes('android:screenOrientation=')) {
            manifest = manifest.replace(
                '<activity',
                '<activity\n            android:screenOrientation="portrait"'
            );
        }
        if (!manifest.includes('android:scheme="eyetest"')) {
            manifest = manifest.replace(
                '</activity>',
                `            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="eyetest" />
            </intent-filter>
        </activity>`
            );
        }
        if (!manifest.includes('android.permission.CAMERA')) {
            manifest = manifest.replace(
                '</manifest>',
                '    <uses-permission android:name="android.permission.CAMERA" />\n    <uses-permission android:name="android.permission.VIBRATE" />\n</manifest>'
            );
        }
        fs.writeFileSync(manifestPath, manifest, 'utf8');
    }

    // 4. 套用極簡黑白 EyeTest 啟動圖示
    const resDir = path.join(appRoot, 'android', 'app', 'src', 'main', 'res');
    const iconSrc = path.join(repoRoot, 'eyestest-assets', 'icon-512.png');
    if (fs.existsSync(resDir) && fs.existsSync(iconSrc)) {
        for (const entry of fs.readdirSync(resDir)) {
            if (entry.startsWith('mipmap-')) {
                const dir = path.join(resDir, entry);
                for (const name of ['ic_launcher.png', 'ic_launcher_round.png', 'ic_launcher_foreground.png']) {
                    const target = path.join(dir, name);
                    if (fs.existsSync(target)) {
                        fs.copyFileSync(iconSrc, target);
                    }
                }
            }
        }
    }

    console.log('[setup-native] Android 實體紅外線、藍牙遙控攔截、跨 App 跳轉與圖示設定完成！');
}

function setupIOS() {
    const iosAppDir = path.join(appRoot, 'ios', 'App', 'App');
    if (!fs.existsSync(iosAppDir)) {
        throw new Error(`找不到 iOS 目錄：${iosAppDir}（請先執行 npx cap add ios）`);
    }

    // 1. 複製 Swift 雙紅外線、跨 App 跳轉、藍牙遙控、Apple Watch 連動外掛與 BridgeViewController
    const swiftFiles = [
        'InfraredProximityPlugin.swift',
        'AppSwitcherPlugin.swift',
        'BluetoothRemotePlugin.swift',
        'WatchBridgePlugin.swift',
        'EyeTestBridgeViewController.swift'
    ];
    for (const file of swiftFiles) {
        fs.copyFileSync(
            path.join(appRoot, 'native-plugins', 'ios', file),
            path.join(iosAppDir, file)
        );
    }

    // 2. 更新 Main.storyboard 使用 EyeTestBridgeViewController
    const storyboardPath = path.join(iosAppDir, 'Base.lproj', 'Main.storyboard');
    if (fs.existsSync(storyboardPath)) {
        let sb = fs.readFileSync(storyboardPath, 'utf8');
        sb = sb.replace(/customClass="CAPBridgeViewController"/g, 'customClass="EyeTestBridgeViewController"');
        sb = sb.replace(/customModule="Capacitor"/g, 'customModule="App"');
        fs.writeFileSync(storyboardPath, sb, 'utf8');
    }

    // 3. 更新 AppDelegate.swift 轉發 eyetest:// 深度連結給 AppSwitcherPlugin
    const appDelegatePath = path.join(iosAppDir, 'AppDelegate.swift');
    if (fs.existsSync(appDelegatePath)) {
        let ad = fs.readFileSync(appDelegatePath, 'utf8');
        if (!ad.includes('Notification.Name.eyeTestDeepLink')) {
            ad = ad.replace(
                'return ApplicationDelegateProxy.shared.application(app, open: url, options: options)',
                `AppSwitcherPlugin.pendingDeepLinkUrl = url.absoluteString
        NotificationCenter.default.post(name: .eyeTestDeepLink, object: url.absoluteString)
        return ApplicationDelegateProxy.shared.application(app, open: url, options: options)`
            );
            fs.writeFileSync(appDelegatePath, ad, 'utf8');
        }
    }

    // 4. 更新 Info.plist（加入 eyetest:// URL Scheme、LSApplicationQueriesSchemes 與權限說明）
    const plistPath = path.join(iosAppDir, 'Info.plist');
    if (fs.existsSync(plistPath)) {
        let plist = fs.readFileSync(plistPath, 'utf8');
        let extraEntries = '';

        if (!plist.includes('NSCameraUsageDescription')) {
            extraEntries += `\t<key>NSCameraUsageDescription</key>
\t<string>用於 TrueDepth 紅外線測距或前鏡頭光線變化感應，完全在手機本地即時運算，不錄影不上傳。</string>
\t<key>NSMotionUsageDescription</key>
\t<string>用於偵測手機翻蓋與輕晃手勢。</string>
`;
        }

        if (!plist.includes('<string>eyetest</string>')) {
            extraEntries += `\t<key>CFBundleURLTypes</key>
\t<array>
\t\t<dict>
\t\t\t<key>CFBundleURLName</key>
\t\t\t<string>com.eyetest.magic</string>
\t\t\t<key>CFBundleURLSchemes</key>
\t\t\t<array>
\t\t\t\t<string>eyetest</string>
\t\t\t</array>
\t\t</dict>
\t</array>
`;
        }

        if (!plist.includes('LSApplicationQueriesSchemes')) {
            extraEntries += `\t<key>LSApplicationQueriesSchemes</key>
\t<array>
\t\t<string>photos-redirect</string>
\t\t<string>mobilenotes</string>
\t\t<string>shortcuts</string>
\t\t<string>calshow</string>
\t\t<string>maps</string>
\t\t<string>instagram</string>
\t\t<string>line</string>
\t\t<string>eyetest</string>
\t</array>
`;
        }

        if (extraEntries) {
            plist = plist.replace('</dict>\n</plist>', `${extraEntries}</dict>\n</plist>`);
            fs.writeFileSync(plistPath, plist, 'utf8');
        }
    }

    // 5. 注入 5 個 Swift 檔案至 Xcode project.pbxproj（免手動拉檔）
    const pbxPath = path.join(appRoot, 'ios', 'App', 'App.xcodeproj', 'project.pbxproj');
    if (fs.existsSync(pbxPath)) {
        let pbx = fs.readFileSync(pbxPath, 'utf8');
        const entries = [
            {
                name: 'InfraredProximityPlugin.swift',
                fileRefId: 'E7E500010000000000000001',
                buildFileId: 'E7E500020000000000000001'
            },
            {
                name: 'EyeTestBridgeViewController.swift',
                fileRefId: 'E7E500010000000000000002',
                buildFileId: 'E7E500020000000000000002'
            },
            {
                name: 'AppSwitcherPlugin.swift',
                fileRefId: 'E7E500010000000000000003',
                buildFileId: 'E7E500020000000000000003'
            },
            {
                name: 'BluetoothRemotePlugin.swift',
                fileRefId: 'E7E500010000000000000004',
                buildFileId: 'E7E500020000000000000004'
            },
            {
                name: 'WatchBridgePlugin.swift',
                fileRefId: 'E7E500010000000000000005',
                buildFileId: 'E7E500020000000000000005'
            }
        ];

        for (const item of entries) {
            if (pbx.includes(item.name)) continue;
            pbx = pbx.replace(
                '/* End PBXBuildFile section */',
                `\t\t${item.buildFileId} /* ${item.name} in Sources */ = {isa = PBXBuildFile; fileRef = ${item.fileRefId} /* ${item.name} */; };\n/* End PBXBuildFile section */`
            );
            pbx = pbx.replace(
                '/* End PBXFileReference section */',
                `\t\t${item.fileRefId} /* ${item.name} */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = ${item.name}; sourceTree = "<group>"; };\n/* End PBXFileReference section */`
            );
            pbx = pbx.replace(
                /(AppDelegate\.swift \*\/,\s*\n)/,
                `$1\t\t\t\t${item.fileRefId} /* ${item.name} */,\n`
            );
            pbx = pbx.replace(
                /(AppDelegate\.swift in Sources \*\/,\s*\n)/,
                `$1\t\t\t\t${item.buildFileId} /* ${item.name} in Sources */,\n`
            );
        }
        fs.writeFileSync(pbxPath, pbx, 'utf8');
    }

    // 6. 套用 1024x1024 極簡黑白 EyeTest AppIcon
    const iconSrc = path.join(repoRoot, 'eyestest-assets', 'icon-1024.png');
    const iconDst = path.join(iosAppDir, 'Assets.xcassets', 'AppIcon.appiconset', 'AppIcon-512@2x.png');
    if (fs.existsSync(iconSrc) && fs.existsSync(path.dirname(iconDst))) {
        fs.copyFileSync(iconSrc, iconDst);
    }

    console.log('[setup-native] iOS 雙紅外線、藍牙遙控攔截、跨 App 跳轉（eyetest://）與 AppIcon 設定完成！');
}

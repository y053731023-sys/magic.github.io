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

    // 1. 複製純 Java 實體紅外線外掛
    const pluginSrc = path.join(appRoot, 'native-plugins', 'android', 'InfraredProximityPlugin.java');
    fs.copyFileSync(pluginSrc, path.join(pkgDir, 'InfraredProximityPlugin.java'));

    // 2. 更新 MainActivity.java 自動註冊外掛
    const mainActivityPath = path.join(pkgDir, 'MainActivity.java');
    const mainActivityCode = `package com.eyetest.magic;

import android.os.Bundle;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(InfraredProximityPlugin.class);
        super.onCreate(savedInstanceState);
    }
}
`;
    fs.writeFileSync(mainActivityPath, mainActivityCode, 'utf8');

    // 3. 設定 AndroidManifest.xml（鎖定直式顯示＋保留相機權限供備用）
    const manifestPath = path.join(appRoot, 'android', 'app', 'src', 'main', 'AndroidManifest.xml');
    if (fs.existsSync(manifestPath)) {
        let manifest = fs.readFileSync(manifestPath, 'utf8');
        if (!manifest.includes('android:screenOrientation=')) {
            manifest = manifest.replace(
                '<activity',
                '<activity\n            android:screenOrientation="portrait"'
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

    console.log('[setup-native] Android 原生實體紅外線外掛、直式鎖定與圖示設定完成！');
}

function setupIOS() {
    const iosAppDir = path.join(appRoot, 'ios', 'App', 'App');
    if (!fs.existsSync(iosAppDir)) {
        throw new Error(`找不到 iOS 目錄：${iosAppDir}（請先執行 npx cap add ios）`);
    }

    // 1. 複製 Swift 實體紅外線外掛與自訂 BridgeViewController
    const swiftFiles = ['InfraredProximityPlugin.swift', 'EyeTestBridgeViewController.swift'];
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

    // 3. 更新 Info.plist（加入相機說明與直式鎖定）
    const plistPath = path.join(iosAppDir, 'Info.plist');
    if (fs.existsSync(plistPath)) {
        let plist = fs.readFileSync(plistPath, 'utf8');
        if (!plist.includes('NSCameraUsageDescription')) {
            plist = plist.replace(
                '</dict>\n</plist>',
                '\t<key>NSCameraUsageDescription</key>\n\t<string>選用功能：僅用於前鏡頭光線變化偵測，不錄影不上傳。</string>\n\t<key>NSMotionUsageDescription</key>\n\t<string>選用功能：用於偵測手機翻蓋與輕晃手勢。</string>\n</dict>\n</plist>'
            );
        }
        fs.writeFileSync(plistPath, plist, 'utf8');
    }

    // 4. 注入 Swift 檔案至 Xcode project.pbxproj（免手動拉檔）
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

    // 5. 套用 1024x1024 極簡黑白 EyeTest AppIcon
    const iconSrc = path.join(repoRoot, 'eyestest-assets', 'icon-1024.png');
    const iconDst = path.join(iosAppDir, 'Assets.xcassets', 'AppIcon.appiconset', 'AppIcon-512@2x.png');
    if (fs.existsSync(iconSrc) && fs.existsSync(path.dirname(iconDst))) {
        fs.copyFileSync(iconSrc, iconDst);
    }

    console.log('[setup-native] iOS 原生實體紅外線外掛、BridgeViewController 與 AppIcon 設定完成！');
}

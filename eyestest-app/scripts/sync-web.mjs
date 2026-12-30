import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const appRoot = path.resolve(__dirname, '..');
const repoRoot = path.resolve(appRoot, '..');
const wwwDir = path.join(appRoot, 'www');

fs.rmSync(wwwDir, { recursive: true, force: true });
fs.mkdirSync(path.join(wwwDir, 'eyestest-assets'), { recursive: true });

// 單一原始碼：直接同步倉庫根目錄最新的 eyestest.html 為 www/index.html
const srcHtml = path.join(repoRoot, 'eyestest.html');
if (!fs.existsSync(srcHtml)) {
    throw new Error(`找不到來源檔案：${srcHtml}`);
}
fs.copyFileSync(srcHtml, path.join(wwwDir, 'index.html'));

// 同步極簡黑白圖示資源
const srcAssets = path.join(repoRoot, 'eyestest-assets');
if (fs.existsSync(srcAssets)) {
    for (const file of fs.readdirSync(srcAssets)) {
        fs.copyFileSync(path.join(srcAssets, file), path.join(wwwDir, 'eyestest-assets', file));
    }
}

console.log('[sync-web] 已同步 eyestest.html 與圖示至 eyestest-app/www/');

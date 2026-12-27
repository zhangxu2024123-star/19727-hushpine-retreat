# 19727 Environment / 复现

- Windows11, Flutter **3.35.5 stable** at `D:\dev\flutter_windows_3.35.5-stable\flutter`, Dart **3.9.2**。离线 pub 缓存 `C:\Users\Zhangxu\AppData\Local\Pub\Cache` hosted pub.flutter-io.cn（本工程仅Flutter SDK/flutter_test等缓存依赖，无第三方业务包）。 
- 在候选目录（initial/solution/workspace/variants/...）：
```powershell
$env:FLUTTER_ROOT='D:\dev\flutter_windows_3.35.5-stable\flutter'
$env:PUB_CACHE="$env:LOCALAPPDATA\Pub\Cache"
& "$env:FLUTTER_ROOT\bin\cache\dart-sdk\bin\dart.exe" pub get --offline
& "$env:FLUTTER_ROOT\bin\flutter.bat" analyze --no-pub
& "$env:FLUTTER_ROOT\bin\flutter.bat" test --no-pub
```
- 独立验收（见 verifier/README? 参见verify help）：`python verifier/verify.py --candidate solution/workspace --label reference`；初始`--candidate initial --label initial`；Alternative `--candidate variants/alternative/workspace --label alternative`。验证脚本默认DEFAULT_FLUTTER_ROOT同上；临时scratch可`--workdir`。 
- 报告：`verifier/reports/{initial,reference,alternative}.json`；每label原始日志 `verifier/reports/logs/<label>/01_pub_get.log...04_ui.log` 等。最终 reference/alternative PASS100.0，initial FAIL21.0。由于原独立测试两处明显笔误，已修测试并重跑 reference/alternative（同一实现/测试，结果40/40），详见CHANGES。 
- 渲染：`renders/reference/*.png`（真实Flutter widget render probe输出；清单见目录）；未运行真实Android手机/模拟器；Flutter test engine为真实执行但非真机。 
- `_probe`/`_tools`/logs仅制作探测/原始证据；交付zip排除build/.dart_tool及非必要探针大cache（保留真实logs/renders/verifier）。

# 19727 · Hushpine Cat Retreat — Flutter 3.35.5 需求变更 · 中等 · 完整 B5 题包

原创虚构 **Hushpine Cat Retreat**（猫咪寄养移动端柜台，离线优先，本地JSON文档持久化）。v1.4 已实现单人房/单人猫预约、看板、账单、护理项、取消、旧数据；新需求迭代新增“登记结伴猫同住（bonded duo）”：伴侣固定 **$24/晚**、仅主猫房费在长住阈值享折扣、护理服务按猫计、双猫同时占用/冲突/取消释两猫、不同双猫名单、报价/持久化/详情、v1→v2 JSON迁移保留旧预订冻结合同金额和旧读数。 
- `initial/`：真实可运行Flutter工程 v1.4旧功能完整，但未实现/部分错误新需求；`solution/workspace/`完整参考解；`solution/reference.patch`。
- `verifier/verify.py`：独立 verifier，真实Flutter test engine运行逻辑+UI+冻结旧回归（不读/import候选内部实现；用公开API/Keys）；`verifier/tests/{verifier_suite_test.dart,verifier_ui_test.dart,verifier_legacy_frozen_test.dart}`。`verifier/reports/`原始JSON+日志。
- `variants/alternative/workspace/`：不同正确实现（money格式化用StringBuffer/整数绝对值重写）真实重复通过；`renders/reference/`真实Flutter渲染PNG；`logs/`原始pubget/analyze/test/render日志。
- PROBLEM/ENVIRONMENT/RIGHTS/CHANGES/HANDOFF/PLAYTEST_RUBRIC/SHA256SUMS。

**最终真实验证**：`initial` **FAIL 21.0/100，acceptance 0/20，新回归0/6，旧基线14/14通过**（旧功能在但新需求未实现）；`solution/workspace` **PASS 100.0/100**（acceptance20/20，new regression6/6，legacy regression14/14，真实 graded tests 40/40）；`variants/alternative` **PASS 100.0/100**。独立engine真实执行。测试修正轨迹：原独立UI测试A18误写`$772.80`、误判合法单数“1 night”，经对原legacy receipt与UI核对改为`$779.80`并保留合法的1 night（只禁止“1 nights”）；重跑reference/alternative均40/40 100。修正只针对明显测试预期笔误，不改候选实现/不软化规格；实现与旧冻结金额原证据见报告。 
**局限**：Flutter flutter_tester真实引擎逻辑/widget，非真实Android/iOS真机或APK验证；没有真人评分/外部模型；原创脱敏虚构，无真实凭证/隐私；B5 verifier代码与候选实现独立但由同批AI产出，非人类审计。

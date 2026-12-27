# 19727 设计/验证/修正轨迹（真实）

1. 设计原创 Hushpine Cat Retreat v1.4 baseline：Dart/Flutter记账、定价、房型berth、护理、comp、状态 persistence、看板/列表/详情/取消；旧 seed 与原冻结预订。新需求多轮口径最终：companion固定$24/晚、仅主猫≥5晚9折、护理按猫、双猫占用/冲突/取消释放、JSON v1→v2迁移保留旧金额、UI只显示合法伴侣/切换单人房清companion/收据正确。 
2. initial v1.4故意未实现新需求（公开baseline测试通过）；solution完整实现新模型/定价/迁移/UI；独立verifier由三suite逻辑/真实widgetUI/冻结旧回归组成。 
3. Real run第一次reference为96.5/FAIL仅1项UI A18：独立测试误写`$772.80`期望/`find.textContaining('1 night'), findsNothing`与合法冻结数据779.80/HP-1003一晚标签冲突；核对legacy doc totalCents77980与UI显示后，仅纠正独立测试预期：`$779.80`和只禁止“1 nights”，不改候选实现/不降低其他断言。重跑reference **100.0/100 PASS，40/40 graded tests**。Alternative用不同正确money格式化实现重跑 **100.0/100 PASS**。initial保持旧数据/旧功能但新需求未实现：FAIL21.0/100，acceptance0/20、new regression0/6、legacy14/14。 
4. 之前中间记录可能显示96.5，是已知笔误阶段；最终以重跑reports/reference.json&alternative.json为准。所有报告由真实flutter test engine生成，不编造。

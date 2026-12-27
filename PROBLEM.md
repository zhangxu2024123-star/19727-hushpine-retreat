# Hushpine Cat Retreat v2.0 — Flutter 需求变更与兼容迁移（中等）

## 变更需求
v1.4 baseline（`initial/README.md`读旧契约）：one cat, one suite, date range, optional care services per night, comp trial，看板/列表/详情、取消、JSON文档持久化。旧预订 HP-1000..HP-1004 等合同金额已冻结，不允许按新价格重算历史订单。
新需求（多轮反馈最终口径）：
1. 预约可以登记一只 **companion cat（结伴猫）**，与primary同住；不是所有猫都可结伴/房型：按原设计只有符合条件有双猫容量房型（至少2个berth的mossLoft/cedarDen等，pineNook单人房不可）且bonded合法组合；不合法/已有冲突应拒绝且UI提示原因。 
2. **价格**：伴侣同住固定 **$24.00/晚**（不参与折扣、不能因长住减）；仅主猫房费按新规则：**连续≥5晚** 主猫房费9折（10%折扣），更短原价；护理服务护理费按每只猫计，按各自选/配置项数量；comp trial/wroteOff保持原语义；所有金额 integer cents（分）避免浮点。PriceBreakdown需包含 nights/lodging/ companion/ care/discount/total/guestCount 与旧JSON兼容读取。
3. **可用性/结算**：同房双猫占用该房所有berth；任何重叠/冲突按半开日期等baseline规则处理；取消/移除时释放两猫；同一猫不能同时出现在两段冲突住宿；双猫取消后看板/可用房数刷新正确。 
4. **v1→v2 JSON迁移**：旧预订文档没有companion字段/新breakdown字段，读取必须兼容；旧订单的冻结 price/totalCents/折扣/护理/主猫记录逐字段保持原值（如HP-1002为77980=$779.80、HP-1000=70800=$708.00、HP-1003=10400=$104.00、HP-1004=0 comp，被取消HP-1001不在看板），不得按新duo/阈值重报价；迁移后仍可展示旧详情/取消旧单；新数据保存新schema v2并可重开恢复。 
5. **UI**：手机柜台界面（Flutter widgets）能选主要猫、房型、日期、护理、伴侣合格列表；不合格/单人房不显示伴侣；切换到单人房自动丢弃伴侣并报价回到单人；修改选择/报价预览即时更新；重复提交同bonded阻挡且有可见说明；新建双猫收据/详情/持久化全部显示两猫、伴侣费/折扣/总额；长住双猫明细分项正确；无溢出（在契约phone尺寸）与无异常。
保留旧v1.4功能、种子、数据格式/公开API/Keys，不删旧测试/不做硬编码针对测试输入。 

## 验收标准（对应原单B5五条）
1. 完整：本PROBLEM、initial Flutter可运行旧工程、solution完整参考、verifier。 
2. 环境：Flutter3.35.5/Dart3.9.2离线pub缓存可独立复现；逻辑、真实Widget UI、冻结旧回归三类测试真实执行。 
3. verifier：20 acceptance units（逻辑N01-N10 + UI A11-A20） + 6 new regression units R01-R05/R08 + 14 legacy frozen L01-L14；真实读公开API/真实Widget Keys，不阅读私有实现；任何默认/不完整错误失败。 
4. 不完整/回归：initial FAIL21.0/100（acceptance0/20、new regression0/6、旧14/14通过）；reference PASS100.0/100（20/20、6/6、14/14）；alternative不同正确实现 PASS100.0/100。初始版已经真实证明不完整，不存在只改UI/忽略旧功能通过。 
5. RIGHTS原创/授权/合规，无真实数据/凭证；依赖许可保留。 

## 独立verifier运行
`python verifier/verify.py --candidate solution/workspace --label reference`（从`b2_20261228/19727`运行，Windows本地Flutter缓存在默认路径，可用`--workdir`换scratch）；其它候选同理。verifier复制候选scratch、恢复它控制的legacy frozen test与自身tests、离线pubget、`flutter test --no-pub --machine`运行三suite；只有预期IDs全通过且退出0才PASS；报告原始JSON。

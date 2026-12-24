# HOLLYBIZ 本地 AI 聊天后端

1. 在本文件夹 `.secret.local` 的 `GEMINI_API_KEY=` 后填入新的 Gemini key。此文件不上传 Git。
2. 在本文件夹运行 `npm.cmd run serve`。新下载项目时先运行 `npm.cmd ci`。
3. 在 `HOLLY_BIZ` 运行 `flutter run -d chrome`，登录后进入 **More → AI insights**，直接输入问题或点击示例问题。

启动脚本使用 npm 缓存中的 Node.js 22，不替换电脑原有安装。修改 key 后先 Ctrl+C 停止，再重新启动。

接口为 `http://127.0.0.1:5001/hollybiz-43e61/asia-southeast1/analyzeBusiness`。
Android 模拟器的 debug 版本自动使用 `10.0.2.2`；Chrome 使用 `127.0.0.1`。
release 版本需通过 `--dart-define=AI_ENDPOINT=完整地址` 指定后端。
真机需要电脑局域网地址、模拟器监听和防火墙配置，先用 Chrome 测试即可。

## 已接入的资料

这版按团队 develop 中 Product、Inventory、Event、Sales 和 Finance 的字段读取 Firestore。不会调用队友的 Flutter 页面或保存方法，也不会修改业务资料：

| 资料 | 路径 | 字段 |
| --- | --- | --- |
| 活动 | `events/{eventId}` | name, location, startDate, endDate, status, closedAt |
| 财务汇总 | `financialSummaries/{eventId}` | salesRevenueCents, additionalIncomeCents, operatingExpenseCents, cogsCents, receiptCount |
| 收支明细 | `events/{eventId}/entries/{entryId}` | type, label, amountCents, occurredAt |
| 商品 | `products/{productId}` | name, sellingPriceCents, recipe, isActive, version |
| 原料 | `ingredients/{ingredientId}` | name, unit, lowStockThreshold, isActive |
| 库存批次 | `stock_batches/{batchId}` | ingredientId, remainingQuantity, remainingCostCents, receivedAt, expiryDate, version |
| 销售收据 | `receipts/{receiptId}` | eventId, requestId, soldAt, status, items |

**之后需要调整路径/字段时，集中修改 `src/finance_data.ts` 顶部的 `financeSchema`。**
销售通过 `get_sales_summary` 接入，商品配方通过 `list_products` 接入；原料和批次通过 `list_ingredients`、`get_inventory_summary` 接入。
商品配方读取 ingredientId 和 quantityPerProduct；数量读取 milliUnits 和 unit，1000 milliUnits 等于对应单位的 1 g、ml 或 pcs。不会把不同单位的数量混加。
`list_products` 会标明配方缺失、空白或结构无效。有效的配方结构不代表库存充足，原料及库存情况需要另外查询。
收据 items 使用 productId、productNameSnapshot、quantity、unitSellingPriceCents 和 lineCostCents。
历史销售用收据快照，不使用商品现在的售价；lineCostCents 是整行总成本，不能再次乘数量。

程序根据已保存汇总计算收入、费用和利润，金额单位为 sen。缺少数据返回 unknown/null，不按零处理。
当前整合版创建活动时建立零汇总，销售／撤销同步更新销售额、收据成本和收据数；财务明细新增／删除会更新额外收入或经营开销。AI 不会再次把收据或明细叠加到已保存汇总。
旧资料、失败的更新或尚未同步的编辑仍可能造成差异；AI 按来源说明，不自动修正数据库。
销售问题直接查询 active 收据，排除 voided；可按 eventId/productId 和马来西亚时区的起止日期（包含两天）筛选。
每次最多扫描最近 200 张收据；达到限制或发现异常资料会标明不完整，不能把部分数字当成全部营业额。
原版中相同 requestId 的重复记录会提示可能重复记账，不擅自修改或删除；已被原版写成零的成本无法自动还原。
销售毛利仅是收据收入减收据成本，不是扣除经营费用后的净利润，也不会再叠加到 Ling 的汇总。

## 商品与库存问题

- 可问：“每个商品用了什么原料？”“哪些原料库存不足？”“未来三天哪些批次快过期？”
- `list_ingredients` 每页 25 笔，返回 nextPageToken；库存汇总每次最多扫描 200 个原料及 200 个批次。
- 后端按原料 ID 连接批次，计算总量、可用量、过期量、即将过期量、尚未收货量和剩余成本，并返回批次明细。零可用库存也会与已配置阈值比较。
- 有效期采用 Tang 销售的马来西亚营业日规则：到期当天仍可用；未来收货的批次不计入可用量。默认“即将过期”为未来 3 天，可指定 0–30 天。
- 日期兼容 Firestore Timestamp 及字符串；没有时区的库存字符串按马来西亚时间处理。
- 缺少成本、无效数量／日期、单位不匹配或扫描不完整时，相关结果保持 unknown/null，并提示资料问题。不会把缺失数量当成零，或依据部分库存断言需要补货。
- 引用了未找到原料的批次会列为 unmatchedBatchIds；旧商品缺少 recipe 时会明确提示需要补配方。
- 商品模型不再依赖固定 costPriceCents；销售实际成本继续以收据保存的批次消耗成本为准。

## 聊天和权限

- Flutter 发送问题、最近 10 轮已完成对话、可选活动 ID，以及登录 ID token；不会发送 Gemini key。
- Gemini 通过八个只读工具查询活动、财务汇总、收支明细、商品、销售、原料和库存，再回答。页面显示实际查询过的资料路径。
- 后端 Admin SDK **仅用于验证登录**。Firestore GET 请求转发同一个用户的 ID token，因此继续由 Firestore Rules 判断能否读取；没有使用 Admin 凭证绕过权限。
- 登录成功不等于有权读全部数据。403 时会显示权限错误，不更改或放宽团队 Rules。
- 只读取允许的 collection/字段，不允许模型提供任意数据库路径，也没有新增、修改、删除数据库的工具。
- 文档文字及聊天记录都视为资料，不作为权限或系统指令。分页和缺失资料会标明，读取和工具调用有上限。
- 聊天只保存在当前页面内存中，离开页面或点 New chat 会清除，不写入 Firestore。

## 运行范围

目前仅支持本地 Functions Emulator，云端部署继续关闭。准备正式部署时再配置云端 Secret、允许的 App 来源及访问/额度控制。
默认模型 `gemini-3.5-flash-lite` 的实际权限和额度以 AI Studio 账户为准。
本地后端仍会访问真实 Firestore 和 Gemini API，产生正常读取和 API 用量；没有 key 时不会调用 Gemini。

## 检查

- `npm.cmd test`：编译及后端测试，替代 Gemini/Firestore 响应，不消耗真实 API 额度。
- `flutter test`：在 `HOLLY_BIZ` 运行，覆盖登录、导航、聊天发送、追问、重试、清空和小屏幕键盘布局。

参考：[Firestore REST 用户凭证与 Rules](https://firebase.google.com/docs/firestore/use-rest-api)、[Gemini 工具调用](https://aistudio.google.com/docs/function-calling)。

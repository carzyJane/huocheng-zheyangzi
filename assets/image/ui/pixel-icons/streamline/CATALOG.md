# Streamline Pixel Icon Catalog

资源路径前缀：`image/ui/pixel-icons/streamline/`

共 60 张原始图标，均为 32×32 RGBA 透明 PNG。当前只入库，不直接修改现有界面。

## 项目补充生成图标

以下图标依据本库风格生成并经过颜色、透明度和像素边缘归一化，存放于相邻目录：
`image/ui/pixel-icons/generated/`

| 文件 | 用途 |
|---|---|
| `gym.png` | 普通商业健身房，建筑与哑铃标识 |
| `strength-gym.png` | 力量馆，负重杠铃 |
| `climbing-gym.png` | 攀岩馆，岩壁与攀爬者 |
| `swimming-pool.png` | 游泳池，泳池扶梯与水波 |
| `tennis-court.png` | 网球场，球拍与网球 |
| `strength.png` | 力量身体印象，弯曲手臂 |
| `body-type.png` | 体型身体印象，中性躯干轮廓 |

## 第一批：适合直接替换现有占位符

状态：已接入首轮界面。统一路径由 `scripts/data/PixelIconData.lua` 管理，组件由
`scripts/ui/PixelIcon.lua` 提供。

| 图标文件 | 建议位置 | 当前占位 |
|---|---|---|
| `Health-Monitor-Heart-Beat--Streamline-Pixel.png` | 地点页“本月健康现场”标题、健康状态 | `╱╲╱` / 文字 |
| `Health-Drug-Medicine-Bag-Aid-1--Streamline-Pixel.png` | 医院、康复室、身体异常检查 | `＋` |
| `Hand-Like--Streamline-Pixel.png` | 按摩店、缓解疲劳 | `≈` |
| `Food-Drink-Pizza--Streamline-Pixel.png` | 路边摊 | `≡` |
| `Building-Real-Eastate-House-2--Streamline-Pixel.png` | 住处、恢复地点 | 纯文字 |
| `Transportation-Bicycle--Streamline-Pixel.png` | 骑行道 | `◇` |
| `Ecology-Tree--Streamline-Pixel.png` | 公园、徒步路线、户外训练 | `⌃` / `┼` |
| `Interface-Essential-Flash--Streamline-Pixel.png` | 精力、状态良好、氮泵 | 文字符号 |
| `Health-Brain-2--Streamline-Pixel.png` | 压力、精神负荷 | 文字符号 |
| `User-Sleep--Streamline-Pixel.png` | 睡眠、补觉、恢复不足 | 文字符号 |
| `Interface-Essential-Heart-Favorite--Streamline-Pixel.png` | 健康、身体印象 | `◆` 等抽象符号 |
| `Entertainment-Events-Hobbies-Board-Game-Dice--Streamline-Pixel.png` | “不想填，完全随机”、随机事件 | 文字按钮 |
| `Business-Prodect-Diamond--Streamline-Pixel.png` | 稀有天赋入口与稀有度 | 纯文字 |
| `Interface-Essential-Calendar-Appointment--Streamline-Pixel.png` | 本月、年度计划、人生记录 | 纯文字 |
| `Interface-Essential-Alert-Circle-1--Streamline-Pixel.png` | 未处理地点、身体警告 | `!` / 旧提示图标 |

## 第二批：适合事件、NPC 和结算

状态：已接入第二轮界面。事件卡会根据事件编号与正文自动选择图标；人物关系、最近观察、
共同记录、人生记录与结算标题使用对应图标。尚无当前事件数据的图标已保留在统一路径表中，
后续新增事件无需再次处理资源路径。

| 图标文件 | 建议用途 |
|---|---|
| `Interface-Essential-Key-1--Streamline-Pixel.png` | 林稳“备用钥匙”、最终关系事件 |
| `Photography-Camera-1--Streamline-Pixel.png` | “别拍我”、拍照事件、唐薄相关事件 |
| `Photography-Light-Mode-Flash-On--Streamline-Pixel.png` | 偷拍、闪光灯、社交展示倾向 |
| `Logo-Social-Media-Youtube-Circle--Streamline-Pixel.png` | 健身博主、视频事件 |
| `Social-Rewards-Certified-Ribbon--Streamline-Pixel.png` | 比赛纪录、奖牌、已解锁成就 |
| `School-Science-Graduation-Cap--Streamline-Pixel.png` | 学生身份、科研与毕业事件 |
| `Computers-Devices-Electronics-Memory--Streamline-Pixel.png` | 程序员、技术岗、“肌肉有本地缓存” |
| `Coding-Apps-Websites-Live-Status--Streamline-Pixel.png` | 平台劳动、在线状态、系统运行 |
| `Email-Envelope-Close--Streamline-Pixel.png` | 消息、通知、NPC 邀请 |
| `Vintage-Phone--Streamline-Pixel.png` | 家庭电话、临时工作、关系事件 |
| `Hand-Love--Streamline-Pixel.png` | 人物关系、照护责任、共同经历 |
| `Interface-Essential-Hierarchy-1--Streamline-Pixel.png` | NPC 关系层级、职业分支 |
| `Interface-Essential-Link-Broken-1--Streamline-Pixel.png` | 失联、关系破裂、永久离开 |
| `Entertainment-Events-Hobbies-Horror-Ghost--Streamline-Pixel.png` | NPC 长期未出现、档案中的“已失联” |
| `Interface-Essential-Clock--Streamline-Pixel.png` | 最近见面、剩余月份、事件顺延 |
| `Interface-Essential-Clip-2--Streamline-Pixel.png` | 人生记录、共同经历、档案附件 |

## 游戏结束与危险状态

| 图标文件 | 建议用途 |
|---|---|
| `Interface-Essential-Skull-2--Streamline-Pixel.png` | 游戏结束主警告 |
| `Health-Health-Dead--Streamline-Pixel.png` | 健康归零、运行终止 |
| `Internet-Network-Cloud-Error--Streamline-Pixel.png` | “人生运行终止报告”、系统失联 |
| `Health-Virus--Streamline-Pixel.png` | 生病、急性透支 |
| `Interface-Essential-Loading-50-Percent-1--Streamline-Pixel.png` | 恢复进度、康复中 |
| `Interface-Essential-Alert-Circle-2--Streamline-Pixel.png` | 次级警告，避免与主要未处理提示混用 |

## 身份与生活背景

| 图标文件 | 建议用途 |
|---|---|
| `User-Gender-Female--Streamline-Pixel.png` | 女性选项 |
| `User-Gender-Male--Streamline-Pixel.png` | 男性选项 |
| `User-Gender-Female-Male--Streamline-Pixel.png` | 其他 / 不限定性别选项 |
| `Pet-Animals-Dog--Streamline-Pixel.png` | 有宠物标签 |
| `Pet-Animals-Bear--Streamline-Pixel.png` | 宠物或玩偶类随机事件 |
| `Pet-Animals-Pig--Streamline-Pixel.png` | 饮食、体脂或荒诞事件，谨慎用于人物评价 |
| `Pet-Animals-Buffalo--Streamline-Pixel.png` | 力量型 NPC 或极限训练事件 |
| `Building-Real-Eastate-House-2--Streamline-Pixel.png` | 居住状态、住处 |

## 食物、消费和娱乐事件

| 图标文件 | 建议用途 |
|---|---|
| `Food-Drink-Desert-Cotton-Candy--Streamline-Pixel.png` | 高糖随机事件、路边摊商品 |
| `Food-Drink-Desert-Icecream--Streamline-Pixel.png` | 即时快乐、压力缓解 |
| `Food-Drink-Pizza--Streamline-Pixel.png` | 路边摊主入口 |
| `Music-Album-Cd-Disk-Playlist--Streamline-Pixel.png` | 训练歌单、音乐事件 |
| `Music-Disk-Cd-1--Streamline-Pixel.png` | 怀旧或健身房音乐事件 |
| `Music-Notes-Music-1--Streamline-Pixel.png` | 音乐状态标签 |
| `Music-Notes-Music-2--Streamline-Pixel.png` | 音乐事件变体 |
| `Computers-Devices-Electronics-Television-Vintage--Streamline-Pixel.png` | 躺着刷视频、住处娱乐 |
| `Entertainment-Events-Hobbies-Glasses-3d--Streamline-Pixel.png` | 电影、逃避现实事件 |

## 数据、成长和系统类

| 图标文件 | 建议用途 |
|---|---|
| `Ecology-Wood-Plant-Grow--Streamline-Pixel.png` | 训练成长、身体变化 |
| `Interface-Essential-Light-Bulb--Streamline-Pixel.png` | 新发现、事件提示、资料揭露 |
| `Interface-Essential-Pie-Chart-Poll-Report-1--Streamline-Pixel.png` | 身体数据、年度总结 |
| `Interface-Essential-Pie-Chart-Poll-Report-2--Streamline-Pixel.png` | 另一种数据摘要，不要与前者同时出现 |
| `Design-Crop-Edit-Picture--Streamline-Pixel.png` | 调整档案、编辑生活背景 |
| `Internet-Network-Computer-Download--Streamline-Pixel.png` | 载入存档、下载报告 |
| `Interface-Essential-Paginate-Filter-Heart--Streamline-Pixel.png` | 健康事件筛选、身体记录 |

## 暂缓替换

- `Entertainment-Events-Hobbies-Glasses-3d--Streamline-Pixel.png`、唱片与音乐图标目前没有稳定的常驻入口，优先用于随机事件。
- `Pet-Animals-Pig--Streamline-Pixel.png` 容易产生羞辱感，不建议直接代表体脂或玩家体型。
- 两个饼图、两个警告圆圈语义相近，同一页面只选择一种，避免图标系统再次失去层级。
- 当前训练地点中没有适合“健身房、力量馆、攀岩馆、泳池、网球场”的直接图标，不建议为了消灭字符占位而强行错配。

## 接入规范

1. 在 Lua 中使用资源路径时不要包含 `assets/`，例如：
   `image/ui/pixel-icons/streamline/Health-Monitor-Heart-Beat--Streamline-Pixel.png`。
2. 建议显示尺寸为 16、20、24 或 32 逻辑像素，保持整数倍缩放。
3. 使用 `backgroundFit = "contain"`，不要拉伸为非正方形。
4. 图标原色已经接近项目深绿色；先原色使用，不统一叠加高饱和染色。
5. 紧凑标签仍可保留文字，不要让每个 8px 标签都塞入一张 32px 图标。

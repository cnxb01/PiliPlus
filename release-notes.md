## 本次更新日志

- 构建时间：2026-12-31 22:19:32 北京时间
- 上游基线：b730398

### 上游更新
共 59 个上游提交：

- b73039838 fix(rcmd): show retry when the initial feed request fails (#3923)
- 40e53baf0 fix(msg): allow loading more received likes after refreshing the last page (#3924)
- db2229880 fix passing isPipMode
- 87bdad952 fix #3836
- b8636b985 fix(player): configure Range for Akamai url (#3733)
- 3cbf937a7 fix: try-catch loading (#3888)
- 214d29025 fix(live): remove the selected block rule instead of using a stale index (#3920)
- cb8030021 fix(audio): clear media session when last page is disposed (#3918)
- 5a23b0995 fix desktop header gesture
- 6b4f60a77 fix confirm refresh token
- 2a7c04457 set semantics textDirection
- 4e4db7ce0 fix #3909
- 548a28421 correct coin thunder position
- 97b540936 fix tab bar semantics
- 4c6d9e59e restore live fans panel btn
- 0e05082f7 fix(player): sync toolbar animation with shared controls state (#3917)
- d5e0340b9 fix(cdn): match UPOS mirror URLs with explicit port (#3914)
- 948adfe5b upgrade deps
- d36f9c27b fix(dynamics): reuse the like icon color when status is missing (#3891)
- 55ddd6e86 allow dragging window when hiding title bar
- b83788557 migrate player tabbar
- 1a302c67f adjust player gesture threshold
- 007f285d2 fix dyn-common cover
- 8783e7b90 fix(wbi): prevent using stale WBI key (#3889)
- 4c1647462 fix(ios): default to PingFang SC with native CJK fallbacks to fix iOS scroll jank (#3886)
- 4ed799131 add fontweight test
- 68fbba7c9 align `FontWeight.bold` with appFontWeight
- c92f5d640 fix(desktop,linux): fix exitDesktopPip bounds order, PagePanel hasClients, and detached xdg-open (#3879)
- 69b784969 refa player bar
- e2b82e374 update danmaku icons
- e494ec5f4 jump to list top on reload
- 5b6c72cd1 mark history progress stale on push
- 23e104b11 fix(dynamics): stop paginating when offset does not advance (#3828)
- 55acfd456 fix: do not cache failed WBI key fetch for the whole day (#3826)
- eb323b1a3 fix(player): null check for video controller (#3875)
- bf51b9e63 more image thumbnail test
- abca2a130 fix(download): restart from scratch when server ignores Range header (#3827)
- 3360d4051 fix(login): keep keyboard open while entering phone number (#3869)
- 02bb3a727 test(accounts): initialize isolated settings and BUVID for deletion tests (#3822)
- 0295ef0aa fix #3868
- 7ffac2fb0 pass episode dimension to video page
- efea12f90 update csrf on refresh token
- 86649e8a9 fix update im ack
- 4191044e0 handle live emote permission
- 5ce265e9d upgrade deps
- ec16fc06f fix(pgc): copy share url without playtime (#3862)
- 114d57e78 remove unused dyn layout
- 1d695fe1a fix #3831
- 67581fc0c fix dyn author gesture
- 34bb65cee feat(search): remove pubtime constraints (#3860)

（其余 9 个提交略）

### 本 fork 自带功能
- 空降助手：启动及每 6 小时拉取服务器列表，仅从可读写节点中优选最低延迟服务器（保证片段提交可用），支持手动刷新与手动地址兜底
- 合集自动连播反向：播放设置新增开关，开启后合集播完跳上一个（顺序播放、列表循环、自动连播均生效）
- 充电内容过滤：设置中可分别开启隐藏充电专属视频（推荐/热门/相关/搜索/UP主投稿）与隐藏充电专属动态（仅充电可见、充电专属视频、UPower 专属动态）
- 选集标题搜索：选集工具栏定位按钮右侧新增搜索框，输入关键词确认后原列表直接替换为命中集数（无弹窗），点击命中项即恢复原列表并定位到该集；分P、合集、剧集均支持

### 构建说明
- 仅编译 Android arm64-v8a，使用固定签名；其余平台已跳过

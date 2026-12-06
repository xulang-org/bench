# 领域扩充应用基准套件（Batch J：生信 / 索引 / 网络路由 / 纠删码 / UI 布局 / 文档解析 / 博弈搜索）

本组 8 项基准覆盖生物信息学、基因组索引、空间数据库、网络路由器查表、分布式纠删码、浏览器布局引擎、文档标记解析与棋类对抗搜索，全部基于精确 64 位整数或定点数（Q8）算术，确保跨语言（Xu / Go / C / Rust / Swift）逐比特输出一致。

| 负载 | 分类 | 计算特征 | 主源 | 对照语言 |
| --- | --- | --- | --- | --- |
| `smith_waterman` | `algo` | Gotoh 仿射空位 Smith-Waterman DNA 局部比对（120 对 × 256 bp） | [`smith_waterman.xu`](../smith_waterman.xu) | Go / C / Rust / Swift |
| `bwt_fm_index` | `algo` | BWT 倍增后缀数组 + 采样 Occ/C 表 FM-Index 40,000 次后向检索 | [`bwt_fm_index.xu`](../bwt_fm_index.xu) | Go / C / Rust / Swift |
| `rtree_geospatial` | `storage` | 二维 R-Tree 空间索引（10,000 框插入 + 6,000 窗口 + 3,000 Top-4 kNN） | [`rtree_geospatial.xu`](../rtree_geospatial.xu) | Go / C / Rust / Swift |
| `ip_radix_lpm` | `systems` | IPv4 CIDR 二叉基数树最长前缀匹配（16,384 前缀 + 400k 查找 + 4k 更新） | [`ip_radix_lpm.xu`](../ip_radix_lpm.xu) | Go / C / Rust / Swift |
| `reed_solomon_gf256` | `systems` | `RS(14,10)` $GF(2^8)$ Cauchy 编码、高斯消元求逆与 4 路容错重建 | [`reed_solomon_gf256.xu`](../reed_solomon_gf256.xu) | Go / C / Rust / Swift |
| `flexbox_layout` | `graphics` | Q8 定点 CSS Flexbox 两阶段布局引擎（1,024 节点 × 480 帧） | [`flexbox_layout.xu`](../flexbox_layout.xu) | Go / C / Rust / Swift |
| `markdown_render` | `string` | CommonMark 子集块级/行内解析与 HTML 转义渲染（32 KiB × 40 轮） | [`markdown_render.xu`](../markdown_render.xu) | Go / C / Rust / Swift |
| `chess_alphabeta` | `algo` | Alpha-Beta 剪枝（深度 4）+ 静态搜索 + Zobrist 16K 置换表（6 局） | [`chess_alphabeta.xu`](../chess_alphabeta.xu) | Go / C / Rust / Swift |

# 仿真、后量子密码、共识与并发引擎套件（Batch K：8 题）

本组 8 项基准涵盖离散事件网络仿真、LBM 流体动力学、金融期权定价、NIST ML-KEM 后量子多项式 NTT、社交/内容推荐关联索引、Raft 分布式共识协议，以及 8-worker 并发日志聚合与 RESP 协议 KV 引擎。

| 负载 | 分类 | 计算特征 | 主源 | 对照语言 |
| --- | --- | --- | --- | --- |
| `des_network_sim` | `control` | 二叉堆事件队列驱动 32 节点二维网格分组交换仿真（65,000 包） | [`des_network_sim.xu`](../des_network_sim.xu) | Go / C / Rust / Swift |
| `lbm_fluid_2d` | `graphics` | D2Q9 BGK 格子玻尔兹曼流体腔 + 圆柱绕流（64×64 × 140 步） | [`lbm_fluid_2d.xu`](../lbm_fluid_2d.xu) | Go / C / Rust / Swift |
| `blackscholes_opt` | `ai` | 纯代数多阶 Horner `exp`/`ln` + Abramowitz-Stegun 期权定价（250k） | [`blackscholes_opt.xu`](../blackscholes_opt.xu) | Go / C / Rust / Swift |
| `mlkem_ntt` | `crypto` | FIPS 203 ML-KEM $\mathbb{Z}_{3329}[X]/(X^{256}+1)$ NTT/INTT 与 $k=3$ 矩阵乘 | [`mlkem_ntt.xu`](../mlkem_ntt.xu) | Go / C / Rust / Swift |
| `related_post_gen` | `data` | Zipf 标签倒排索引与 Top-5 相关文章共现推荐（4,000 篇） | [`related_post_gen.xu`](../related_post_gen.xu) | Go / C / Rust / Swift |
| `raft_sim` | `storage` | 5 节点 Raft 选举/日志复制/法定提交 + 周期分区（24,000 ticks） | [`raft_sim.xu`](../raft_sim.xu) | Go / C / Rust / Swift |
| `onebrc_parallel` | `concurrency` | 1BRC 启发 8-worker `chan` 气象行生成、字节解析与站点聚合（3.14M 行） | [`onebrc_parallel.xu`](../onebrc_parallel.xu) | Go / C / Rust |
| `resp_kv_concurrent` | `concurrency` | 8-worker 分片 Redis RESP2 协议解析、KV 执行与响应编码（1.31M 次） | [`resp_kv_concurrent.xu`](../resp_kv_concurrent.xu) | Go / C / Rust |

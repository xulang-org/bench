# AI Infrastructure, Media & Signal Codecs Suite (Batch H)

Self-contained deterministic benchmarks covering LLM BPE tokenization, quantized Transformer inference (`llama2.c` style), HNSW approximate nearest neighbor vector search, QOI lossless image coding, JPEG baseline 8×8 DCT/RLE, real-time stereo audio Biquad+FIR DSP, and RFC 1951 DEFLATE compression. All 7 workloads provide five-language ports (`Xu`, `Go`, `C`, `Rust`, `Swift`) with LF-normalized deterministic stdout goldens.

| Benchmark | Category | Domain / Algorithm | Scale | Golden |
|---|---|---|---|---|
| `bpe_tokenizer` | `ai` | 64-rule BPE merge encoding & lossless stack decoding | 120 × 2,048 bytes | `191237\n180258383\n` |
| `llama_quant_infer` | `ai` | Q8 grouped-dequant Transformer (`dim=64`, RoPE, KV-cache, attention, FFN) | 16 seqs × 32 steps | `10362\n150328\n` |
| `hnsw_ann_search` | `ai` | 4-level HNSW 16D L2 graph build (`M=8`) & Top-8 beam search | 2,048 pts × 1,600 queries | `228564\n406714241\n` |
| `qoi_image_codec` | `graphics` | QOI lossless RGBA encoder/decoder (`RUN`/`INDEX`/`DIFF`/`LUMA`/`RGB`/`RGBA`) | 256×256 × 16 passes | `3131504\n29718156\n` |
| `jpeg_dct_rle` | `graphics` | 8×8 integer 2D-DCT, quantization, ZigZag, DC/AC RLE & IDCT | 256×256 × 16 passes | `171504\n118018740\n` |
| `audio_biquad_dsp` | `graphics` | 4-stage stereo DF-II Biquad IIR + 16-tap FIR + 2× decimation | 384 × 1,024 samples | `54117\n2803\n` |
| `deflate_codec` | `systems` | RFC 1951 LZ77 hash-chain + static Huffman LSB codec & decode verify | 4 × 16 × 16 KiB | `3492121\n340499023\n` |
